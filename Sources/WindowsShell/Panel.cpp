// A transient Win32 popup. The hidden tray window owns scheduling and all
// cached readings. This window owns no timers, USB handles or input hooks.
#include "Glyph.h"
#include <dwmapi.h>
#include <commctrl.h>

using namespace Gdiplus;

namespace {
enum Page { Home, Preferences, Info };
constexpr int width = 344, height = 346;
struct Item {
    Page page;
    UINT id;
    const WCHAR *label;
    int x, y, w, h;
    HWND button;
};
Item items[] = {
    {Home, Refresh, L"Refresh Now", 16, 286, 158, 42},
    {Home, About, L"About", 184, 286, 74, 42},
    {Home, ExitApp, L"Exit", 264, 286, 64, 42},
    {Home, Settings, L"Settings", 233, 11, 95, 34},
    {Preferences, Back, L"Back", 12, 10, 70, 34},
    {Preferences, Number, L"Show number instead of mouse", 16, 55, 312, 38},
    {Preferences, White, L"White shell", 16, 93, 150, 38},
    {Preferences, Grips, L"Grip tapes", 178, 93, 150, 38},
    {Preferences, Pace+5, L"5 min", 148, 142, 56, 32},
    {Preferences, Pace+10, L"10 min", 208, 142, 58, 32},
    {Preferences, Pace+30, L"30 min", 270, 142, 58, 32},
    {Preferences, Launch, L"Start at sign-in", 16, 180, 312, 38},
    {Preferences, StartupApps, L"Manage startup in Windows", 16, 180, 312, 38},
    {Preferences, Alerts, L"Low battery alerts", 16, 228, 312, 38},
    {Preferences, Threshold+10, L"10%", 16, 293, 58, 34},
    {Preferences, Threshold+15, L"15%", 79, 293, 58, 34},
    {Preferences, Threshold+20, L"20%", 142, 293, 58, 34},
    {Preferences, Threshold+25, L"25%", 205, 293, 58, 34},
    {Preferences, Threshold+30, L"30%", 268, 293, 60, 34},
    {Info, Back, L"Back", 12, 10, 70, 34},
    {Info, Repository, L"View on GitHub", 16, 158, 312, 39},
    {Info, Sponsors, L"GitHub Sponsors", 16, 285, 174, 42},
    {Info, Coffee, L"Ko-fi", 198, 285, 130, 42},
    {Info, Privacy, L"Privacy policy", 16, 285, 174, 42},
    {Info, ReportIssue, L"Issues", 198, 285, 130, 42},
};
bool available(UINT id) {
    if (id == Launch || id == Sponsors || id == Coffee) return !shell.packaged;
    if (id == StartupApps || id == Privacy || id == ReportIssue) return shell.packaged;
    return true;
}
HWND panel, hot;
Page page;
float scale;
bool light, keyboardFocus;
int login;
int px(float n) { return int(n * scale + .5f); }
Color color(DWORD rgb) { return Color(0xFF000000UL | rgb); }
Color pair(DWORD dark, DWORD day) { return color(light ? day : dark); }
Color surface() { return pair(0x181C20, 0xFAFBFC); }
Color ink() { return pair(0xF5F7F9, 0x151F26); }
Color secondary() { return pair(0xB1BCC4, 0x52636D); }
Color accent() { return pair(0x58E4B2, 0x007254); }
Color tint() { return pair(0x203D36, 0xD6F4E9); }

void roundBox(Graphics &g, float x, float y, float w, float h, float radius, Color fill) {
    if (w <= 0 || h <= 0) return;
    float d = min(2 * radius, min(w,h));
    GraphicsPath path;
    path.AddArc(x,y,d,d,180.f,90.f);
    path.AddArc(x+w-d,y,d,d,270.f,90.f);
    path.AddArc(x+w-d,y+h-d,d,d,0.f,90.f);
    path.AddArc(x,y+h-d,d,d,90.f,90.f);
    path.CloseFigure();
    SolidBrush brush(fill);
    g.FillPath(&brush, &path);
}

void label(Graphics &g, const WCHAR *s, float x, float y, float w, float h, float size,
           Color c, bool bold = false, StringAlignment align = StringAlignmentNear, bool wrap = false) {
    Font font(bold ? L"Segoe UI Semibold" : L"Segoe UI", size, FontStyleRegular, UnitPixel);
    SolidBrush brush(c);
    StringFormat format;
    if (!wrap) format.SetFormatFlags(StringFormatFlagsNoWrap);
    format.SetTrimming(StringTrimmingEllipsisCharacter);
    format.SetAlignment(align);
    format.SetLineAlignment(StringAlignmentCenter);
    g.DrawString(s, -1, &font, RectF(x,y,w,h), &format, &brush);
}

void rule(Graphics &g, int y) {
    Pen p(pair(0x343B40, 0xDFE5E8), 1);
    g.DrawLine(&p, 18, y, width - 18, y);
}

// Draw the shell in logical coordinates, independent of the tiny tray glyph.
void mouse(Graphics &g, float x, float y, float zoom) {
    auto state = g.Save();
    g.TranslateTransform(x,y);
    g.ScaleTransform(zoom,zoom);
    GraphicsPath body;
    viperOutline(body);
    Matrix shape(7.f,0.f,0.f,7.8f,-12.5f,-8.5f);
    body.Transform(&shape);
    for (int i = 9; i > 0; --i) {
        SolidBrush shade(Color(10,0,0,0));
        g.TranslateTransform(0.f, float(i));
        g.FillPath(&shade,&body);
        g.TranslateTransform(0.f, -float(i));
    }
    bool white = shell.white;
    LinearGradientBrush fill(Point(6,0), Point(73,116),
        color(white ? 0xFFFFFF : 0x474F56), color(white ? 0xC6CDD1 : 0x13181C));
    Pen rim(color(white ? 0xADB7BE : 0x626C74),1.1f);
    g.FillPath(&fill,&body);
    g.DrawPath(&rim,&body);
    Pen seam(color(white ? 0x9CA7AD : 0x0B1014),1.4f);
    g.DrawLine(&seam,40,1,40,53);
    g.DrawBezier(&seam,6,47,19,53,61,53,74,47);
    roundBox(g,33,10,14,32,7,color(0x101517));
    roundBox(g,36,13,8,25,4,color(0x4C5457));
    Pen tread(color(0x1A1D20),1);
    for (int i=17; i<36; i+=3) g.DrawLine(&tread,36,i,44,i);
    if (shell.grips) {
        constexpr int edges[] = {11,51};
        for (int left : edges) {
            roundBox(g,float(left),11,18,33,7,color(0x171C1F));
            Pen tape(color(0x444B50),1.2f);
            for (int i=19; i<42; i+=6) g.DrawLine(&tape,left+3,i,left+15,i-4);
        }
    }
    if (shell.charging == 1 && shell.percent >= 0) {
        Point bolt[] = {{42,77},{31,93},{39,93},{36,104},{50,86},{42,86}};
        SolidBrush mark(color(white ? 0x007254 : 0x58E4B2));
        g.FillPolygon(&mark,bolt,ARRAYSIZE(bolt));
    }
    g.Restore(state);
}

void home(Graphics &g) {
    auto state = g.Save();
    g.TranslateTransform(16.f,15.f);
    g.ScaleTransform(1.35f,1.35f);
    viperGlyph(g,shell);
    g.Restore(state);
    label(g,L"ViperBar",48,9,174,36,17,ink(),true);
    roundBox(g,16,56,312,166,15,pair(0x242B30,0xEBF0F3));
    mouse(g,42,76,.96f);
    bool available = shell.percent >= 0;
    Color status = shell.percent <= 20 && shell.charging == 0 ? pair(0xFFB067,0xA13F07) : accent();
    if (available) {
        label(g,shell.model,143,69,173,27,17,ink(),true);
        WCHAR digits[12];
        StringCchPrintfW(digits,ARRAYSIZE(digits),L"%d%%",shell.percent);
        label(g,digits,138,91,188,68,49,ink(),true);
        roundBox(g,146,164,158,7,3.5f,pair(0x46525B,0xCBD5DA));
        roundBox(g,146,164,1.58f * shell.percent,7,3.5f,status);
        label(g,shell.charging < 0 ? L"Charge unknown" : shell.charging ? L"Charging" : L"Not charging",
              143,177,170,29,14,secondary());
    } else {
        label(g,shell.stamp[0] ? L"Unavailable" : L"Checking...",142,75,177,32,19,ink(),true);
        label(g,shell.detail,142,107,169,96,14,secondary(),false,StringAlignmentNear,true);
    }
    roundBox(g,21,245,8,8,4,available ? status : secondary());
    label(g,available ? (shell.wired ? L"Wired USB" : L"HyperSpeed") : L"No reading",
          35,231,124,36,14,ink(),true);
    WCHAR updated[40] = {};
    if (shell.stamp[0]) StringCchPrintfW(updated,ARRAYSIZE(updated),L"Checked %s",shell.stamp);
    label(g,updated,153,231,174,36,13,secondary(),false,StringAlignmentFar);
    rule(g,273);
}

void content(Graphics &g) {
    g.Clear(surface());
    if (page == Home) { home(g); return; }
    label(g,page == Info ? L"About" : L"Settings",86,10,172,34,16,ink(),true,StringAlignmentCenter);
    rule(g,49);
    if (page == Preferences) {
        rule(g,135);
        rule(g,224);
        label(g,L"Check every",20,141,120,34,14,ink());
        label(g,L"Alert threshold",20,265,280,24,13,secondary());
        return;
    }
    roundBox(g,18,68,70,70,16,pair(0x242C31,0xE6EDF1));
    mouse(g,36,76,.43f);
    WCHAR version[80];
    StringCchPrintfW(version,ARRAYSIZE(version),L"Windows   \x00B7   v%s",shell.version);
    label(g,L"ViperBar",101,60,225,34,23,ink(),true);
    label(g,version,102,94,225,22,13,secondary());
    label(g,L"\x00A9 2026 kaonis   \x00B7   GPL-3.0-only",102,116,227,23,13,secondary());
    rule(g,216);
    label(g,shell.packaged ? L"Privacy and support" : L"Support ViperBar",16,226,312,27,16,ink(),true);
    label(g,shell.packaged ? L"Battery readings stay on this PC." : L"Help keep ViperBar free and open source.",
          16,251,312,22,13,secondary());
}

bool link(UINT id) {
    return id == Repository || id == Sponsors || id == Coffee ||
           id == StartupApps || id == Privacy || id == ReportIssue;
}

bool toggle(UINT id) { return id == White || id == Grips || id == Number || id == Alerts || id == Launch; }
bool selected(UINT id) {
    switch (id) {
        case White: return shell.white;
        case Grips: return shell.grips;
        case Number: return shell.number;
        case Alerts: return shell.options.alerts;
        case Launch: return login == 1;
    }
    if (id > Threshold) return id == Threshold + shell.options.threshold;
    if (id > Pace) return id == Pace + shell.options.pace;
    return false;
}

void paintItem(Graphics &g, const Item &item, UINT state) {
    const UINT id = item.id;
    float w = float(item.w), h = float(item.h);
    bool focus = (state & ODS_FOCUS) && keyboardFocus;
    bool hover = hot == item.button || (state & ODS_SELECTED);
    bool active = selected(id);
    Color base = hover ? pair(0x333C43,0xE3E9EE) : surface();
    Color text = ink();
    const WCHAR *title = item.label;
    if (id == Refresh) {
        if (shell.reading) title = L"Checking...";
        base = hover ? pair(0x305B4E,0xBCE7DA) : tint();
        text = accent();
    } else if (link(id)) {
        if (id == Repository || id == StartupApps) {
            base = hover ? pair(0x305B4E,0xBCE7DA) : tint();
            text = accent();
        } else if (!hover) base = pair(0x292F35,0xE9EEF1);
    } else if (id > Pace) {
        if (active) { base = tint(); text = accent(); }
        else if (!hover) base = pair(0x252A30,0xE9EEF1);
    }
    g.Clear(surface());
    if (focus) roundBox(g,0,0,w,h,9,accent());
    float padding = focus ? 2.f : 0.f;
    roundBox(g,padding,padding,w-2*padding,h-2*padding,8,base);
    if (toggle(id)) {
        label(g,title,4,0,w-46,h,14,text);
        roundBox(g,w-39,h/2-9,34,18,9,active ? accent() : pair(0x555F67,0x9CA7AF));
        roundBox(g,active ? w-21 : w-37,h/2-7,14,14,7,
                 active && !light ? surface() : color(0xFFFFFF));
    } else if (link(id)) {
        if (id != Sponsors && id != Coffee) {
            label(g,title,13,0,w-45,h,14,text,true);
        } else {
            bool heart = id == Sponsors;
            float x = heart ? 11.f : 21.f;
            SolidBrush brush(heart ? pair(0xFF92C2,0xBC256A) : pair(0xFF937D,0xBC4431));
            if (heart) {
                GraphicsPath path;
                path.AddBezier(19,28,2,17,15,9,19,17);
                path.AddBezier(19,17,23,9,36,17,19,28);
                g.FillPath(&brush,&path);
            } else {
                Pen handle(pair(0xFF937D,0xBC4431),1.8f);
                g.DrawEllipse(&handle,x+9,17.f,7.f,7.f);
                roundBox(g,x,16,12,11,3,pair(0xFF937D,0xBC4431));
            }
            label(g,title,x+22,0,w-x-43,h,13,text,true);
        }
        Pen arrow(text,1.35f);
        g.DrawLine(&arrow,w-21,h/2+4,w-13,h/2-4);
        g.DrawLine(&arrow,w-21,h/2-4,w-13,h/2-4);
        g.DrawLine(&arrow,w-13,h/2-4,w-13,h/2+4);
    } else if (id == Settings || id == Refresh || id == Back) {
        const WCHAR *symbol = id == Settings ? L"\xE713" : id == Back ? L"\xE72B" : L"\xE72C";
        Font glyph(L"Segoe MDL2 Assets",14.f,FontStyleRegular,UnitPixel);
        SolidBrush brush(text);
        float offset = id == Refresh ? 22.f : 7.f;
        g.DrawString(symbol,-1,&glyph,PointF(offset,h/2-7.5f),&brush);
        label(g,title,offset+21,0,w-offset-20,h,id == Refresh ? 14.f : 13.f,text,true);
    } else {
        label(g,title,0,0,w,h,13.5f,text,active,StringAlignmentCenter);
    }
}

LRESULT CALLBACK buttonProc(HWND button, UINT msg, WPARAM w, LPARAM l, UINT_PTR, DWORD_PTR) {
    if (msg == WM_MOUSEMOVE && hot != button) {
        TRACKMOUSEEVENT tracking = {sizeof(tracking), TME_LEAVE, button, 0};
        TrackMouseEvent(&tracking);
        hot = button;
        InvalidateRect(button,NULL,FALSE);
    } else if (msg == WM_MOUSELEAVE && hot == button) {
        hot = NULL;
        InvalidateRect(button,NULL,FALSE);
    } else if (msg == WM_LBUTTONDOWN) {
        keyboardFocus = false;
    }
    return DefSubclassProc(button,msg,w,l);
}

void changePage(Page next) {
    page = next;
    hot = NULL;
    HWND first = NULL;
    for (auto &item : items) {
        if (!item.button) continue;
        ShowWindow(item.button, item.page == next ? SW_SHOWNA : SW_HIDE);
        if (!first && item.page == next) first = item.button;
    }
    updatePanel();
    if (first) SetFocus(first);
}

void click(UINT id) {
    if (id == Settings) changePage(Preferences);
    else if (id == About) changePage(Info);
    else if (id == Back) changePage(Home);
    else if (id == ExitApp || link(id)) { closePanel(); choose(id); }
    else if (id == Refresh) {
        if (!shell.reading) choose(id);
    } else if (toggle(id) || id > Pace) {
        choose(id == White && shell.white ? Black : id);
        updatePanel();
    }
}

void render(HDC target, RECT rect, const Item *item = NULL, UINT state = 0) {
    int w = rect.right - rect.left, h = rect.bottom - rect.top;
    HDC buffer = CreateCompatibleDC(target);
    HBITMAP image = CreateCompatibleBitmap(target,w,h);
    HGDIOBJ old = SelectObject(buffer,image);
    {
        Graphics g(buffer);
        g.SetSmoothingMode(SmoothingModeAntiAlias);
        g.SetTextRenderingHint(TextRenderingHintClearTypeGridFit);
        g.ScaleTransform(scale,scale);
        if (item) paintItem(g,*item,state);
        else content(g);
    }
    BitBlt(target,rect.left,rect.top,w,h,buffer,0,0,SRCCOPY);
    SelectObject(buffer,old);
    DeleteObject(image);
    DeleteDC(buffer);
}

LRESULT CALLBACK panelProc(HWND window, UINT msg, WPARAM w, LPARAM l) {
    switch (msg) {
        case WM_ERASEBKGND: return TRUE;
        case WM_PAINT: {
            PAINTSTRUCT ps;
            RECT bounds;
            GetClientRect(window,&bounds);
            HDC dc = BeginPaint(window,&ps);
            render(dc,bounds);
            EndPaint(window,&ps);
            return 0;
        }
        case WM_DRAWITEM: {
            auto *draw = reinterpret_cast<DRAWITEMSTRUCT *>(l);
            for (auto &item : items) {
                if (item.button == draw->hwndItem) {
                    render(draw->hDC,draw->rcItem,&item,draw->itemState);
                    return TRUE;
                }
            }
            break;
        }
        case WM_COMMAND:
            if (l && HIWORD(w) == BN_CLICKED) {
                for (const auto &item : items) {
                    if (item.page == page && item.id == LOWORD(w) && item.button == (HWND)l) {
                        click(item.id);
                        break;
                    }
                }
            }
            return 0;
        case WM_ACTIVATE:
            if (LOWORD(w) == WA_INACTIVE && panel == window) closePanel();
            return 0;
        case WM_CLOSE: case WM_DISPLAYCHANGE: case WM_DPICHANGED:
            if (panel == window) closePanel();
            return 0;
    }
    return DefWindowProcW(window,msg,w,l);
}

void destroyPanel() {
    HWND window = panel;
    panel = hot = NULL;
    if (window) DestroyWindow(window);
}
} // namespace

