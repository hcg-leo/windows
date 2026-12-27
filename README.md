### windows config

my setup for windows - thats it.

![screenshot](config/images/screenshot.png)

```
├── config
│   ├── ahk
│   ├── altsnap
│   ├── cursors
│   ├── discord
│   ├── git
│   ├── gtk
│   ├── images
│   ├── librewolf
│   ├── localsend
│   ├── minecraft
│   ├── mpv
│   ├── patches
│   ├── powershell
│   ├── prism
│   ├── qview
│   ├── rtk
│   ├── ssh
│   ├── wpods
│   ├── zed
│   ├── apps.json
│   ├── displays.json
│   ├── files.json
│   ├── autounattend.xml
│   ├── onenote.xml
│   ├── performance.reg
│   ├── power.pow
│   ├── taskbar.xml
│   └── windows.reg
├── setup
│   ├── setup.ps1
│   ├── windows.ps1
│   ├── apps.ps1
│   ├── config.ps1
│   ├── displays.ps1
│   ├── strip.ps1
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
> or run .\setup help for the commands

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

setup starts riots installer, sign in there and let the game install. then in the game turn off limit fps always, under settings, video, or it can never go over that number.

vanguard can run only while you play, riot calls that pre-check. its icon doesnt start with windows here, so open vgtray in C:\Program Files\Riot Vanguard, right click the icon by the clock, and if pre-check is there:

1. turn on memory integrity, which it needs. run this in a terminal as admin and restart

```
reg add HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard /v EnableVirtualizationBasedSecurity /t REG_DWORD /d 1 /f
reg add HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity /v Enabled /t REG_DWORD /d 1 /f
```

2. right click the icon again and run pre-check

memory integrity is off until then because it slows the game down a little.

## keybinds

| key | function |
| --- | --- |
| win | the start menu, or with the bar on: search apps, windows settings, the web and power options |
| win enter | terminal |
| win shift t | new task in obsidian |
| win q | close window |
| win w | maximise window and back |
| win s | move window to other screen |
| win drag | move window |
| win right drag | resize window |
| win 1 to 0 | go to desktop, 0 is the tenth |
| win shift 1 to 0 | move window to desktop |
| win esc | show the bar, or go back to the normal taskbar. it starts off |
| alt 1 to 9 | go to an open app |
| click the song on the bar | pause and play |
| right click the song | skip it |
| click study on the bar | start or stop the focus timer in obsidian |
| win then enter | librewolf, with the bar on |
| t and a task in search | add it to the obsidian to-do list |
| ctrl q | close tab in librewolf, ctrl w is off |
| ctrl shift b | hide or show the bookmarks in librewolf |
