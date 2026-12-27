param([switch]$Now)

$services = [ordered]@{
    'wuauserv' = 4; 'UsoSvc' = 4; 'WaaSMedicSvc' = 4
    'SCardSvr' = 4; 'ScDeviceEnum' = 4; 'SCPolicySvc' = 4; 'UmRdpService' = 4; 'TabletInputService' = 4; 'TapiSrv' = 4
    'IntelConnectService' = 4; 'Intel Connectivity Network Service' = 4; 'Intel Analytics Service' = 4; 'IDBWM' = 4
    'dptftcs' = 4; 'WMIRegistrationService' = 4; 'InventorySvc' = 4; 'whesvc' = 4
    'lfsvc' = 4; 'MapsBroker' = 4; 'DusmSvc' = 4; 'OneSyncSvc' = 4; 'LanmanServer' = 4
    'PimIndexMaintenanceSvc' = 4; 'UnistoreSvc' = 4; 'UserDataSvc' = 4
    'DiagTrack' = 4; 'dmwappushservice' = 4; 'PcaSvc' = 4; 'WerSvc' = 4; 'WSAIFabricSvc' = 4
    'RetailDemo' = 4; 'wisvc' = 4; 'WpcMonSvc' = 4; 'WalletService' = 4; 'PhoneSvc' = 4; 'SmsRouter' = 4; 'RemoteRegistry' = 4
    'XblAuthManager' = 4; 'XblGameSave' = 4; 'XboxNetApiSvc' = 4
    'vgk' = 4; 'vgc' = 4; 'WSearch' = 4; 'TrkWks' = 4; 'iphlpsvc' = 4; 'lmhosts' = 4; 'SSDPSRV' = 4
    'CDPSvc' = 4; 'CDPUserSvc' = 4; 'WpnService' = 4; 'WpnUserService' = 4; 'PenService' = 4; 'cbdhsvc' = 4
    'SensorService' = 4; 'SensrSvc' = 4; 'SensorDataService' = 4; 'ElanTouchXiSvc' = 4
    'DolbyDAXAPI' = 4; 'IntelAudioService' = 4; 'RtkAudioUniversalService' = 4; 'cplspcon' = 4; 'Intel(R) Platform License Manager Service' = 4
    'jhi_service' = 3; 'StiSvc' = 3; 'ClickToRunSvc' = 3; 'AppXSvc' = 3; 'CoworkVMService' = 3; 'WPodsService' = 3
}
$tasks = @(
    '\Microsoft\Windows\UpdateOrchestrator\*'
    '\Microsoft\Windows\WindowsUpdate\*'
    '\Microsoft\Windows\WaaSMedic\*'
    '\Microsoft\Windows\InstallService\*'
    '\Microsoft\Windows\AccountHealth\*'
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser*'
    '\Microsoft\Windows\Application Experience\MareBackup'
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask'
    '\Microsoft\Windows\Application Experience\StartupAppTask'
    '\Microsoft\Windows\AppListBackup\*'
    '\Microsoft\Windows\CloudRestore\*'
    '\Microsoft\Windows\ConsentUX\UnifiedConsent\*'
    '\Microsoft\Windows\Autochk\Proxy'
    '\Microsoft\Windows\Customer Experience Improvement Program\*'
    '\Microsoft\Windows\Device Information\*'
    '\Microsoft\Windows\DeviceDirectoryClient\*'
    '\Microsoft\Windows\DiskDiagnostic\*'
    '\Microsoft\Windows\Feedback\*'
    '\Microsoft\Windows\Maps\*'
    '\Microsoft\Windows\PerformanceTrace\*'
    '\Microsoft\Windows\PI\Sqm-Tasks'
    '\Microsoft\Windows\Power Efficiency Diagnostics\*'
    '\Microsoft\Windows\Shell\FamilySafety*'
    '\Microsoft\Windows\Shell\ThemesSyncedImageDownload'
    '\Microsoft\Windows\Sustainability\*'
    '\Microsoft\Windows\Windows Error Reporting\*'
    '\Microsoft\Windows\WindowsAI\*'
    '\Microsoft\Windows\Work Folders\*'
    '\Microsoft\XblGameSave\*'
    '\Microsoft\Windows\Active Directory Rights Management Services Client\*'
    '\Microsoft\Windows\BitLocker\*'
    '\Microsoft\Windows\Chkdsk\ProactiveScan'
    '\Microsoft\Windows\Data Integrity Scan\*'
    '\Microsoft\Windows\Diagnosis\*'
    '\Microsoft\Windows\DiskFootprint\*'
    '\Microsoft\Windows\DUSM\*'
    '\Microsoft\Windows\EDP\*'
    '\Microsoft\Windows\FileHistory\*'
    '\Microsoft\Windows\Flighting\*'
    '\Microsoft\Windows\Hotpatch\*'
    '\Microsoft\Windows\input\*'
    '\Microsoft\Windows\International\*'
    '\Microsoft\Windows\LanguageComponentsInstaller\*'
    '\Microsoft\Windows\Location\*'
    '\Microsoft\Windows\Maintenance\WinSAT'
    '\Microsoft\Windows\Management\Provisioning\*'
    '\Microsoft\Windows\MemoryDiagnostic\*'
    '\Microsoft\Windows\Multimedia\SystemSoundsService'
    '\Microsoft\Windows\Printing\EduPrintProv'
    '\Microsoft\Windows\ReFsDedupSvc\*'
    '\Microsoft\Windows\Shell\IndexerAutomaticMaintenance'
    '\Microsoft\Windows\SpacePort\*'
    '\Microsoft\Windows\Storage Tiers Management\*'
    '\Microsoft\Windows\Subscription\*'
    '\Microsoft\Windows\Sysmain\*'
    '\Microsoft\Windows\SystemRestore\SR'
    '\Microsoft\Windows\UPnP\*'
    '\Microsoft\Windows\WlanSvc\CDSSync'
    '\Microsoft\Windows\WwanSvc\*'
    '\RtkAudUService64_BG'
    '\Winhance\*'
    '\Microsoft\Windows\ExploitGuard\*'
    '\Microsoft\Windows\PushToInstall\*'
    '\Microsoft\Office\Office Automatic Updates 2.0'
    '\Microsoft\Office\Office Feature Updates*'
    '\Microsoft\Office\Office Actions Server'
    '\Microsoft\Office\Office Background Push Maintenance'
    '\Microsoft\Office\Office ClickToRun Service Monitor'
    '\Microsoft\Office\Office Performance Monitor'
    '\Microsoft\Office\Office Serviceability Manager'
    '\Microsoft\Office\Office Startup Maintenance'
    '\SoftLanding\*'
)

