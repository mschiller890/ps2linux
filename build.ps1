#requires -Version 5.1
<#
  build.ps1 - rebuild the boot images and sync them to the stick.

      powershell -ExecutionPolicy Bypass -File .\build.ps1 [-Drive E] [-NoCopy]

  Builds images\INITRD-*.GZ from images\rollback\INITRD-STOCK.GZ plus src\*.sh,
  checks /sbin/init round-trips through the new image, then copies images,
  tools and configs to the stick, removes the retired pfetch and rewrites
  LINUX\docs\SHA256SUMS.txt. Never writes PS2NS\CONFIG.TXT or DISC.BIN.
#>
[CmdletBinding()]
param(
  [ValidatePattern('^[A-Za-z]$')][string]$Drive = 'E',
  [switch]$NoCopy
)

$ErrorActionPreference = 'Stop'
$root     = $PSScriptRoot
$images   = Join-Path $root 'images'
$src      = Join-Path $root 'src'
$tools    = Join-Path $root 'tools'
$configs  = Join-Path $root 'configs'
$stockGz  = Join-Path $images 'rollback\INITRD-STOCK.GZ'
$patch    = Join-Path $root 'scripts\patch-initrd.ps1'
$maxInit  = 4096        # bytes the stock image has for /sbin/init

function Step([string]$text) { Write-Host "`n== $text" -ForegroundColor Cyan }
function Ok([string]$text)   { Write-Host "   ok   $text" -ForegroundColor Green }
function Info([string]$text) { Write-Host "        $text" }
function Fail([string]$text) { Write-Host "   FAIL $text" -ForegroundColor Red }

# --- 7-Zip ----------------------------------------------------------------
$sevenZip = (Get-Command 7z -ErrorAction SilentlyContinue).Source
foreach ($candidate in 'C:\Program Files\7-Zip\7z.exe',
                       "$env:USERPROFILE\scoop\shims\7z.exe") {
  if (-not $sevenZip -and (Test-Path $candidate)) { $sevenZip = $candidate }
}
if (-not $sevenZip) { throw '7z.exe not found. Install 7-Zip or put 7z on PATH.' }

foreach ($p in $stockGz, $patch, (Join-Path $src 'init-shell.sh'),
                 (Join-Path $src 'init-rw.sh')) {
  if (-not (Test-Path $p)) { throw "missing: $p" }
}

