$xanh = [pscustomobject]@{
    name = 'XanhMono-Italic.ttf'
    digest = 'sha256:e74ed4105efc797c05ec0631182e0a76bb5ecbf1b6adedb9e0170c79964b2f6f'
    browser_download_url = 'https://raw.githubusercontent.com/google/fonts/b2c6bf4fcbac0cf7527a8005f47b90e2afdf1a8a/ofl/xanhmono/XanhMono-Italic.ttf'
}
$weights = [ordered]@{
    'Regular' = ''; 'Italic' = ' Italic'; 'Medium' = ' Medium'; 'MediumItalic' = ' Medium Italic'
    'SemiBold' = ' SemiBold'; 'SemiBoldItalic' = ' SemiBold Italic'; 'Bold' = ' Bold'; 'BoldItalic' = ' Bold Italic'
}
$cursors = [ordered]@{
    Arrow = 'arrow'; Help = 'help'; AppStarting = 'busy'; Wait = 'wait'; Crosshair = 'cross'; IBeam = 'text'
    NWPen = 'pen'; No = 'no'; SizeNS = 'ns'; SizeWE = 'we'; SizeNWSE = 'nwse'; SizeNESW = 'nesw'
    SizeAll = 'move'; UpArrow = 'up'; Hand = 'hand'; Pin = 'hand'; Person = 'hand'
}

function Invoke-SystemParameter([uint32]$action, [IntPtr]$value, [uint32]$flags) {
    if (-not ('Native.Spi' -as [type])) {
        Add-Type -Namespace Native -Name Spi -MemberDefinition '[DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] public static extern bool Set(uint action, uint number, IntPtr value, uint flags);'
    }
    if (-not [Native.Spi]::Set($action, 0, $value, $flags)) { throw "windows refused setting $action" }
}

function Install-Fonts {
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
    $release = Get-Release 'vercel/geist-font' '^geist-font-.*\.zip$'
    $from = Expand-Zip (Get-Asset $release.Asset)
    foreach ($weight in $weights.Keys) {
        $name = "GeistMono-$weight.ttf"
        $file = Get-ChildItem $from -Recurse -Filter $name | Select-Object -First 1
        if (-not $file) { throw "no $name in $($release.Asset.name)" }
        $target = Join-Path $env:SystemRoot "Fonts\$name"
        if (-not (Test-Path $target)) { Copy-Item -LiteralPath $file.FullName $target }
        Set-ItemProperty $key "Geist Mono$($weights[$weight]) (TrueType)" $name
    }
    $target = Join-Path $env:SystemRoot "Fonts\$($xanh.name)"
    if (-not (Test-Path $target)) { Copy-Item -LiteralPath (Get-Asset $xanh) $target }
    Set-ItemProperty $key 'Xanh Mono Italic (TrueType)' $xanh.name
    "geist mono $($release.Tag) and xanh mono"
}

function Install-Cursors {
    $to = New-Folder (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Cursors\nord')
    Copy-Item (Join-Path $config 'windows\cursors\*.cur') $to -Force
    $key = 'HKCU:\Control Panel\Cursors'
    Set-ItemProperty $key '(default)' 'nord'
    foreach ($name in $cursors.Keys) { Set-ItemProperty $key $name (Join-Path $to "$($cursors[$name]).cur") }
    Set-ItemProperty $key 'Scheme Source' 1 -Type DWord
    Invoke-SystemParameter 0x57 ([IntPtr]::Zero) 2
    "$($cursors.Count) cursors"
}

function Disable-Sounds {
    Set-ItemProperty 'HKCU:\AppEvents\Schemes' '(default)' '.None'
    Get-ChildItem 'HKCU:\AppEvents\Schemes\Apps' -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.PSChildName -eq '.Current' } |
        ForEach-Object { Set-ItemProperty $_.PSPath '(default)' '' }
    'silent'
}

