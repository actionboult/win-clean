#Requires -Version 5.1
<#
.SYNOPSIS
    Core helper module for win-clean: backup, logging, safe registry/service/task tweaks,
    cache cleanup, startup auditing, and full rollback support.
#>

Set-StrictMode -Version Latest

$script:LogFilePath = $null

function Initialize-WinCleanLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$LogDir
    )

    if (-not (Test-Path -LiteralPath $LogDir)) {
        New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
    }

    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $script:LogFilePath = Join-Path -Path $LogDir -ChildPath "win-clean-$timestamp.log"
    return $script:LogFilePath
}

function Write-WinCleanLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet('INFO', 'OK', 'WARN', 'ERROR', 'DRYRUN')]
        [string]$Level = 'INFO'
    )

    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "[$timestamp] [$Level] $Message"

    switch ($Level) {
        'OK'     { Write-Host $line -ForegroundColor Green }
        'WARN'   { Write-Host $line -ForegroundColor Yellow }
        'ERROR'  { Write-Host $line -ForegroundColor Red }
        'DRYRUN' { Write-Host $line -ForegroundColor Cyan }
        default  { Write-Host $line -ForegroundColor Gray }
    }

    if ($script:LogFilePath) {
        Add-Content -LiteralPath $script:LogFilePath -Value $line -Encoding UTF8
    }
}

function Test-IsAdmin {
    [CmdletBinding()]
    param()

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function New-WinCleanBackupObject {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Profile
    )

    return [PSCustomObject]@{
        schemaVersion  = '1.0.0'
        createdAt      = (Get-Date).ToString('o')
        computerName   = $env:COMPUTERNAME
        profile        = $Profile
        registry       = New-Object System.Collections.Generic.List[object]
        services       = New-Object System.Collections.Generic.List[object]
        scheduledTasks = New-Object System.Collections.Generic.List[object]
    }
}

function Save-WinCleanBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object]$Backup,

        [Parameter(Mandatory = $true)]
        [string]$BackupDir
    )

    if (-not (Test-Path -LiteralPath $BackupDir)) {
        New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
    }

    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $path = Join-Path -Path $BackupDir -ChildPath "backup-$timestamp.json"
    $Backup | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $path -Encoding UTF8
    Write-WinCleanLog -Level 'OK' -Message "Saved rollback backup to $path"
    return $path
}

function New-WinCleanRestorePoint {
    [CmdletBinding()]
    param(
        [switch]$DryRun
    )

    if ($DryRun) {
        Write-WinCleanLog -Level 'DRYRUN' -Message 'Would create System Restore Point "win-clean backup".'
        return
    }

    try {
        Enable-ComputerRestore -Drive 'C:\' -ErrorAction Stop
        Checkpoint-Computer -Description 'win-clean backup' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        Write-WinCleanLog -Level 'OK' -Message 'Created System Restore Point "win-clean backup".'
    }
    catch {
        Write-WinCleanLog -Level 'WARN' -Message "Could not create System Restore Point (Windows limits creation to once per 24h, or System Protection may be disabled): $($_.Exception.Message)"
    }
}

