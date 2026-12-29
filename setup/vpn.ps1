$tunnel = @{
    'tunnel.dll'               = '04A476D9C0E09FB1700ECB497A49BEE5052114C2664CE57AAA7493992D6A0478'
    'wireguard-tunnel-tcp.dll' = '1A6A30B194008A62551A3989138B80BE7EE7C8A25739403611F7DCCA0970B719'
    'wireguard.dll'            = 'D2AD6CE25634776F5067FD9D5750A5E3D2ADD1ADDE98EB1F56A2DF194D0E9CBB'
    'wintun.dll'               = 'E5DA8447DC2C320EDC0FC52FA01885C103DE8C118481F683643CACC3220DAFCE'
}

function Install-Tunnel($to) {
    foreach ($name in $tunnel.Keys) {
        $file = Join-Path $to $name
        if ((Test-Path -LiteralPath $file) -and (Get-FileHash -LiteralPath $file).Hash -eq $tunnel[$name]) { continue }
        Get-Service 'vpn-*' | Stop-Service -Force
        $url = "https://raw.githubusercontent.com/ProtonVPN/win-app/v5.1.10/Setup/Native/x64/$name"
        Copy-Item (Get-Asset ([pscustomobject]@{ name = $name; digest = "sha256:$($tunnel[$name])"; browser_download_url = $url })) $file -Force
    }
    $code = Join-Path $PSScriptRoot 'vpn.cs'
    $mark = (Get-FileHash -LiteralPath $code).Hash
    if ((Test-Path "$to\vpn.exe") -and (Get-Versions)['vpn'] -eq $mark) { return }
    Get-Service 'vpn-*' | Stop-Service -Force
    Add-Type -Path $code -OutputAssembly "$to\vpn.exe" -OutputType ConsoleApplication
    Set-Version 'vpn' $mark
}

function Add-Service($name, $line) {
    if (-not (Get-Service $name -ErrorAction SilentlyContinue)) {
        [void](New-Service $name $line -DependsOn 'Nsi', 'TcpIp', 'BFE' -StartupType Manual)
        sc.exe sidtype $name unrestricted | Out-Null
        sc.exe failure $name reset= 0 actions= restart/0 | Out-Null
        sc.exe sdset $name 'D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWRPWPLOCRRC;;;IU)(A;;CCLCSWLOCRRC;;;SU)' | Out-Null
    }
    $name
}

function Set-Tunnel($to, $kind, $name, $text) {
    $file = Join-Path (New-Folder "$to\$kind") "$name.conf"
    if (-not (Test-Path -LiteralPath $file) -or [IO.File]::ReadAllText($file) -cne $text) {
        [IO.File]::WriteAllText($file, $text)
        Lock-File $file
    }
    Add-Service "vpn-$kind-$name" "`"$to\vpn.exe`" `"$file`" $kind"
}

function Set-Vpn {
    $to = Join-Path $env:ProgramFiles 'vpn'
    $files = Get-ChildItem (Join-Path $config 'private\vpn\*.conf') -ErrorAction SilentlyContinue
    if ($files) { Install-Tunnel (New-Folder $to) }
    $kept = @(foreach ($file in $files) {
        $name = $file.BaseName -creplace '-[A-Z]{2}\b.*$' -replace '[^\w-]', '-'
        $short = $name -replace '-stealth$'
        $text = [IO.File]::ReadAllText($file.FullName) -replace '(?m)^(AllowedIPs\s*=)[^\r\n]*', '$1 10.2.0.1/32, 0.0.0.0/1, 128.0.0.0/1, ::/1, 8000::/1'
        Set-Tunnel $to 'tls' $short ($text -replace '(?m)^(Endpoint\s*=.*:)\d+', '${1}443')
        if ($short -eq $name) { Set-Tunnel $to 'udp' $short $text }
    })
    if ($files) {
        $kept += Add-Service 'vpn-hold' "`"$to\vpn.exe`" hold"
        Lock-Folder $to
    }
    foreach ($old in Get-Service 'vpn-*' | Where-Object { $kept -notcontains $_.Name }) {
        Stop-Service $old -Force
        sc.exe delete $old.Name | Out-Null
        $null, $kind, $name = $old.Name -split '-', 3
        Remove-Item -LiteralPath "$to\$kind\$name.conf" -ErrorAction SilentlyContinue
    }
    if (-not $files) {
        Remove-Item -LiteralPath $to -Recurse -Force -ErrorAction SilentlyContinue
        return 'no profiles in config\private\vpn'
    }
    ($kept -like 'vpn-tls-*' -replace '^vpn-tls-') -join ', '
}