function Build-PowerShell {
    Import-Module Microsoft.PowerShell.Utility, Microsoft.PowerShell.Management, Microsoft.PowerShell.Security, PSReadLine
    $ngen = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'ngen.exe'
    $files = [AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { $_.Location } | ForEach-Object { $_.Location } | Select-Object -Unique
    foreach ($file in $files) { Run $ngen @('install', $file, '/nologo') -log 'ngen' }
    'compiled, starts faster'
}

function Export-Key($key) {
    $file = Join-Path $state 'export.reg'
    $ErrorActionPreference = 'Continue'
    & "$env:SystemRoot\System32\reg.exe" export $key $file /y *> $null
    if ($LASTEXITCODE -ne 0) { return }
    [IO.File]::ReadAllText($file) -replace '\\\r\n\s*', ''
}

function Backup-Registry($files) {
    $lines = @('Windows Registry Editor Version 5.00')
    $now = @{}
    foreach ($line in $files | ForEach-Object { [IO.File]::ReadAllLines($_) }) {
        if ($line -match '^\[(.+)\]$') {
            $lines += '', $line
            $now = @{}
            $inside = $false
            foreach ($old in (Export-Key $matches[1]) -split '\r\n') {
                if ($old -like '`[*') { $inside = $old -eq $line }
                elseif ($inside -and $old -match '^(@|"(?:[^"\\]|\\.)*")=') { $now[$matches[1]] = $old }
            }
        } elseif ($line -match '^(@|"(?:[^"\\]|\\.)*")=') {
            $lines += if ($now[$matches[1]]) { $now[$matches[1]] } else { "$($matches[1])=-" }
        }
    }
    foreach ($key in 'HKEY_CURRENT_USER\Control Panel\Cursors', 'HKEY_CURRENT_USER\AppEvents\Schemes') {
        $lines += (Export-Key $key) -split '\r\n' | Select-Object -Skip 1
    }
    Remove-Item (Join-Path $state 'export.reg') -ErrorAction SilentlyContinue
    $folder = New-Folder (Join-Path $state 'backup')
    $last = Get-ChildItem $folder -Filter 'registry-*.reg' | Sort-Object Name | Select-Object -Last 1
    if ($last -and ([IO.File]::ReadAllLines($last.FullName) -join "`n") -ceq ($lines -join "`n")) { return 'same as last time' }
    $to = Join-Path $folder "registry-$(Get-Date -Format 'yyyy-MM-dd-HHmmss').reg"
    [IO.File]::WriteAllLines($to, $lines, [Text.Encoding]::Unicode)
    "saved to $to"
}

function Set-Power {
    $plan = '6c617074-6f70-4000-8000-000000000001'
    $powercfg = Join-Path $env:SystemRoot 'System32\powercfg.exe'
    if (-not (Test-Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\$plan")) {
        Run $powercfg @('/duplicatescheme', 'SCHEME_BALANCED', $plan) -log 'power'
        Run $powercfg @('/changename', $plan, 'laptop') -log 'power'
    }
    foreach ($set in Read-Json (Join-Path $config 'windows\power.json')) {
        & $powercfg /setacvalueindex $plan $set.group $set.id $set.plugged 2>$null
        & $powercfg /setdcvalueindex $plan $set.group $set.id $set.battery 2>$null
    }
    Run $powercfg @('/setactive', $plan) -log 'power'
    $boot = Join-Path $env:SystemRoot 'System32\bcdedit.exe'
    $wait = if (@((& $boot /enum active) -match 'winload').Count -gt 1) { 10 } else { 0 }
    Run $boot @('/timeout', $wait) -log 'power'
    Set-Service SysMain -StartupType Automatic
    Start-Service SysMain
    $agent = Get-MMAgent
    if ($agent.MemoryCompression -or $agent.ApplicationPreLaunch -or $agent.PageCombining) { Disable-MMAgent -MemoryCompression -ApplicationPreLaunch -PageCombining }
    Start-Service SysMain
    'plan and app preloading on'
}

function Set-Clock {
    Start-Service W32Time
    foreach ($try in 1..5) {
        w32tm.exe /resync /rediscover | Out-Null
        if ((w32tm.exe /query /source) -match ',0x') { break }
        Start-Sleep 2
    }
    Stop-Service W32Time
}

function Set-Late {
    $to = New-Folder (Join-Path $env:ProgramFiles 'windows-setup')
    Copy-Item (Join-Path $PSScriptRoot 'late.cmd') $to -Force
    Lock-Folder $to
    $who = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    $cmd = Join-Path $env:SystemRoot 'System32\cmd.exe'
    Set-Task 'late' $cmd "/c `"`"$to\late.cmd`"`"" $to (New-ScheduledTaskTrigger -AtStartup) $who
    'clock, sound, thunderbolt and camera after the sign in screen'
}

function Set-Popups {
    if (-not (Get-Item "$env:SystemRoot\System32\DriverStore\FileRepository\sfourswcomp*\SamsungSystemSupportOSD.exe" -ErrorAction SilentlyContinue)) { return 'not a samsung' }
    $to = New-Folder (Join-Path $env:ProgramFiles 'windows-setup')
    $exe = Join-Path $to 'osd.exe'
    $code = Join-Path $PSScriptRoot 'osd.cs'
    $mark = (Get-FileHash -LiteralPath $code).Hash
    if (-not (Test-Path $exe) -or (Get-Versions)['osd'] -ne $mark) {
        Add-Type -Path $code -OutputAssembly $exe -OutputType WindowsApplication
        Set-Version 'osd' $mark
    }
    Lock-Folder $to
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\SamsungSystemSupportOSD.exe'
    [void](New-Item $key -Force)
    Set-ItemProperty $key Debugger "`"$exe`""
    'keyboard light and performance go to the bar'
}

function Set-Wallpaper {
    $to = Join-Path (New-Folder (Join-Path $state 'images')) 'forest.jpg'
    Copy-Item (Join-Path $config 'windows\forest.jpg') $to -Force
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' WallpaperStyle '10'
    $text = [Runtime.InteropServices.Marshal]::StringToHGlobalUni($to)
    Invoke-SystemParameter 20 $text 3
    [void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
    [void][Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $extensions = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
    $read = ($extensions | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' }).MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @([Windows.Storage.StorageFile]::GetFileFromPathAsync($to)))
    $image = $read.GetAwaiter().GetResult()
    $set = ($extensions | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' }).Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($image)))
    [void]$set.GetAwaiter().GetResult()
    'forest, on the lock screen too'
}

function Wait-For([scriptblock]$test, $seconds = 20) {
    $deadline = (Get-Date).AddSeconds($seconds)
    while (-not (& $test) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
}

function Set-Pins {
    $pinned = { Get-ChildItem "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\*.lnk" -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -notin 'Microsoft Edge', 'File Explorer' } }
    if (& $pinned) { return 'yours are left alone' }
    $policy = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'
    if (-not (Test-Path $policy)) { [void](New-Item $policy -Force) }
    $file = Join-Path (New-Folder $build) 'taskbar.xml'
    Copy-Item (Join-Path $config 'windows\taskbar.xml') $file -Force
    Set-ItemProperty $policy StartLayoutFile $file -Type ExpandString
    Set-ItemProperty $policy LockedStartLayout 1 -Type DWord
    Stop-Process -Name StartMenuExperienceHost, explorer -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:LOCALAPPDATA\Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState\start2.bin" -ErrorAction SilentlyContinue
    Wait-For $pinned
    Start-Sleep 2
    Remove-ItemProperty $policy StartLayoutFile, LockedStartLayout
    if (& $pinned) { 'librewolf, chromium and obsidian' } else { throw 'windows did not take the pins' }
}

function Set-Browser {
    if (-not (Test-Path 'HKLM:\SOFTWARE\Classes\LibreWolfHTM')) { return 'librewolf is not here' }
    $links = 'Software\Microsoft\Windows\Shell\Associations\UrlAssociations'
    $files = 'Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts'
    $user = [Microsoft.Win32.Registry]::CurrentUser
    $ready = {
        $ids = @((Get-ItemProperty "HKCU:\$links\https\UserChoice", "HKCU:\$links\https\UserChoiceLatest\ProgId" -ErrorAction SilentlyContinue).ProgId | Where-Object { $_ })
        $ids -and -not ($ids -ne 'LibreWolfHTM')
    }
    if (& $ready) { return 'librewolf' }
    foreach ($kind in 'http', 'https') { $user.DeleteSubKeyTree("$links\$kind\UserChoice", $false) }
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $id = 'SystemSettings_DefaultApps_DefaultBrowserWithPinToStartAndTaskbarAction_Button'
    $find = New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::AutomationIdProperty, $id)
    Start-Process 'ms-settings:defaultapps?registeredAppMachine=LibreWolf'
    foreach ($try in 1..20) {
        Start-Sleep -Milliseconds 500
        $button = [Windows.Automation.AutomationElement]::RootElement.FindFirst('Descendants', $find)
        if ($button) { $button.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); break }
    }
    Start-Sleep 2
    Stop-Process -Name SystemSettings -ErrorAction SilentlyContinue
    foreach ($type in '.html', '.htm') { foreach ($key in 'UserChoice', 'UserChoiceLatest') { $user.DeleteSubKeyTree("$files\$type\$key", $false) } }
    if (& $ready) { 'librewolf' } else { throw 'windows did not take librewolf, set it in settings under default apps' }
}

function Set-Sidebar {
    $app = New-Object -ComObject Shell.Application
    $pinned = { @($app.Namespace('shell:::{679f85cb-0220-4080-b29b-5540cc05aab6}').Items() | Where-Object { $_.ExtendedProperty('System.Home.IsPinned') }) }
    $places = @{}
    foreach ($name in 'Desktop', 'MyDocuments', 'MyMusic', 'MyPictures', 'MyVideos') { $places[$name] = [Environment]::GetFolderPath($name, 'DoNotVerify') }
    $bin = '::{645FF040-5081-101B-9F08-00AA002F954E}'
    & $pinned | Where-Object { $_.Path -in $places.MyDocuments, $places.MyMusic, $places.MyVideos } | ForEach-Object { $_.InvokeVerb('unpinfromhome') }
    $want = @($bin, $places.Desktop, (Join-Path $env:USERPROFILE 'Downloads'), $places.MyPictures)
    $old = @(& $pinned)
    if ($old.Count -and $old[0].Path -ne $bin) {
        $old = @($old | Where-Object { $app.Namespace($_.Path) })
        $want = @($bin) + @($old.Path | Where-Object { $_ -ne $bin }) + $want | Select-Object -Unique
        $old | ForEach-Object { $_.InvokeVerb('unpinfromhome') }
    }
    foreach ($path in $want) {
        if ((& $pinned).Path -notcontains $path) {
            $app.Namespace($path).Self.InvokeVerb('pintohome')
            Wait-For { (& $pinned).Path -contains $path } 5
        }
    }
    if ((& $pinned).Path -notcontains $bin) { throw 'windows did not pin the rubbish bin' }
    'rubbish bin, desktop, downloads and pictures'
}

function Hide-SendTo {
    $folder = [Environment]::GetFolderPath('SendTo')
    $files = @('Bluetooth File Transfer.LNK', 'Documents.mydocs', 'Fax Recipient.lnk', 'Mail Recipient.MAPIMail' | ForEach-Object { Get-Item -LiteralPath (Join-Path $folder $_) -Force -ErrorAction SilentlyContinue })
    foreach ($file in $files) { $file.Attributes = $file.Attributes -bor [IO.FileAttributes]'Hidden, System' }
    "$($files.Count) hidden"
}

function Hide-Library {
    if (-not ('Native.Reg' -as [type])) {
        Add-Type -Namespace Native -Name Reg -MemberDefinition @'
[DllImport("ntdll.dll")] public static extern int RtlAdjustPrivilege(int privilege, bool on, bool thread, out bool was);
[DllImport("advapi32.dll", CharSet = CharSet.Unicode)] public static extern int RegCreateKeyExW(UIntPtr root, string path, int zero, string type, int options, int access, IntPtr security, out IntPtr key, out int made);
[DllImport("advapi32.dll", CharSet = CharSet.Unicode)] public static extern int RegSetValueExW(IntPtr key, string name, int zero, int type, ref int data, int size);
[DllImport("advapi32.dll")] public static extern int RegCloseKey(IntPtr key);
'@
    }
    $path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\CommandStore\shell\Windows.includeinlibrary'
    if (-not (Test-Path "HKLM:\$path")) { return 'no button here' }
    $was = $false; $key = [IntPtr]::Zero; $made = 0; $hide = 0x639bc8
    foreach ($privilege in 17, 18) { [void][Native.Reg]::RtlAdjustPrivilege($privilege, $true, $false, [ref]$was) }
    $code = [Native.Reg]::RegCreateKeyExW([UIntPtr]::new(2147483650), $path, 0, $null, 4, 0x20006, [IntPtr]::Zero, [ref]$key, [ref]$made)
    if ($code) { throw "windows refused the library button, error $code" }
    $code = [Native.Reg]::RegSetValueExW($key, 'HideBasedOnVelocityId', 0, 4, [ref]$hide, 4)
    [void][Native.Reg]::RegCloseKey($key)
    if ($code) { throw "windows refused the library button, error $code" }
    'button hidden'
}

function Restart-Explorer {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep 1
    foreach ($file in Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache_*.db" -Force) { try { $file.Delete() } catch { } }
    Start-Sleep 1
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
    Run "$env:SystemRoot\System32\reg.exe" @('import', (Join-Path $config 'windows\windows.reg')) -log 'reg'
    'restarted, sign out once for the rest'
}

function Invoke-Drivers {
    $folder = Join-Path $config 'private\drivers'
    $found = @(Get-ChildItem $folder -Recurse -File -Filter *.inf -ErrorAction SilentlyContinue)
    if (-not $found) { return }
    Write-Title 'drivers'
    Step 'drivers' "$($found.Count) from config\private\drivers" {
        Run "$env:SystemRoot\System32\pnputil.exe" @('/add-driver', "$folder\*.inf", '/subdirs', '/install') -ok @(0, 259, 3010) -log 'drivers'
    }
}

function Invoke-Steps($title, $steps, $names) {
    $steps = $steps.GetEnumerator() | Where-Object { -not $names -or $names -contains $_.Key }
    if (-not $steps) { return }
    Write-Title $title
    foreach ($one in $steps) { Step $one.Key 'set up' $one.Value }
}

function Invoke-Strips($names) {
    $regs = 'windows.reg', 'performance.reg' | ForEach-Object { Join-Path $config "windows\$_" }
    Invoke-Steps 'registry and services' ([ordered]@{
        'backup'   = { Backup-Registry $regs }
        'strip'    = { Invoke-Strip }
        'registry' = { foreach ($reg in $regs) { Run "$env:SystemRoot\System32\reg.exe" @('import', $reg) -log 'reg' }; 'done' }
    }) $names
}

function Invoke-Windows($names) {
    Invoke-Steps 'windows' ([ordered]@{
        'power'     = { Set-Power }
        'late'      = { Set-Late }
        'popups'    = { Set-Popups }
        'mouse'     = { Invoke-SystemParameter 113 ([IntPtr]4) 3; 'speed 4' }
        'displays'  = { Set-Displays }
        'fonts'     = { Install-Fonts }
        'cursors'   = { Install-Cursors }
        'sounds'    = { Disable-Sounds }
        'compile'   = { Build-PowerShell }
        'wallpaper' = { Set-Wallpaper }
        'name'      = { if ($env:COMPUTERNAME -eq 'main') { 'main' } else { Rename-Computer -NewName 'main' -Force -WarningAction SilentlyContinue; 'main after a restart' } }
        'pins'      = { Set-Pins }
        'browser'   = { Set-Browser }
        'sidebar'   = { Set-Sidebar }
        'send to'   = { Hide-SendTo }
        'library'   = { Hide-Library }
    }) $names
    if ($names) { return }
    Step 'explorer' 'restart it' { Restart-Explorer }
}