function Set-WinCleanRegistryValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object]$Tweak,

        [Parameter(Mandatory = $true)]
        [object]$Backup,

        [switch]$DryRun
    )

    $keyExisted = Test-Path -LiteralPath $Tweak.path
    $valueExisted = $false
    $previousValue = $null
    $previousType = $null

    if ($keyExisted) {
        $existingKey = Get-Item -LiteralPath $Tweak.path -ErrorAction SilentlyContinue
        if ($null -ne $existingKey -and ($existingKey.GetValueNames() -contains $Tweak.name)) {
            $valueExisted = $true
            $previousValue = $existingKey.GetValue($Tweak.name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            $previousType = $existingKey.GetValueKind($Tweak.name).ToString()
        }
    }

    if ($DryRun) {
        $currentDisplay = if ($valueExisted) { "$previousValue ($previousType)" } else { '<not set>' }
        Write-WinCleanLog -Level 'DRYRUN' -Message "[$($Tweak.id)] $($Tweak.path)\$($Tweak.name): $currentDisplay -> $($Tweak.value) ($($Tweak.type))"
        return
    }

    if ($valueExisted -and ($previousValue -eq $Tweak.value)) {
        Write-WinCleanLog -Level 'INFO' -Message "[$($Tweak.id)] Already set to $($Tweak.value)."
        return
    }

    try {
        if (-not $keyExisted) {
            New-Item -Path $Tweak.path -Force -ErrorAction Stop | Out-Null
        }

        $Backup.registry.Add([PSCustomObject]@{
            id            = $Tweak.id
            path          = $Tweak.path
            name          = $Tweak.name
            keyExisted    = $keyExisted
            valueExisted  = $valueExisted
            previousValue = $previousValue
            previousType  = $previousType
        })

        New-ItemProperty -Path $Tweak.path -Name $Tweak.name -Value $Tweak.value -PropertyType $Tweak.type -Force -ErrorAction Stop | Out-Null
        Write-WinCleanLog -Level 'OK' -Message "[$($Tweak.id)] Set $($Tweak.name) = $($Tweak.value)"
    }
    catch {
        Write-WinCleanLog -Level 'ERROR' -Message "[$($Tweak.id)] Failed to set $($Tweak.path)\$($Tweak.name): $($_.Exception.Message)"
    }
}

function Set-WinCleanServiceStartup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object]$ServiceTweak,

        [Parameter(Mandatory = $true)]
        [object]$Backup,

        [switch]$DryRun
    )

    $svc = Get-Service -Name $ServiceTweak.name -ErrorAction SilentlyContinue
    if ($null -eq $svc) {
        Write-WinCleanLog -Level 'INFO' -Message "[$($ServiceTweak.id)] Service '$($ServiceTweak.name)' not present on this system. Skipping."
        return
    }

    $wmiSvc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$($ServiceTweak.name)'" -ErrorAction SilentlyContinue
    $originalStartMode = if ($null -ne $wmiSvc) { $wmiSvc.StartMode } else { $svc.StartType.ToString() }
    if ($originalStartMode -eq 'Auto') {
        $originalStartMode = 'Automatic'
    }
    $wasRunning = ($svc.Status -eq 'Running')

    if ($DryRun) {
        Write-WinCleanLog -Level 'DRYRUN' -Message "[$($ServiceTweak.id)] Service '$($ServiceTweak.name)': StartMode $originalStartMode -> $($ServiceTweak.startupType) (Running: $wasRunning)"
        return
    }

    if ($originalStartMode -eq $ServiceTweak.startupType -and (-not ($ServiceTweak.startupType -eq 'Disabled' -and $wasRunning))) {
        Write-WinCleanLog -Level 'INFO' -Message "[$($ServiceTweak.id)] Service '$($ServiceTweak.name)' already set to $($ServiceTweak.startupType)."
        return
    }

    try {
        $Backup.services.Add([PSCustomObject]@{
            id                = $ServiceTweak.id
            name              = $ServiceTweak.name
            originalStartMode = $originalStartMode
            wasRunning        = $wasRunning
        })

        Set-Service -Name $ServiceTweak.name -StartupType $ServiceTweak.startupType -ErrorAction Stop
        if ($ServiceTweak.startupType -eq 'Disabled' -and $wasRunning) {
            Stop-Service -Name $ServiceTweak.name -Force -ErrorAction SilentlyContinue
        }
        Write-WinCleanLog -Level 'OK' -Message "[$($ServiceTweak.id)] Service '$($ServiceTweak.name)' set to $($ServiceTweak.startupType)."
    }
    catch {
        Write-WinCleanLog -Level 'ERROR' -Message "[$($ServiceTweak.id)] Failed to update service '$($ServiceTweak.name)': $($_.Exception.Message)"
    }
}

