#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
SetWinDelay -1
SetKeyDelay -1
SendMode "Event"
Thread "Interrupt", 0
ProcessSetPriority "High"
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")

#q::WinActive("ahk_class Progman") || WinClose("A")
#w::WinGetMinMax("A") = 1 ? WinRestore("A") : WinMaximize("A")
$#s::SendLevel(1), Send("#+{Right}")
#Enter::Terminal()
#+t::Task()
#HotIf WinActive("ahk_exe librewolf.exe") || WinActive("ahk_exe chrome.exe")
$^w::return
$^q::Send("^w")
#HotIf
#Escape::Swap()
~LWin:: {
    static snap := false
    if Interface()
        Mask()
    if !snap
        snap := true, ProcessExist("AltSnap.exe") || Run('"' A_AppData '\AltSnap\AltSnap.exe"', A_AppData "\AltSnap")
}
~LWin Up::(A_PriorKey = "LWin") && Interface() && Launcher.Toggle()

Loop 10 {
    Hotkey("#" Mod(A_Index, 10), Desktop.Bind(A_Index, 9))
    Hotkey("#+" Mod(A_Index, 10), Desktop.Bind(A_Index, 10))
}
HotIf((*) => !Interface() && !WinActive("ahk_exe javaw.exe"))
Loop 9
    Hotkey("!" A_Index, Jump.Bind(A_Index))
HotIf()

Ready(), Launcher.Start(), Spare.Start()
SetTimer(() => ProcessClose("CrossDeviceResume.exe"), -60000)
OnMessage(DllCall("RegisterWindowMessage", "str", "SHELLHOOK"), Shell)
DllCall("RegisterShellHookWindow", "ptr", A_ScriptHwnd)
try Loop 10 {
    DllCall("combase\WindowsCreateString", "wstr", String(A_Index), "uint", StrLen(A_Index), "ptr*", &name := 0)
    ComCall(16, Manager(), "ptr", Target(A_Index), "ptr", name)
    DllCall("combase\WindowsDeleteString", "ptr", name)
}

Shell(event, hwnd, *) {
    if event = 1
        for wait in [1, 40, 250, 900]
            SetTimer(Welcome.Bind(hwnd), -wait)
    if event = 1 || event = 2
        Spare.Wake()
    if event = 0x8006 && A_TickCount < Launcher.fresh - 9000 {
        was := DetectHiddenWindows(true), Launcher.fresh := 0
        Focus(hwnd), DetectHiddenWindows(was)
    }
}

Welcome(hwnd) {
    front := DllCall("GetForegroundWindow", "ptr")
    if front = hwnd || !Shown(hwnd, 0, true)
        return
    try empty := !front || WinGetClass(front) ~= "^(Shell_TrayWnd|Progman|WorkerW)$"
    catch
        empty := true
    if empty || front = Launcher.back && A_TickCount < Launcher.fresh
        Focus(hwnd)
}

Jump(n, *) {
    static order := []
    open := Map(), next := []
    for hwnd in WinGetList()
        if Shown(hwnd)
            open[hwnd] := true
    for hwnd in order
        if open.Has(hwnd)
            next.Push(hwnd), open.Delete(hwnd)
    for hwnd in open
        next.Push(hwnd)
    order := next
    if n <= order.Length
        Strike(0xE8), Focus(order[n])
}

Swap() {
    if !(hwnd := Interface())
        return Run('"' A_AhkPath '" ui.ahk', A_ScriptDir)
    DetectHiddenWindows true
    pid := WinGetPID(hwnd)
    try PostMessage(0x10,,,, hwnd)
    if ProcessWaitClose(pid, 1)
        ProcessClose(pid), ProcessWaitClose(pid, 1)
    if !Tray()
        Run("explorer.exe")
    while !Tray() && A_Index < 100
        Sleep(50)
    NumPut("uint", 48, data := Buffer(48, 0)), NumPut("ptr", Tray(), data, 8)
    DllCall("shell32\SHAppBarMessage", "uint", 10, "ptr", data)
    try WinSetExStyle("-0x20", Tray()), WinSetTransparent("Off", Tray())
    Veil("Off"), popup := 0
    while popup := DllCall("FindWindowEx", "ptr", 0, "ptr", popup, "str", "XamlExplorerHostIslandWindow", "ptr", 0, "ptr")
        if WinGetExStyle(popup) & 0x8000000
            WinSetTransparent("Off", popup)
}

Terminal() {
    open := Map(), tries := 0
    for hwnd in WinGetList("ahk_class CASCADIA_HOSTING_WINDOW_CLASS")
        open[hwnd] := true
    Run('wt.exe -d "' A_Desktop '"')
    SetTimer(Raise, 30)

    Raise() {
        for hwnd in WinGetList("ahk_class CASCADIA_HOSTING_WINDOW_CLASS") {
            if !open.Has(hwnd) {
                SetTimer(Raise, 0)
                try Focus(hwnd)
                return
            }
        }
        if ++tries > 300
            SetTimer(Raise, 0)
    }
}

Task() {
    Run("obsidian://task?vault=obsidian"), Spare.Give(2)
    if hwnd := WinWait("ahk_exe Obsidian.exe",, 10)
        Focus(hwnd)
}

Mask() {
    from := A_TickCount
    while !(DllCall("GetAsyncKeyState", "int", 0x5B, "short") & 0x8000) && A_TickCount - from < 30
        continue
    Strike(0xE8)
}

Interface() {
    DetectHiddenWindows true
    return WinExist(A_ScriptDir "\ui.ahk ahk_class AutoHotkey")
}

#Include desktop.ahk
#Include canvas.ahk
#Include launcher.ahk
#Include pages.ahk
#Include spare.ahk
