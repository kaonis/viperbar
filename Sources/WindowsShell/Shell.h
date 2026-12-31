#pragma once
#define UNICODE
#define _UNICODE
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <strsafe.h>
#include "WindowsShell.h"

typedef struct {
    HWND window;
    TrayOptions options;
    WCHAR summary[128], detail[128], version[32];
    int white, grips, percent, wired, charging;
    BOOL reading;
} Shell;

extern Shell shell;
int sendEvent(int kind, int value);
void drawIcon(BOOL add);
HICON mouseIcon(int size, int white, int grips, int percent, int wired, int charging);
void loadSettings(void);
void saveValue(const WCHAR *name, DWORD value);
void showMenu(POINT anchor);