function Disable-WinCleanScheduledTask {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object]$TaskTweak,

        [Parameter(Mandatory = $true)]
        [object]$Backup,

        [switch]$DryRun
    )

    $task = Get-ScheduledTask -TaskPath $TaskTweak.path -TaskName $TaskTweak.name -ErrorAction SilentlyContinue
    if ($null -eq $task) {
        Write-WinCleanLog -Level 'INFO' -Message "[$($TaskTweak.id)] Task '$($TaskTweak.path)$($TaskTweak.name)' not found. Skipping."
        return
    }

    $wasEnabled = ($task.State -ne 'Disabled')

    if ($DryRun) {
        Write-WinCleanLog -Level 'DRYRUN' -Message "[$($TaskTweak.id)] Task '$($TaskTweak.path)$($TaskTweak.name)': State $($task.State) -> Disabled"
        return
    }

    if (-not $wasEnabled) {
        Write-WinCleanLog -Level 'INFO' -Message "[$($TaskTweak.id)] Task '$($TaskTweak.name)' already disabled."
        return
    }

    try {
        $Backup.scheduledTasks.Add([PSCustomObject]@{
            id         = $TaskTweak.id
            path       = $TaskTweak.path
            name       = $TaskTweak.name
            wasEnabled = $wasEnabled
        })

        Disable-ScheduledTask -TaskPath $TaskTweak.path -TaskName $TaskTweak.name -ErrorAction Stop | Out-Null
        Write-WinCleanLog -Level 'OK' -Message "[$($TaskTweak.id)] Disabled task '$($TaskTweak.name)'."
    }
    catch {
        Write-WinCleanLog -Level 'ERROR' -Message "[$($TaskTweak.id)] Failed to disable task '$($TaskTweak.name)': $($_.Exception.Message)"
    }
}

function Remove-WinCleanAppxPackages {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$Packages,

        [switch]$DryRun
    )

    foreach ($pkg in $Packages) {
        $installed = Get-AppxPackage -Name $pkg.pattern -ErrorAction SilentlyContinue
        $provisioned = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like $pkg.pattern }

        if ($null -eq $installed -and $null -eq $provisioned) {
            Write-WinCleanLog -Level 'INFO' -Message "[$($pkg.id)] Package '$($pkg.pattern)' not installed."
            continue
        }

        if ($DryRun) {
            Write-WinCleanLog -Level 'DRYRUN' -Message "[$($pkg.id)] Would remove AppX package '$($pkg.pattern)' ($($pkg.description))."
            continue
        }

        try {
            if ($null -ne $installed) {
                $installed | Remove-AppxPackage -ErrorAction Stop
            }
            if ($null -ne $provisioned) {
                $provisioned | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
            }
            Write-WinCleanLog -Level 'OK' -Message "[$($pkg.id)] Removed '$($pkg.pattern)'."
        }
        catch {
            Write-WinCleanLog -Level 'WARN' -Message "[$($pkg.id)] Could not fully remove '$($pkg.pattern)': $($_.Exception.Message)"
        }
    }
}

function Clear-DirectoryContentsSafe {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$Label,

        [switch]$DryRun
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return [int64]0
    }

    $bytesFound = [int64]0
    $items = Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($null -eq $items) {
        return [int64]0
    }

    $files = Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue
    if ($null -ne $files) {
        $measure = ($files | Measure-Object -Property Length -Sum).Sum
        if ($null -ne $measure) {
            $bytesFound = [int64]$measure
        }
    }

    $sizeMB = [math]::Round($bytesFound / 1MB, 2)

    if ($DryRun) {
        Write-WinCleanLog -Level 'DRYRUN' -Message "Would clean $Label ($Path) - approx. $sizeMB MB"
        return $bytesFound
    }

    $bytesFreed = [int64]0
    foreach ($item in $items) {
        try {
            $itemBytes = [int64]0
            if ($item.PSIsContainer) {
                $subSum = (Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
                if ($null -ne $subSum) { $itemBytes = [int64]$subSum }
            }
            else {
                $itemBytes = [int64]$item.Length
            }

            Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
            $bytesFreed += $itemBytes
        }
        catch {
            # In-use temp files are expected and safely skipped.
            continue
        }
    }

    $freedMB = [math]::Round($bytesFreed / 1MB, 2)
    Write-WinCleanLog -Level 'OK' -Message "Cleaned $Label - freed approx. $freedMB MB (locked files skipped)."
    return $bytesFreed
}