BOOL panelKey(MSG *message) {
    if (!panel || message->message != WM_KEYDOWN ||
        (message->hwnd != panel && !IsChild(panel,message->hwnd))) return FALSE;
    WPARAM key = message->wParam;
    if (key == VK_ESCAPE) { closePanel(); return TRUE; }
    keyboardFocus = true;
    if (key == VK_TAB || key == VK_UP || key == VK_DOWN || key == VK_LEFT || key == VK_RIGHT) {
        BOOL previous = key == VK_UP || key == VK_LEFT || (key == VK_TAB && GetKeyState(VK_SHIFT) < 0);
        SetFocus(GetNextDlgTabItem(panel,GetFocus(),previous));
        return TRUE;
    }
    if (key == VK_RETURN && GetFocus() != panel) {
        SendMessageW(GetFocus(),BM_CLICK,0,0);
        return TRUE;
    }
    if (key == VK_BACK && page != Home) { changePage(Home); return TRUE; }
    if (key == VK_F5 && page == Home) { click(Refresh); return TRUE; }
    return FALSE;
}

void updatePanel(void) {
    if (!panel) return;
    light = lightTheme(L"AppsUseLightTheme");
    login = page == Preferences && !shell.packaged ? startup() : 0;
    WCHAR title[300];
    StringCchPrintfW(title,ARRAYSIZE(title),L"%s  %s",shell.summary,shell.detail);
    SetWindowTextW(panel,page == Preferences ? L"ViperBar settings" : page == Info ? L"About ViperBar" : title);
    for (auto &item : items) {
        if (item.page != page || !item.button) continue;
        if (toggle(item.id) || item.id > Pace) {
            StringCchPrintfW(title,ARRAYSIZE(title),L"%s, %s",item.label,
                             selected(item.id) ? L"on" : L"off");
            SetWindowTextW(item.button,title);
        }
        InvalidateRect(item.button,NULL,FALSE);
    }
    InvalidateRect(panel,NULL,FALSE);
}

