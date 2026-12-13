<#
  Replaces /sbin/init in the ext2 initrd image without Linux tools.

      powershell -File .\scripts\patch-initrd.ps1 `
          -Image C:\tmp\INITRD -Script .\src\init-rw.sh -Out C:\tmp\INITRD-RW

  Direct blocks only; the new script must fit what the old one already
  allocated (4096 B in the stock image).
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$Image,
  [Parameter(Mandatory)][string]$Script,
  [Parameter(Mandatory)][string]$Out
)
$ErrorActionPreference = 'Stop'

$bytes   = [IO.File]::ReadAllBytes($Image)
$content = [IO.File]::ReadAllBytes($Script)

function U16([int]$o) { [BitConverter]::ToUInt16($bytes, $o) }
function U32([int]$o) { [BitConverter]::ToUInt32($bytes, $o) }

# --- superblock -------------------------------------------------------------
$sb = 1024
if ((U16 ($sb + 56)) -ne 0xEF53) { throw 'Not an ext2 filesystem (bad magic).' }
$logBlockSize   = U32 ($sb + 24)
$bs             = 1024 -shl [int]$logBlockSize
$firstDataBlock = U32 ($sb + 20)
$inodesPerGroup = U32 ($sb + 40)
$inodeSize      = if ((U32 ($sb + 76)) -ge 1) { U16 ($sb + 88) } else { 128 }
if ($inodeSize -lt 128) { $inodeSize = 128 }
Write-Host "block size $bs, inode size $inodeSize, inodes/group $inodesPerGroup"

# --- group descriptor / inode table ----------------------------------------
$gdt = ($firstDataBlock + 1) * $bs
$inodeTableBlock = U32 ($gdt + 8)
Write-Host "inode table at block $inodeTableBlock"

function Get-InodeOffset([int]$ino) {
  $inodeTableBlock * $bs + (($ino - 1) % $inodesPerGroup) * $inodeSize
}

function Get-BlockPtr([int]$ino, [int]$i) {
  U32 ((Get-InodeOffset $ino) + 40 + 4 * $i)
}

function Get-DirectBlocks([int]$ino, [int]$size) {
  $count = [math]::Ceiling($size / $bs)
  if ($count -gt 12) { throw "inode $ino uses indirect blocks - not supported." }
  $list = @()
  for ($i = 0; $i -lt $count; $i++) { $list += (Get-BlockPtr $ino $i) }
  $list
}

function Find-DirEntry([int]$dirIno, [string]$name) {
  $dirOff  = Get-InodeOffset $dirIno
  $dirSize = U32 ($dirOff + 4)
  foreach ($blk in (Get-DirectBlocks $dirIno $dirSize)) {
    $off = $blk * $bs
    $pos = 0
    while ($pos -lt $bs) {
      $entryIno = U32 ($off + $pos)
      $recLen   = U16 ($off + $pos + 4)
      $nameLen  = $bytes[$off + $pos + 6]
      if ($recLen -eq 0) { break }
      if ($nameLen -gt 0 -and $entryIno -ne 0) {
        $entryName = [Text.Encoding]::ASCII.GetString($bytes, $off + $pos + 8, $nameLen)
        if ($entryName -eq $name) { return $entryIno }
      }
      $pos += $recLen
    }
  }
  throw "entry '$name' not found in inode $dirIno"
}

$rootIno = 2
$sbinIno = Find-DirEntry $rootIno 'sbin'
$initIno = Find-DirEntry $sbinIno 'init'
$initOff = Get-InodeOffset $initIno
$oldSize = U32 ($initOff + 4)
$oldAlloc = (U32 ($initOff + 28)) * 512
Write-Host "found /sbin/init: inode $initIno, size $oldSize, allocated $oldAlloc"

# --- sanity check: the inode content must look like the old init script -----
$oldBlocks = Get-DirectBlocks $initIno $oldSize
$oldText = [Text.Encoding]::ASCII.GetString($bytes, $oldBlocks[0] * $bs, [math]::Min(80, $oldSize))
if ($oldText -notmatch '^#!/bin/sh') { throw "unexpected /sbin/init content: $oldText" }

$need = [math]::Ceiling($content.Length / $bs)
if ($need -gt $oldBlocks.Count) { throw "new script needs $need blocks, only $($oldBlocks.Count) available." }
if ($content.Length -gt $oldAlloc) { throw "new script ($($content.Length) B) exceeds allocation ($oldAlloc B)." }
if ($content.Length -lt 64) { throw 'new script looks suspiciously short.' }

# --- write the script into the same blocks, clear the rest of the last block -
for ($i = 0; $i -lt $need; $i++) {
  $dst = $oldBlocks[$i] * $bs
  $n = [math]::Min($bs, $content.Length - $i * $bs)
  [Array]::Copy($content, $i * $bs, $bytes, $dst, $n)
  if ($n -lt $bs) { [Array]::Clear($bytes, $dst + $n, $bs - $n) }
}
$sizeBytes = [BitConverter]::GetBytes([uint32]$content.Length)
[Array]::Copy($sizeBytes, 0, $bytes, $initOff + 4, 4)

[IO.File]::WriteAllBytes($Out, $bytes)

# --- verify by re-reading the result ---------------------------------------
$check = [IO.File]::ReadAllBytes($Out)
$bs2 = 1024 -shl [int]([BitConverter]::ToUInt32($check, $sb + 24))
$newIno = U32 ($initOff + 4)
$start = $oldBlocks[0] * $bs2
$textLen = [math]::Min(64, $newIno)
$head = [Text.Encoding]::ASCII.GetString($check, $start, $textLen)
Write-Host "patched size $newIno, first line: $($head.Split("`n")[0])"
if ($newIno -ne $content.Length) { throw 'verification failed: size mismatch.' }
Write-Host "OK -> $Out"
