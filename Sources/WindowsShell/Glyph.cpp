#include "Glyph.h"

using namespace Gdiplus;

static ULONG_PTR token;

BOOL startGraphics(void) {
    GdiplusStartupInput input;
    return GdiplusStartup(&token, &input, NULL) == Ok;
}

void stopGraphics(void) {
    GdiplusShutdown(token);
}

// Match ViperBar/ViperGlyph.swift in its original 20 x 18 coordinate system.
void viperOutline(GraphicsPath &body) {
    body.AddBezier(7.5f,1.65f, 5.7f,.6f, 2.3f,1.8f, 2.6f,3.8f);
    body.AddBezier(2.6f,3.8f, 3.1f,8.f, 2.1f,8.6f, 2.1f,11.6f);
    body.AddBezier(2.1f,11.6f, 2.1f,18.7f, 12.9f,18.7f, 12.9f,11.6f);
    body.AddBezier(12.9f,11.6f, 12.9f,8.6f, 11.9f,8.f, 12.4f,3.8f);
    body.AddBezier(12.4f,3.8f, 12.7f,1.8f, 9.3f,.6f, 7.5f,1.65f);
    body.CloseFigure();
}

static void capsule(GraphicsPath &path, float x, float y, float w, float h) {
    path.AddArc(x,y,w,w,180.f,180.f);
    path.AddArc(x,y+h-w,w,w,0.f,180.f);
    path.CloseFigure();
}

void viperGlyph(Graphics &g, const Shell &s) {
    bool full = s.percent == 100;
    bool charging = s.charging == 1;
    bool low = s.percent <= 20 && s.charging == 0;
    Color accent(s.percent < 0 ? 0xFF92969C : full || charging ? 0xFF10D774 :
                 low ? 0xFFFF9500 : s.wired ? 0xFFB05AF0 : 0xFF21A8FF);
    SolidBrush fill(accent);
    Pen badge(accent,1.4f);
    badge.SetLineCap(LineCapRound,LineCapRound,DashCapRound);
    badge.SetLineJoin(LineJoinRound);
    Color dark(0xFF191919), light(0xFFF7F7F7);
    Pen ink(s.white ? dark : light,1.65f);
    ink.SetLineCap(LineCapRound,LineCapRound,DashCapRound);
    GraphicsPath body;
    viperOutline(body);
    g.DrawPath(&ink,&body);
    LinearGradientBrush shade(Point(0,1),Point(0,17),s.white ? light : Color(0xFF424242),
                              s.white ? Color(0xFFD1D1D1) : dark);
    g.FillPath(&shade,&body);
    if (s.grips) {
        SolidBrush black(Color(0xFF121212));
        Pen texture(Color(0xFF909090),.45f);
        constexpr float columns[] = {3.25f,9.3f};
        constexpr float ridges[] = {3.9f,5.25f,6.6f};
        for (float x : columns) {
            GraphicsPath tape;
            capsule(tape,x,2.55f,2.45f,5.4f);
            g.FillPath(&black,&tape);
            for (float y : ridges) g.DrawLine(&texture,x+.45f,y,x+2,y-.65f);
        }
    }
    ink.SetWidth(.65f);
    g.DrawLine(&ink,7.5f,1.7f,7.5f,9.4f);
    GraphicsPath wheel;
    capsule(wheel,6.5f,3.3f,2,4.2f);
    g.DrawPath(&ink,&wheel);
    g.FillPath(&fill,&wheel);
    if (s.percent < 0) {
        if (s.stamp[0]) {
            Pen slash(light,3.f);
            g.DrawLine(&slash,1.2f,1.3f,14.4f,16.7f);
            slash.SetColor(dark);
            slash.SetWidth(1.4f);
            g.DrawLine(&slash,1.2f,1.3f,14.4f,16.7f);
        }
    } else if (full) {
        PointF check[] = {{5.3f,12.2f},{7,13.7f},{9.9f,10.8f}};
        g.DrawLines(&badge,check,ARRAYSIZE(check));
    } else if (charging) {
        PointF bolt[] = {{19.3f,5.6f},{14.2f,11.7f},{16.9f,11.7f},
                         {15.5f,17.1f},{19.6f,10.1f},{17.7f,10.1f}};
        Pen edge(Color(165,20,20,20),.75f);
        edge.SetLineJoin(LineJoinRound);
        g.DrawPolygon(&edge,bolt,ARRAYSIZE(bolt));
        g.FillPolygon(&fill,bolt,ARRAYSIZE(bolt));
    } else if (low) {
        badge.SetWidth(1.9f);
        g.DrawLine(&badge,17.f,6.2f,17.f,11.3f);
        g.FillEllipse(&fill,15.9f,13.1f,2.2f,2.2f);
    } else if (s.wired) {
        PointF plug[] = {{15.5f,4},{15.5f,6},{18.5f,6},{18.5f,4}};
        g.DrawLines(&badge,plug,ARRAYSIZE(plug));
        g.DrawLine(&badge,17,6,17,10);
    } else {
        badge.SetWidth(1.25f);
        constexpr float radii[] = {2.4f,5.f};
        for (float r : radii) g.DrawArc(&badge,13.6f-r,5.4f-r,2*r,2*r,-44.f,80.f);
    }
}

HICON mouseIcon(int size) {
    if (size <= 0 || size > 128) return NULL;
    Bitmap source(size*4,size*4,PixelFormat32bppPARGB);
    {
        Graphics g(&source);
        g.SetSmoothingMode(SmoothingModeAntiAlias);
        g.SetPixelOffsetMode(PixelOffsetModeHalf);
        g.ScaleTransform(size/5.f,size/5.f);
        g.TranslateTransform(0.f,1.f);
        viperGlyph(g,shell);
    }
    Bitmap icon(size,size,PixelFormat32bppPARGB);
    {
        Graphics g(&icon);
        g.SetInterpolationMode(InterpolationModeHighQualityBicubic);
        g.SetPixelOffsetMode(PixelOffsetModeHalf);
        g.DrawImage(&source,0,0,size,size);
    }
    HICON result = NULL;
    icon.GetHICON(&result);
    return result;
}
