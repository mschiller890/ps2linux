#requires -Version 5.1
<#
  make-usb.ps1 - rebuild the whole stick from scratch.

      powershell -File .\scripts\make-usb.ps1 -Drive E

  Downloads the kernels, initrds and live USB from SourceForge into a cache,
  extracts the live tree to <Drive>:\PS2NS, adds our tools, configs and images,
  copies the extra kernels to <Drive>:\LINUX, and adds the
  "Linux (Kernelloader)" FMCB entry (originals kept as *.orig).
  Downloads are cached and the config edit is idempotent, so re-running is safe.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][ValidatePattern('^[A-Za-z]$')][string]$Drive,
  [string]$Cache = (Join-Path $env:TEMP 'opencode\ps2linux'),
  [string]$SevenZip = 'C:\Program Files\7-Zip\7z.exe'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$root = "${Drive}:\"
if (-not (Test-Path $root)) { throw "Drive $root not found." }
if (-not (Test-Path $SevenZip)) {
  $SevenZip = (Get-Command 7z -ErrorAction SilentlyContinue).Source
  if (-not $SevenZip) { throw "7z.exe not found (install 7-Zip or pass -SevenZip)." }
}
New-Item -ItemType Directory -Force -Path $Cache | Out-Null

$sf = 'https://sourceforge.net/projects/kernelloader/files'
$files = @(
  @{ Name = 'ps2linux_live_v5_pal_netsurf_usb.7z'
     Url  = "$sf/BlackRhino%20Linux%20Distribution/Live%20Linux%20USB/PS2%20Live%20Linux%20USB%20v5/ps2linux_live_v5_pal_netsurf_usb.7z/download" }
  @{ Name = 'kloader3.0.elf'
     Url  = "$sf/Kernelloader/Kernelloader%203.0/kloader3.0.elf/download" }
  @{ Name = 'vmlinux_v11.gz'
     Url  = "$sf/Linux%202.6/Linux%202.6%20Test%20Files%20Version%2011/vmlinux_v11.gz/download" }
  @{ Name = 'initrd_v11.gz'
     Url  = "$sf/Linux%202.6/Linux%202.6%20Test%20Files%20Version%2011/initrd_v11.gz/download" }
  @{ Name = 'linux-2.6.35.4-mipsel-ps2-modules-v11.tar.bz2'
     Url  = "$sf/Linux%202.6/Linux%202.6%20Test%20Files%20Version%2011/linux-2.6.35.4-mipsel-ps2-modules-v11.tar.bz2/download" }
  @{ Name = 'vmlinux_fat_and_slim_v4.gz'
     Url  = "$sf/Linux%202.4/Linux%202.4.17%20Kernel/vmlinux_fat_and_slim_v4.gz/download" }
  @{ Name = 'initrd.gz-ps2-20071224'
     Url  = "$sf/Initial%20RAM%20Disc/Initrd%20for%20general%20testing%20and%20installing%20BlackRhino/initrd.gz-ps2-20071224/download" }
  @{ Name = 'initrd.usb2.gz'
     Url  = "$sf/Initial%20RAM%20Disc/Initrd%20for%20booting%20from%20USB%20memory%20stick/initrd.usb2.gz/download" }
  @{ Name = 'blackrhino_baseimage-1.0.tar.gz'
     Url  = "$sf/BlackRhino%20Linux%20Distribution/Base%20Image/blackrhino_baseimage-1.0.tar.gz/download" }
  @{ Name = 'readme_kloader3.0.txt'
     Url  = "$sf/Kernelloader/Kernelloader%203.0/readme_kloader3.0.txt/download" }
  @{ Name = 'readme_linux_2.6_test_v11.txt'
     Url  = "$sf/Linux%202.6/Linux%202.6%20Test%20Files%20Version%2011/readme_linux_2.6_test_v11.txt/download" }
)

foreach ($f in $files) {
  $p = Join-Path $Cache $f.Name
  if (-not (Test-Path $p)) {
    Write-Host "Downloading $($f.Name) ..."
    & curl.exe -sS -L --retry 3 -o $p $f.Url
    if ($LASTEXITCODE) { throw "Download failed: $($f.Name)" }
  }
}

Write-Host 'Extracting live system to PS2NS ...'
& $SevenZip x (Join-Path $Cache 'ps2linux_live_v5_pal_netsurf_usb.7z') -o$root -y | Out-Null
if ($LASTEXITCODE) { throw '7-Zip extraction failed.' }

$dirs = 'LINUX\kloader', 'LINUX\kernel-2.6.35.4', 'LINUX\kernel-2.4.17',
        'LINUX\persistent', 'LINUX\modules', 'LINUX\docs'
