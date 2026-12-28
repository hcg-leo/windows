
$services = [ordered]@{
    'wuauserv' = 4; 'UsoSvc' = 4; 'WaaSMedicSvc' = 4; 'DoSvc' = 4
    'SCardSvr' = 4; 'ScDeviceEnum' = 4; 'SCPolicySvc' = 4; 'UmRdpService' = 4; 'TabletInputService' = 4; 'TapiSrv' = 4
    'IntelConnectService' = 4; 'Intel Connectivity Network Service' = 4; 'Intel Analytics Service' = 4; 'IDBWM' = 4
    'dptftcs' = 4; 'WMIRegistrationService' = 4; 'InventorySvc' = 4; 'whesvc' = 4
    'lfsvc' = 4; 'MapsBroker' = 4; 'DusmSvc' = 4; 'OneSyncSvc' = 4; 'LanmanServer' = 4; 'LanmanWorkstation' = 4
    'InstallService' = 4; 'PimIndexMaintenanceSvc' = 4; 'UnistoreSvc' = 4; 'UserDataSvc' = 4
    'DiagTrack' = 4; 'dmwappushservice' = 4; 'PcaSvc' = 4; 'WerSvc' = 4; 'DPS' = 4; 'WdiServiceHost' = 4; 'WdiSystemHost' = 4; 'WSAIFabricSvc' = 4
    'RetailDemo' = 4; 'wisvc' = 4; 'WpcMonSvc' = 4; 'WalletService' = 4; 'PhoneSvc' = 4; 'SmsRouter' = 4; 'RemoteRegistry' = 4
    'XblAuthManager' = 4; 'XblGameSave' = 4; 'XboxNetApiSvc' = 4
    'WSearch' = 4; 'TrkWks' = 4; 'iphlpsvc' = 4; 'lmhosts' = 4; 'SSDPSRV' = 4; 'Spooler' = 4; 'ShellHWDetection' = 4
    'CDPSvc' = 4; 'CDPUserSvc' = 4; 'WpnService' = 4; 'WpnUserService' = 4; 'PenService' = 4; 'cbdhsvc' = 4
    'SensrSvc' = 4; 'SensorDataService' = 4; 'ElanTouchXiSvc' = 4
    'DolbyDAXAPI' = 4; 'IntelAudioService' = 4; 'RtkAudioUniversalService' = 4; 'cplspcon' = 4; 'Intel(R) Platform License Manager Service' = 4
    'jhi_service' = 3; 'StiSvc' = 3; 'ClickToRunSvc' = 3; 'AppXSvc' = 3; 'SensorService' = 3
    'mrxsmb20' = 4; 'mrxsmb' = 4; 'bowser' = 4; 'Dfsc' = 4; 'NetBIOS' = 4; 'NetBT' = 4; 'lltdio' = 4; 'rspndr' = 4; 'MsLldp' = 4
    'NdisCap' = 4; 'tcpipreg' = 4; 'Ndu' = 4; 'BthPan' = 4; 'CldFlt' = 4; 'storqosflt' = 4; 'wcifs' = 4; 'UnionFS' = 4; 'luafv' = 4
    'FileCrypt' = 4; 'UCPD' = 4; 'rdbss' = 4; 'CimFS' = 4; 'Beep' = 4; 'cdrom' = 3
}
$tasks = @(
    'Bluetooth\*', 'BrokerInfrastructure\*', 'CertificateServicesClient\AikCertEnrollTask', 'CloudExperienceHost\*', 'Defrag\*'
    'DirectX\DXGIAdapterCache', 'License Manager\*', 'NlaSvc\*', 'Plug and Play\*', 'Shell\CreateObjectTask', 'SoftwareProtectionPlatform\*'
    'StateRepository\*', 'Task Manager\*', 'TextServicesFramework\*', 'Time Synchronization\*', 'Time Zone\*', 'TPM\*', 'WCM\*'
    'Windows Defender\*', 'Windows Filtering Platform\*', 'WlanSvc\MoProfileManagement'
)
$shared = 'CryptSvc', 'StorSvc', 'Audiosrv'
$devices = @(
    'ROOT\KDNIC\*'
    'ROOT\RDPBUS\*'
    'PCI\VEN_8086&DEV_51FC&*'
    'PCI\VEN_8086&DEV_A74F&*'
    '{DD8E82AE-334B-49A2-AEAE-AEB0FD5C40DD}\DETECTIONVERIFICATION\*'
)
$hosts = @(
    "$env:SystemRoot\System32\wuaueng.dll"
    "$env:SystemRoot\System32\WaaSMedicSvc.dll"
    "$env:SystemRoot\System32\upfc.exe"
    "$env:SystemRoot\System32\ShellHost.exe"
    "$env:SystemRoot\System32\Microsoft.Data.UsageAndQualityInsights.MaintenanceTask.exe"
    "$env:CommonProgramFiles\microsoft shared\ink\TabTip.exe"
    "$env:SystemRoot\System32\DriverStore\FileRepository\ipf_cpu.inf_*\ipf_helper.exe"
)
$office = 'aimgr', 'Microsoft.Office.ActionsServer', 'Microsoft.OfficePushNotificationUtility', 'Microsoft.Office.OneNoteVirtualPrinter'

