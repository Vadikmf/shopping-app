#!/usr/bin/env python3
"""Smoke-тест «Покупок» на живом эмуляторе: реальные тапы + скриншоты.

Сценарий: пустой список -> форма добавления -> Milk 1.2 кг, 89 -> позиция
в списке с суммой -> отметить купленной -> вкладка «Куплено» -> тёмная тема.
"""
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

SHOTS = "emulator_shots"
os.makedirs(SHOTS, exist_ok=True)
FAILS = []


def sh(*args, check=True):
    return subprocess.run(args, capture_output=True, text=True, check=check)


def adb_shell(cmd):
    return sh("adb", "shell", cmd, check=False).stdout


def dump_all_text():
    out = subprocess.run(
        ["adb", "exec-out", "uiautomator", "dump"], capture_output=True
    ).stdout
    try:
        root = ET.fromstring(out)
    except ET.ParseError:
        return "", []
    texts = [n.get("text") or "" for n in root.iter("node") if n.get("text")]
    return out.decode("utf-8", "replace"), texts


def nodes():
    out = subprocess.run(
        ["adb", "exec-out", "uiautomator", "dump"], capture_output=True
    ).stdout
    try:
        root = ET.fromstring(out)
    except ET.ParseError:
        return []
    return list(root.iter("node"))


def find(*, text=None, desc=None, cls=None, checkable=None, clickable=None):
    for n in nodes():
        if text is not None and text not in (n.get("text") or ""):
            continue
        if desc is not None and desc != (n.get("content-desc") or ""):
            continue
        if cls is not None and cls not in (n.get("class") or ""):
            continue
        if checkable is not None and (n.get("checkable") == "true") != checkable:
            continue
        if clickable is not None and (n.get("clickable") == "true") != clickable:
            continue
        return n
    return None


def center(n):
    m = [int(x) for x in re.findall(r"-?\d+", n.get("bounds") or "")]
    return (m[0] + m[2]) // 2, (m[1] + m[3]) // 2


def tap(label, **query):
    n = find(**query)
    if n is None:
        FAILS.append(f"не найден элемент: {query} ({label})")
        print(f"FAIL find {query}", flush=True)
        return False
    x, y = center(n)
    adb_shell(f"input tap {x} {y}")
    time.sleep(1.2)
    print(f"tap {label} @ ({x},{y})", flush=True)
    return True


def type_text(s):
    adb_shell(f"input text {s}")
    time.sleep(0.6)


def shot(name):
    with open(os.path.join(SHOTS, f"{name}.png"), "wb") as f:
        f.write(subprocess.run(["adb", "exec-out", "screencap", "-p"], capture_output=True).stdout)
    print(f"shot {name}", flush=True)


def expect(sub, where):
    _, texts = dump_all_text()
    blob = " | ".join(texts)
    ok = sub in blob
    print(f"expect {sub!r} in {where}: {'OK' if ok else 'MISS'}", flush=True)
    if not ok:
        FAILS.append(f"нет текста {sub!r} ({where}); экран: {blob[:400]}")
    return ok


def main():
    adb_shell("am force-stop com.vadikmf.pokupki")
    adb_shell("am start -n com.vadikmf.pokupki/.MainActivity")
    time.sleep(4)
    shot("01_empty")
    expect("Покупать нечего", "пустой список")

    if not tap("кнопка добавить", desc="Добавить"):
        shot("99_fail_add_btn")
        sys.exit(1)
    time.sleep(1)
    shot("02_sheet")
    expect("Новая позиция", "форма добавления")

    name_field = find(text="Например: Молоко") or find(cls="EditText")
    if name_field is None:
        FAILS.append("не найдено поле названия")
    else:
        x, y = center(name_field)
        adb_shell(f"input tap {x} {y}")
        time.sleep(0.8)
        type_text("Milk")

    sw = find(checkable=True)
    if sw is not None:
        x, y = center(sw)
        adb_shell(f"input tap {x} {y}")
        time.sleep(1)
        print("switch вес: tap", flush=True)
    weight_field = find(text="Например: 1,2")
    if weight_field is not None:
        x, y = center(weight_field)
        adb_shell(f"input tap {x} {y}")
        time.sleep(0.8)
        type_text("1.2")
    tap("единица кг", text="кг")

    price_field = find(text="Например: 89")
    if price_field is not None:
        x, y = center(price_field)
        adb_shell(f"input tap {x} {y}")
        time.sleep(0.8)
        type_text("89")
    shot("03_filled")

    if not tap("сохранить", text="Добавить"):
        shot("99_fail_save")
        sys.exit(1)
    time.sleep(1.5)
    shot("04_row")
    expect("Milk", "список Купить")
    expect("1,2 кг", "подпись веса")
    expect("89", "цена/сумма")

    if not tap("отметить купленной", desc="toggle"):
        shot("99_fail_toggle")
        sys.exit(1)
    time.sleep(1)
    shot("05_after_toggle")
    expect("Куплено", "вкладки")
    if not tap("вкладка Куплено", text="Куплено"):
        shot("99_fail_tab")
        sys.exit(1)
    time.sleep(1)
    shot("06_bought_tab")
    expect("Milk", "вкладка Куплено")

    adb_shell("cmd uimode night yes")
    time.sleep(2)
    tap("вкладка Купить", text="Купить")
    shot("07_dark")

    print("SMOKE FAILS:", len(FAILS), flush=True)
    for f in FAILS:
        print(" -", f, flush=True)
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
