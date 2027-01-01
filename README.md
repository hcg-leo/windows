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
│   ├── qview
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

## showcase

![bar](config/images/bar.webp)

**speed**

| what | normal windows | this |
| --- | --- | --- |
| processes | 187 | 55 |
| services running | about 130 | 57 |
| scheduled tasks on | about 150 | 22 |
| app packages | 112 | 62 |
| cpu doing nothing | 10% | 1.1% |
| power doing nothing | about 10 w | 3.4 w |
| memory used by programs | about 3 gb | 0.56 gb |
| boot to desktop | 42 s | 15 s |
| search opens | about 300 ms | 6.4 ms |
| discord memory | 1 gb | 116 mb |
| vpn memory | 340 mb | 24 mb |
| minecraft | about 150 fps | 662 fps |

**opening apps**

| what | normal windows | this |
| --- | --- | --- |
| librewolf | about 950 ms | 32 ms |
| obsidian | about 600 ms | 31 ms |
| discord | about 300 ms | 47 ms |
| mpv | about 150 ms | 82 ms |
| terminal | about 500 ms | 109 ms |
| prism launcher | about 200 ms | 125 ms |
| a 4k picture | about 400 ms | 144 ms |
| zed | about 300 ms | 162 ms |
| file explorer | about 400 ms | 172 ms |
| localsend | about 600 ms | 343 ms |
| onenote | about 1 s | 344 ms |
| chromium | about 800 ms | 407 ms |
| rnote | about 850 ms | 563 ms |
| settings | about 1.1 s | 617 ms |
| minecraft | about 30 s | 17.7 s |

about means its a guess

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
