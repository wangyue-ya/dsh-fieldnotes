# slim-dsh.ps1 - reclaim disk under ~/.dsh without touching live profiles
#
#   .\slim-dsh.ps1 -DryRun    # report only
#   .\slim-dsh.ps1            # actually delete
#
# Only touches: component_crx_cache contents, duplicate ffmpeg copies, ff.zip.
# Never touches: cookies, login state, profile dirs themselves, bin/ffmpeg.exe,
# Chrome's Privacy Sandbox .ort models (see README: they are safe but a class riskier).

param([switch]$DryRun)

$ErrorActionPreference = 'SilentlyContinue'
$root = Join-Path $env:USERPROFILE '.dsh'
if (-not (Test-Path $root)) { Write-Host "no $root"; exit 1 }

function SizeMB($p) {
  [math]::Round(((Get-ChildItem $p -Recurse -File | Measure-Object Length -Sum).Sum) / 1MB, 1)
}

# --- who is live ---------------------------------------------------------
$live = @()
Get-CimInstance Win32_Process -Filter "Name='chrome.exe'" | ForEach-Object {
  if ($_.CommandLine -match 'user-data-dir=(?:"([^"]+)"|(\S+))') {
    $p = ($matches[1] + $matches[2]).Trim()
    if ($p) { $live += $p }
  }
}
$live = $live | Sort-Object -Unique

Write-Host "== live chrome profiles =="
if ($live) { $live | ForEach-Object { Write-Host "  $_" } } else { Write-Host "  (none)" }

# --- 1. big files --------------------------------------------------------
Write-Host "`n== files > 100 MB =="
Get-ChildItem $root -Recurse -File |
  Where-Object { $_.Length -gt 100MB } |
  Sort-Object Length -Descending |
  ForEach-Object { Write-Host ("{0,7:N0} MB  {1}" -f ($_.Length / 1MB), $_.FullName.Replace($root, '')) }

# --- 2. component caches -------------------------------------------------
Write-Host "`n== component_crx_cache =="
$freed = 0.0
Get-ChildItem $root -Recurse -Directory -Filter 'component_crx_cache' | ForEach-Object {
  $profDir = $_.Parent.FullName
  $inUse = $live | Where-Object { $profDir.StartsWith($_, 'OrdinalIgnoreCase') }
  if ($inUse) { Write-Host ("  skip (live)  {0}" -f $profDir.Replace($root, '')); return }

  $sz = SizeMB $_.FullName
  if ($DryRun) {
    Write-Host ("  would free {0,7:N1} MB  {1}" -f $sz, $profDir.Replace($root, ''))
  } else {
    Get-ChildItem $_.FullName -File | Remove-Item -Force
    Write-Host ("  freed {0,7:N1} MB  {1}" -f $sz, $profDir.Replace($root, ''))
  }
  $freed += $sz
}

# --- 3. duplicate ffmpeg -------------------------------------------------
Write-Host "`n== ffmpeg copies =="
$ffRoot = Join-Path $root 'tools\ffmpeg'
if (Test-Path $ffRoot) {
  Get-ChildItem $ffRoot -Directory |
    Where-Object { $_.Name -ne 'bin' } | ForEach-Object {
      $sz = SizeMB $_.FullName
      if ($DryRun) {
        Write-Host ("  would free {0,7:N1} MB  {1}" -f $sz, $_.FullName.Replace($root, ''))
      } else {
        Remove-Item $_.FullName -Recurse -Force
        Write-Host ("  freed {0,7:N1} MB  {1}" -f $sz, $_.FullName.Replace($root, ''))
      }
      $freed += $sz
    }

  $zip = Join-Path $ffRoot 'ff.zip'
  if (Test-Path $zip) {
    $sz = [math]::Round((Get-Item $zip).Length / 1MB, 1)
    if ($DryRun) {
      Write-Host ("  would free {0,7:N1} MB  tools\ffmpeg\ff.zip" -f $sz)
    } else {
      Remove-Item $zip -Force
      Write-Host ("  freed {0,7:N1} MB  tools\ffmpeg\ff.zip" -f $sz)
    }
    $freed += $sz
  }

  Write-Host ("`nffmpeg bin intact: {0}" -f (Test-Path (Join-Path $ffRoot 'bin\ffmpeg.exe')))
}

Write-Host ("`nTOTAL {0}: {1:N1} MB" -f $(if ($DryRun) { 'reclaimable' } else { 'freed' }), $freed)
