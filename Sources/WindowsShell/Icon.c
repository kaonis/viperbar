#include "Shell.h"

int lightTheme(const WCHAR *name) {
    DWORD value = 0, bytes = sizeof(value);
    RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
                 name, RRF_RT_REG_DWORD, NULL, &value, &bytes);
    return value != 0;
}

static HICON finishIcon(HBITMAP image, int size) {
    HBITMAP mask = CreateBitmap(size, size, 1, 1, NULL);
    ICONINFO icon = {TRUE, 0, 0, mask, image};
    HICON result = mask ? CreateIconIndirect(&icon) : NULL;
    if (mask) DeleteObject(mask);
    DeleteObject(image);
    return result;
}

// Use one slot. Fit every digit, including 100, and keep the percent sign
// in the tooltip. Convert GDI grayscale coverage into premultiplied alpha.
HICON numberIcon(int size, int percent, int charging) {
    if (size < 12 || percent < 0 || percent > 100) return NULL;
    WCHAR digits[4];
    StringCchPrintfW(digits, ARRAYSIZE(digits), L"%d", percent);
    BITMAPINFO info = {0};
    info.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
    info.bmiHeader.biWidth = size;
    info.bmiHeader.biHeight = -size;
    info.bmiHeader.biPlanes = 1;
    info.bmiHeader.biBitCount = 32;
    DWORD *bits;
    HBITMAP image = CreateDIBSection(NULL, &info, DIB_RGB_COLORS, (void **)&bits, NULL, 0);
    if (!image) return NULL;
    ZeroMemory(bits, size * size * sizeof(DWORD));
    HDC dc = CreateCompatibleDC(NULL);
    if (!dc) { DeleteObject(image); return NULL; }
    HGDIOBJ bitmap = SelectObject(dc, image);
    SetTextColor(dc, RGB(255,255,255));
    SetBkMode(dc, TRANSPARENT);
    RECT rect = {0, 0, size, size};
    for (int h = size; h >= size/2; --h) {
        int width = percent == 100 ? (h * 32 / 100) : 0;
        HFONT font = CreateFontW(-h, width, 0, 0, FW_BOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
                                 OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY,
                                 DEFAULT_PITCH, L"Segoe UI");
        if (!font) break;
        HGDIOBJ oldFont = SelectObject(dc, font);
        SIZE extent = {0};
        GetTextExtentPoint32W(dc, digits, (int)wcslen(digits), &extent);
        BOOL fits = extent.cx <= size;
        if (fits) DrawTextW(dc, digits, -1, &rect, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
        SelectObject(dc, oldFont);
        DeleteObject(font);
        if (fits) break;
    }
    SelectObject(dc, bitmap);
    DeleteDC(dc);
    GdiFlush();
    int light = lightTheme(L"SystemUsesLightTheme");
    DWORD ink = light ? 0x141920 : 0xFFFFFF;
    if (charging == 1) ink = light ? 0x00715B : 0x60F0BD;
    if (charging == 0 && percent <= 20) ink = light ? 0xA13F07 : 0xFFAB64;
    unsigned coverage = 0;
    for (int i = 0; i < size * size; ++i) {
        unsigned a = bits[i] & 255;
        coverage += a;
        bits[i] = (a << 24) | (((ink >> 16) * a / 255) << 16) |
                  ((((ink >> 8) & 255) * a / 255) << 8) | ((ink & 255) * a / 255);
    }
    if (!coverage) { DeleteObject(image); return NULL; }
    return finishIcon(image, size);
}
