@echo off
rem sound, thunderbolt and the camera hold up boot for seconds, so they start right after the sign in screen instead
rem windows only reads the off mark at boot, so turn each device on and mark it off again for next time
for %%d in (
    "PCI\VEN_8086&DEV_51CA&SUBSYS_CA06144D&REV_01\3&11583659&0&FB"
    "PCI\VEN_8086&DEV_A76E&SUBSYS_CA06144D&REV_00\3&11583659&0&38"
    "USB\VID_2B7E&PID_C668&MI_00\6&3692FF9A&0&0000"
) do (
    pnputil /enable-device "%%~d" >nul
    reg query "HKLM\SYSTEM\CurrentControlSet\Enum\%%~d" >nul 2>&1 && reg add "HKLM\SYSTEM\CurrentControlSet\Enum\%%~d" /v ConfigFlags /t REG_DWORD /d 1 /f >nul
)
