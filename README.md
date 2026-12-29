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

## showcase

![bar](config/images/bar.webp)

**speed**

the same laptop with a normal windows 11 against this. the normal side is a guess, my side is measured.

| what | normal windows | this |
| --- | --- | --- |
| processes, browser and notes open | about 200 | 92 |
| services running | about 130 | 62 |
| scheduled tasks on | about 150 | 22 |
| cpu busy doing nothing | about 4% | 1.2% |
| search opens in | about 300 ms | 6.4 ms |
| memory used, discord and a terminal open | about 6.5 gb | 3.4 gb |
| discord, memory | about 450 mb | 116 mb |
| discord, opens the second time in | about 2 s | 0.3 s |
| vpn, memory | about 340 mb | 24 to 42 mb |
| minecraft 1.21.11 in a world | about 150 fps | 662 fps |
| boot, without valorants anti-cheat | about 15 s | 6 to 10 s |
| store apps | about 45 | 10 |

with vanguard boot takes 18 s, the valorant part below has a way around it.

**bar**

- desktops are roman numerals: the block is where you are, white has windows, blue wants you
- window name in the middle with the song next to it, click it to pause and right click to skip
- point at the clock and the middle turns into uptime, study streak, cpu, gpu, ram, heat, network and battery. click it to keep them there
- volume, brightness, keyboard light and charging fill the whole bar like a level and hide everything else
- windows and samsungs own popups are gone, the bar says it instead: performance mode, fn lock, touchpad, camera and mic block, wifi, airpods, vpn
- airpods battery for left, right and case. it lights up when the case opens, a click switches noise cancelling and transparency
- time studied today comes from obsidian, a click starts the focus timer
- knows when a game borrows the screen and stays out of its way
- win esc swaps it for the normal taskbar and back

**windows and search**

- no title bars, no round corners, a 4 pixel gap around everything
- hold win and drag from anywhere in a window to move it, right drag to resize, scroll for volume
- press win and type: apps, 80 settings pages, the web, vpn, airpods, restart. it learns what you use most
- t and some text in search adds a task to obsidian, win shift t does it from anywhere
- librewolf and obsidian keep a hidden window loaded, so they are just there when you open them

**vpn**

- my own wireguard client with no window, it lives in the bar and joins in under a second
- when a network blocks vpns it hides as normal web traffic by itself
- if the line drops nothing gets out until its back

**apps**

- discord and localsend are built from source with my own patches: square, lowercase, words instead of icons. discord is a native one in rust, not a browser
- librewolf has its tabs on the side, bookmarks as icons next to the address, and 15 sites with their own nord theme
- chess.com without the streaks, leagues, coach and animations, jellyfin with a slim media strip instead of the big one
- mpv plays everything and shows pictures too, with a bar thats only text and a line
- zed with vim keys and nothing else on screen, no title bar, tabs, buttons or ai. a small map of the code shows while the sidebar is open
- the terminal prompt is the folder, the branch and how far ahead it is, and it turns red after an error

**minecraft**

- java 25 with zgc and small object headers, 1.1 gb less memory at the menu than on java 21
- my own nord pack: 178 textures and a shader that recolours the menu text
- 42 mods for pvp, 65 for survival

**look**

- nord and geist mono everywhere, even in 7zip, rnote and the airpods app
- 15 cursors of my own

**under it**

- 89 services and drivers off, and no updates, telemetry, widgets, notifications, indexing or lock screen
- sound card, thunderbolt and camera load after the sign in screen so they dont hold up the boot
- the clock syncs at every start, because a wrong clock breaks vpns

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
