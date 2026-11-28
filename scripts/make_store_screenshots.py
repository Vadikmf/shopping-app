#!/usr/bin/env python3
"""Store-скриншоты App Store: кадры UI-теста -> маркетинговые подложки.

Использование: make_store_screenshots.py <att_dir> <out_dir>
  att_dir — вывод `xcresulttool export attachments` (содержит manifest.json)
  out_dir — сюда ложатся PNG 1320x2868 (6.9") и 1242x2688 (6.5")

Подложка повторяет палитру иконки (#1D4ED8 -> #0891B2), текст поверх кадра.
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

try:
    RESAMPLE = Image.Resampling.LANCZOS
except AttributeError:  # старое PIL
    RESAMPLE = Image.LANCZOS

TOP = (29, 78, 216)     # #1D4ED8 — как у иконки
BOT = (8, 145, 178)     # #0891B2
SUB = (235, 243, 255)

FONTS = [
    "/System/Library/Fonts/SFNS.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
    "/System/Library/Fonts/Supplemental/Arial.ttf",
]

# key кадра -> (заголовок, подзаголовок)
COPY = {
    "st-01-list": ("Весь список — в кармане",
                   "Позиции, цены и примерная сумма чека"),
    "st-02-search": ("Находи за секунду",
                     "Поиск прямо по списку покупок"),
    "st-03-add": ("Добавляй за 10 секунд",
                  "Название, количество, цена — и готово"),
    "st-04-reminder": ("Покупки не забудутся сами",
                       "Напоминание по времени или рядом с магазином"),
    "st-05-bought": ("Всё под контролем",
                     "Купленное — в отдельной вкладке"),
    "st-06-dark-list": ("Комфортно даже ночью",
                        "Тёмная тема — по-настоящему тёмная"),
    "st-07-dark-bought": ("Прогресс виден сразу",
                          "Сколько куплено и сколько осталось"),
}


def get_font(size, bold=False):
    for path in FONTS:
        try:
            f = ImageFont.truetype(path, size)
            if bold:
                try:
                    f.set_variation_by_axes([700])
                except Exception:
                    pass
            return f
        except Exception:
            continue
    return ImageFont.load_default()


def wrap(text, font, max_w, draw):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=font) <= max_w:
            cur = t
        else:
            if cur:
                lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def gradient(w, h):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(h - 1, 1)
        c = tuple(int(TOP[i] + (BOT[i] - TOP[i]) * t) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    return img, d


def rounded_with_shadow(img, radius, shadow_off, blur):
    """RGBA-скругление + мягкая тень под изображением."""
    w, h = img.size
    pad = blur * 3
    canvas = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        [pad + shadow_off // 3, pad + shadow_off,
         pad + w + shadow_off // 3, pad + h + shadow_off],
        radius=radius, fill=(0, 0, 0, 170))
    shadow = shadow.filter(ImageFilter.GaussianBlur(blur))
    canvas = Image.alpha_composite(canvas, shadow)
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, w - 1, h - 1], radius=radius, fill=255)
    rgba = img.convert("RGBA")
    rgba.putalpha(mask)
    canvas.paste(rgba, (pad, pad), rgba)
    return canvas


def compose(shot_path, headline, sub, out_path, W=1320, H=2868):
    scale = W / 1320.0
    canvas, d = gradient(W, H)
    f_big = get_font(int(92 * scale), bold=True)
    f_sub = get_font(int(46 * scale))
    max_tw = W - int(140 * scale)

    y = int(130 * scale)
    for line in wrap(headline, f_big, max_tw, d):
        d.text(((W - d.textlength(line, font=f_big)) / 2, y),
               line, font=f_big, fill=(255, 255, 255))
        y += int(112 * scale)
    y += int(14 * scale)
    for line in wrap(sub, f_sub, max_tw, d):
        d.text(((W - d.textlength(line, font=f_sub)) / 2, y),
               line, font=f_sub, fill=SUB)
        y += int(60 * scale)

    img = Image.open(shot_path).convert("RGB")
    top = y + int(46 * scale)
    max_h = H - top - int(60 * scale)
    max_w = W - int(120 * scale)
    k = min(max_w / img.width, max_h / img.height)
    nw, nh = int(img.width * k), int(img.height * k)
    img = img.resize((nw, nh), RESAMPLE)
    card = rounded_with_shadow(img, int(36 * scale), int(18 * scale),
                               int(26 * scale))
    pad = card.width - nw
    canvas.paste(card, ((W - nw) // 2 - pad // 2, top - pad // 2), card)
    canvas.save(out_path, "PNG", optimize=True)


def main():
    att_dir, out_dir = sys.argv[1], sys.argv[2]
    manifest = os.path.join(att_dir, "manifest.json")
    if not os.path.isdir(att_dir) or not os.path.isfile(manifest):
        print(f"no manifest in {att_dir}", file=sys.stderr)
        return 1
    with open(manifest, encoding="utf-8") as fh:
        entries = json.load(fh)
    if isinstance(entries, list) and entries and \
            isinstance(entries[0], dict) and "attachments" in entries[0]:
        entries = [a for e in entries for a in e.get("attachments", [])]
    elif isinstance(entries, dict):
        entries = entries.get("attachments", [])
    by_key = {}
    for e in entries:
        name = e.get("suggestedHumanReadableName") or ""
        f = os.path.join(att_dir, e.get("exportedFileName") or "")
        for key in COPY:
            if name.startswith(key + "_") or name.startswith(key + "."):
                by_key[key] = f
    os.makedirs(out_dir, exist_ok=True)
    made = 0
    for key, (head, sub) in COPY.items():
        src = by_key.get(key)
        if not src or not os.path.isfile(src):
            print(f"skip {key}: no shot", file=sys.stderr)
            continue
        compose(src, head, sub,
                os.path.join(out_dir, f"{key}_1320x2868.png"), 1320, 2868)
        compose(src, head, sub,
                os.path.join(out_dir, f"{key}_1242x2688.png"), 1242, 2688)
        made += 2
    print(f"composed {made} images")
    return 0


if __name__ == "__main__":
    sys.exit(main())
