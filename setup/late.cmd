@echo off
sc config vgk start= disabled >nul 2>&1
for %%d in (
    "PCI\VEN_8086&DEV_51CA&SUBSYS_CA06144D&REV_01\3&11583659&0&FB"
    "PCI\VEN_8086&DEV_A76E&SUBSYS_CA06144D&REV_00\3&11583659&0&38"
    "USB\VID_2B7E&PID_C668&MI_00\6&3692FF9A&0&0000"
) do (
    pnputil /enable-device "%%~d" >nul
    reg query "HKLM\SYSTEM\CurrentControlSet\Enum\%%~d" >nul 2>&1 && reg add "HKLM\SYSTEM\CurrentControlSet\Enum\%%~d" /v ConfigFlags /t REG_DWORD /d 1 /f >nul
)
del /q "%SystemRoot%\Temp\*.log" 2>nul
net start w32time >nul 2>&1
for /l %%n in (1,1,60) do (
    w32tm /resync /rediscover >nul 2>&1
    w32tm /query /source | find ",0x" >nul && goto done
    ping -n 6 127.0.0.1 >nul
)
:done
net stop w32time >nul 2>&1