foreach ($d in $dirs) { New-Item -ItemType Directory -Force -Path (Join-Path $root $d) | Out-Null }

$copy = @{
  'kloader3.0.elf'                                 = 'LINUX\kloader\kloader3.0.elf'
  'vmlinux_v11.gz'                                 = 'LINUX\kernel-2.6.35.4\vmlinux_v11.gz'
  'initrd_v11.gz'                                  = 'LINUX\kernel-2.6.35.4\initrd_v11.gz'
  'vmlinux_fat_and_slim_v4.gz'                     = 'LINUX\kernel-2.4.17\vmlinux_fat_and_slim_v4.gz'
  'initrd.gz-ps2-20071224'                         = 'LINUX\kernel-2.4.17\initrd.gz'
  'initrd.usb2.gz'                                 = 'LINUX\persistent\initrd.usb2.gz'
  'blackrhino_baseimage-1.0.tar.gz'                = 'LINUX\persistent\blackrhino_baseimage-1.0.tar.gz'
  'linux-2.6.35.4-mipsel-ps2-modules-v11.tar.bz2'  = 'LINUX\modules\linux-2.6.35.4-mipsel-ps2-modules-v11.tar.bz2'
  'readme_kloader3.0.txt'                          = 'LINUX\docs\readme_kloader3.0.txt'
  'readme_linux_2.6_test_v11.txt'                  = 'LINUX\docs\readme_linux_2.6_test_v11.txt'
}
foreach ($k in $copy.Keys) { Copy-Item (Join-Path $Cache $k) (Join-Path $root $copy[$k]) -Force }

# FMCB menu entry (keep the original config as *.orig)
function Add-LinuxEntry([string]$Path) {
  $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::ASCII)
  if ($text -match 'name_OSDSYS_ITEM_6\s*=\s*Linux') { return }
  if (-not (Test-Path "$Path.orig")) { Copy-Item $Path "$Path.orig" }
  $entry = "name_OSDSYS_ITEM_6 = Linux (Kernelloader)`n" +
           "path1_OSDSYS_ITEM_6 = mass:/PS2NS/kloader.elf`n" +
           "path2_OSDSYS_ITEM_6 = mc?:/kloader/kloader3.0.elf`n" +
           "path3_OSDSYS_ITEM_6 = mc?:/BOOT/kloader3.0.elf`n"
  $sep = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
  $entry = $entry -replace "`n", $sep
  $text = $text.Replace("name_OSDSYS_ITEM_98", $entry + "name_OSDSYS_ITEM_98")
  [IO.File]::WriteAllText($Path, $text, [Text.Encoding]::ASCII)
}
$cnf = Join-Path $root 'INSTALL\SYS-CONF\FREEMCB.CNF'
if (Test-Path $cnf) {
  Add-LinuxEntry $cnf
  Copy-Item $cnf (Join-Path $root 'FREEMCB.CNF') -Force
}

Copy-Item (Join-Path $repo 'README-LINUX.txt') $root -Force -ErrorAction SilentlyContinue

# our own additions: boot scripts, config variants and the patched initrds
$toolsSrc = Join-Path $repo 'tools'
$imgSrc   = Join-Path $repo 'images'
$ps2ns    = Join-Path $root 'PS2NS'
New-Item -ItemType Directory -Force -Path (Join-Path $ps2ns 'TOOLS') | Out-Null
Copy-Item (Join-Path $toolsSrc '*') (Join-Path $ps2ns 'TOOLS') -Force
Copy-Item (Join-Path $repo 'configs\CONFIG-*.TXT') $ps2ns -Force -ErrorAction SilentlyContinue
foreach ($img in 'INITRD-SHELL.GZ', 'INITRD-RW4.GZ') {
  $p = Join-Path $imgSrc $img
  if (Test-Path $p) { Copy-Item $p $ps2ns -Force }
  else { Write-Warning "$img not built yet - run build.ps1 afterwards." }
}
if (Test-Path (Join-Path $root 'PS2NS\CONFIG.TXT')) {
  Copy-Item (Join-Path $root 'PS2NS\CONFIG.TXT') (Join-Path $root 'LINUX\docs\CONFIG.TXT.live-orig') -Force
}
Get-ChildItem (Join-Path $root 'LINUX') -Recurse -File |
  Get-FileHash -Algorithm SHA256 |
  ForEach-Object { '{0}  {1}' -f $_.Hash.ToLower(), $_.Path.Substring(2).Replace('\', '/') } |
  Set-Content (Join-Path $root 'LINUX\docs\SHA256SUMS.txt') -Encoding ascii

Write-Host "Done. Check $root and read README-LINUX.txt."
