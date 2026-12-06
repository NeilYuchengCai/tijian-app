#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate a premium AppIcon: privacy shield + medical cross, deep gradient."""
from PIL import Image, ImageDraw, ImageFilter

S = 2048   # supersample canvas
OUT = 1024

cx = cy = S // 2
W = S * 0.30  # shield half-width

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

# --- Background: vertical deep gradient (one row per line, cheap) ---
img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)
c1, c2 = (10, 14, 28), (26, 40, 74)
for y in range(S):
    d.line([(0, y), (S, y)], fill=lerp(c1, c2, y / (S - 1)))

# subtle radial highlight top-left
glow = Image.new("L", (S, S), 0)
gd = ImageDraw.Draw(glow)
gd.ellipse([-int(S*0.3), -int(S*0.4), int(S*0.9), int(S*0.7)], fill=70)
glow = glow.filter(ImageFilter.GaussianBlur(int(S*0.12)))
img = Image.composite(Image.new("RGB", (S, S), (60, 110, 220)), img, glow).convert("RGBA")

def shield_points(scale=1.0, top=0.235, bottom=0.80):
    pts = []
    w = W * scale
    xL, xR = cx - w, cx + w
    yT, yB = S * top, S * bottom
    pts += [(xL, yT), (xR, yT)]
    yS = yT + (yB - yT) * 0.42
    pts.append((xR, yS))
    p0, p1, p2 = (xR, yS), (xR * 0.96, yB * 0.88), (cx, yB)
    for i in range(1, 25):
        t = i / 24
        pts.append(((1-t)**2*p0[0] + 2*(1-t)*t*p1[0] + t*t*p2[0],
                    (1-t)**2*p0[1] + 2*(1-t)*t*p1[1] + t*t*p2[1]))
    p0, p1, p2 = (cx, yB), (xL * 0.96 + cx * 0.04, yB * 0.88), (xL, yS)
    for i in range(1, 25):
        t = i / 24
        pts.append(((1-t)**2*p0[0] + 2*(1-t)*t*p1[0] + t*t*p2[0],
                    (1-t)**2*p0[1] + 2*(1-t)*t*p1[1] + t*t*p2[1]))
    pts.append((xL, yT))
    return pts

shield = shield_points()

# shield glow
g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
gd = ImageDraw.Draw(g)
gd.polygon(shield, fill=(79, 140, 255, 45), outline=(79, 140, 255, 220), width=int(S*0.018))
g = g.filter(ImageFilter.GaussianBlur(int(S*0.02)))
img = Image.alpha_composite(img, g)

d = ImageDraw.Draw(img)
d.polygon(shield, fill=(28, 46, 84, 255))
d.line(shield + [shield[0]], fill=(120, 168, 255, 255), width=int(S*0.011), joint="curve")

# medical cross
arm, thick, top = S*0.085, S*0.052, S*0.335
d.rounded_rectangle([cx-thick, top, cx+thick, top+arm*2.6], radius=int(thick*0.45), fill=(238, 246, 255, 255))
d.rounded_rectangle([cx-arm*1.3, top+arm*0.82, cx+arm*1.3, top+arm*0.82+thick*2], radius=int(thick*0.45), fill=(238, 246, 255, 255))

# cross glow
cg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
cd = ImageDraw.Draw(cg)
cd.rounded_rectangle([cx-thick, top, cx+thick, top+arm*2.6], radius=int(thick*0.45), fill=(120, 190, 255, 120))
cd.rounded_rectangle([cx-arm*1.3, top+arm*0.82, cx+arm*1.3, top+arm*0.82+thick*2], radius=int(thick*0.45), fill=(120, 190, 255, 120))
img = Image.alpha_composite(img, cg.filter(ImageFilter.GaussianBlur(int(S*0.02))))

# privacy lock
d = ImageDraw.Draw(img)
ly, lr = S*0.610, S*0.038
d.rounded_rectangle([cx-lr*1.25, ly, cx+lr*1.25, ly+lr*1.9], radius=int(lr*0.35), fill=(150, 200, 255, 230))
d.arc([cx-lr*0.75, ly-lr*0.95, cx+lr*0.75, ly+lr*0.35], 180, 360, fill=(150, 200, 255, 230), width=int(S*0.012))

img.convert("RGB").resize((OUT, OUT), Image.LANCZOS).save(
    "TijianApp/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", optimize=True
)
print("icon written:", OUT)