function Clear-WinCleanTempFiles {
    [CmdletBinding()]
    param(
        [switch]$ClearUpdateCache,
        [switch]$DryRun
    )

    $totalBytes = [int64]0
    $totalBytes += Clear-DirectoryContentsSafe -Path $env:TEMP -Label 'User Temp' -DryRun:$DryRun
    $totalBytes += Clear-DirectoryContentsSafe -Path 'C:\Windows\Temp' -Label 'Windows Temp' -DryRun:$DryRun

    if ($ClearUpdateCache) {
        $wuPath = 'C:\Windows\SoftwareDistribution\Download'
        if ($DryRun) {
            $totalBytes += Clear-DirectoryContentsSafe -Path $wuPath -Label 'Windows Update Download Cache' -DryRun
        }
        else {
            $wuService = Get-Service -Name 'wuauserv' -ErrorAction SilentlyContinue
            $wasRunning = ($null -ne $wuService -and $wuService.Status -eq 'Running')
            try {
                if ($wasRunning) {
                    Stop-Service -Name 'wuauserv' -Force -ErrorAction SilentlyContinue
                }
                $totalBytes += Clear-DirectoryContentsSafe -Path $wuPath -Label 'Windows Update Download Cache'
            }
            finally {
                if ($wasRunning) {
                    Start-Service -Name 'wuauserv' -ErrorAction SilentlyContinue
                }
            }
        }
    }

    if ($DryRun) {
        Write-WinCleanLog -Level 'DRYRUN' -Message 'Would clear Delivery Optimization cache and flush DNS cache.'
    }
    else {
        if (Get-Command -Name 'Delete-DeliveryOptimizationCache' -ErrorAction SilentlyContinue) {
            try {
                Delete-DeliveryOptimizationCache -Force -ErrorAction Stop | Out-Null
                Write-WinCleanLog -Level 'OK' -Message 'Cleared Delivery Optimization cache.'
            }
            catch {
                Write-WinCleanLog -Level 'WARN' -Message "Delivery Optimization cache cleanup skipped: $($_.Exception.Message)"
            }
        }
        if (Get-Command -Name 'Clear-DnsClientCache' -ErrorAction SilentlyContinue) {
            Clear-DnsClientCache -ErrorAction SilentlyContinue
            Write-WinCleanLog -Level 'OK' -Message 'Flushed DNS resolver cache.'
        }
    }

    $totalMB = [math]::Round($totalBytes / 1MB, 2)
    Write-WinCleanLog -Level 'INFO' -Message "Temp cleanup total (estimated): $totalMB MB"
}

function Get-WinCleanStartupReport {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host '=== Startup Apps Audit (Read-Only) ===' -ForegroundColor Cyan

    $runKeys = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
    )

    $entries = New-Object System.Collections.Generic.List[object]

    foreach ($key in $runKeys) {
        if (Test-Path -LiteralPath $key) {
            $props = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
            if ($null -ne $props) {
                foreach ($p in $props.PSObject.Properties) {
                    if ($p.Name -notlike 'PS*') {
                        $entries.Add([PSCustomObject]@{
                            Source  = $key
                            Name    = $p.Name
                            Command = [string]$p.Value
                        })
                    }
                }
            }
        }
    }

    $startupFolders = @(
        [Environment]::GetFolderPath('Startup'),
        [Environment]::GetFolderPath('CommonStartup')
    )

    foreach ($folder in $startupFolders) {
        if ($folder -and (Test-Path -LiteralPath $folder)) {
            Get-ChildItem -LiteralPath $folder -File -ErrorAction SilentlyContinue | ForEach-Object {
                $entries.Add([PSCustomObject]@{
                    Source  = $folder
                    Name    = $_.Name
                    Command = $_.FullName
                })
            }
        }
    }

    if ($entries.Count -eq 0) {
        Write-Host 'No startup entries found.' -ForegroundColor Green
        return
    }

    $entries | Format-Table -AutoSize -Wrap
    Write-Host 'Tip: Review these in Task Manager -> Startup apps to disable any apps you do not need at boot.' -ForegroundColor Yellow
}

