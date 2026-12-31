#Requires -Version 5.1
<#
.SYNOPSIS
    win-clean: Safe, reversible Windows tracker removal, debloat, and speedup utility.

.DESCRIPTION
    Applies declarative, auditable privacy and performance tweaks defined in config/tweaks.json.
    Creates a rollback JSON backup before making any change and optionally creates a System Restore Point.

.PARAMETER Profile
    Preset profile to apply: safe (default), balanced, or performance.

.PARAMETER DryRun
    Preview every change that would be made without modifying the system.

.PARAMETER CleanTemp
    Clean temporary files, Delivery Optimization cache, and flush DNS cache.

.PARAMETER ClearUpdateCache
    Also clear C:\Windows\SoftwareDistribution\Download (briefly stops/restarts wuauserv).

.PARAMETER RemoveBloatApps
    Remove optional Microsoft promotional/bloat AppX packages listed in config/tweaks.json.

.PARAMETER StartupAudit
    Print a read-only table of programs configured to launch at Windows startup.

.PARAMETER Status
    Show current state of tweaks for the selected profile (read-only).

.PARAMETER Restore
    Restore the latest backup (or the file specified by -BackupFile).

.PARAMETER BackupFile
    Specific backup JSON file to restore when used with -Restore.

.PARAMETER SkipRestorePoint
    Skip attempting to create a Windows System Restore Point.

.PARAMETER ConfigPath
    Path to tweaks.json configuration file.

.PARAMETER BackupDir
    Directory where rollback backup JSON files are stored.

.PARAMETER LogDir
    Directory where execution logs are saved.

.EXAMPLE
    .\src\Invoke-WinClean.ps1 -Profile safe -DryRun
    Preview all changes in the safe profile without modifying anything.

.EXAMPLE
    .\src\Invoke-WinClean.ps1 -Profile safe -CleanTemp
    Apply safe tracker/ad cleanup and clean temporary caches.

.EXAMPLE
    .\src\Invoke-WinClean.ps1 -Restore
    Revert the most recent win-clean backup.
#>

