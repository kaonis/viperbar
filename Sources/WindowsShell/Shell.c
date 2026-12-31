#include "Shell.h"
#include <dbt.h>
#include <hidsdi.h>
#include <windowsx.h>
#include <wtsapi32.h>

Shell shell;
static TrayCallback callback;
static void *owner;
static NOTIFYICONDATAW icon;
static UINT taskbarCreated;
static UINT_PTR timer, generation = 10;
static HANDLE thread;
static void (*work)(void *);
static void *argument;
static unsigned reads;
enum { Click = WM_APP + 1, Complete, RetryIcon = 1 };

int sendEvent(int kind, int value) {
    shell.options.now = GetTickCount64();
    return callback(owner, kind, value, shell.options);
}

static DWORD WINAPI readBattery(void *unused) {
    (void)unused;
    work(argument);
    PostMessageW(shell.window, Complete, 0, 0);
    return 0;
}

int tray_read(void (*worker)(void *), void *context) {
    work = worker;
    argument = context;
    thread = CreateThread(NULL, 0, readBattery, NULL, 0, NULL);
    shell.reading = thread != NULL;
    updatePanel();
    if (thread) SetPropW(shell.window, L"ViperBar.Reads", (HANDLE)(UINT_PTR)++reads);
    return shell.reading;
}

static void joinRead(void) {
    if (!thread) return;
    WaitForSingleObject(thread, INFINITE); // Worker contains a bounded viper_sample.
    CloseHandle(thread);
    thread = NULL;
    shell.reading = FALSE;
}

void tray_timer(int milliseconds) {
    if (timer) KillTimer(shell.window, timer);
    timer = milliseconds ? SetCoalescableTimer(shell.window, ++generation, milliseconds,
                                               NULL, milliseconds * 15 / 100) : 0;
}

void drawIcon(BOOL add) {
    NOTIFYICONIDENTIFIER ident = {.cbSize = sizeof(ident), .hWnd = shell.window, .uID = 1};
    RECT bounds;
    int size = GetSystemMetricsForDpi(SM_CXSMICON, GetDpiForWindow(shell.window));
    if (SUCCEEDED(Shell_NotifyIconGetRect(&ident, &bounds)) && bounds.bottom > bounds.top)
        size = min(128, bounds.bottom - bounds.top);
    icon.uFlags = NIF_ICON | NIF_TIP | NIF_SHOWTIP | NIF_MESSAGE;
    icon.hIcon = shell.number && shell.percent >= 0 ? numberIcon(size, shell.percent, shell.charging) : NULL;
    if (!icon.hIcon)
        icon.hIcon = mouseIcon(size);
    StringCchPrintfW(icon.szTip, ARRAYSIZE(icon.szTip), L"%s\n%s", shell.summary, shell.detail);
    SetWindowTextW(shell.window, icon.szTip);
    BOOL ok = Shell_NotifyIconW(add ? NIM_ADD : NIM_MODIFY, &icon);
    if (add && !ok) ok = Shell_NotifyIconW(NIM_MODIFY, &icon);
    if (ok && add) {
        icon.uVersion = NOTIFYICON_VERSION_4;
        Shell_NotifyIconW(NIM_SETVERSION, &icon);
    }
    if (!ok) SetTimer(shell.window, RetryIcon, 5000, NULL);
    else KillTimer(shell.window, RetryIcon);
    if (icon.hIcon) DestroyIcon(icon.hIcon);
    icon.hIcon = NULL;
    updatePanel();
}

