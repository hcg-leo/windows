function Update-Path {
    $parts = @([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'), $bin)
    $env:Path = (($parts -join ';') -split ';' | Where-Object { $_ } | Select-Object -Unique) -join ';'
}

function Add-UserPath($folder) {
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    $now = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    if (($now -split ';') -notcontains $folder) {
        $key.SetValue('Path', (($folder, $now | Where-Object { $_ }) -join ';'), 'ExpandString')
        [Environment]::SetEnvironmentVariable('windows-setup', $null, 'User')
    }
    $key.Close()
}

function Get-Github($repo, $path) {
    $cache = Join-Path (New-Folder (Join-Path $state 'releases')) ("$repo $path" -replace '\W', '.')
    if (-not (Test-Path $cache) -or (Get-Item $cache).LastWriteTime -lt (Get-Date).AddHours(-1)) {
        try {
            $reply = Invoke-WebRequest "https://api.github.com/repos/$repo/$path" -UseBasicParsing
        } catch {
            $reset = if ($_.Exception.Response) { $_.Exception.Response.Headers['X-RateLimit-Reset'] }
            if ($_.Exception.Response.StatusCode -eq 403 -and $reset) {
                $at = [DateTimeOffset]::FromUnixTimeSeconds([long]$reset).LocalDateTime.ToString('HH:mm')
                throw "github's hourly limit is used up, run this again after $at"
            }
            throw
        }
        [IO.File]::WriteAllText($cache, [Text.Encoding]::UTF8.GetString($reply.RawContentStream.ToArray()))
    }
    Read-Json $cache
}

function Get-Release($repo, $pattern) {
    foreach ($path in 'releases/latest', 'releases?per_page=10') {
        foreach ($release in Get-Github $repo $path) {
            if ($release.draft -or $release.prerelease) { continue }
            $asset = $release.assets | Where-Object { $_.name -match $pattern } | Select-Object -First 1
            if ($asset) { return [pscustomobject]@{ Tag = $release.tag_name; Asset = $asset } }
        }
    }
    throw "no recent release of $repo has a windows download"
}

function Get-Asset($asset) {
    $file = Join-Path (New-Folder (Join-Path $state 'downloads')) $asset.name
    $want = if ($asset.digest) { ($asset.digest -split ':')[1] }
    if (-not ($want -and (Test-Path -LiteralPath $file) -and (Get-FileHash -LiteralPath $file).Hash -eq $want)) {
        (New-Object Net.WebClient).DownloadFile($asset.browser_download_url, $file)
    }
    if ($want -and (Get-FileHash -LiteralPath $file).Hash -ne $want) {
        Remove-Item -LiteralPath $file
        throw "$($asset.name) doesn't match its checksum"
    }
    $file
}

function Get-Python {
    $python = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python314\python.exe'
    if (Test-Path $python) { $python } else { (Get-Command python).Source }
}

function Install-Binary($file, $folder = $bin, $name = (Split-Path $file -Leaf)) {
    $target = Join-Path (New-Folder $folder) $name
    $clean = { Get-ChildItem -LiteralPath $folder -Filter "$name.old*" | Remove-Item -Force -ErrorAction SilentlyContinue }
    & $clean
    if (Test-Path -LiteralPath $target) { Move-Item -LiteralPath $target "$target.old$(Get-Date -Format HHmmss)" }
    Copy-Item -LiteralPath $file $target
    if ($name -match '^(.+-)\d+\.dll$') { Get-ChildItem -LiteralPath $folder -Filter "$($matches[1])*.dll" | Where-Object Name -ne $name | Remove-Item -Force }
    & $clean
}

function Install-Compilers {
    if ($script:compilers) { return }
    $script:compilers = $true
    $env:MSBUILDDISABLENODEREUSE = '1'
    $list = '--quiet --wait --norestart --nocache --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended'
    Run (Get-Command winget).Source @('install', '--id', 'Microsoft.VisualStudio.2022.BuildTools', '--exact', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity', '--override', $list) -ok 0, 3010, -1978335189 -log 'buildtools'
    $vs = & (Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe') -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    cmd /d /c "`"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul 2>&1 && set" | ForEach-Object {
        $name, $value = $_ -split '=', 2
        if ($name -and $value) { [Environment]::SetEnvironmentVariable($name, $value, 'Process') }
    }
    if (-not $env:VSCMD_VER) { throw 'the visual studio build tools did not load' }
}

function Remove-Compilers {
    $vs = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio'
    $setup = Join-Path $vs 'Installer\setup.exe'
    if (Test-Path $setup) {
        Run $setup @('uninstall', '--installPath', "$vs\2022\BuildTools", '--quiet', '--norestart', '--force') -ok 0, 3010 -log 'buildtools'
        Run $setup @('/uninstall', '--quiet') -ok 0, 3010 -log 'buildtools'
    }
    Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' |
        Where-Object { $_.DisplayName -in 'vs_CoreEditorFonts', 'Windows SDK AddOn' } |
        ForEach-Object { Run "$env:SystemRoot\System32\msiexec.exe" @('/x', $_.PSChildName, '/qn', '/norestart') -ok 0, 1605, 3010 -log 'buildtools' }
    $left = @(
        $vs, "${env:ProgramFiles(x86)}\Windows Kits", $build
        "$env:LOCALAPPDATA\pip", "$env:LOCALAPPDATA\Microsoft\VisualStudio", "$env:ProgramData\Microsoft\VisualStudio", "$env:ProgramData\Microsoft DevDiv"
        "$env:APPDATA\Visual Studio Setup", "$env:APPDATA\NuGet", "$env:APPDATA\.dart-tool", "$env:APPDATA\.flutter", "$env:APPDATA\.flutter_tool_state"
        "$env:TEMP\dd_*", "$env:LOCALAPPDATA\Packages\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\AC\INetCache\*"
    )
    Remove-Item $left -Recurse -Force -ErrorAction SilentlyContinue
    'removed'
}

function Get-Tool($name, $url, $hash) {
    $to = Join-Path $build $name
    if (Test-Path $to) { return $to }
    $file = Get-Asset ([pscustomobject]@{ name = Split-Path $url -Leaf; digest = "sha256:$hash"; browser_download_url = $url })
    Run "$env:SystemRoot\System32\tar.exe" @('-xf', $file, '-C', (New-Folder $to)) -log $name
    Remove-Item -LiteralPath $file
    $to
}

function Install-Rust {
    $env:CARGO_PROFILE_RELEASE_LTO = 'fat'
    $env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = '1'
    $env:RUSTFLAGS = '-C target-feature=+crt-static -C target-cpu=native'
    $env:RUSTUP_HOME = Join-Path $build 'rustup'
    $env:CARGO_HOME = Join-Path $build 'cargo'
    $env:Path = "$env:CARGO_HOME\bin;$env:Path"
    if (Test-Path "$env:CARGO_HOME\bin\cargo.exe") { return }
    $rustup = Join-Path (New-Folder $build) 'rustup-init.exe'
    (New-Object Net.WebClient).DownloadFile('https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-msvc/rustup-init.exe', $rustup)
    Run $rustup @('-y', '--no-modify-path', '--profile', 'minimal') -log 'rust'
}

function Get-Source($app) {
    $git = (Get-Command git).Source
    $src = Join-Path (New-Folder $build) $app.name
    if (Test-Path $src) { Remove-Item -LiteralPath $src -Recurse -Force }
    Run $git @('-c', 'core.autocrlf=false', '-c', 'advice.detachedHead=false', 'clone', '--depth', 1, '--branch', $app.tag, "https://github.com/$($app.source)", $src) -log $app.name
    Run $git @('config', 'core.autocrlf', 'false') $src -log $app.name
    Run $git @('apply', (Join-Path $config $app.patch)) $src -log $app.name
    $src
}

$recipes = @{
    'discord' = {
        param($app, $src)
        $venv = Join-Path $build 'venv'
        Run (Get-Python) @('-m', 'venv', $venv) -log $app.name
        Run "$venv\Scripts\python.exe" @('-m', 'pip', 'install', '--quiet', 'cmake', 'libclang') -log $app.name
        $nasm = Join-Path (Get-Tool 'nasm' 'https://www.nasm.us/pub/nasm/releasebuilds/3.02/win64/nasm-3.02-win64.zip' '161D0BFAFF53C2F9E9F3E69FD0672323EBABAFD1268976A5CEC11BE92A19AEE7') 'nasm-3.02'
        Install-Rust
        $env:Path = "$venv\Scripts;$nasm;$env:Path"
        $env:NASM = $env:ASM_NASM = "$nasm\nasm.exe"
        $env:LIBCLANG_PATH = "$venv\Lib\site-packages\clang\native"
        $env:CARGO_NET_GIT_FETCH_WITH_CLI = 'true'
        $free = [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB)
        $env:CARGO_BUILD_JOBS = [Math]::Max(2, [Math]::Min([Environment]::ProcessorCount, $free - 2))
        Run "$env:CARGO_HOME\bin\cargo.exe" @('build', '--release', '--locked', '-p', 'rustcord') $src -log $app.name
        "$src\target\release\rustcord.exe"
    }
    'localsend' = {
        param($app, $src)
        $words = Join-Path $src 'app\lib\gen\strings_en.g.dart'
        $lower = { param($part) if ($part.Length -eq 1) { $part.Value.ToLower() } else { $part.Value } }
        $text = [regex]::Replace([IO.File]::ReadAllText($words), "(?m)(?<!^ *///.*)'(?:\\.|\$\{[^}]*\}|[^'\\\r\n])*'", { param($line) [regex]::Replace($line.Value, '\$\{[^}]*\}|\\.|[A-Z]', $lower) })
        [IO.File]::WriteAllText($words, $text)
        $all = Invoke-RestMethod 'https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json' -UseBasicParsing
        $want = (Read-Json (Join-Path $src '.fvmrc')).flutter
        $release = $all.releases | Where-Object { $_.version -eq $want -and $_.channel -eq 'stable' } | Select-Object -First 1
        if (-not $release) { throw "no flutter $want" }
        $flutter = Join-Path (Get-Tool 'flutter' "$($all.base_url)/$($release.archive)" $release.sha256) 'flutter\bin\flutter.bat'
        Install-Rust
        $env:PUB_CACHE = Join-Path $build 'pub'
        $env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
        foreach ($step in 'pub get', 'build windows --release') {
            Run "$env:SystemRoot\System32\cmd.exe" (@('/d', '/c', $flutter) + ($step -split ' ')) (Join-Path $src 'app') -log $app.name
        }
        $made = "$src\app\build\windows\x64\runner\Release"
        Copy-Item "$env:VCToolsRedistDir\x64\Microsoft.VC143.CRT\*" $made -Include 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll'
        "$made\*"
    }
}

function Get-Mark($app) {
    $text = "${function:Install-Rust}$($recipes[$app.name])" + [IO.File]::ReadAllText((Join-Path $config $app.patch)) -replace '\r'
    $hash = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($text))
    "$($app.tag) $(-join ($hash[0..5] | ForEach-Object { $_.ToString('x2') }))"
}

function Install-Source($app) {
    $version = Get-Mark $app
    if ((Test-App $app) -and (Get-Versions)[$app.name] -eq $version) { return "$($app.tag) already" }
    $kept = Join-Path $config "private\apps\$($app.link)"
    $mark = "$kept.txt"
    $same = (Test-Path $mark) -and [IO.File]::ReadAllText($mark).Trim() -eq $version
    if (-not $same) {
        Install-Compilers
        $was = [Environment]::GetEnvironmentVariables()
        try { $made = & $recipes[$app.name] $app (Get-Source $app) | Select-Object -Last 1 }
        finally { foreach ($name in @([Environment]::GetEnvironmentVariables().Keys)) { [Environment]::SetEnvironmentVariable($name, $was[$name]) } }
        if (Test-Path $kept) { Remove-Item -LiteralPath $kept -Recurse -Force }
        Copy-Item $made (New-Folder $kept) -Recurse
        [IO.File]::WriteAllText($mark, $version)
    }
    Get-Process ([IO.Path]::GetFileNameWithoutExtension($app.check)) -ErrorAction SilentlyContinue | Stop-Process -Force -PassThru | Wait-Process -Timeout 5
    Copy-Item "$kept\*" (New-Folder (Join-Path $programs $app.link)) -Recurse -Force
    Set-Version $app.name $version
    if ($same) { "$($app.tag), your saved build" } else { "$($app.tag) built" }
}

function Get-Versions {
    $file = Join-Path $state 'versions.json'
    $versions = @{}
    if (Test-Path $file) { (Read-Json $file).PSObject.Properties | ForEach-Object { $versions[$_.Name] = $_.Value } }
    $versions
}

function Set-Version($name, $version) {
    $versions = Get-Versions
    $versions[$name] = $version
    [IO.File]::WriteAllText((Join-Path $state 'versions.json'), ($versions | ConvertTo-Json))
}

function Test-App($app) {
    [bool]($app.check | Where-Object { Test-Path ([Environment]::ExpandEnvironmentVariables($_)) })
}

function Expand-Zip($zip) {
    $to = Join-Path $state "unpacked\$([IO.Path]::GetFileNameWithoutExtension($zip))"
    if (Test-Path $to) { Remove-Item -LiteralPath $to -Recurse -Force }
    Run "$env:SystemRoot\System32\tar.exe" @('-xf', $zip, '-C', (New-Folder $to)) -log 'unzip'
    $to
}

function Install-Winget($app) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe
        Update-Path
    }
    $verb = if (Test-App $app) { 'upgrade' } else { 'install' }
    $list = @($verb, '--id', $app.winget, '--exact', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity', '--source', 'winget')
    if ($app.file) { Copy-Item (Join-Path $config $app.file) (New-Folder $build) -Force }
    if ($app.override) { $list += '--override', [Environment]::ExpandEnvironmentVariables($app.override) } else { $list += '--silent' }
    $ok = 0, 3010, -1978335189, -1978335135
    try {
        try { Run (Get-Command winget).Source $list -ok $ok -log $app.name }
        catch { Start-Sleep 5; Run (Get-Command winget).Source $list -ok $ok -log $app.name }
    } catch {
        if ($verb -eq 'upgrade' -or -not (Test-App $app)) { throw }
    }
    if ($verb -eq 'upgrade') { 'up to date' } else { 'installed' }
}

function Install-Release($app) {
    $release = Get-Release $app.repo $app.asset
    $version = if ($release.Asset.digest) { "$($release.Tag) $($release.Asset.digest)" } else { $release.Tag }
    if ((Test-App $app) -and (Get-Versions)[$app.name] -eq $version) { return "$($release.Tag) already" }
    if ($app.busy -and (Get-Process $app.busy -ErrorAction SilentlyContinue)) { return "$($release.Tag) is out, close $($app.busy) and run this again" }
    $file = Get-Asset $release.Asset
    if ($app.bin) {
        $to = if ($app.to) { [Environment]::ExpandEnvironmentVariables($app.to) } else { $bin }
        if ($app.to) { Get-Process ([IO.Path]::GetFileNameWithoutExtension($app.check)) -ErrorAction SilentlyContinue | Stop-Process -Force -PassThru | Wait-Process -Timeout 5 }
        if ($file -like '*.exe') { Install-Binary $file $to $app.bin[0] }
        else {
            $from = Expand-Zip $file
            foreach ($name in $app.bin) { Get-ChildItem $from -Recurse -Filter $name | ForEach-Object { Install-Binary $_.FullName $to } }
        }
    } elseif ($app.folder) {
        $to = New-Folder (Join-Path $programs $app.folder)
        Get-ChildItem (Expand-Zip $file) | Copy-Item -Destination $to -Recurse -Force
    } elseif ($file -like '*.msixbundle') {
        Add-AppxPackage $file
    } elseif ($file -like '*.msi') {
        Run "$env:SystemRoot\System32\msiexec.exe" @('/i', $file, '/qn', '/norestart') -ok @(0, 3010)
    } else {
        Run $file ($app.args -split ' ') -ok @(0, 3010)
    }
    Set-Version $app.name $version
    $release.Tag
}

$menu = [Environment]::GetFolderPath('Programs', 'Create')

function Set-Opener($id, $exe, $types) {
    foreach ($type in $types) {
        $key = "HKCU:\Software\Classes\.$type"
        if (-not (Test-Path $key)) { [void](New-Item $key -Force) }
        Set-ItemProperty $key '(default)' $id
        $list = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.$type\OpenWithList"
        if ((Get-ItemProperty $list -ErrorAction SilentlyContinue).MRUList) { continue }
        [void](New-Item $list -Force)
        Set-ItemProperty $list a $exe
        Set-ItemProperty $list MRUList a
    }
}

function Set-CameraPreview($dll) {
    $latin = [Text.Encoding]::GetEncoding(28591)
    $text = $latin.GetString([IO.File]::ReadAllBytes($dll))
    $tail = $latin.GetString([byte[]](0x75, 0x2e, 0x48, 0x8d, 0x54, 0x24, 0x20))
    $head = $latin.GetString([byte[]](0x83, 0x7f, 0x18))
    $raw, $camera = ($head + [char]0 + $tail), ($head + [char]255 + $tail)
    if ($text.Contains($camera)) { return }
    if (($text.Length - $text.Replace($raw, '').Length) -ne $raw.Length) { throw 'qview changed, its raw photos will look pink' }
    [IO.File]::WriteAllBytes($dll, $latin.GetBytes($text.Replace($raw, $camera)))
}
function Complete-App($name) {
    if ($name -eq 'mpv') {
        $mpv = Join-Path $programs 'mpv\mpv.exe'
        if (-not (Test-Path 'HKCU:\Software\Classes\io.mpv.file\shell\open\command')) { Run $mpv @('--register') -log 'mpv' }
        New-Shortcut (Join-Path $menu 'mpv.lnk') $mpv '--player-operation-mode=pseudo-gui'
        Set-Opener 'io.mpv.file' 'mpv.exe' 'mp4', 'mkv', 'webm', 'mov', 'avi', 'm4v', 'wmv', 'mpg', 'mpeg', 'mp3', 'flac', 'm4a', 'aac', 'ogg', 'opus', 'wav', 'wma'
    } elseif ($name -eq 'qview') {
        Set-CameraPreview (Join-Path $programs 'qView\imageformats\kimg_raw.dll')
        New-Shortcut (Join-Path $menu 'qView.lnk') (Join-Path $programs 'qView\qView.exe') "-stylesheet `"$env:APPDATA\qView\nord.qss`""
        Set-Opener 'qView.1' 'qView.exe' 'png', 'jpg', 'jpeg', 'jfif', 'gif', 'webp', 'avif', 'bmp', 'ico', 'tif', 'tiff', 'heic', 'heif', 'jxl', 'nef', 'nrw', 'dng', 'cr2', 'cr3', 'arw', 'raf', 'orf', 'rw2'
    } elseif ($name -eq 'librewolf') {
        $link = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\LibreWolf\LibreWolf.lnk'
        $to = Join-Path $menu 'LibreWolf.lnk'
        if ((Test-Path $link) -and -not (Test-Path $to)) { Move-Item $link $to }
    } elseif ($name -eq 'chromium') {
        $ids = (Get-ChildItem 'HKCU:\Software\Classes' | Where-Object PSChildName -match '^Chromium(HTM|PDF)').PSChildName
        Set-Opener ($ids -like '*HTM*')[0] 'chrome.exe' 'html', 'htm', 'xhtml', 'svg'
        Set-Opener ($ids -like '*PDF*')[0] 'chrome.exe' 'pdf'
    } elseif ($name -eq 'obsidian') {
        $exe = Join-Path $programs 'Obsidian\Obsidian.exe'
        foreach ($link in "$menu\Obsidian.lnk", "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Obsidian.lnk") {
            if (Test-Path $link) { New-Shortcut $link $exe 'obsidian://open?vault=obsidian' (Split-Path $exe) }
        }
    } elseif ($name -eq '7zip') {
        $to = Join-Path $env:ProgramFiles '7-Zip'
        $dark = Expand-Zip (Get-Asset (Get-Release 'ozone10/7zip-Dark7zip' '-x64\.zip$').Asset)
        Copy-Item "$dark\7zFM.exe", "$dark\7zG.exe", (Join-Path $config 'patches\7zDark.ini') $to -Force
        Remove-Item "$to\Lang", "$to\7-zip.chm", "$to\History.txt", "$to\readme.txt", "$to\descript.ion" -Recurse -Force -ErrorAction SilentlyContinue
    } elseif ($name -eq 'python') {
        Run (Get-Python) @('-m', 'pip', 'install', '--quiet', '--disable-pip-version-check', '--no-cache-dir', 'pillow') -log $name
    } elseif ($name -eq 'autohotkey') {
        Start-Script 'wm'
    } elseif ($name -eq 'onenote') {
        Set-Service ClickToRunSvc -StartupType Automatic
        [void](Invoke-Strip)
    } elseif ($name -eq 'wpods') {
        $css = Join-Path $env:ProgramFiles 'WPods\web\app.css'
        $theme = [IO.File]::ReadAllText((Join-Path $config 'patches\wpods.css'))
        $text = ([IO.File]::ReadAllText($css) -split [regex]::Escape(($theme -split '\r?\n')[0]))[0].TrimEnd()
        [IO.File]::WriteAllText($css, "$text`n$theme")
        Copy-Item (Join-Path $config 'patches\wpods.js') (Join-Path $env:ProgramFiles 'WPods\web\osd.js') -Force
        Copy-Item (Join-Path $config 'patches\wpods-popup.js') (Join-Path $env:ProgramFiles 'WPods\web\popup.js') -Force
        foreach ($file in 'en-GB', 'en-US') {
            $file = Join-Path $env:ProgramFiles "WPods\locales\$file.json"
            $lines = [IO.File]::ReadAllLines($file) | ForEach-Object { if ($_ -match '^(\s*"(?!legal\.)[^"]+":)(.*)$') { $matches[1] + $matches[2].Replace('WPods', 'airpods') } else { $_ } }
            [IO.File]::WriteAllLines($file, [string[]]$lines)
        }
        $link = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\WPods.lnk'
        if (Test-Path $link) { Move-Item $link (Join-Path (Split-Path $link) 'airpods.lnk') -Force }
        sc.exe sdset WPodsService 'D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWRPLOCRRC;;;IU)(A;;CCLCSWLOCRRC;;;SU)' | Out-Null
    }
}

function Clear-Menu {
    $junk = 'Accessibility', 'Accessories', 'Administrative Tools', 'Git', 'Microsoft Office Tools', 'Python 3*', 'USBip', 'Windows PowerShell',
        '7-Zip\7-Zip Help.lnk', 'LibreWolf', 'System Tools\Command Prompt.lnk', 'System Tools\Run.lnk',
        'Administrative Tools.lnk', 'AutoHotkey *.lnk', 'Sticky Notes (new).lnk', 'Visual Studio Installer.lnk', 'Visual Studio 2022'
    $found = @(foreach ($menu in $env:ProgramData, $env:APPDATA) {
        foreach ($one in $junk) { Get-Item (Join-Path $menu "Microsoft\Windows\Start Menu\Programs\$one") -Force -ErrorAction SilentlyContinue }
    })
    $found | Remove-Item -Recurse -Force
    "$($found.Count) entries cleared"
}

function Install-App($app) {
    Update-Path
    $said = if ($app.source) { Install-Source $app }
    elseif ($app.repo) { Install-Release $app }
    elseif ($app.winget) { Install-Winget $app }
    elseif (Test-App $app) { 'updates itself' }
    else {
        Run "$PSHOME\powershell.exe" @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "irm $($app.script) | iex") -log $app.name
        'installed'
    }
    if ($app.link) { New-Shortcut (Join-Path $menu "$($app.link).lnk") ([Environment]::ExpandEnvironmentVariables($app.check)) }
    Complete-App $app.name
    $said
}

function Invoke-Apps($names) {
    Write-Title 'apps'
    foreach ($app in Select-Named (Read-Json (Join-Path $config 'apps.json')) $names 'app') {
        $from = if ($app.source) { "$($app.source) $($app.tag) with your patch" } elseif ($app.repo) { "release of $($app.repo)" } elseif ($app.winget) { "winget $($app.winget)" } else { $app.script }
        Step $app.name $from { Install-App $app }
    }
    if ($script:compilers) { Step 'compilers' 'remove them' { Remove-Compilers } }
    Step 'path' "add $bin" { [void](New-Folder $bin); Add-UserPath $bin; 'done' }
    Step 'menu' 'clear the extra start menu entries' { Clear-Menu }
}
