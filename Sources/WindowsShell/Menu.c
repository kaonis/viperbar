#include "Shell.h"
#include <appmodel.h>

static const WCHAR prefs[] = L"Software\\ViperBar";
static const WCHAR run[] = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
static WCHAR command[MAX_PATH + 3];

static DWORD setting(const WCHAR *name, DWORD fallback) {
    DWORD value, bytes = sizeof(value);
    return RegGetValueW(HKEY_CURRENT_USER, prefs, name, RRF_RT_REG_DWORD, NULL, &value, &bytes)
        == ERROR_SUCCESS ? value : fallback;
}

void saveValue(const WCHAR *name, DWORD value) {
    RegSetKeyValueW(HKEY_CURRENT_USER, prefs, name, REG_DWORD, &value, sizeof(value));
}

void loadSettings(void) {
    UINT32 length = 0;
    shell.packaged = GetCurrentPackageFullName(&length, NULL) == ERROR_INSUFFICIENT_BUFFER;
    shell.white = setting(L"White", 0) == 1;
    shell.grips = setting(L"Grips", 0) == 1;
    shell.number = setting(L"Number", 0) == 1;
    shell.options.alerts = setting(L"Alerts", 0) == 1;
    shell.options.latched = setting(L"Latched", 0) == 1;
    DWORD pace = setting(L"Pace", 10), threshold = setting(L"Threshold", 20);
    shell.options.pace = pace == 5 || pace == 30 ? pace : 10;
    shell.options.threshold = threshold >= 10 && threshold <= 30 && threshold % 5 == 0 ? threshold : 20;
    if (shell.packaged) return; // Windows owns the startup task for MSIX.
    WCHAR path[MAX_PATH];
    DWORD n = GetModuleFileNameW(NULL, path, ARRAYSIZE(path));
    if (n && n < ARRAYSIZE(path)) StringCchPrintfW(command, ARRAYSIZE(command), L"\"%s\"", path);
}

// Do not replace or remove another installation's login entry.
int startup(void) {
    WCHAR value[ARRAYSIZE(command)];
    DWORD bytes = sizeof(value);
    if (shell.packaged || !command[0]) return -1;
    LSTATUS result = RegGetValueW(HKEY_CURRENT_USER, run, L"ViperBar", RRF_RT_REG_SZ, NULL, value, &bytes);
    if (result == ERROR_FILE_NOT_FOUND) return 0;
    return result == ERROR_SUCCESS && !_wcsicmp(value, command) ? 1 : -1;
}

void choose(UINT id) {
    TrayOptions *options = &shell.options;
    switch (id) {
        case Refresh: sendEvent(TrayRefresh, 0); return;
        case White: case Black: saveValue(L"White", shell.white = id == White); break;
        case Grips: saveValue(L"Grips", shell.grips = !shell.grips); break;
        case Number: saveValue(L"Number", shell.number = !shell.number); break;
        case Alerts:
            saveValue(L"Alerts", options->alerts = !options->alerts);
            if (!options->alerts) saveValue(L"Latched", options->latched = 0);
            break;
        case Launch: {
            if (shell.packaged) return;
            int active = startup();
            if (active == 0)
                RegSetKeyValueW(HKEY_CURRENT_USER, run, L"ViperBar", REG_SZ, command,
                                (DWORD)((wcslen(command) + 1) * sizeof(WCHAR)));
            if (active == 1) RegDeleteKeyValueW(HKEY_CURRENT_USER, run, L"ViperBar");
            if (active < 0 || startup() != !active)
                MessageBoxW(shell.window, L"Check Startup apps and the location of ViperBar.exe.",
                            L"Could not change startup", MB_OK | MB_ICONWARNING);
            return;
        }
        case Repository: case Sponsors: case Coffee: case StartupApps: case Privacy: case ReportIssue: {
            if (shell.packaged && (id == Sponsors || id == Coffee)) return;
            const WCHAR *url;
            switch (id) {
                case StartupApps: url = L"ms-settings:startupapps"; break;
                case Privacy: url = L"https://github.com/kaonis/viperbar/blob/main/docs/code-signing.md#privacy-policy"; break;
                case ReportIssue: url = L"https://github.com/kaonis/viperbar/issues"; break;
                case Sponsors: url = L"https://github.com/sponsors/kaonis"; break;
                case Coffee: url = L"https://ko-fi.com/harrykaonis"; break;
                default: url = L"https://github.com/kaonis/viperbar";
            }
            if ((INT_PTR)ShellExecuteW(shell.window, L"open", url, NULL, NULL, SW_SHOWNORMAL) <= 32)
                MessageBoxW(shell.window, url, L"Could not open link", MB_OK | MB_ICONWARNING);
            return;
        }
        case ExitApp: PostMessageW(shell.window, WM_CLOSE, 0, 0); return;
        default:
            if (id >= Threshold) saveValue(L"Threshold", options->threshold = id - Threshold);
            else if (id >= Pace) saveValue(L"Pace", options->pace = id - Pace);
            else return;
    }
    sendEvent(TraySettings, 0);
    drawIcon(FALSE);
}