[CmdletBinding()]
param(
    [ValidateSet('safe', 'balanced', 'performance')]
    [string]$Profile,

    [switch]$DryRun,
    [switch]$CleanTemp,
    [switch]$ClearUpdateCache,
    [switch]$RemoveBloatApps,
    [switch]$StartupAudit,
    [switch]$Status,
    [switch]$Restore,
    [string]$BackupFile,
    [switch]$SkipRestorePoint,

    [string]$ConfigPath,
    [string]$BackupDir,
    [string]$LogDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptRoot

if (-not $ConfigPath) { $ConfigPath = Join-Path -Path $repoRoot -ChildPath 'config\tweaks.json' }
if (-not $BackupDir)  { $BackupDir  = Join-Path -Path $repoRoot -ChildPath 'backups' }
if (-not $LogDir)     { $LogDir     = Join-Path -Path $repoRoot -ChildPath 'logs' }

Import-Module (Join-Path -Path $scriptRoot -ChildPath 'WinClean.Common.psm1') -Force

function Show-WinCleanBanner {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  win-clean  |  Safe Windows Privacy & Speedup Utility' -ForegroundColor Cyan
    Write-Host '  Reversible  |  Transparent  |  Defender-Safe' -ForegroundColor DarkCyan
    Write-Host '============================================================' -ForegroundColor Cyan
}

function Assert-AdminIfNeeded {
    param([switch]$DryRun)
    if ($DryRun) { return }
    if (-not (Test-IsAdmin)) {
        Write-WinCleanLog -Level 'ERROR' -Message 'Administrator privileges are required to apply changes or restore backups. Right-click win-clean.bat -> Run as administrator, or open an elevated PowerShell window.'
        exit 1
    }
}

function Invoke-ProfileRun {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Config,

        [Parameter(Mandatory = $true)]
        [ValidateSet('safe', 'balanced', 'performance')]
        [string]$SelectedProfile,

        [switch]$DryRun,
        [switch]$DoCleanTemp,
        [switch]$DoClearUpdateCache,
        [switch]$DoRemoveBloatApps,
        [switch]$DoSkipRestorePoint
    )

    Assert-AdminIfNeeded -DryRun:$DryRun

    $logFile = Initialize-WinCleanLog -LogDir $LogDir
    Write-WinCleanLog -Level 'INFO' -Message "Starting win-clean (profile: $SelectedProfile, dryRun: $DryRun)"
    Write-WinCleanLog -Level 'INFO' -Message "Log file: $logFile"

    if (-not $DoSkipRestorePoint) {
        New-WinCleanRestorePoint -DryRun:$DryRun
    }

    $backup = New-WinCleanBackupObject -Profile $SelectedProfile

    $regTweaks = @($Config.registry | Where-Object { $_.profiles -contains $SelectedProfile })
    $svcTweaks = @($Config.services | Where-Object { $_.profiles -contains $SelectedProfile })
    $taskTweaks = @($Config.scheduledTasks | Where-Object { $_.profiles -contains $SelectedProfile })

    Write-WinCleanLog -Level 'INFO' -Message "Processing $($regTweaks.Count) registry tweaks..."
    foreach ($t in $regTweaks) {
        Set-WinCleanRegistryValue -Tweak $t -Backup $backup -DryRun:$DryRun
    }

    Write-WinCleanLog -Level 'INFO' -Message "Processing $($svcTweaks.Count) service tweaks..."
    foreach ($s in $svcTweaks) {
        Set-WinCleanServiceStartup -ServiceTweak $s -Backup $backup -DryRun:$DryRun
    }

    Write-WinCleanLog -Level 'INFO' -Message "Processing $($taskTweaks.Count) scheduled task tweaks..."
    foreach ($tk in $taskTweaks) {
        Disable-WinCleanScheduledTask -TaskTweak $tk -Backup $backup -DryRun:$DryRun
    }

    if (-not $DryRun) {
        $hasChanges = ($backup.registry.Count -gt 0) -or ($backup.services.Count -gt 0) -or ($backup.scheduledTasks.Count -gt 0)
        if ($hasChanges) {
            Save-WinCleanBackup -Backup $backup -BackupDir $BackupDir | Out-Null
        }
        else {
            Write-WinCleanLog -Level 'INFO' -Message 'No settings needed changing; system already matches this profile.'
        }
    }

    if ($DoRemoveBloatApps) {
        Write-WinCleanLog -Level 'INFO' -Message "Processing $($Config.appxPackages.Count) optional AppX bloat packages..."
        Remove-WinCleanAppxPackages -Packages $Config.appxPackages -DryRun:$DryRun
    }

    if ($DoCleanTemp) {
        Write-WinCleanLog -Level 'INFO' -Message 'Running temporary file and cache cleanup...'
        Clear-WinCleanTempFiles -ClearUpdateCache:$DoClearUpdateCache -DryRun:$DryRun
    }

    if ($DryRun) {
        Write-WinCleanLog -Level 'DRYRUN' -Message 'Dry run complete. No changes were made to your PC.'
    }
    else {
        Write-WinCleanLog -Level 'OK' -Message 'win-clean completed! Restart Windows for all changes to take full effect.'
    }
}

function Invoke-RestoreFlow {
    param(
        [string]$ExplicitBackupFile,
        [switch]$DryRun
    )

    Assert-AdminIfNeeded -DryRun:$DryRun
    Initialize-WinCleanLog -LogDir $LogDir | Out-Null

    $target = $ExplicitBackupFile
    if (-not $target) {
        if (-not (Test-Path -LiteralPath $BackupDir)) {
            Write-WinCleanLog -Level 'ERROR' -Message "No backup directory found at $BackupDir"
            return
        }
        $latest = Get-ChildItem -LiteralPath $BackupDir -Filter 'backup-*.json' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($null -eq $latest) {
            Write-WinCleanLog -Level 'ERROR' -Message "No backup files found in $BackupDir"
            return
        }
        $target = $latest.FullName
    }

    Restore-WinCleanBackup -BackupFile $target -DryRun:$DryRun
}

if (-not (Test-Path -LiteralPath $ConfigPath)) {
    Write-Host "Configuration file not found: $ConfigPath" -ForegroundColor Red
    exit 1
}

$config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json

# Direct CLI mode when any action switch or -Profile is supplied
$cliMode = $PSBoundParameters.ContainsKey('Profile') -or $CleanTemp -or $ClearUpdateCache -or $RemoveBloatApps -or $StartupAudit -or $Status -or $Restore

