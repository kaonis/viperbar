// Use the real click handler without opening a browser, Settings or a window.
#include "../../Sources/WindowsShell/Panel.cpp"
Shell shell = {};
int sendEvent(int, int) { return 0; }
void drawIcon(BOOL) {}

static const WCHAR *opened;
static HINSTANCE testOpen(HWND, LPCWSTR operation, LPCWSTR url, LPCWSTR args, LPCWSTR, INT) {
    if (args || opened || wcscmp(operation, L"open")) ExitProcess(10);
    opened = url;
    return (HINSTANCE)42;
}
#define ShellExecuteW testOpen
#include "../../Sources/WindowsShell/Menu.c"

static bool routes(UINT id, const WCHAR *expected) {
    for (auto &item : items) {
        if (item.id != id || !available(id)) continue;
        opened = NULL;
        item.button = reinterpret_cast<HWND>(&item);
        page = Home;
        panelProc(NULL, WM_COMMAND, id, (LPARAM)item.button);
        if (opened) return false;
        page = item.page;
        panelProc(NULL, WM_COMMAND, id, (LPARAM)item.button);
        return opened && !wcscmp(opened, expected);
    }
    return false;
}

int main() {
    if (!available(Launch) || available(StartupApps) || available(Privacy) || available(ReportIssue)) return 1;
    if (!routes(Sponsors, L"https://github.com/sponsors/kaonis") ||
        !routes(Coffee, L"https://ko-fi.com/harrykaonis")) return 2;
    shell.packaged = TRUE;
    if (available(Launch) || available(Sponsors) || available(Coffee) || startup() != -1) return 3;
    if (!routes(StartupApps, L"ms-settings:startupapps") ||
        !routes(Repository, L"https://github.com/kaonis/viperbar") ||
        !routes(Privacy, L"https://github.com/kaonis/viperbar/blob/main/docs/code-signing.md#privacy-policy") ||
        !routes(ReportIssue, L"https://github.com/kaonis/viperbar/issues")) return 4;
    return 0;
}