void tray_show(int percent, int wired, int charging, const char *status, int checked) {
    shell.percent = percent;
    shell.wired = wired;
    shell.charging = charging;
    WCHAR text[128] = {0};
    MultiByteToWideChar(CP_UTF8, 0, status, -1, text, ARRAYSIZE(text));
    SYSTEMTIME time;
    GetLocalTime(&time);
    WCHAR stamp[24] = {0};
    if (checked) StringCchPrintfW(stamp, ARRAYSIZE(stamp), L"%02d:%02d:%02d",
                                 time.wHour, time.wMinute, time.wSecond);
    StringCchCopyW(shell.stamp, ARRAYSIZE(shell.stamp), stamp);
    StringCchCopyW(shell.model, ARRAYSIZE(shell.model), percent >= 0 ? text : L"ViperBar");
    if (percent >= 0) {
        StringCchPrintfW(shell.summary, ARRAYSIZE(shell.summary), L"%s    %d%%", text, percent);
        StringCchPrintfW(shell.detail, ARRAYSIZE(shell.detail), L"%s   \x00B7   %s   \x00B7   %s",
                         wired ? L"Wired USB" : L"HyperSpeed",
                         charging < 0 ? L"Charge unknown" : charging ? L"Charging" : L"Not charging", stamp);
    } else {
        StringCchPrintfW(shell.summary, ARRAYSIZE(shell.summary), L"ViperBar    %s", stamp);
        StringCchCopyW(shell.detail, ARRAYSIZE(shell.detail), text);
    }
    drawIcon(FALSE);
}

void tray_alert(int latched, int notify) {
    if (shell.options.latched != latched) saveValue(L"Latched", shell.options.latched = latched);
    if (!notify) return;
    icon.uFlags = NIF_INFO;
    icon.dwInfoFlags = NIIF_INFO | NIIF_RESPECT_QUIET_TIME;
    StringCchCopyW(icon.szInfoTitle, ARRAYSIZE(icon.szInfoTitle), L"Low mouse battery");
    StringCchPrintfW(icon.szInfo, ARRAYSIZE(icon.szInfo), L"%s remaining. Time to plug in.", shell.summary);
    Shell_NotifyIconW(NIM_MODIFY, &icon);
}

static void power(WPARAM event, LPARAM data) {
    if (event == PBT_APMSUSPEND) sendEvent(TraySleep, 1);
    if (event == PBT_APMRESUMEAUTOMATIC || event == PBT_APMRESUMESUSPEND) sendEvent(TraySleep, 0);
    if (event == PBT_POWERSETTINGCHANGE && data) {
        POWERBROADCAST_SETTING *setting = (void *)data;
        if (setting->DataLength != sizeof(DWORD)) return;
        DWORD value;
        memcpy(&value, setting->Data, sizeof(value));
        if (IsEqualGUID(&setting->PowerSetting, &GUID_CONSOLE_DISPLAY_STATE))
            sendEvent(TrayDisplay, value == 0);
        if (IsEqualGUID(&setting->PowerSetting, &GUID_POWER_SAVING_STATUS)) {
            shell.options.lowPower = value != 0;
            sendEvent(TraySettings, 0);
        }
    }
}

static LRESULT CALLBACK windowProc(HWND window, UINT msg, WPARAM w, LPARAM l) {
    if (taskbarCreated && msg == taskbarCreated) { drawIcon(TRUE); return 0; }
    switch (msg) {
        case Click:
            if (LOWORD(l) == NIN_SELECT || LOWORD(l) == NIN_KEYSELECT || LOWORD(l) == WM_CONTEXTMENU) {
                POINT point = {GET_X_LPARAM(w), GET_Y_LPARAM(w)};
                BOOL keyboard = LOWORD(l) == NIN_KEYSELECT || (point.x == -1 && point.y == -1);
                if (point.x == -1 && point.y == -1) GetCursorPos(&point);
                showMenu(point, keyboard);
            }
            return 0;
        case Complete:
            if (thread) {
                joinRead();
                sendEvent(TrayComplete, 0);
                updatePanel();
            }
            return 0;
        case WM_TIMER:
            if (w == RetryIcon) { KillTimer(window, RetryIcon); drawIcon(TRUE); }
            else if (w && w == timer) { tray_timer(0); sendEvent(TrayTimer, 0); }
            return 0;
        case WM_DEVICECHANGE:
            if ((w == DBT_DEVICEARRIVAL || w == DBT_DEVICEREMOVECOMPLETE) && l) {
                DEV_BROADCAST_DEVICEINTERFACE_W *change = (void *)l;
                // This hint only schedules a fresh, fully validated enumeration.
                if (change->dbcc_devicetype == DBT_DEVTYP_DEVICEINTERFACE &&
                    (!_wcsnicmp(change->dbcc_name, L"\\\\?\\HID#VID_1532&PID_00E5&MI_03", 31) ||
                     !_wcsnicmp(change->dbcc_name, L"\\\\?\\HID#VID_1532&PID_00E6&MI_03", 31)))
                    sendEvent(TrayDevice, 0);
            }
            return TRUE;
        case WM_POWERBROADCAST: power(w, l); return TRUE;
        case WM_WTSSESSION_CHANGE:
            if (w == WTS_SESSION_LOCK || w == WTS_SESSION_UNLOCK) sendEvent(TrayLock, w == WTS_SESSION_LOCK);
            if (w == WTS_CONSOLE_DISCONNECT || w == WTS_CONSOLE_CONNECT ||
                w == WTS_REMOTE_DISCONNECT || w == WTS_REMOTE_CONNECT)
                sendEvent(TraySession, w == WTS_CONSOLE_DISCONNECT || w == WTS_REMOTE_DISCONNECT);
            return 0;
        case WM_DPICHANGED: case WM_DISPLAYCHANGE: case WM_SETTINGCHANGE:
            if (icon.hWnd) drawIcon(FALSE);
            return 0;
        case WM_CLOSE: EndMenu(); PostQuitMessage(0); return 0;
    }
    return DefWindowProcW(window, msg, w, l);
}

