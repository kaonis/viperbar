#include <windows.h>
#include <math.h>
#include <stdint.h>

// Render at the taskbar's pixel size. A two-tone rim works on light and dark
// desktops. The badge changes shape for charge, low and unavailable states.
static DWORD pixel(double x, double y, int white, int grips, int percent, int wired, int charging) {
    double dx = fabs(x - 8), dy = fabs(y - 10);
    DWORD dark = 0x17191E, light = 0xF5F7FA, ink = white ? dark : light;
    DWORD body = white ? light : dark;
    double distance = pow(dx / 6.2, 2.5) + pow(dy / 8.6, 2.5);
    DWORD color = 0;
    if (distance < 1.15) color = ink;
    if (distance < .70) {
        color = body;
        if ((dx < .55 && y < 10) || (dx < 1.25 && y > 4 && y < 8)) color = ink;
        if (grips && dx > 2.1 && dx < 4.45 && y > 4 && y < 9)
            color = fmod(y + dx * .5, 2.2) < .75 ? 0x90969B : 0x07080A;
    }
    double u = x - 15, v = y - 14.5;
    double radius = u*u + v*v;
    if (radius < 27) color = dark;
    if (radius < 18) {
        int low = percent <= 20 && charging == 0;
        color = percent < 0 ? 0xA1A7B0 : charging == 1 || percent == 100 ? 0x31E997 :
                low ? 0xFF9A37 : wired ? 0xC393FF : 0x4DBBFF;
        if (percent < 0 && fabs(v) < .82 && fabs(u) < 2.6) color = dark;
        else if (charging == 1 && fabs(u + .58*v) < 1.2 && fabs(v) < 3.2 &&
                 (v < 0 ? u < 1.5 : u > -1.5)) color = dark;
        else if (low && fabs(u) < .88 && (v < .5 || v > 1.45) && fabs(v) < 3) color = dark;
    }
    return color;
}

HICON mouseIcon(int size, int white, int grips, int percent, int wired, int charging) {
    BITMAPINFO info = {0};
    info.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
    info.bmiHeader.biWidth = size;
    info.bmiHeader.biHeight = -size;
    info.bmiHeader.biPlanes = 1;
    info.bmiHeader.biBitCount = 32;
    DWORD *bits;
    HBITMAP image = CreateDIBSection(NULL, &info, DIB_RGB_COLORS, (void **)&bits, NULL, 0);
    if (!image) return NULL;
    for (int y = 0; y < size; ++y) {
        for (int x = 0; x < size; ++x) {
            unsigned r = 0, g = 0, b = 0, a = 0;
            for (int i = 0; i < 16; ++i) {
                DWORD c = pixel((x + (i % 4 + .5) / 4) * 20 / size, (y + (i / 4 + .5) / 4) * 20 / size,
                                white, grips, percent, wired, charging);
                r += c >> 16;
                g += (c >> 8) & 255;
                b += c & 255;
                if (c) a += 255;
            }
            bits[y*size+x] = (a/16 << 24) | (r/16 << 16) | (g/16 << 8) | b/16;
        }
    }
    HBITMAP mask = CreateBitmap(size, size, 1, 1, NULL);
    ICONINFO icon = {TRUE, 0, 0, mask, image};
    HICON result = mask ? CreateIconIndirect(&icon) : NULL;
    if (mask) DeleteObject(mask);
    DeleteObject(image);
    return result;
}