function Get-WinCleanStatus {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object]$Config,

        [ValidateSet('safe', 'balanced', 'performance')]
        [string]$Profile = 'safe'
    )

    Write-Host ''
    Write-Host "=== win-clean Status Check (profile: $Profile) ===" -ForegroundColor Cyan

    $regApplied = 0
    $regTotal = 0
    foreach ($t in $Config.registry) {
        if ($t.profiles -contains $Profile) {
            $regTotal++
            $val = $null
            if (Test-Path -LiteralPath $t.path) {
                $k = Get-Item -LiteralPath $t.path -ErrorAction SilentlyContinue
                if ($null -ne $k -and ($k.GetValueNames() -contains $t.name)) {
                    $val = $k.GetValue($t.name)
                }
            }
            if ($val -eq $t.value) {
                $regApplied++
                Write-Host "  [CLEAN]   $($t.id)" -ForegroundColor Green
            }
            else {
                $shown = if ($null -eq $val) { '<not set>' } else { "$val" }
                Write-Host "  [DEFAULT] $($t.id) (current: $shown, target: $($t.value))" -ForegroundColor Yellow
            }
        }
    }

    $svcApplied = 0
    $svcTotal = 0
    foreach ($s in $Config.services) {
        if ($s.profiles -contains $Profile) {
            $svcTotal++
            $wmi = Get-CimInstance -ClassName Win32_Service -Filter "Name='$($s.name)'" -ErrorAction SilentlyContinue
            if ($null -eq $wmi) {
                $svcApplied++
                Write-Host "  [N/A]     $($s.id) (service not installed)" -ForegroundColor DarkGray
            }
            else {
                $mode = if ($wmi.StartMode -eq 'Auto') { 'Automatic' } else { $wmi.StartMode }
                if ($mode -eq $s.startupType) {
                    $svcApplied++
                    Write-Host "  [CLEAN]   $($s.id) ($mode)" -ForegroundColor Green
                }
                else {
                    Write-Host "  [DEFAULT] $($s.id) (current: $mode, target: $($s.startupType))" -ForegroundColor Yellow
                }
            }
        }
    }

    $taskApplied = 0
    $taskTotal = 0
    foreach ($tk in $Config.scheduledTasks) {
        if ($tk.profiles -contains $Profile) {
            $taskTotal++
            $found = Get-ScheduledTask -TaskPath $tk.path -TaskName $tk.name -ErrorAction SilentlyContinue
            if ($null -eq $found) {
                $taskApplied++
                Write-Host "  [N/A]     $($tk.id) (task not found)" -ForegroundColor DarkGray
            }
            elseif ($found.State -eq 'Disabled') {
                $taskApplied++
                Write-Host "  [CLEAN]   $($tk.id) (Disabled)" -ForegroundColor Green
            }
            else {
                Write-Host "  [DEFAULT] $($tk.id) (current: $($found.State), target: Disabled)" -ForegroundColor Yellow
            }
        }
    }

    Write-Host ''
    Write-Host "Summary ($Profile): Registry $regApplied/$regTotal | Services $svcApplied/$svcTotal | Tasks $taskApplied/$taskTotal" -ForegroundColor Cyan
}