int tray_run(const char *version, TrayCallback handler, void *context) {
    HANDLE instance = CreateMutexW(NULL, FALSE, L"Local\\ViperBar.Tray");
    if (!instance) return 1;
    if (GetLastError() == ERROR_ALREADY_EXISTS) { CloseHandle(instance); return 0; }
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
    callback = handler;
    owner = context;
    loadSettings();
    SYSTEM_POWER_STATUS status;
    if (GetSystemPowerStatus(&status)) shell.options.lowPower = status.SystemStatusFlag == 1;
    MultiByteToWideChar(CP_UTF8, 0, version, -1, shell.version, ARRAYSIZE(shell.version));
    WNDCLASSW cls = {0};
    cls.lpfnWndProc = windowProc;
    cls.lpszClassName = L"ViperBar.Tray";
    cls.hInstance = GetModuleHandleW(NULL);
    if (RegisterClassW(&cls))
        shell.window = CreateWindowW(cls.lpszClassName, L"ViperBar", WS_POPUP, 0, 0, 0, 0,
                                     NULL, NULL, cls.hInstance, NULL);
    if (!shell.window) { CloseHandle(instance); return 1; }
    if (!startGraphics()) { DestroyWindow(shell.window); CloseHandle(instance); return 1; }
    taskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
    icon.cbSize = sizeof(icon);
    icon.hWnd = shell.window;
    icon.uID = 1;
    icon.uCallbackMessage = Click;
    shell.percent = -1;
    StringCchCopyW(shell.summary, ARRAYSIZE(shell.summary), L"ViperBar    Checking...");
    drawIcon(TRUE);

    DEV_BROADCAST_DEVICEINTERFACE_W filter = {
        .dbcc_size = sizeof(filter), .dbcc_devicetype = DBT_DEVTYP_DEVICEINTERFACE
    };
    HidD_GetHidGuid(&filter.dbcc_classguid);
    HDEVNOTIFY usb = RegisterDeviceNotificationW(shell.window, &filter, DEVICE_NOTIFY_WINDOW_HANDLE);
    HPOWERNOTIFY display = RegisterPowerSettingNotification(shell.window, &GUID_CONSOLE_DISPLAY_STATE, 0);
    HPOWERNOTIFY saver = RegisterPowerSettingNotification(shell.window, &GUID_POWER_SAVING_STATUS, 0);
    BOOL session = WTSRegisterSessionNotification(shell.window, NOTIFY_FOR_THIS_SESSION);
    sendEvent(TrayStart, 0);
    MSG message;
    while (GetMessageW(&message, NULL, 0, 0) > 0) {
        if (panelKey(&message)) continue;
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }
    closePanel();
    tray_timer(0);
    if (usb) UnregisterDeviceNotification(usb);
    if (display) UnregisterPowerSettingNotification(display);
    if (saver) UnregisterPowerSettingNotification(saver);
    if (session) WTSUnRegisterSessionNotification(shell.window);
    Shell_NotifyIconW(NIM_DELETE, &icon);
    joinRead();
    RemovePropW(shell.window, L"ViperBar.Reads");
    DestroyWindow(shell.window);
    stopGraphics();
    CloseHandle(instance);
    return 0;
}
