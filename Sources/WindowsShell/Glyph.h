#pragma once
#include "Shell.h"
#include <objidl.h>
#include <gdiplus.h>

void viperOutline(Gdiplus::GraphicsPath &body);
void viperGlyph(Gdiplus::Graphics &g, const Shell &state);
