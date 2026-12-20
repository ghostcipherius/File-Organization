<# :
@echo off
start "Deep Nested File Finder" powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-Location -LiteralPath '%~dp0'; Invoke-Expression ([System.IO.File]::ReadAllText('%~f0'))"
exit /b
#>

$Host.UI.RawUI.WindowTitle = "Deep Nested File Finder (PowerShell)"
$root = (Get-Location).Path
$selfName = [System.IO.Path]::GetFileName($MyInvocation.MyCommand.Path)

Clear-Host
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "        DEEP NESTED FILE FINDER           " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Target Directory: $root" -ForegroundColor DarkGray
Write-Host ""

$query = (Read-Host "Enter keyword or extension to search (e.g. report, .pdf, IMG2024 - or press Enter for ALL files)").Trim()

Write-Host ""
Write-Host "Scanning all nested subfolders..." -ForegroundColor Cyan

# Recursively search every subfolder at any depth
$matches = @(Get-ChildItem -LiteralPath $root -File -Recurse -Force -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -ne $selfName -and
    $_.Extension -notin @(".ps1", ".bat") -and
    ($query -eq "" -or $_.Name -like "*$query*")
})

if ($matches.Count -eq 0) {
    Write-Host "No matching files found anywhere in the subfolders." -ForegroundColor Yellow
    Read-Host "Press Enter to exit"
    exit
}

$totalBytes = ($matches | Measure-Object -Property Length -Sum).Sum
if (-not $totalBytes) { $totalBytes = 0 }
$totalMB = [math]::Round($totalBytes / 1MB, 2)

Write-Host "Found $($matches.Count) matching file(s) ($totalMB MB total):" -ForegroundColor Green
Write-Host ""

# Display clean table directly in PowerShell
$table = foreach ($m in $matches) {
    $relFolder = $m.DirectoryName.Substring($root.Length)
    if ($relFolder -eq "") { $relFolder = "\ (Main Folder)" }
    [PSCustomObject]@{
        FileName   = $m.Name
        "Size(KB)" = [math]::Round($m.Length / 1KB, 1)
        Modified   = $m.LastWriteTime.ToString("yyyy-MM-dd")
        Location   = $relFolder
    }
}

$table | Format-Table -AutoSize

Write-Host "What would you like to do with these $($matches.Count) found file(s)?" -ForegroundColor Cyan
Write-Host "  [1] Keep them where they are (Exit)" -ForegroundColor White
Write-Host "  [2] COPY all found files into a 'FOUND_FILES' folder" -ForegroundColor White
Write-Host "  [3] MOVE all found files into a 'FOUND_FILES' folder" -ForegroundColor White
Write-Host "  [4] Open results in a searchable PowerShell Grid Window" -ForegroundColor White
$action = (Read-Host "Enter choice (1-4)").Trim()

if ($action -eq "4") {
    $table | Out-GridView -Title "Deep File Finder Results ($($matches.Count) files)" -Wait
    Read-Host "Press Enter to exit"
    exit
}

if ($action -ne "2" -and $action -ne "3") {
    Write-Host "Done! Files left in their original locations." -ForegroundColor Yellow
    Read-Host "Press Enter to exit"
    exit
}

$destDir = Join-Path $root "FOUND_FILES"
if (-not (Test-Path -LiteralPath $destDir)) {
    New-Item -ItemType Directory -Path $destDir | Out-Null
}

$processed = 0
$failed = 0

foreach ($file in $matches) {
    if ($file.DirectoryName -eq $destDir) { continue }

    $dest = Join-Path $destDir $file.Name
    $num = 1
    while (Test-Path -LiteralPath $dest) {
        $newName = "{0}_{1}{2}" -f $file.BaseName, $num, $file.Extension
        $dest = Join-Path $destDir $newName
        $num++
    }

    try {
        if ($action -eq "2") {
            Copy-Item -LiteralPath $file.FullName -Destination $dest -ErrorAction Stop
        } else {
            Move-Item -LiteralPath $file.FullName -Destination $dest -ErrorAction Stop
        }
        $processed++
    } catch {
        Write-Host "Failed: $($file.FullName) - $($_.Exception.Message)" -ForegroundColor Red
        $failed++
    }
}

$verb = if ($action -eq "2") { "copied" } else { "moved" }
Write-Host ""
Write-Host "Done! Successfully $verb $processed file(s) into FOUND_FILES. (Failed: $failed)" -ForegroundColor Green
Read-Host "Press Enter to exit"
