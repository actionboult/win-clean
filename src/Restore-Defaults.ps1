#Requires -Version 5.1
<#
.SYNOPSIS
    Convenience wrapper to restore the latest win-clean backup (or a specific file).
#>

[CmdletBinding()]
param(
    [string]$BackupFile,
    [switch]$DryRun
)

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$invokePath = Join-Path -Path $scriptRoot -ChildPath 'Invoke-WinClean.ps1'

$params = @{
    Restore = $true
}
if ($BackupFile) { $params['BackupFile'] = $BackupFile }
if ($DryRun)     { $params['DryRun'] = $true }

& $invokePath @params