# these share a process instead of having one each
$shared = 'CryptSvc', 'StorSvc', 'Audiosrv', 'InstallService'
$devices = @(
    'PCI\VEN_8086&DEV_51FC&*'
    'PCI\VEN_8086&DEV_A74F&*'
    '{DD8E82AE-334B-49A2-AEAE-AEB0FD5C40DD}\DETECTIONVERIFICATION\*'
)
$hosts = @(
    "$env:SystemRoot\System32\wuaueng.dll"
    "$env:SystemRoot\System32\WaaSMedicSvc.dll"
    "$env:SystemRoot\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\SearchHost.exe"
    "$env:SystemRoot\SystemApps\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\StartMenuExperienceHost.exe"
    "$env:SystemRoot\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\CrossDeviceResume.exe"
    "$env:SystemRoot\System32\ShellHost.exe"
    "$env:CommonProgramFiles\microsoft shared\ink\TabTip.exe"
)

function Stop-Hosts {
    foreach ($file in $hosts | Where-Object { Test-Path -LiteralPath $_ }) {
        takeown /f $file /a | Out-Null
        icacls $file /grant '*S-1-5-32-544:F' | Out-Null
        Remove-Item -LiteralPath "$file.off" -Force -ErrorAction SilentlyContinue
        try { Rename-Item -LiteralPath $file "$(Split-Path $file -Leaf).off" -ErrorAction Stop } catch { continue }
        Stop-Process -Name ([IO.Path]::GetFileNameWithoutExtension($file)) -Force -ErrorAction SilentlyContinue
        "host|$file"
    }
}

function Join-Services {
    foreach ($name in $shared) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
        if ((Get-ItemProperty $key -ErrorAction SilentlyContinue).Type -ne 16) { continue }
        Set-ItemProperty $key Type 32
        "shared|$name"
    }
}

function Stop-Devices {
    foreach ($device in Get-PnpDevice -PresentOnly) {
        $id = $device.InstanceId
        if ($device.Problem -eq 'CM_PROB_DISABLED' -or -not ($devices | Where-Object { $id -like $_ })) { continue }
        pnputil /disable-device $id | Out-Null
        "device|$id"
    }
}

function Stop-Extras {
    foreach ($name in $services.Keys) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
        $was = (Get-ItemProperty $key -ErrorAction SilentlyContinue).Start
        if ($null -eq $was -or $was -ge $services[$name]) { continue }
        try { Set-ItemProperty $key Start $services[$name] -ErrorAction Stop } catch { continue }
        "service|$name|$was"
        if ($services[$name] -eq 4) { Stop-Service $name -Force -ErrorAction SilentlyContinue }
    }
    foreach ($task in Get-ScheduledTask) {
        $path = $task.TaskPath + $task.TaskName
        if ($task.State -eq 'Disabled' -or -not ($tasks | Where-Object { $path -like $_ })) { continue }
        try { [void]($task | Disable-ScheduledTask -ErrorAction Stop); "task|$path" } catch { continue }
    }
}

function Get-Changed($file) {
    foreach ($line in [IO.File]::ReadAllLines($file)) {
        if ($line -match '^\[(.+)\]$') { $key = $matches[1]; continue }
        if ($line -notmatch '^(?:@|"((?:[^"\\]|\\.)*)")=(dword:|hex:|")(.*?)"?$') { continue }
        $name, $kind, $want = "$($matches[1])", $matches[2], $matches[3]
        if ($kind -eq 'dword:') { $want = [Convert]::ToInt32($want, 16) } elseif ($kind -eq '"') { $want = $want -replace '\\(.)', '$1' }
        $is = [Microsoft.Win32.Registry]::GetValue($key, ($name -replace '\\(.)', '$1'), $null)
        if ($is -is [byte[]]) { $is = ($is | ForEach-Object { $_.ToString('x2') }) -join ',' }
        if ($null -eq $is -or "$is" -ne "$want") { "registry|$key\$name|$is" }
    }
}

if ($Now) {
    $file = Join-Path $PSScriptRoot 'performance.reg'
    $back = @(Get-Changed $file)
    if ($back) { Start-Process "$env:SystemRoot\System32\reg.exe" "import `"$file`"" -WindowStyle Hidden -Wait }
    $back += @(Stop-Extras) + @(Stop-Hosts) + @(Stop-Devices) + @(Join-Services)
    if ($back) { [IO.File]::AppendAllLines((Join-Path $PSScriptRoot 'log.txt'), [string[]]($back | ForEach-Object { "$(Get-Date -Format 'yyyy-MM-dd HH:mm')|$_" })) }
}