# --- 1. msh safety --------------------------------------------------------
# A construct msh cannot parse kills PID 1 before anything prints, so a broken
# script must never reach an image.
Step 'Checking the scripts the initrd runs (BusyBox v0.60.5 msh)'
$mshChecks = @(
  @{ Name = 'function definition'; Pattern = '(?m)^\s*\w+\s*\(\)' }
  @{ Name = 'brace group';         Pattern = '(^|;|\|\|)\s*\{\s' }
  @{ Name = 'elif';                Pattern = '(^|;)\s*elif\b' }
  @{ Name = 'arithmetic $(( ))';   Pattern = '\$\(\(' }
  @{ Name = 'pattern trim ${x%y}'; Pattern = '\$\{[A-Za-z0-9_]+(%|#)' }
  @{ Name = '[[ ]]';               Pattern = '\[\[' }
  @{ Name = 'backtick';            Pattern = '`' }
)
$bad = $false
foreach ($f in (Join-Path $src 'init-shell.sh'), (Join-Path $src 'init-rw.sh'),
               (Join-Path $tools 'init-config.sh'), (Join-Path $tools 'boot.sh')) {
  $lines = [IO.File]::ReadAllLines($f)
  $code  = ($lines | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
  $hits  = @()
  foreach ($c in $mshChecks) { if ($code -match $c.Pattern) { $hits += $c.Name } }
  if ([IO.File]::ReadAllText($f).Contains("`r")) { $hits += 'CRLF line endings' }
  $len = (Get-Item $f).Length
  if ($hits.Count) {
    Fail ('{0} ({1} B): {2}' -f (Split-Path $f -Leaf), $len, ($hits -join ', '))
    $bad = $true
  } else {
    Ok ('{0,-16} {1,5} B' -f (Split-Path $f -Leaf), $len)
  }
}
if ($bad) {
  throw 'Refusing to build: a script above is outside what msh can parse. Fix it first.'
}

# --- 2. rebuild -----------------------------------------------------------
function Build-Initrd([string]$scriptPath, [string]$outGz) {
  $work = Join-Path $workRoot ([IO.Path]::GetFileNameWithoutExtension($outGz))
  New-Item -ItemType Directory -Force -Path $work | Out-Null
  & $sevenZip e $stockGz "-o$work" -y | Out-Null
  $raw = Get-ChildItem $work -File | Select-Object -First 1 -ExpandProperty FullName
  & $patch -Image $raw -Script $scriptPath -Out (Join-Path $work 'patched') | Out-Null
  $bytes = [IO.File]::ReadAllBytes((Join-Path $work 'patched'))
  $fs = [IO.File]::Create($outGz)
  $gz = New-Object IO.Compression.GZipStream($fs, [IO.Compression.CompressionLevel]::Optimal)
  $gz.Write($bytes, 0, $bytes.Length); $gz.Close(); $fs.Close()
}

$workRoot = Join-Path $env:TEMP ('ps2build-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $workRoot | Out-Null

$targets = @(
  @{ Script = (Join-Path $src 'init-shell.sh'); Gz = (Join-Path $images 'INITRD-SHELL.GZ'); What = 'shell mode (bash + winns)' }
  @{ Script = (Join-Path $src 'init-rw.sh');    Gz = (Join-Path $images 'INITRD-RW4.GZ');  What = 'NetSurf autostart' }
)

Step 'Rebuilding the boot images from the pristine stock initrd'
foreach ($t in $targets) {
  $size = (Get-Item $t.Script).Length
  if ($size -gt $maxInit) { throw "$($t.Script) is $size B, the image only has $maxInit B for /sbin/init." }
  Build-Initrd $t.Script $t.Gz
  Ok ('{0,-18} {1,7} B   {2}' -f (Split-Path $t.Gz -Leaf), (Get-Item $t.Gz).Length, $t.What)
}

# --- 3. verify ------------------------------------------------------------
Step 'Verifying: /sbin/init read back out of each new .GZ'
foreach ($t in $targets) {
  $vdir = Join-Path $workRoot ('verify-' + [IO.Path]::GetFileNameWithoutExtension($t.Gz))
  New-Item -ItemType Directory -Force -Path $vdir | Out-Null
  & $sevenZip e $t.Gz "-o$vdir" -y | Out-Null
  $raw = Get-ChildItem $vdir -File | Select-Object -First 1 -ExpandProperty FullName
  $idir = Join-Path $vdir 'init'
  & $sevenZip e $raw 'sbin/init' "-o$idir" -y | Out-Null
  $got  = (Get-FileHash (Join-Path $idir 'init') -Algorithm SHA256).Hash
  $want = (Get-FileHash $t.Script -Algorithm SHA256).Hash
  if ($got -ne $want) { throw "round-trip mismatch in $($t.Gz)" }
  Ok ('{0,-18} sbin/init == {1}' -f (Split-Path $t.Gz -Leaf), (Split-Path $t.Script -Leaf))
}

# --- 4. sync --------------------------------------------------------------
$stick = "${Drive}:\"
if ($NoCopy) {
  Step 'Sync skipped (-NoCopy)'
} elseif (-not (Test-Path (Join-Path $stick 'PS2NS'))) {
  Step "Sync skipped: no PS2NS folder on $stick"
  Info 'Attach the stick and run again, or pass -Drive X.'
} else {
  Step "Syncing to $stick"
  foreach ($img in 'INITRD-SHELL.GZ', 'INITRD-RW4.GZ') {
    $p = Join-Path $images $img
    if (Test-Path $p) { Copy-Item $p (Join-Path $stick 'PS2NS') -Force; Info "PS2NS\$img" }
  }
  Copy-Item (Join-Path $tools '*') (Join-Path $stick 'PS2NS\TOOLS') -Force
  Info 'PS2NS\TOOLS\ (boot.sh, init-config.sh, ps2fetch, neofetch)'
  Copy-Item (Join-Path $configs 'CONFIG-*.TXT') (Join-Path $stick 'PS2NS') -Force
  Info 'PS2NS\CONFIG-*.TXT variants (CONFIG.TXT untouched)'

  $docs = Join-Path $stick 'LINUX\docs'
  New-Item -ItemType Directory -Force -Path $docs | Out-Null
  Copy-Item (Join-Path $root 'README-LINUX.txt') $stick -Force
  Copy-Item (Join-Path $src 'init-shell.sh'), (Join-Path $src 'init-rw.sh'),
            $patch, (Join-Path $tools 'ps2fetch') $docs -Force
  Info 'E:\README-LINUX.txt and LINUX\docs\'

  foreach ($dead in 'PS2NS\TOOLS\pfetch', 'PS2NS\TOOLS\install-tools.sh',
                   'PS2NS\INITRD-RW2.GZ', 'PS2NS\INITRD-RW3.GZ',
                   'PS2NS\INITRD26-RW.GZ', 'PS2NS\CONFIG-2.6-RW.TXT',
                   'LINUX\docs\CONFIG.TXT.custom-2.6.35.4-example',
                   'README-LINUX-CZ.txt') {
    $p = Join-Path $stick $dead
    if (Test-Path $p) { Remove-Item $p -Force; Info "removed the retired $dead" }
  }

  $manifest = Join-Path $docs 'SHA256SUMS.txt'
  $files = @()
  foreach ($dir in (Join-Path $stick 'PS2NS'), (Join-Path $stick 'LINUX')) {
    $files += Get-ChildItem $dir -Recurse -File | Where-Object { $_.FullName -ne $manifest }
  }
  $lines = foreach ($f in $files) {
    '{0}  {1}' -f (Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLower(), $f.FullName.Substring(3)
  }
  [IO.File]::WriteAllLines($manifest, $lines, (New-Object Text.ASCIIEncoding))
  Ok "manifest rewritten: $($lines.Count) files"
}

# --- summary --------------------------------------------------------------
$marker = (Select-String -Path (Join-Path $tools 'boot.sh') -Pattern '^V=').Line
Step 'Summary'
Info "boot images : $(@(Get-ChildItem $images -File -Filter *.GZ).Count) in images\"
Info "tool version: $marker"
Info 'next        : boot the console, then run: ps2fetch'

Remove-Item $workRoot -Recurse -Force -ErrorAction SilentlyContinue
