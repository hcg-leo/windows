$env:DOCUMENTS = [Environment]::GetFolderPath('MyDocuments', 'DoNotVerify')
$places = 'LOCALAPPDATA', 'APPDATA', 'DOCUMENTS', 'USERPROFILE'

function Test-Match($path, $patterns) {
    [bool]($patterns | Where-Object { $path -like $_ })
}

function Get-ConfigFiles($item) {
    $from = Join-Path $config $item.from
    if (-not (Test-Path -LiteralPath $from)) { return }
    $to = [Environment]::ExpandEnvironmentVariables($item.to)
    foreach ($file in Get-ChildItem -LiteralPath $from -Recurse -File -Force) {
        $path = $file.FullName.Substring($from.Length + 1)
        if (Test-Match $path $item.skip) { continue }
        [pscustomobject]@{
            Path   = $path
            Repo   = $file.FullName
            Live   = Join-Path $to $path
            Expand = Test-Match $path $item.expand
            Merge  = Test-Match $path $item.merge
            Lock   = Test-Match $path $item.lock
            Loose  = Test-Match $path $item.loose
        }
    }
}

function Join-Json($old, $new, [switch]$Known) {
    foreach ($p in $new.PSObject.Properties) {
        $now = $old.PSObject.Properties[$p.Name]
        if ($now -and $now.Value -is [Management.Automation.PSCustomObject] -and $p.Value -is [Management.Automation.PSCustomObject]) {
            Join-Json $now.Value $p.Value -Known:$Known
        } elseif ($now -and $p.Value -is [Array] -and $p.Value[0] -is [Management.Automation.PSCustomObject] -and @($now.Value).Count -eq $p.Value.Count) {
            for ($i = 0; $i -lt $p.Value.Count; $i++) { Join-Json $now.Value[$i] $p.Value[$i] -Known:$Known }
        } elseif ($now) {
            $now.Value = $p.Value
        } elseif (-not $Known) {
            $old | Add-Member NoteProperty $p.Name $p.Value
        }
    }
}

function Join-Text($old, $new, $path, [switch]$Known) {
    if ($path -like '*.json') {
        $all = $old | ConvertFrom-Json
        Join-Json $all ($new | ConvertFrom-Json) -Known:$Known
        return $all | ConvertTo-Json -Depth 50
    }
    $lines = [Collections.Generic.List[string]]($old.TrimEnd() -split '\r?\n')
    $from = -1
    foreach ($line in $new.TrimEnd() -split '\r?\n') {
        if ($line -match '^\[.+\]$') {
            $from = $lines.IndexOf($line)
            if ($from -lt 0 -and -not $Known) { $lines.Add($line); $from = $lines.Count - 1 }
            continue
        }
        if ($line -notmatch '^([^=\[]+)=') { continue }
        $key = $matches[1]
        $to = $from + 1
        while ($to -lt $lines.Count -and $lines[$to] -notmatch '^\[.+\]$' -and -not $lines[$to].StartsWith("$key=")) { $to++ }
        if ($to -lt $lines.Count -and $lines[$to].StartsWith("$key=")) { $lines[$to] = $line } elseif (-not $Known) { $lines.Insert($from + 1, $line) }
    }
    ($lines -join "`n") + "`n"
}

