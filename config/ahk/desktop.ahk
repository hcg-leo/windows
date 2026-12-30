Spares() => ["librewolf", "obsidian"]

Online() {
    static list := ComObject("{DCB00C01-570F-4A9B-8D69-199FDBA5723B}", "{DCB00000-570F-4A9B-8D69-199FDBA5723B}")
    ComCall(12, list, "short*", &on := 0)
    return on != 0
}

Mood() {
    DllCall("shell32\SHQueryUserNotificationState", "int*", &state := 0)
    return state
}

Covered() {
    if Mood() = 3
        return true
    for hwnd in WinGetList()
        try if Shown(hwnd) {
            WinGetPos(&x, &y, &w, &h, hwnd)
            if x <= 0 && y <= 0 && x + w >= A_ScreenWidth && y + h >= A_ScreenHeight
                return true
        }
    return false
}

Borrowed() {
    size := []
    for mode in [-1, -2] {
        NumPut("ushort", 220, info := Buffer(220, 0), 68), DllCall("EnumDisplaySettings", "ptr", 0, "int", mode, "ptr", info)
        size.Push(NumGet(info, 172, "int64"))
    }
    return size[1] != size[2]
}

Busy() {
    static twice := false
    wait := Covered() ? 5000 : !twice && Borrowed() ? 2000 : 0
    return (twice := wait = 2000, wait)
}

Vault() => EnvGet("ProgramFiles") "\vpn"

Vpns() {
    names := []
    Loop Files Vault() "\tls\*.conf"
        names.Push(SubStr(A_LoopFileName, 1, -5))
    return names
}

Manager(fresh := false) {
    static manager := 0
    if fresh || !manager
        manager := ComObjQuery(ComObject("{C2F03A33-21F5-47FA-B4BB-156362A2F239}", "{6D5140C1-7436-11CE-8034-00AA006009FA}"),
            "{C5E0CDCA-7B6E-41B2-9FC4-D93975CC467B}", "{53F5CA0B-158F-4124-900C-057158060B27}")
    return manager
}

Target(n) {
    DllCall("ole32\CLSIDFromString", "wstr", "{3F07F4BE-B107-441A-AF0F-39D82529072C}", "ptr", kind := Buffer(16))
    Loop {
        ComCall(7, Manager(), "ptr*", list := ComValue(13, 0))
        ComCall(3, list, "uint*", &count := 0)
        if count >= n
            break
        ComCall(11, Manager(), "ptr*", ComValue(13, 0))
    }
    ComCall(4, list, "uint", n - 1, "ptr", kind, "ptr*", found := ComValue(13, 0))
    return found
}

Order(name := "VirtualDesktopIDs") {
    Loop 9
        try return RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VirtualDesktops", name, "")
    return ""
}

Current() => (InStr(Order(), Order("CurrentVirtualDesktop") || "none") - 1) // 32 + 1

Desktop(n, action, *) {
    static want := 0
    want := action = 9 ? n : 0
    try ComCall(action, Manager(), "ptr", Target(n))
    catch
        try Manager(true), ComCall(action, Manager(), "ptr", Target(n))
        catch
            return Send("^#{Left 9}" (n > 1 ? "^#{Right " (n - 1) "}" : ""))
    if action = 9
        FocusTop(), SetTimer(Stay, -100)

    Stay() {
        if want = n && Current() != n
            try ComCall(9, Manager(), "ptr", Target(n)), FocusTop()
    }
}

Tray() => DllCall("FindWindow", "str", "Shell_TrayWnd", "ptr", 0, "ptr")

Ready() {
    Loop 2400 {
        try if Tray() && Manager()
            return true
        Sleep(25)
    }
}

Strike(key) {
    for up in [0, 2]
        DllCall("keybd_event", "uchar", key, "uchar", 0, "uint", up, "uptr", 0xFFC3D44F)
}

Focus(hwnd) {
    if !WinExist("ahk_id " hwnd)
        return
    if WinGetMinMax(hwnd) = -1
        WinRestore(hwnd)
    Loop 4 {
        DllCall("SetForegroundWindow", "ptr", hwnd)
        if DllCall("GetForegroundWindow", "ptr") = hwnd
            return true
        Strike(0xE8), Sleep(10)
    }
}

FocusTop() {
    for hwnd in WinGetList(,, "Program Manager") {
        DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "int", 14, "int*", &hidden := 0, "int", 4)
        if !hidden && DllCall("IsWindowVisible", "ptr", hwnd) && WinGetTitle(hwnd) != "" && WinGetMinMax(hwnd) != -1 && !(WinGetExStyle(hwnd) & 0x80)
            return DllCall("SetForegroundWindow", "ptr", hwnd)
    }
    Focus(WinExist("ahk_class Progman"))
}

Veil(alpha) {
    menu := 0
    while menu := DllCall("FindWindowEx", "ptr", 0, "ptr", menu, "str", "Windows.UI.Core.CoreWindow", "ptr", 0, "ptr")
        try if WinGetProcessName(menu) ~= "^(StartMenuExperience|Search)Host"
            WinSetTransparent(alpha, menu)
}

Shown(hwnd, cloak := 0, bare := false) {
    if DllCall("GetProp", "ptr", hwnd, "str", "spare", "ptr")
        return false
    try {
        if !DllCall("IsWindowVisible", "ptr", hwnd) || (style := WinGetExStyle(hwnd)) & 0x80 || !bare && WinGetTitle(hwnd) = "" || WinGetClass(hwnd) = "Progman"
            return false
        if DllCall("GetWindow", "ptr", hwnd, "uint", 4, "ptr") && !(style & 0x40000)
            return false
        DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "int", 14, "int*", &hidden := 0, "int", 4)
        return !hidden || hidden = cloak
    }
    return false
}

Status(name) {
    manager := DllCall("advapi32\OpenSCManager", "ptr", 0, "ptr", 0, "uint", 1, "ptr"), service := DllCall("advapi32\OpenService", "ptr", manager, "str", name, "uint", 4, "ptr")
    DllCall("advapi32\QueryServiceStatus", "ptr", service, "ptr", state := Buffer(28, 0))
    for handle in [service, manager]
        DllCall("advapi32\CloseServiceHandle", "ptr", handle)
    return service && NumGet(state, 4, "uint")
}
