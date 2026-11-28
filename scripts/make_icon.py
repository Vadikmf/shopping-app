#!/usr/bin/env python3
"""Генерация иконки приложения 1024x1024 (PNG, без альфа-канала).

Примитивы PIL, 4x супер-сэмплинг: сине-голубой диагональный градиент,
белая карточка-список (строка с галочкой, строка без), в углу карточки —
круглый бейдж с сумкой-пакетом (покупочный якорь).
"""
from PIL import Image, ImageDraw
import os

S = 4            # супер-сэмплинг
OUT = os.path.join(os.path.dirname(__file__), "..",
                   "ios", "ShoppingApp", "Assets.xcassets",
                   "AppIcon.appiconset", "AppIcon.png")
W = 1024 * S

WHITE = (255, 255, 255)
GREEN = (22, 163, 74)     # #16A34A
GRAY = (156, 163, 175)    # #9CA3AF
LIGHT = (209, 213, 221)   # #D1D5DB


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def rounded_check(d, cx, cy, r):
    """Зелёный круг с жирной симметричной белой галочкой."""
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=GREEN)
    w = int(r * 0.34)
    p1 = (cx - int(r * 0.50), cy + int(r * 0.02))
    p2 = (cx - int(r * 0.14), cy + int(r * 0.36))
    p3 = (cx + int(r * 0.54), cy - int(r * 0.36))
    d.line([p1, p2], fill=WHITE, width=w)
    d.line([p2, p3], fill=WHITE, width=w)
    for p in (p1, p2, p3):
        d.ellipse([p[0] - w // 2, p[1] - w // 2, p[0] + w // 2, p[1] + w // 2],
                  fill=WHITE)


def empty_circle(d, cx, cy, r):
    w = int(r * 0.22)
    d.ellipse([cx - r + w // 2, cy - r + w // 2, cx + r - w // 2, cy + r - w // 2],
              outline=GRAY, width=w)


def bag_badge(d, cx, cy, r):
    """Зелёный круг-бейдж с белым пакетом: корпус + дужка-дуга."""
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=GREEN)
    bw, bh = int(r * 1.10), int(r * 0.92)          # корпус пакета
    top = cy - int(r * 0.14)
    d.rounded_rectangle([cx - bw // 2, top, cx + bw // 2, top + bh],
                        radius=int(bw * 0.12), outline=WHITE,
                        width=max(4 * S, bw // 9))
    # дужка: дуга сверху; её низ прячется за верхней кромкой корпуса
    hw = int(bw * 0.30)
    d.arc([cx - hw, top - int(hw * 1.05), cx + hw, top + int(hw * 0.95)],
          start=180, end=360, fill=WHITE, width=max(4 * S, bw // 10))


def main():
    top = (29, 78, 216)     # #1D4ED8
    bot = (8, 145, 178)     # #0891B2

    img = Image.new("RGB", (W, W))
    dr = ImageDraw.Draw(img)
    for y in range(W):
        dr.line([(0, y), (W, y)], fill=lerp(top, bot, y / W))
    # светлая дымка вверху слева
    glow = Image.new("L", (W, W), 0)
    ImageDraw.Draw(glow).ellipse(
        [-W * 0.35, -W * 0.35, W * 0.75, W * 0.75], fill=40)
    img = Image.composite(
        Image.new("RGB", (W, W), lerp(top, WHITE, 0.55)), img, glow)
    dr = ImageDraw.Draw(img)

    # карточка-список
    cw, ch = int(W * 0.58), int(W * 0.62)
    x0, y0 = (W - cw) // 2, int(W * 0.16)
    x1, y1 = x0 + cw, y0 + ch
    rad = int(cw * 0.15)
    dr.rounded_rectangle([x0, y0, x1, y1], radius=rad, fill=WHITE)

    # две строки: (галочка, две полосы) и (пустой круг, две полосы)
    pad = int(cw * 0.12)
    r = int(cw * 0.085)
    line_h = int(cw * 0.062)
    gap = int(line_h * 0.75)
    lx = x0 + pad + 2 * r + int(cw * 0.07)
    widths = [int(cw * 0.52), int(cw * 0.58)]
    rows = [(y0 + int(ch * 0.30), True, widths[0]),
            (y0 + int(ch * 0.66), False, widths[1])]
    for ry, checked, wrow in rows:
        if checked:
            rounded_check(dr, x0 + pad + r, ry, r)
        else:
            empty_circle(dr, x0 + pad + r, ry, r)
        dzh = 2 * line_h + gap
        dr.rounded_rectangle([lx, ry - dzh // 2, lx + wrow,
                              ry - dzh // 2 + line_h],
                             radius=line_h // 2, fill=GRAY)
        dr.rounded_rectangle([lx, ry - dzh // 2 + line_h + gap,
                              lx + int(wrow * 0.55), ry + dzh // 2],
                             radius=line_h // 2, fill=LIGHT)

    # бейдж-пакет на нижнем правом углу карточки
    bag_badge(dr, x1 - int(cw * 0.06), y1 - int(ch * 0.04), int(cw * 0.20))

    try:
        resample = Image.Resampling.LANCZOS
    except AttributeError:
        resample = Image.LANCZOS
    img = img.resize((1024, 1024), resample)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, "PNG", optimize=True)
    print("wrote", OUT, img.size, img.mode)


if __name__ == "__main__":
    main()