if ($cliMode) {
    Show-WinCleanBanner

    if ($Restore) {
        Invoke-RestoreFlow -ExplicitBackupFile $BackupFile -DryRun:$DryRun
        exit 0
    }

    if ($Status) {
        $checkProfile = if ($Profile) { $Profile } else { 'safe' }
        Get-WinCleanStatus -Config $config -Profile $checkProfile
    }

    if ($StartupAudit) {
        Get-WinCleanStartupReport
    }

    if ($Profile) {
        Invoke-ProfileRun -Config $config -SelectedProfile $Profile -DryRun:$DryRun -DoCleanTemp:$CleanTemp -DoClearUpdateCache:$ClearUpdateCache -DoRemoveBloatApps:$RemoveBloatApps -DoSkipRestorePoint:$SkipRestorePoint
    }
    elseif ($CleanTemp -or $ClearUpdateCache -or $RemoveBloatApps) {
        Assert-AdminIfNeeded -DryRun:$DryRun
        Initialize-WinCleanLog -LogDir $LogDir | Out-Null
        if ($RemoveBloatApps) {
            Remove-WinCleanAppxPackages -Packages $config.appxPackages -DryRun:$DryRun
        }
        if ($CleanTemp -or $ClearUpdateCache) {
            Clear-WinCleanTempFiles -ClearUpdateCache:$ClearUpdateCache -DryRun:$DryRun
        }
    }

    exit 0
}

# Interactive Menu Mode
while ($true) {
    Show-WinCleanBanner
    $adminText = if (Test-IsAdmin) { 'Administrator' } else { 'Standard User (read-only options only)' }
    Write-Host "  Privilege level: $adminText" -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [1] Preview Safe cleanup (Dry Run - makes no changes)'
    Write-Host '  [2] Apply Safe profile + temp cleanup (Recommended)'
    Write-Host '  [3] Apply Balanced profile + temp cleanup (Edge/Bing/Widgets/AI policies)'
    Write-Host '  [4] Apply Performance profile + deep cache cleanup'
    Write-Host '  [5] Remove optional Microsoft bloat apps (interactive confirm)'
    Write-Host '  [6] Audit startup apps (read-only)'
    Write-Host '  [7] Check current tracker/privacy status (read-only)'
    Write-Host '  [8] Restore latest backup'
    Write-Host '  [0] Exit'
    Write-Host ''

    $choice = Read-Host 'Select an option'

    switch ($choice.Trim()) {
        '1' {
            Invoke-ProfileRun -Config $config -SelectedProfile 'safe' -DryRun -DoCleanTemp -DoSkipRestorePoint
        }
        '2' {
            Invoke-ProfileRun -Config $config -SelectedProfile 'safe' -DoCleanTemp -DoSkipRestorePoint:$SkipRestorePoint
        }
        '3' {
            Invoke-ProfileRun -Config $config -SelectedProfile 'balanced' -DoCleanTemp -DoSkipRestorePoint:$SkipRestorePoint
        }
        '4' {
            $confirm = Read-Host 'Performance profile includes SysMain->Manual and UI/background tweaks. Continue? (y/N)'
            if ($confirm -match '^[Yy]$') {
                Invoke-ProfileRun -Config $config -SelectedProfile 'performance' -DoCleanTemp -DoClearUpdateCache -DoSkipRestorePoint:$SkipRestorePoint
            }
        }
        '5' {
            Write-Host ''
            Write-Host 'Optional Microsoft AppX packages that will be removed:' -ForegroundColor Yellow
            foreach ($pkg in $config.appxPackages) {
                Write-Host "  - $($pkg.pattern): $($pkg.description)"
            }
            Write-Host ''
            $confirm = Read-Host 'Remove these optional apps if installed? (y/N)'
            if ($confirm -match '^[Yy]$') {
                Assert-AdminIfNeeded
                Initialize-WinCleanLog -LogDir $LogDir | Out-Null
                Remove-WinCleanAppxPackages -Packages $config.appxPackages
            }
        }
        '6' {
            Get-WinCleanStartupReport
        }
        '7' {
            Get-WinCleanStatus -Config $config -Profile 'balanced'
        }
        '8' {
            Invoke-RestoreFlow
        }
        '0' {
            Write-Host 'Goodbye!' -ForegroundColor Cyan
            exit 0
        }
        default {
            Write-Host 'Invalid choice. Please enter a number from 0 to 8.' -ForegroundColor Yellow
        }
    }

    Write-Host ''
    Read-Host 'Press Enter to return to the menu' | Out-Null
}