function Convert-Places($text, [switch]$Back) {
    foreach ($place in $places) {
        $real = [Environment]::GetEnvironmentVariable($place).Replace('\', '\\')
        $text = if ($Back) { $text.Replace($real, "%$place%") } else { $text.Replace("%$place%", $real) }
    }
    $text
}

function Get-Wanted($file) {
    $text = [IO.File]::ReadAllText($file.Repo)
    if ($file.Expand) { $text = Convert-Places $text }
    if (-not $file.Merge -or -not (Test-Path -LiteralPath $file.Live)) { return $text }
    $live = [IO.File]::ReadAllText($file.Live)
    $joined = Join-Text $live $text $file.Path
    if ($joined -ceq (Join-Text $live $live $file.Path)) { $live } else { $joined }
}

function Get-Bare($path) {
    [IO.File]::ReadAllLines($path) | Where-Object { $_.Trim() -and $_ -notmatch '^\s*(#|//)|^lastServer:' }
}

function Test-Loose($file) {
    $live = [Collections.Generic.HashSet[string]][string[]]@((Get-Bare $file.Live) -replace '\s')
    -not (@((Get-Bare $file.Repo) -replace '\s') | Where-Object { -not $live.Contains($_) })
}

function Test-Same($file) {
    if (-not (Test-Path -LiteralPath $file.Live)) { return $false }
    if ($file.Loose -and -not $file.Merge) { return Test-Loose $file }
    if ($file.Expand -or $file.Merge) { return [IO.File]::ReadAllText($file.Live) -ceq (Get-Wanted $file) }
    (Get-FileHash -LiteralPath $file.Repo).Hash -eq (Get-FileHash -LiteralPath $file.Live).Hash
}

function Lock-File($path) {
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    icacls $path /inheritance:r /grant:r "*${me}:F" '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
    if ($LASTEXITCODE) { throw "could not lock $path" }
}

function Lock-Folder($path) {
    icacls $path /setowner '*S-1-5-32-544' /T /Q | Out-Null
    icacls $path /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /Q | Out-Null
    if ($LASTEXITCODE) { throw "could not lock $path" }
}

function Copy-Config($item) {
    $changed = 0
    $stamp = Get-Date -Format 'yyyy-MM-dd-HHmmss'
    foreach ($file in Get-ConfigFiles $item) {
        if (Test-Same $file) { continue }
        $changed++
        if ($Plan) { continue }
        if (Test-Path -LiteralPath $file.Live) {
            $keep = Join-Path $state "backup\$stamp\$($item.name)\$($file.Path)"
            [void](New-Folder (Split-Path $keep))
            Copy-Item -LiteralPath $file.Live $keep -Force
        }
        [void](New-Folder (Split-Path $file.Live))
        if ($file.Expand -or $file.Merge) { [IO.File]::WriteAllText($file.Live, (Get-Wanted $file)) }
        else { Copy-Item -LiteralPath $file.Repo $file.Live -Force; Unblock-File -LiteralPath $file.Live }
        if ($file.Lock) { Lock-File $file.Live }
    }
    if ($changed) { "$changed files" } else { 'up to date' }
}

function Save-Config($item) {
    $changed = 0
    foreach ($file in Get-ConfigFiles $item) {
        if (-not (Test-Path -LiteralPath $file.Live) -or (Test-Same $file)) { continue }
        $changed++
        if ($file.Loose -and -not $file.Merge) { [IO.File]::WriteAllLines($file.Repo, [string[]]@(Get-Bare $file.Live)); continue }
        if (-not $file.Expand -and -not $file.Merge) { Copy-Item -LiteralPath $file.Live $file.Repo -Force; continue }
        $text = [IO.File]::ReadAllText($file.Live)
        if ($file.Merge) {
            $known = Join-Text ([IO.File]::ReadAllText($file.Repo)) $text $file.Path -Known
            if ($known -cne (Join-Text $text $text $file.Path)) { $text = $known }
        }
        if ($file.Expand) { $text = Convert-Places $text -Back }
        [IO.File]::WriteAllText($file.Repo, $text)
    }
    if ($changed) { "$changed files" } else { 'no changes' }
}

function Copy-Folder($from, $to, $flags) {
    if (-not (Test-Path -LiteralPath $from)) { return }
    Run "$env:SystemRoot\System32\robocopy.exe" (@($from, $to, '/NJH', '/NJS', '/NFL', '/NDL') + $flags) -ok (0..7) -log 'minecraft'
}

function Set-Minecraft {
    $login = Join-Path $env:APPDATA 'PrismLauncher\accounts.json'
    if (-not (Test-Path $login)) { Copy-Item (Join-Path $config 'private\prism\accounts.json') $login -ErrorAction SilentlyContinue }
    $copied = foreach ($from in Get-ChildItem (Join-Path $config 'private\prism\instances\*\minecraft') -Directory) {
        $to = Join-Path $env:APPDATA "PrismLauncher\instances\$($from.Parent.Name)\minecraft"
        if (Test-Path -LiteralPath (Join-Path $to 'mods')) { continue }
        foreach ($name in 'mods', 'resourcepacks', 'saves') { Copy-Folder (Join-Path $from.FullName $name) (Join-Path $to $name) '/E' }
        $from.Parent.Name
    }
    if ($copied) { "mods, packs and worlds for $($copied -join ' and ')" } else { 'yours are left alone' }
}

function Save-Minecraft {
    if (Get-Process javaw -ErrorAction SilentlyContinue) { throw 'close minecraft first' }
    Copy-Item (Join-Path $env:APPDATA 'PrismLauncher\accounts.json') (Join-Path $config 'private\prism') -ErrorAction SilentlyContinue
    $saved = foreach ($from in Get-ChildItem (Join-Path $env:APPDATA 'PrismLauncher\instances\*\minecraft') -Directory) {
        $to = Join-Path $config "private\prism\instances\$($from.Parent.Name)\minecraft"
        foreach ($name in 'mods', 'resourcepacks') {
            if (Get-ChildItem (Join-Path $from.FullName $name) -File -ErrorAction SilentlyContinue) { Copy-Folder (Join-Path $from.FullName $name) (Join-Path $to $name) @('/MIR', '/XD', 'nord') }
        }
        foreach ($world in Get-ChildItem (Join-Path $from.FullName 'saves') -Directory -ErrorAction SilentlyContinue) {
            Copy-Folder $world.FullName (Join-Path $to "saves\$($world.Name)") @('/MIR', '/XF', 'session.lock')
        }
        $from.Parent.Name
    }
    "login, mods, packs and worlds for $($saved -join ' and ')"
}

function Start-Script($names) {
    foreach ($name in $names) { Start-ScheduledTask $name '\windows-setup\' -ErrorAction SilentlyContinue }
}

function Set-Startup {
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $when = New-ScheduledTaskTrigger -AtLogOn -User $me
    $who = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Limited
    $ahk = Join-Path $programs 'AutoHotkey'
    Set-Task 'wm' (Join-Path $ahk 'AutoHotkey64.exe') 'wm.ahk' $ahk $when $who
    Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' 'WPods' -ErrorAction SilentlyContinue
    Start-Script 'wm'
    'keys only, win esc for the bar'
}

function Set-Policy($key, $extensions) {
    if (-not (Test-Path $key)) { [void](New-Item $key -Force) }
    Set-ItemProperty $key ExtensionSettings ($extensions | ConvertTo-Json -Depth 5 -Compress)
}

function Get-LibreWolfProfile {
    $base = Join-Path $env:APPDATA 'librewolf'
    $ini = Join-Path $base 'profiles.ini'
    if (-not (Test-Path $ini)) { return }
    $section = ''
    $default = $null
    foreach ($line in [IO.File]::ReadAllLines($ini)) {
        if ($line -match '^\[(.+)\]') { $section = $matches[1] }
        elseif ($section -like 'Install*' -and $line -match '^Default=(.+)$') { $default = $matches[1] }
    }
    if (-not $default) { return }
    if ([IO.Path]::IsPathRooted($default)) { $default } else { Join-Path $base $default.Replace('/', '\') }
}

function Stop-Spare {
    if (-not (Get-CimInstance Win32_Process -Filter "Name = 'AutoHotkey64.exe'" | Where-Object CommandLine -like '*wm.ahk*')) { return }
    'DetectHiddenWindows true
    while WinExist("\wm.ahk ahk_class AutoHotkey") && A_Index < 9
        PostMessage(0x10), WinWaitClose(,, 3)' | & (Join-Path $programs 'AutoHotkey\AutoHotkey64.exe') '*' | Out-Null
    $deadline = (Get-Date).AddSeconds(20)
    while (($open = Get-Process librewolf -ErrorAction SilentlyContinue) -and -not ($open | Where-Object { $_.MainWindowHandle -ne 0 }) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200 }
}

function Set-LibreWolf {
    $exe = Join-Path $env:ProgramFiles 'LibreWolf\librewolf.exe'
    if (-not (Test-Path $exe)) { throw 'librewolf is not installed' }
    Stop-Spare
    if (Get-Process librewolf -ErrorAction SilentlyContinue) { throw 'close librewolf first' }
    $settings = [ordered]@{ '*' = @{ installation_mode = 'allowed'; allowed_types = @('dictionary', 'extension', 'sitepermission', 'theme') } }
    foreach ($extension in (Read-Json (Join-Path $config 'librewolf\extensions.json')).PSObject.Properties) {
        $settings[$extension.Value] = @{
            installation_mode = 'normal_installed'
            install_url       = "https://addons.mozilla.org/firefox/downloads/latest/$($extension.Name)/latest.xpi"
            private_browsing  = $extension.Name -eq 'ublock-origin'
        }
    }
    Set-Policy 'HKLM:\SOFTWARE\Policies\Mozilla\LibreWolf' $settings
    Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Mozilla\LibreWolf' NoDefaultBookmarks 0 -Type DWord
    foreach ($policy in @{ SearchEngines = 'search.json'; '3rdparty' = 'ublock.json'; Permissions = 'permissions.json' }.GetEnumerator()) {
        Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Mozilla\LibreWolf' $policy.Key ([string[]][IO.File]::ReadAllLines((Join-Path $config "librewolf\$($policy.Value)"))) -Type MultiString
    }
    $overrides = New-Folder (Join-Path $env:USERPROFILE '.librewolf')
    Copy-Item (Join-Path $config 'librewolf\librewolf.overrides.cfg'), (Join-Path $config 'librewolf\bookmarks.html') $overrides -Force
    $folder = Get-LibreWolfProfile
    if (-not $folder) {
        Start-Process $exe @('--headless', 'about:blank')
        Wait-For { Get-LibreWolfProfile } 60
        $folder = Get-LibreWolfProfile
        if ($folder) { Wait-For { @(Get-ChildItem "$folder\extensions\*.xpi" -ErrorAction SilentlyContinue).Count -ge $settings.Count - 1 } 90 }
        Start-Sleep 15
        Stop-Process -Name librewolf -Force -ErrorAction SilentlyContinue
        Wait-For { -not (Get-Process librewolf -ErrorAction SilentlyContinue) }
        if (-not $folder) { throw 'librewolf made no profile, open it once and run setup config again' }
    }
    Copy-Item (Join-Path $config 'librewolf\chrome'), (Join-Path $config 'librewolf\customKeys.json') $folder -Recurse -Force
    Run (Get-Python) @((Join-Path $PSScriptRoot 'addons.py'), (Join-Path $folder 'storage-sync-v2.sqlite'), (Join-Path $config 'librewolf')) -log 'addons'
    Run (Get-Python) @((Join-Path $PSScriptRoot 'bitwarden.py'), $exe, $folder, (Join-Path $config 'private\bitwarden.json')) -log 'bitwarden'
    'extensions, settings and theme'
}

function Send-Page($address, $code) {
    $none = [Threading.CancellationToken]::None
    $socket = New-Object Net.WebSockets.ClientWebSocket
    $socket.ConnectAsync($address, $none).Wait()
    $text = [Text.Encoding]::UTF8.GetBytes((@{ id = 1; method = 'Runtime.evaluate'; params = @{ expression = $code } } | ConvertTo-Json -Compress))
    $socket.SendAsync([ArraySegment[byte]]::new($text), 'Text', $true, $none).Wait()
    [void]$socket.ReceiveAsync([ArraySegment[byte]]::new([byte[]]::new(4096)), $none).Wait(5000)
    $socket.Dispose()
}

function Approve-Vault($id) {
    $log = Join-Path (New-Folder (Join-Path $state 'logs')) 'obsidian'
    $app = Start-Process (Join-Path $programs 'Obsidian\Obsidian.exe') '--remote-debugging-port=9333' -PassThru -RedirectStandardOutput "$log.out.log" -RedirectStandardError "$log.log"
    $script:page = $null
    Wait-For { $script:page = try { (Invoke-RestMethod 'http://127.0.0.1:9333/json' -TimeoutSec 2) | Where-Object url -like 'app://obsidian.md/index.html*' } catch { }; $script:page } 60
    if (-not $page) { throw 'obsidian did not open, press trust when it asks' }
    Send-Page $page.webSocketDebuggerUrl "localStorage.setItem('enable-plugin-$id', 'true')"
    Start-Sleep 6
    [void]$app.CloseMainWindow()
    if (-not $app.WaitForExit(10000)) { $app.Kill() }
}

function Set-Obsidian {
    $vault = Join-Path $config 'private\obsidian'
    if (-not (Test-Path -LiteralPath $vault)) { throw 'put the vault in config\private\obsidian first' }
    $file = Join-Path (New-Folder (Join-Path $env:APPDATA 'obsidian')) 'obsidian.json'
    $settings = if (Test-Path $file) { Read-Json $file } else { [pscustomobject]@{ vaults = [pscustomobject]@{}; frame = 'hidden'; updateDisabled = $true } }
    $vaults = $settings.vaults.PSObject.Properties
    if (@($vaults | ForEach-Object { $_.Value.path }) -contains $vault) { return 'up to date' }
    $moved = $vaults | Where-Object { (Split-Path $_.Value.path -Leaf) -eq 'obsidian' -and -not (Test-Path -LiteralPath $_.Value.path) } | Select-Object -First 1
    $id = [guid]::NewGuid().ToString('n').Substring(0, 16)
    if ($moved) { $moved.Value.path = $vault }
    else { $vaults.Add([Management.Automation.PSNoteProperty]::new($id, @{ path = $vault; ts = [DateTimeOffset]::Now.ToUnixTimeMilliseconds(); open = $true })) }
    [IO.File]::WriteAllText($file, ($settings | ConvertTo-Json -Depth 5 -Compress))
    if (-not $moved) { Approve-Vault $id }
    'config\private\obsidian'
}

function Invoke-Config($names) {
    Write-Title 'config'
    $special = [ordered]@{ 'librewolf' = { try { Set-LibreWolf } finally { if ($names -and $names -notcontains 'startup') { Start-Script 'wm' } } }; 'minecraft' = { Set-Minecraft }; 'obsidian' = { Set-Obsidian }; 'vpn' = { Set-Vpn }; 'startup' = { Set-Startup } }
    $files = @($names | Where-Object { $_ -and -not $special.Contains($_) })
    foreach ($item in $(if ($files -or -not $names) { Select-Named (Read-Json (Join-Path $config 'files.json')) $files 'config' })) {
        Step $item.name $(if ($Plan) { "$(Copy-Config $item), $($item.to)" }) { Copy-Config $item }
    }
    foreach ($name in $special.Keys) {
        if (-not $names -or $names -contains $name) { Step $name 'set up' $special[$name] }
    }
}

function Invoke-Save($names) {
    Write-Title 'save'
    $special = [ordered]@{ 'minecraft' = { Save-Minecraft }; 'displays' = { Save-Displays } }
    $files = @($names | Where-Object { $_ -and -not $special.Contains($_) })
    foreach ($item in $(if ($files -or -not $names) { Select-Named (Read-Json (Join-Path $config 'files.json')) $files 'config' })) {
        if (-not $item.nosave) { Step $item.name "copy back into config\$($item.from)" { Save-Config $item } }
    }
    foreach ($name in $special.Keys) {
        if (-not $names -or $names -contains $name) { Step $name 'copy back into config' $special[$name] }
    }
}