void closePanel(void) {
    if (!panel) return;
    destroyPanel();
    sendEvent(TrayDismiss,0);
}

BOOL showPanel(POINT anchor, BOOL keyboard) {
    HIGHCONTRASTW contrast = {sizeof(contrast),0,NULL};
    if (SystemParametersInfoW(SPI_GETHIGHCONTRAST,sizeof(contrast),&contrast,0) &&
        (contrast.dwFlags & HCF_HIGHCONTRASTON)) return FALSE;
    WNDCLASSW cls = {};
    cls.lpszClassName = L"ViperBar.Panel";
    cls.hInstance = GetModuleHandleW(NULL);
    cls.lpfnWndProc = panelProc;
    cls.style = CS_DROPSHADOW;
    cls.hCursor = LoadCursorW(NULL,IDC_ARROW);
    if (!RegisterClassW(&cls) && GetLastError() != ERROR_CLASS_ALREADY_EXISTS) return FALSE;
    panel = CreateWindowExW(WS_EX_TOPMOST | WS_EX_TOOLWINDOW,cls.lpszClassName,L"ViperBar",
                            WS_POPUP | WS_CLIPCHILDREN,anchor.x,anchor.y,1,1,
                            shell.window,NULL,cls.hInstance,NULL);
    if (!panel) { destroyPanel(); return FALSE; }
    MONITORINFO monitor = {};
    monitor.cbSize = sizeof(monitor);
    GetMonitorInfoW(MonitorFromPoint(anchor,MONITOR_DEFAULTTONEAREST),&monitor);
    RECT work = monitor.rcWork;
    scale = GetDpiForWindow(panel) / 96.f;
    int w = px(width), h = px(height), margin = px(8);
    if (w + 2*margin > work.right-work.left || h + 2*margin > work.bottom-work.top) {
        destroyPanel();
        return FALSE;
    }
    int x = max(work.left + margin, min(anchor.x - w/2,work.right - margin - w));
    int y = anchor.y - margin - h;
    if (y < work.top + margin) y = anchor.y + margin;
    y = max(work.top + margin, min(y,work.bottom - margin - h));
    SetWindowPos(panel,HWND_TOPMOST,x,y,w,h,SWP_NOACTIVATE);
    DWORD corner = 2; // DWMWCP_ROUND on Windows 11
    if (FAILED(DwmSetWindowAttribute(panel,33,&corner,sizeof(corner)))) {
        HRGN region = CreateRoundRectRgn(0,0,w+1,h+1,px(18),px(18));
        if (region && !SetWindowRgn(panel,region,FALSE)) DeleteObject(region);
    }
    for (auto &item : items) {
        if (!available(item.id)) { item.button = NULL; continue; }
        item.button = CreateWindowW(L"BUTTON",item.label,WS_CHILD | WS_TABSTOP | BS_OWNERDRAW,
                                    px(item.x),px(item.y),px(item.w),px(item.h),panel,
                                    reinterpret_cast<HMENU>(UINT_PTR(item.id)),cls.hInstance,NULL);
        if (!item.button) { destroyPanel(); return FALSE; }
        SetWindowSubclass(item.button,buttonProc,1,0);
    }
    keyboardFocus = keyboard;
    changePage(Home);
    ShowWindow(panel,SW_SHOW);
    SetForegroundWindow(panel);
    SetFocus(items[0].button);
    return TRUE;
}
