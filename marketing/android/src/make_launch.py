#!/usr/bin/env python3
"""Android launch ("out now on Google Play") images.

    /opt/homebrew/bin/python3.14 marketing/android/src/make_launch.py [name ...]

Writes to marketing/drafts/images/android-launch/ (gitignored):
  ig-1-out-now.png       1080×1350  launch announcement (carousel slide 1)
  ig-2-everything.png    1080×1350  three screens, what's in it (carousel slide 2)
  ig-3-move-over.png     1080×1350  bring your collection over (carousel slide 3)
  ig-4-thanks.png        1080×1350  thank-you to the beta testers
  story-out-now.png      1080×1920  story / TikTok cover
  x-out-now.png          1600×900   X / Reddit / Discord

Same brand helpers and Android captures as make_coming_soon.py.
"""

import importlib.util
import sys
from pathlib import Path

from PIL import Image

_spec = importlib.util.spec_from_file_location("coming_soon", Path(__file__).with_name("make_coming_soon.py"))
CS = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(CS)
L, INK, cap, FULL, TOP = CS.L, CS.INK, CS.cap, CS.FULL, CS.TOP

OUT = CS.ROOT / "marketing/drafts/images/android-launch"


def ig_out_now():
    c = L.background(1080, 1350, INK["emerald"], 700)
    y = L.text_center(c, 64, "OUT NOW ON", L.HEAVY, 132, L.WHITE, max_width=960)
    L.text_center(c, y - 4, "Android", L.ITALIC, 160, L.GOLD)
    tile, _ = L.screen(cap("01-collection"), (0, 150, 1080, 1500), 520)
    L.place_center(c, tile, 540, 400)
    L.cta(c, 1236, "Free on Google Play · link in bio")
    return L.finish(c, 51)


def ig_everything():
    c = L.background(1080, 1350, INK["sapphire"], 760)
    y = L.text_center(c, 60, "EVERYTHING YOU", L.HEAVY, 104, L.WHITE, max_width=980)
    L.text_center(c, y - 4, "asked for", L.ITALIC, 84, L.GOLD)
    left, _ = L.screen(cap("04-stats"), TOP, 360, radius=32)
    right, _ = L.screen(cap("05-set"), TOP, 360, radius=32)
    mid, _ = L.screen(cap("02-card"), TOP, 420, radius=36)
    c.alpha_composite(left.rotate(6, resample=Image.BICUBIC, expand=True), (-10, 400))
    c.alpha_composite(right.rotate(-6, resample=Image.BICUBIC, expand=True), (590, 400))
    L.place_center(c, mid, 540, 320)
    L.text_center(c, 1150, "Scan · Track · Price history · Decks · Binders", L.DEMI, 38, L.SOFT, max_width=980)
    L.cta(c, 1225, "Free on iOS & Android")
    return L.finish(c, 52)


def ig_move_over():
    c = L.background(1080, 1350, INK["amber"], 980)
    y = L.text_center(c, 120, "DON'T START", L.HEAVY, 140, L.WHITE, max_width=980)
    L.text_center(c, y - 4, "over", L.ITALIC, 150, L.GOLD)
    y = 560
    for line in ("Import your collection from", "the official Disney Lorcana app,", "Dreamborn, Collectr, or an", "Ink Well Keeper iPhone backup."):
        y = L.text_center(c, y, line, L.DEMI, 50, L.WHITE, max_width=980) + 14
    L.cta(c, 1180, "Free on Google Play · link in bio")
    return L.finish(c, 53)


def ig_thanks():
    c = L.background(1080, 1350, INK["amethyst"], 1080)
    L.text_center(c, 150, "TO EVERY", L.HEAVY, 120, L.WHITE)
    y = L.text_center(c, 270, "BETA TESTER", L.HEAVY, 150, L.WHITE, max_width=980)
    y = L.text_center(c, y + 10, "thank you", L.ITALIC, 190, L.GOLD)
    y = L.text_center(c, y + 60, "You got Ink Well Keeper onto Google Play.", L.DEMI, 42, L.SOFT, max_width=980)
    L.cta(c, 1180, "Now live for everyone")
    return L.finish(c, 54)


def story_out_now():
    c = L.background(1080, 1920, INK["emerald"], 1100)
    y = L.text_center(c, 150, "OUT NOW", L.HEAVY, 190, L.WHITE)
    L.text_center(c, y - 10, "on Android", L.ITALIC, 120, L.GOLD)
    tile, _ = L.screen(cap("01-collection"), FULL, 640)
    L.place_center(c, tile, 540, 560)
    return L.finish(c, 55)


def x_out_now():
    c = L.background(1600, 900, INK["emerald"], 520)
    block = Image.new("RGBA", (860, 900), (0, 0, 0, 0))
    y = L.text_center(block, 170, "INK WELL KEEPER", L.HEAVY, 54, L.SOFT, tracking=4)
    y = L.text_center(block, y + 8, "IS OUT NOW ON", L.HEAVY, 96, L.WHITE, max_width=800)
    y = L.text_center(block, y - 6, "Android", L.ITALIC, 140, L.GOLD)
    L.cta(block, y + 40, "Free on Google Play")
    L.text_layer(c).alpha_composite(L.text_layer(block), (60, 0))
    tile, _ = L.screen(cap("01-collection"), (0, 150, 1080, 1850), 520, radius=36)
    c.alpha_composite(tile.rotate(-4, resample=Image.BICUBIC, expand=True), (910, 40))
    return L.finish(c, 56, count=140, stars=22)


RENDERS = {
    "ig-1-out-now": ig_out_now,
    "ig-2-everything": ig_everything,
    "ig-3-move-over": ig_move_over,
    "ig-4-thanks": ig_thanks,
    "story-out-now": story_out_now,
    "x-out-now": x_out_now,
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or RENDERS:
        RENDERS[name]().convert("RGB").save(OUT / f"{name}.png")
        print("wrote", OUT / f"{name}.png")
