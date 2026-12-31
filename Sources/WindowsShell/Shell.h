#pragma once
#define UNICODE
#define _UNICODE
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <strsafe.h>
#include "WindowsShell.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    HWND window;
    TrayOptions options;
    WCHAR summary[128], detail[128], version[32], stamp[24], model[64];
    int white, grips, percent, wired, charging, number;
    BOOL reading, packaged;
} Shell;

extern Shell shell;
int sendEvent(int kind, int value);
void drawIcon(BOOL add);
BOOL startGraphics(void);
void stopGraphics(void);
HICON mouseIcon(int size);
void loadSettings(void);
void saveValue(const WCHAR *name, DWORD value);
enum { Refresh = 1, Black, White, Grips, Launch, Alerts, About, ExitApp, Number,
       Settings, Back, Repository, Sponsors, Coffee, StartupApps, Privacy, ReportIssue,
       Pace = 100, Threshold = 200 };
int startup(void);
void choose(UINT id);
void showMenu(POINT anchor, BOOL keyboard);
BOOL showPanel(POINT anchor, BOOL keyboard);
void closePanel(void);
void updatePanel(void);
BOOL panelKey(MSG *message);
HICON numberIcon(int size, int percent, int charging);
int lightTheme(const WCHAR *setting);

#ifdef __cplusplus
}
#endif