static void option(HMENU menu, UINT id, const WCHAR *text, int checked) {
    AppendMenuW(menu, MF_STRING | (checked ? MF_CHECKED : 0), id, text);
}

static HMENU settings(void) {
    HMENU menu = CreatePopupMenu(), pace = CreatePopupMenu(), threshold = CreatePopupMenu();
    option(menu, Black, L"&Black shell", !shell.white);
    option(menu, White, L"&White shell", shell.white);
    option(menu, Grips, L"Show &grip tapes", shell.grips);
    option(menu, Number, L"Show &number instead of mouse", shell.number);
    AppendMenuW(menu, MF_SEPARATOR, 0, NULL);
    const int intervals[] = {5, 10, 30};
    WCHAR label[32];
    for (int i = 0; i < 3; ++i) {
        int n = intervals[i];
        StringCchPrintfW(label, ARRAYSIZE(label), L"%d minutes", n);
        option(pace, Pace + n, label, shell.options.pace == n);
    }
    AppendMenuW(menu, MF_POPUP, (UINT_PTR)pace, L"Check &every");
    option(menu, Alerts, L"&Low battery alerts", shell.options.alerts);
    for (int n = 10; n <= 30; n += 5) {
        StringCchPrintfW(label, ARRAYSIZE(label), L"%d%%", n);
        option(threshold, Threshold + n, label, shell.options.threshold == n);
    }
    AppendMenuW(menu, MF_POPUP, (UINT_PTR)threshold, L"Alert &threshold");
    if (shell.packaged) AppendMenuW(menu, MF_STRING, StartupApps, L"Manage &startup in Windows...");
    else option(menu, Launch, L"Start at sign-&in", startup() == 1);
    return menu;
}

void showMenu(POINT anchor, BOOL keyboard) {
    int action = sendEvent(TrayClick, 0);
    if (action < 0) { closePanel(); EndMenu(); }
    if (action != 1) return;
    if (showPanel(anchor, keyboard)) return;
    HMENU menu = CreatePopupMenu();
    AppendMenuW(menu, MF_DISABLED, 0, shell.summary);
    if (shell.detail[0]) AppendMenuW(menu, MF_DISABLED, 0, shell.detail);
    AppendMenuW(menu, MF_SEPARATOR, 0, NULL);
    AppendMenuW(menu, shell.reading ? MF_DISABLED : MF_STRING, Refresh,
                shell.reading ? L"Checking..." : L"&Refresh Now");
    AppendMenuW(menu, MF_POPUP, (UINT_PTR)settings(), L"&Settings");
    HMENU about = CreatePopupMenu();
    WCHAR version[80];
    StringCchPrintfW(version, ARRAYSIZE(version), L"ViperBar %s  |  Windows preview", shell.version);
    AppendMenuW(about, MF_DISABLED, 0, version);
    AppendMenuW(about, MF_STRING, Repository, L"View on &GitHub");
    if (shell.packaged) {
        AppendMenuW(about, MF_STRING, Privacy, L"&Privacy policy");
        AppendMenuW(about, MF_STRING, ReportIssue, L"&Issues");
    } else {
        AppendMenuW(about, MF_STRING, Sponsors, L"GitHub &Sponsors");
        AppendMenuW(about, MF_STRING, Coffee, L"&Ko-fi");
    }
    AppendMenuW(menu, MF_POPUP, (UINT_PTR)about, L"&About");
    AppendMenuW(menu, MF_SEPARATOR, 0, NULL);
    AppendMenuW(menu, MF_STRING, ExitApp, L"E&xit");
    SetForegroundWindow(shell.window);
    UINT id = TrackPopupMenuEx(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_BOTTOMALIGN | TPM_CENTERALIGN,
                               anchor.x, anchor.y, shell.window, NULL);
    PostMessageW(shell.window, WM_NULL, 0, 0);
    DestroyMenu(menu);
    sendEvent(TrayDismiss, 0);
    choose(id);
}