function Restore-WinCleanBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$BackupFile,

        [switch]$DryRun
    )

    if (-not (Test-Path -LiteralPath $BackupFile)) {
        Write-WinCleanLog -Level 'ERROR' -Message "Backup file not found: $BackupFile"
        return
    }

    $backup = Get-Content -LiteralPath $BackupFile -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-WinCleanLog -Level 'INFO' -Message "Restoring backup created at $($backup.createdAt) (profile: $($backup.profile))"

    foreach ($reg in $backup.registry) {
        if ($DryRun) {
            Write-WinCleanLog -Level 'DRYRUN' -Message "Would restore registry $($reg.path)\$($reg.name) (valueExisted: $($reg.valueExisted))"
            continue
        }

        try {
            if ($reg.valueExisted) {
                if (-not (Test-Path -LiteralPath $reg.path)) {
                    New-Item -Path $reg.path -Force | Out-Null
                }
                New-ItemProperty -Path $reg.path -Name $reg.name -Value $reg.previousValue -PropertyType $reg.previousType -Force -ErrorAction Stop | Out-Null
                Write-WinCleanLog -Level 'OK' -Message "[$($reg.id)] Restored $($reg.name) = $($reg.previousValue)"
            }
            elseif (Test-Path -LiteralPath $reg.path) {
                Remove-ItemProperty -Path $reg.path -Name $reg.name -ErrorAction SilentlyContinue
                Write-WinCleanLog -Level 'OK' -Message "[$($reg.id)] Removed added value $($reg.name)"
            }
        }
        catch {
            Write-WinCleanLog -Level 'ERROR' -Message "[$($reg.id)] Failed to restore registry value: $($_.Exception.Message)"
        }
    }

    foreach ($svc in $backup.services) {
        if ($DryRun) {
            Write-WinCleanLog -Level 'DRYRUN' -Message "Would restore service '$($svc.name)' to $($svc.originalStartMode) (wasRunning: $($svc.wasRunning))"
            continue
        }

        try {
            Set-Service -Name $svc.name -StartupType $svc.originalStartMode -ErrorAction Stop
            if ($svc.wasRunning) {
                Start-Service -Name $svc.name -ErrorAction SilentlyContinue
            }
            Write-WinCleanLog -Level 'OK' -Message "[$($svc.id)] Restored service '$($svc.name)' to $($svc.originalStartMode)."
        }
        catch {
            Write-WinCleanLog -Level 'ERROR' -Message "[$($svc.id)] Failed to restore service '$($svc.name)': $($_.Exception.Message)"
        }
    }

    foreach ($tk in $backup.scheduledTasks) {
        if ($DryRun) {
            Write-WinCleanLog -Level 'DRYRUN' -Message "Would re-enable task '$($tk.path)$($tk.name)'"
            continue
        }

        try {
            if ($tk.wasEnabled) {
                Enable-ScheduledTask -TaskPath $tk.path -TaskName $tk.name -ErrorAction Stop | Out-Null
                Write-WinCleanLog -Level 'OK' -Message "[$($tk.id)] Re-enabled task '$($tk.name)'."
            }
        }
        catch {
            Write-WinCleanLog -Level 'ERROR' -Message "[$($tk.id)] Failed to re-enable task '$($tk.name)': $($_.Exception.Message)"
        }
    }

    Write-WinCleanLog -Level 'OK' -Message 'Restore finished. Restart Windows for all changes to take full effect.'
}

Export-ModuleMember -Function @(
    'Initialize-WinCleanLog',
    'Write-WinCleanLog',
    'Test-IsAdmin',
    'New-WinCleanBackupObject',
    'Save-WinCleanBackup',
    'New-WinCleanRestorePoint',
    'Set-WinCleanRegistryValue',
    'Set-WinCleanServiceStartup',
    'Disable-WinCleanScheduledTask',
    'Remove-WinCleanAppxPackages',
    'Clear-WinCleanTempFiles',
    'Get-WinCleanStartupReport',
    'Get-WinCleanStatus',
    'Restore-WinCleanBackup'
)
