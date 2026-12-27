@echo off
rem audio holds up boot for seconds, so it starts right after the sign in screen instead
rem off runs at shutdown and only marks it, on runs at boot. if off never ran, boot is just slower
for %%d in ("PCI\VEN_8086&DEV_51CA&SUBSYS_CA06144D&REV_01\3&11583659&0&FB") do (
    if "%1"=="off" (
        reg query "HKLM\SYSTEM\CurrentControlSet\Enum\%%~d" >nul 2>&1 && reg add "HKLM\SYSTEM\CurrentControlSet\Enum\%%~d" /v ConfigFlags /t REG_DWORD /d 1 /f >nul
    ) else (
        pnputil /enable-device "%%~d" >nul
    )
)
