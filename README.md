### windows config

my setup for windows - thats it.

![screenshot](config/images/screenshot.webp)

```
.
├── config
│   ├── windows
│   ├── ahk
│   ├── patches
│   ├── apps.json
│   ├── files.json
│   ├── altsnap
│   ├── discord
│   ├── git
│   ├── librewolf
│   ├── localsend
│   ├── minecraft
│   ├── mpv
│   ├── onenote
│   ├── powershell
│   ├── prism
│   ├── rnote
│   ├── rtk
│   ├── ssh
│   ├── walksylib
│   ├── wpods
│   ├── zed
│   └── images
├── setup
│   ├── setup.ps1
│   ├── strip.ps1
│   ├── windows.ps1
│   ├── displays.ps1
│   ├── apps.ps1
│   ├── config.ps1
│   ├── vpn.ps1
│   ├── vpn.cs
│   ├── osd.cs
│   ├── late.cmd
│   ├── addons.py
│   └── bitwarden.py
└── setup.bat
```

## install

open a terminal in this folder and run

```
.\setup all
```

## defenders reg values

1. turn off tamper protection, then turn off real time protection
2. restart into safe mode. settings, system, recovery, advanced startup, restart now. then troubleshoot, advanced options, startup settings, restart, and press 4
3. in safe mode open regedit via win + r and set the Start value to 4 (dword) under each of these keys:

```
HKLM\SYSTEM\CurrentControlSet\Services\WinDefend
HKLM\SYSTEM\CurrentControlSet\Services\WdBoot
HKLM\SYSTEM\CurrentControlSet\Services\WdFilter
HKLM\SYSTEM\CurrentControlSet\Services\WdNisDrv
HKLM\SYSTEM\CurrentControlSet\Services\WdNisSvc
HKLM\SYSTEM\CurrentControlSet\Services\MDCoreSvc
HKLM\SYSTEM\CurrentControlSet\Services\SecurityHealthService
HKLM\SYSTEM\CurrentControlSet\Services\wscsvc
HKLM\SYSTEM\CurrentControlSet\Services\webthreatdefsvc
HKLM\SYSTEM\CurrentControlSet\Services\webthreatdefusersvc
```

## valorant

vanguard can run only while you play, riot calls that pre-check. its icon doesnt start with windows here, so open vgtray in C:\Program Files\Riot Vanguard, right click the icon by the clock, and if pre-check is there:

1. turn on memory integrity, which it needs. run this in a terminal as admin and restart

```
reg add HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard /v EnableVirtualizationBasedSecurity /t REG_DWORD /d 1 /f
reg add HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity /v Enabled /t REG_DWORD /d 1 /f
```

2. right click the icon again and run pre-check

memory integrity is off until then because it slows the game down a little.
