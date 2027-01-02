; mouse.ahk DIR HWND -- sends mouse events and keys to the drawing window HWND of a CAD, as the file DIR\ask.txt says.
; Clicks are posted to the drawing alone, keys to the window of the same program that has its keyboard focus: neither the
; pointer of the user nor another program is touched, and nothing outside the drawing is ever clicked.
; Lines: wait MS | move X Y | click X Y | rclick X Y | char CODE | key CODE | guard MS ; X and Y in thousandths of the window.
; dialog N, press N TEXT, dkey N CODE, text N TEXT: of the dialog whose title begins with CLAL in this same program, else of its other
; dialog of Windows, such as that of the colors; text puts the TEXT in the first field for a line: its windows are told in the log;
; the button with the TEXT is pressed; the key goes to what has the focus there. N is not used.
; dchar N CODE: the character goes to what has the focus in the dialog.
; on N FIELD X Y, twice N FIELD X Y: a click, or a double one, on the first field of that class, or with that text, of the dialog.
; await MS waits until there is such a dialog.
; guard sends an escape, and closes the dialogs, when DIR\results.txt has not grown in that time since the file of orders was read.
; What was done goes to DIR\mouse.log. It ends with the file DIR\mouse-end.txt, when the window goes, or after 8 minutes.
#Requires AutoHotkey v2.0
DetectHiddenWindows(true)
dir := A_Args[1]
top := Integer(A_Args[2])
log(s) => FileAppend(s "`n", dir "\mouse.log")
size(h, &w, &t) {
    r := Buffer(16, 0)
    DllCall("GetClientRect", "ptr", h, "ptr", r)
    w := NumGet(r, 8, "int")
    t := NumGet(r, 12, "int")
}
; the drawing is the greatest visible window inside
view := top
size(top, &vw, &vh)
best := 0
log("top " WinGetClass(top) " " vw "x" vh)
for c in WinGetControlsHwnd(top) {
    size(c, &w, &t)
    seen := DllCall("IsWindowVisible", "ptr", c, "int")
    log("child " WinGetClass(c) " " w "x" t " visible " seen)
    if (seen && w * t > best) {
        best := w * t
        view := c
    }
}
size(view, &vw, &vh)
log("view " WinGetClass(view) " " vw "x" vh)
; the view of BricsCAD takes the mouse from its frame; that of AutoCAD must have been told that it has the focus
target := WinGetClass(view) = "wxWindowNR" ? DllCall("GetParent", "ptr", view, "ptr") : view
DllCall("PostMessageW", "ptr", top, "uint", 0x0007, "ptr", 0, "ptr", 0, "int")
DllCall("PostMessageW", "ptr", view, "uint", 0x0007, "ptr", 0, "ptr", 0, "int")
bytes() => FileExist(dir "\results.txt") ? FileGetSize(dir "\results.txt") : 0
post(m, wp, x, y) => DllCall("PostMessageW", "ptr", target, "uint", m, "ptr", wp, "ptr", (y << 16) | x, "int")
; the window of this program that gets the keys; the drawing when it is not inside TOP or its frame
tid := DllCall("GetWindowThreadProcessId", "ptr", top, "ptr", 0, "uint")
keys() {
    g := Buffer(72, 0)
    NumPut("uint", 72, g)
    if DllCall("GetGUIThreadInfo", "uint", tid, "ptr", g, "int") {
        f := NumGet(g, 16, "ptr")
        if f
            return f
    }
    return view
}
; the dialog of the probe, or 0
pid := WinGetPID(top)
frame := DllCall("GetAncestor", "ptr", top, "uint", 2, "ptr")
dialog() {
    for w in WinGetList("ahk_pid " pid)
        if (SubStr(WinGetTitle(w), 1, 4) = "CLAL" && DllCall("IsWindowVisible", "ptr", w, "int"))
            return w
    ; what keeps the main window from being used
    if (!DllCall("IsWindowEnabled", "ptr", frame, "int"))
        for w in WinGetList("ahk_pid " pid)
            if (w != frame && DllCall("IsWindowVisible", "ptr", w, "int") && DllCall("IsWindowEnabled", "ptr", w, "int") && WinGetTitle(w) != "")
                return w
    return 0
}
log("keys to " WinGetClass(keys()))
start := A_TickCount
while (A_TickCount - start < 480000 && !FileExist(dir "\mouse-end.txt") && DllCall("IsWindow", "ptr", top, "int")) {
    if FileExist(dir "\ask.txt") {
        text := ""
        before := 0
        try {
            before := bytes()
            text := FileRead(dir "\ask.txt")
            FileDelete(dir "\ask.txt")
            log("orders")
        }
        for line in StrSplit(text, "`n", "`r") {
            a := StrSplit(line, " ")
            if (a.Length < 2)
                continue
            n := Integer(a[2])
            x := n * vw // 1000
            y := a.Length > 2 && IsInteger(a[3]) ? Integer(a[3]) * vh // 1000 : 0
            try {
            switch a[1] {
                case "wait": Sleep(n)
                case "await":
                    t0 := A_TickCount
                    while (!dialog() && bytes() = before && A_TickCount - t0 < n)
                        Sleep(100)
                    Sleep(700)
                    log("await " (A_TickCount - t0))
                case "guard":
                    t0 := A_TickCount
                    while (bytes() = before && A_TickCount - t0 < n)
                        Sleep(50)
                    ; up to a minute: a message may be over the dialog, and the dialog may come late
                    loop 20 {
                        if (bytes() != before)
                            break
                        log("escape")
                        if (d := dialog())
                            DllCall("PostMessageW", "ptr", d, "uint", 0x10, "ptr", 0, "ptr", 0, "int")
                        else {
                            DllCall("PostMessageW", "ptr", keys(), "uint", 0x100, "ptr", 27, "ptr", 1, "int")
                            Sleep(60)
                            DllCall("PostMessageW", "ptr", keys(), "uint", 0x101, "ptr", 27, "ptr", 0xC0000001, "int")
                        }
                        Sleep(3000)
                    }
                case "move": post(0x200, 0, x, y)
                case "click":
                    post(0x200, 0, x, y)
                    Sleep(50)
                    post(0x201, 1, x, y)
                    Sleep(50)
                    post(0x202, 0, x, y)
                case "dialog":
                    d := dialog()
                    log("dialog " (d ? WinGetClass(d) " '" WinGetTitle(d) "'" : "none"))
                    if d
                        for c in WinGetControlsHwnd(d) {
                            size(c, &w, &t)
                            log("  " WinGetClass(c) " " w "x" t " '" ControlGetText(c) "' id " DllCall("GetDlgCtrlID", "ptr", c, "int"))
                        }
                case "press":
                    d := dialog()
                    wanted := SubStr(line, StrLen(a[1]) + StrLen(a[2]) + 3)
                    hit := 0
                    if d
                        for c in WinGetControlsHwnd(d)
                            if (!hit && Trim(StrReplace(ControlGetText(c), "&", "")) = wanted)
                                hit := c
                    if hit
                        DllCall("PostMessageW", "ptr", hit, "uint", 0xF5, "ptr", 0, "ptr", 0, "int")
                    log("press " wanted (hit ? "" : ": not found"))
                case "text":
                    d := dialog()
                    wanted := SubStr(line, StrLen(a[1]) + StrLen(a[2]) + 3)
                    hit := 0
                    if d
                        for c in WinGetControlsHwnd(d)
                            if (!hit && WinGetClass(c) = "Edit" && DllCall("IsWindowVisible", "ptr", c, "int"))
                                hit := c
                    if hit
                        ControlSetText(wanted, hit)
                    log("text " wanted (hit ? "" : ": no field"))
                case "dchar":
                    if dialog()
                        DllCall("PostMessageW", "ptr", keys(), "uint", 0x102, "ptr", Integer(a[3]), "ptr", 1, "int")
                case "on", "twice":
                    hit := 0
                    if (d := dialog())
                        for c in WinGetControlsHwnd(d)
                            if (!hit && (WinGetClass(c) = a[3] || ControlGetText(c) = a[3]) && DllCall("IsWindowVisible", "ptr", c, "int"))
                                hit := c
                    if hit {
                        p := (Integer(a[5]) << 16) | Integer(a[4])
                        DllCall("PostMessageW", "ptr", hit, "uint", 0x201, "ptr", 1, "ptr", p, "int")
                        Sleep(40)
                        DllCall("PostMessageW", "ptr", hit, "uint", 0x202, "ptr", 0, "ptr", p, "int")
                        if (a[1] = "twice") {
                            Sleep(40)
                            DllCall("PostMessageW", "ptr", hit, "uint", 0x203, "ptr", 1, "ptr", p, "int")
                            Sleep(40)
                            DllCall("PostMessageW", "ptr", hit, "uint", 0x202, "ptr", 0, "ptr", p, "int")
                        }
                    }
                    log(a[1] " " a[3] (hit ? "" : ": not found"))
                case "dkey":
                    if (d := dialog()) {
                        k := Integer(a[3])
                        f := keys()
                        ; the keys go to the dialog itself when nothing in it has the focus
                        if (DllCall("GetAncestor", "ptr", f, "uint", 2, "ptr") != d)
                            f := d
                        DllCall("PostMessageW", "ptr", f, "uint", 0x100, "ptr", k, "ptr", 1, "int")
                        Sleep(50)
                        DllCall("PostMessageW", "ptr", f, "uint", 0x101, "ptr", k, "ptr", 0xC0000001, "int")
                        log("dkey to " WinGetClass(f) " of '" WinGetTitle(d) "'")
                    }
                case "rclick":
                    post(0x200, 0, x, y)
                    Sleep(50)
                    post(0x204, 2, x, y)
                    Sleep(50)
                    post(0x205, 0, x, y)
                case "char": DllCall("PostMessageW", "ptr", keys(), "uint", 0x102, "ptr", n, "ptr", 1, "int")
                case "key":
                    DllCall("PostMessageW", "ptr", keys(), "uint", 0x100, "ptr", n, "ptr", 1, "int")
                    Sleep(50)
                    DllCall("PostMessageW", "ptr", keys(), "uint", 0x101, "ptr", n, "ptr", 0xC0000001, "int")
            }
            log("did " line)
            } catch as e {
                log("error at " line ": " e.Message " " e.Extra)
            }
        }
    }
    Sleep(50)
}
log("end")
ExitApp(0)