function Stop-Services {
    foreach ($name in $services.Keys) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
        $was = (Get-ItemProperty $key -ErrorAction SilentlyContinue).Start
        if ($null -eq $was -or $was -ge $services[$name]) { continue }
        try { Set-ItemProperty $key Start $services[$name] -ErrorAction Stop }
        catch {
            sc.exe config $name start= $(if ($services[$name] -eq 4) { 'disabled' } else { 'demand' }) | Out-Null
            if ((Get-ItemProperty $key).Start -ne $services[$name]) { continue }
        }
        "service|$name|$was"
        if ($services[$name] -eq 4) { Stop-Service $name -Force -NoWait -ErrorAction SilentlyContinue }
    }
    foreach ($name in $shared) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
        if ((Get-ItemProperty $key -ErrorAction SilentlyContinue).Type -ne 16) { continue }
        Set-ItemProperty $key Type 32
        "shared|$name"
    }
}

function Stop-Tasks {
    foreach ($task in Get-ScheduledTask -TaskPath '\Microsoft\*', '\SoftLanding\*') {
        $path = $task.TaskPath + $task.TaskName
        if ($task.State -eq 'Disabled' -or ($tasks | Where-Object { $path -like "\Microsoft\Windows\$_" })) { continue }
        try { [void]($task | Disable-ScheduledTask -ErrorAction Stop); "task|$path" } catch { continue }
    }
}

function Stop-Hosts {
    foreach ($file in Get-Item $hosts -ErrorAction SilentlyContinue) {
        if ((Get-Acl -LiteralPath $file.FullName).Access.AccessControlType -contains 'Deny') { continue }
        takeown /f $file.FullName /a | Out-Null
        icacls $file.FullName /deny '*S-1-1-0:(X)' | Out-Null
        Stop-Process -Name $file.BaseName -Force -ErrorAction SilentlyContinue
        "host|$($file.FullName)"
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

function Remove-OfficeExtras {
    Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -in $office } | ForEach-Object {
        [void](Remove-AppxProvisionedPackage -AllUsers -Online -PackageName $_.PackageName)
        "app|$($_.DisplayName)"
    }
    $office | ForEach-Object { Get-AppxPackage -AllUsers $_ } | ForEach-Object { Remove-AppxPackage -AllUsers $_.PackageFullName; "app|$($_.Name)" }
    Remove-Item (Join-Path ([Environment]::GetFolderPath('Startup')) 'Send to OneNote.lnk') -ErrorAction SilentlyContinue
    $root = Join-Path $env:ProgramFiles 'Microsoft Office\root'
    $extras = @(Get-Item "$root\Office16\AI", "$root\vfs\*\Microsoft Shared\Office16\AI" -ErrorAction SilentlyContinue)
    $extras += Get-Item "$root\Office16\sdxs\*\manifest.xml" -ErrorAction SilentlyContinue | Where-Object { [IO.File]::ReadAllText($_.FullName) -notmatch 'Name="Notebook"' } | ForEach-Object Directory
    if ($extras) { $extras | Remove-Item -Recurse -Force; 'office|extras' }
}

function Invoke-Strip {
    $old = @(Stop-Services) + @(Stop-Tasks) + @(Stop-Hosts) + @(Stop-Devices) + @(Remove-OfficeExtras)
    if ($old) { [IO.File]::AppendAllLines((Join-Path (New-Folder (Join-Path $state 'backup')) 'services.txt'), [string[]]$old) }
    "$($old.Count) turned off"
}
