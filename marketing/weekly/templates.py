"""Reusable Instagram post templates in the Ink Well Keeper brand style.

Every template takes a plain dict `spec` (written by the weekly planner) and
returns 1080x1350 RGBA images. Built on the 3.5 launch brand helpers: navy→plum
gradient, ink ribbon, gold sparkles, Avenir Next Condensed Heavy headlines with
gold Baskerville italic accents, real card art, real app captures.

Text never overflows: every block wraps and shrinks to fit its box, and a spec
that still can't fit raises SpecError (the post is then dropped and the week is
put on hold instead of shipping a broken image).
"""

import json
import re
import urllib.request
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "Inkwell Keeper/Data"
CARD_IMAGES = ROOT / "Inkwell Keeper/Resources/CardImages"
CAPTURES = ROOT / "screenshots/duo/captures/folded"
PRICING_API = "https://29kwvipys3.execute-api.us-east-2.amazonaws.com"

# Load the brand helpers from the 3.5 launch script without running its main().
_src_path = ROOT / "marketing/3.5/src/make_launch_images.py"
_source = _src_path.read_text().rsplit("\nmain()", 1)[0]
brand = {"__file__": str(_src_path), "__name__": "brand"}
exec(compile(_source, str(_src_path), "exec"), brand)
event_art = brand["event_art"]
font, text_layer, finish = brand["font"], brand["text_layer"], brand["finish"]
background, cta, screen, place_center = brand["background"], brand["cta"], brand["screen"], brand["place_center"]
HEAVY, DEMI, ITALIC = brand["HEAVY"], brand["DEMI"], brand["ITALIC"]
WHITE, GOLD, SOFT = brand["WHITE"], brand["GOLD"], brand["SOFT"]
INKS = ["amber", "amethyst", "emerald", "ruby", "sapphire", "steel"]

W, H = 1080, 1350
MARGIN = 90
CTA_Y = 1250
DEFAULT_CTA = "Free on iOS & Android"


class SpecError(ValueError):
    pass


# ---------------------------------------------------------------------------
# App screens the planner may use (descriptions are shown to the planner)
# ---------------------------------------------------------------------------

SCREENS = {
    "bookshelf": ("01-bookshelf.png", "Bookshelf: binders and storage boxes on shelves, with cards stored and total value"),
    "import": ("02-import.png", "Bulk import finished: 'Import Complete' with total/unique/normal/foil counts (import a CSV from the official Lorcana app or Dreamborn)"),
    "stats": ("03-stats.png", "Stats: collection overview (cards, unique, value) and a collection value chart over time"),
    "sets": ("04-sets.png", "Card Sets: completion % per set with progress bars"),
    "deck": ("06-deck.png", "Deck builder: a 60-card deck with ink colors, average cost, value and the cards you're missing"),
    "rules": ("07-rules.png", "Rules Assistant: ask a rules question and get an answer citing the comprehensive rules"),
    # Only in the fresh weekly captures:
    "collection": (None, "Collection: binder grid of cards with their values"),
}
# Fresh simulator captures from ~/Developer/insta-scheduler/weekly/capture.py (iPhone,
# 1206x2622), named <screen>.png. Preferred over the older iPhone Duo set when present.
FRESH = ROOT / "marketing/captures/latest"
# Per-screen left trim for the Duo captures (stray UI behind the import modal), and the
# Duo's side rail on the right.
SCREEN_CROP_LEFT = {"import": 100}
SCREEN_CROP_RIGHT = 1190


def screen_source(key):
    """(path, left, right) of the capture to use for a screen."""
    fresh = FRESH / f"{key}.png"
    if fresh.exists():
        w = Image.open(fresh).width
        return fresh, 0, w
    name = SCREENS[key][0]
    if not name:
        raise SpecError(f"feature: no capture of the {key} screen yet")
    return CAPTURES / name, SCREEN_CROP_LEFT.get(key, 0), SCREEN_CROP_RIGHT


# ---------------------------------------------------------------------------
# Card lookup across every set
# ---------------------------------------------------------------------------

@lru_cache(maxsize=1)
def card_index():
    """{lowercased full name: [card dicts]} over every bundled set, Normal printings first."""
    index = {}
    for f in sorted(DATA.glob("*.json")):
        if f.name in {"sets.json", "migration_map.json", "official_card_ids.json", "starter_decks.json"}:
            continue
        try:
            doc = json.loads(f.read_text())
        except Exception:
            continue
        for c in doc.get("cards", []):
            if not c.get("uniqueId"):
                continue
            suffix = "" if c.get("variant") == "Normal" else "-" + str(c.get("variant", "")).lower()
            image = CARD_IMAGES / f.stem / f"{c['uniqueId']}{suffix}.avif"
            if not image.exists():
                continue
            entry = {**c, "image": image, "set_file": f.stem}
            index.setdefault(c["name"].lower(), []).append(entry)
    for entries in index.values():
        entries.sort(key=lambda c: (c.get("variant") != "Normal",))
    return index


def find_card(ref):
    """ref: "Name - Version" or {"name": ..., "set": optional set name/code, "variant": optional}."""
    if isinstance(ref, str):
        ref = {"name": ref}
    name = str(ref.get("name", "")).strip()
    entries = card_index().get(name.lower())
    if not entries:
        # Accept a unique prefix ("Elsa - Spirit of Winter" → may be given as "Elsa - Spirit").
        matches = [k for k in card_index() if k.startswith(name.lower())]
        if len(matches) == 1:
            entries = card_index()[matches[0]]
    if not entries:
        raise SpecError(f'unknown card "{name}" — use the exact "Name - Version" from Inkwell Keeper/Data/*.json')
    if ref.get("set"):
        want = str(ref["set"]).lower()
        entries = [c for c in entries if want in (c.get("setName", "").lower(), c.get("setCode", "").lower(), c["set_file"])] or entries
    if ref.get("variant"):
        entries = [c for c in entries if c.get("variant", "").lower() == str(ref["variant"]).lower()] or entries
    return entries[0]


def ink_of(card):
    return event_art.INK.get(str(card.get("inkColor", "")).split("-")[0].lower(), event_art.INK["amethyst"])


def card_sprite(card, width, rotate=0):
    tile = event_art.card_sprite(card["image"], ink_of(card), width)
    return tile.rotate(rotate, resample=Image.BICUBIC, expand=True) if rotate else tile


def latest_price(card):
    """Latest market price (USD) from our pricing backend, or None."""
    url = f"{PRICING_API}/prices/{card['uniqueId']}/history?days=14"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "InkwellKeeper-Weekly/1.0"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            points = json.loads(resp.read()).get("points", [])
    except Exception:
        return None
    market = [p for p in points if "low" not in p["marketplace"].lower() and p.get("price_usd")]
    return market[-1]["price_usd"] if market else None


# ---------------------------------------------------------------------------
# Text that always fits
# ---------------------------------------------------------------------------

_EMOJI = re.compile("[\U0001F000-\U0001FAFF☀-➿️‍]")


def clean(text):
    """The brand fonts have no emoji; strip them from on-image text."""
    return _EMOJI.sub("", str(text or "")).strip()


def wrap(draw, text, f, max_width):
    words, lines, line = text.split(), [], ""
    for word in words:
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=f) <= max_width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    if line:
        lines.append(line)
    return lines


def fit(text, spec, size, max_width, max_lines, min_size=26):
    """Largest size ≤ `size` at which `text` wraps into ≤ max_lines lines that each fit."""
    draw = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    while size >= min_size:
        f = font(spec, size)
        lines = wrap(draw, text, f, max_width)
        if len(lines) <= max_lines and all(draw.textlength(l, font=f) <= max_width for l in lines):
            return f, lines, size
        size -= 4
    raise SpecError(f'text too long to fit: "{text[:60]}…"')


def block(canvas, y, text, spec, size, fill, max_width=W - 2 * MARGIN, max_lines=2, align="center", x=None, leading=1.08, upper=False):
    """Draw wrapped text starting at y. Returns the y below it."""
    text = clean(text)
    if not text:
        return y
    if upper:
        text = text.upper()
    f, lines, size = fit(text, spec, size, max_width, max_lines)
    d = ImageDraw.Draw(text_layer(canvas))
    line_h = round(size * leading)
    for i, line in enumerate(lines):
        lw = d.textlength(line, font=f)
        lx = (canvas.width - lw) / 2 if align == "center" else x
        d.text((lx, y + i * line_h), line, font=f, fill=fill)
    return y + len(lines) * line_h


def measure(text, spec, size, max_width=W - 2 * MARGIN, max_lines=2, leading=1.08, upper=False):
    text = clean(text)
    if not text:
        return 0
    f, lines, size = fit(text.upper() if upper else text, spec, size, max_width, max_lines)
    return len(lines) * round(size * leading)


def header(c, spec, y=64):
    """Eyebrow + headline + accent; returns the y below them."""
    if spec.get("eyebrow"):
        y = block(c, y, spec["eyebrow"], DEMI, 34, SOFT, max_lines=1, upper=True) + 14
    y = block(c, y, spec.get("headline", ""), HEAVY, 124, WHITE, max_lines=2, upper=True)
    if spec.get("accent"):
        y = block(c, y + 6, spec["accent"], ITALIC, 52, GOLD, max_lines=2) + 4
    return y


def bullets(c, bottom, points, size=38, max_lines_each=2):
    """Bullet points anchored so the block ends at `bottom`. Returns the block's top y."""
    points = [clean(p) for p in points if clean(p)]
    if not points:
        return bottom
    d = ImageDraw.Draw(text_layer(c))
    indent, max_w = 56, W - 2 * MARGIN - 56
    laid = []
    for p in points:
        f, lines, s = fit(p, DEMI, size, max_w, max_lines_each)
        laid.append((f, lines, round(s * 1.2)))
    total = sum(len(l) * lh for _, l, lh in laid) + 22 * (len(laid) - 1)
    y = top = bottom - total
    for f, lines, lh in laid:
        d.ellipse((MARGIN + 6, y + lh * .32, MARGIN + 24, y + lh * .32 + 18), fill=GOLD)
        for i, line in enumerate(lines):
            d.text((MARGIN + indent, y + i * lh), line, font=f, fill=WHITE)
        y += len(lines) * lh + 22
    return top


def fan(c, cards, top, bottom, max_width=300):
    """Cards fanned across the band between top and bottom."""
    n = len(cards)
    if not n:
        return
    band = bottom - top
    width = int(min(max_width, band / 1.39 * (0.86 if n > 1 else 0.92), (W - 160) / (n * 0.78 + 0.3)))
    if width < 120:
        raise SpecError("not enough room for the cards — shorten the text or use fewer cards")
    cy = (top + bottom) / 2
    spread = width * (0.78 if n > 1 else 0)
    order = sorted(range(n), key=lambda i: -abs(i - (n - 1) / 2))
    for i in order:
        k = i - (n - 1) / 2
        sprite = card_sprite(cards[i], width, rotate=-k * 7)
        brand["place_center"](c, sprite, W / 2 + k * spread, cy + abs(k) * 16 - sprite.height / 2)


def ink_bg(spec, seed_text, h=H):
    ink = spec.get("ink") if spec.get("ink") in INKS else INKS[sum(map(ord, seed_text)) % len(INKS)]
    # Ribbon sits at the very bottom, behind the CTA pill, so it never crosses text.
    return background(W, h, event_art.INK[ink], h * 0.985)


def done(c, spec, seed, cta_text=None):
    if cta_text is not False:
        cta(c, CTA_Y, clean(cta_text or spec.get("cta") or DEFAULT_CTA))
    return finish(c, sum(map(ord, seed)) % 10_000)


def cards_from(spec, key="cards", limit=4):
    refs = spec.get(key) or []
    if len(refs) > limit:
        raise SpecError(f"at most {limit} cards here")
    return [find_card(r) for r in refs]


# ---------------------------------------------------------------------------
# Templates
# ---------------------------------------------------------------------------

def tpl_tip(spec):
    """Collector tip: headline, optional cards, up to 4 bullet points."""
    c = ink_bg(spec, spec.get("headline", "tip"))
    y = header(c, {"eyebrow": spec.get("eyebrow", "Collector tip"), **spec})
    points = spec.get("points") or []
    if len(points) > 4:
        raise SpecError("tip: at most 4 points")
    top = bullets(c, CTA_Y - 40, points)
    fan(c, cards_from(spec, limit=3), y + 30, top - 30, max_width=380)
    return [done(c, spec, spec.get("headline", "tip"))]


def tpl_feature(spec):
    """Feature spotlight: headline + a real app screen."""
    key = spec.get("screen")
    if key not in SCREENS:
        raise SpecError(f'feature: screen must be one of {", ".join(SCREENS)}')
    c = ink_bg(spec, spec.get("headline", "feature"))
    y = header(c, {"eyebrow": spec.get("eyebrow", "Inside Ink Well Keeper"), **spec})
    points = spec.get("points") or []
    if len(points) > 2:
        raise SpecError("feature: at most 2 points")
    bottom = bullets(c, CTA_Y - 36, points, size=36, max_lines_each=1) - 20 if points else CTA_Y - 24
    shot_path, left, right = screen_source(key)
    region_h = bottom - (y + 24) - 120  # screen() adds 60px of shadow padding each side
    if region_h < 320:
        raise SpecError("feature: headline/points leave too little room for the screen")
    img = Image.open(shot_path)
    crop_w = min(right, img.width) - left
    width = 600
    crop_h = min(img.height, int(region_h * crop_w / width))
    # screen_from: where the visible window starts, as a fraction of the capture's height (0 = top).
    top = int(max(0.0, min(float(spec.get("screen_from", 0)), 1.0)) * img.height)
    top = min(top, img.height - crop_h)
    tile = faded_screen(shot_path, (left, top, left + crop_w, top + crop_h), width)
    place_center(c, tile, W / 2, y + 24 + 60)
    return [done(c, spec, spec.get("headline", "feature"))]


def faded_screen(image_path, crop, width, radius=40, fade=0.14):
    """A real capture with rounded top corners and a gold edge that fades out at the bottom,
    so the crop never ends in a half-cut row of UI."""
    shot = Image.open(image_path).convert("RGBA").crop(crop)
    height = round(width * shot.height / shot.width)
    shot = shot.resize((width, height), Image.LANCZOS)
    alpha = Image.new("L", shot.size, 0)
    ImageDraw.Draw(alpha).rounded_rectangle((0, 0, width - 1, height + radius), radius=radius, fill=255)
    start = int(height * (1 - fade))
    grad = Image.linear_gradient("L").resize((width, height - start)).point(lambda v: 255 - v)
    alpha.paste(Image.composite(grad, Image.new("L", grad.size, 0), alpha.crop((0, start, width, height))), (0, start))
    rim = Image.new("RGBA", (width + 6, height + 3), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((0, 0, width + 5, height + radius + 3), radius=radius + 3, fill=GOLD + (110,))
    rim_alpha = Image.new("L", rim.size, 0)
    rim_alpha.paste(alpha, (3, 3))
    rim_alpha = rim_alpha.resize(rim.size)
    rim.putalpha(Image.composite(rim.getchannel("A"), Image.new("L", rim.size, 0), rim_alpha.point(lambda v: 255 if v > 0 else 0)))
    rim.putalpha(Image.composite(rim.getchannel("A"), Image.new("L", rim.size, 0), _fade_mask(rim.size, fade)))
    shot.putalpha(alpha)
    tile = Image.new("RGBA", rim.size, (0, 0, 0, 0))
    tile.alpha_composite(rim)
    tile.alpha_composite(shot, (3, 3))
    return tile


def _fade_mask(size, fade):
    w, h = size
    m = Image.new("L", size, 255)
    start = int(h * (1 - fade))
    m.paste(Image.linear_gradient("L").resize((w, h - start)).point(lambda v: 255 - v), (0, start))
    return m


def tpl_card_spotlight(spec):
    """One card, big. Optional live price from our backend (never typed in by hand)."""
    card = find_card(spec.get("card") or "")
    c = ink_bg({"ink": str(card.get("inkColor", "")).split("-")[0].lower(), **spec}, card["name"])
    y = block(c, 60, spec.get("eyebrow", "Card spotlight"), DEMI, 34, SOFT, max_lines=1, upper=True) + 6
    if spec.get("headline"):
        y = block(c, y, spec["headline"], HEAVY, 96, WHITE, max_lines=1, upper=True)
    lines = spec.get("lines") or []
    if len(lines) > 3:
        raise SpecError("card_spotlight: at most 3 lines")
    name, _, version = card["name"].partition(" - ")
    below = measure(name, HEAVY, 80, max_lines=1, upper=True) + (measure(version, ITALIC, 48, max_lines=1) if version else 0)
    price = latest_price(card) if spec.get("show_price") else None
    if spec.get("show_price") and price is None:
        raise SpecError(f"no current price for {card['name']}")
    lines_h = sum(measure(l, DEMI, 38, max_lines=2) + 10 for l in lines)
    price_h = 86 if price else 0
    bottom = CTA_Y - 30 - lines_h - price_h - below - 20
    fan(c, [card], y + 20, bottom, max_width=430)
    y = block(c, bottom + 10, name, HEAVY, 80, WHITE, max_lines=1, upper=True)
    if version:
        y = block(c, y, version, ITALIC, 48, GOLD, max_lines=1)
    if price:
        d = ImageDraw.Draw(text_layer(c))
        label = f"${price:,.2f}  market price today"
        f = font(DEMI, 36)
        lw = d.textlength(label, font=f)
        d.rounded_rectangle(((W - lw) / 2 - 26, y + 14, (W + lw) / 2 + 26, y + 70), radius=28, outline=GOLD, width=3)
        d.text(((W - lw) / 2, y + 22), label, font=f, fill=GOLD)
        y += price_h
    for l in lines:
        y = block(c, y + 10, l, DEMI, 38, WHITE, max_lines=2)
    return [done(c, spec, card["name"])]


def tpl_this_or_that(spec):
    """Engagement: a question and 2–4 cards labelled A–D."""
    cards = cards_from(spec, limit=4)
    if len(cards) < 2:
        raise SpecError("this_or_that: 2–4 cards")
    c = ink_bg(spec, spec.get("headline", "pick"))
    y = header(c, {"eyebrow": spec.get("eyebrow", "Your pick"), **spec})
    n = len(cards)
    slot = (W - 2 * 60) / n
    width = int(min(300, slot * 0.86))
    sub = spec.get("sub", "Comment your pick")
    label_h = 70
    band_top, band_bottom = y + 30, CTA_Y - 40 - measure(sub, ITALIC, 46, max_lines=1) - label_h - 20
    card_h = width * 88 / 63
    if card_h > band_bottom - band_top:
        width = int((band_bottom - band_top) / 1.4)
        card_h = width * 88 / 63
    if width < 140:
        raise SpecError("this_or_that: not enough room — shorten the question")
    cy = (band_top + band_bottom) / 2
    d = ImageDraw.Draw(text_layer(c))
    f_label = font(HEAVY, 64)
    for i, card in enumerate(cards):
        cx = 60 + slot * (i + 0.5)
        sprite = card_sprite(card, width)
        place_center(c, sprite, cx, cy - sprite.height / 2)
        letter = "ABCD"[i]
        lw = d.textlength(letter, font=f_label)
        d.text((cx - lw / 2, cy + card_h / 2 + 18), letter, font=f_label, fill=GOLD)
    block(c, band_bottom + label_h + 30, sub, ITALIC, 46, GOLD, max_lines=1)
    return [done(c, spec, spec.get("headline", "pick"))]


def tpl_shipped(spec):
    """Build in public: what shipped, as a checklist."""
    items = spec.get("items") or []
    if not 1 <= len(items) <= 5:
        raise SpecError("shipped: 1–5 items")
    c = ink_bg({"ink": spec.get("ink", "sapphire"), **spec}, "shipped" + str(items))
    y = header(c, {"eyebrow": spec.get("eyebrow", "Build in public"), "headline": spec.get("headline", "Shipped this week"), **spec})
    d = ImageDraw.Draw(text_layer(c))
    laid = [fit(clean(t), DEMI, 54, W - 2 * MARGIN - 110, 2) for t in items]
    total = sum(len(lines) * round(s * 1.2) + 48 for _, lines, s in laid) - 48
    yy = max(y + 50, (y + CTA_Y) / 2 - total / 2)
    for f, lines, s in laid:
        lh = round(s * 1.2)
        d.rounded_rectangle((MARGIN, yy + 6, MARGIN + 64, yy + 70), radius=16, outline=GOLD, width=5)
        d.line((MARGIN + 15, yy + 38, MARGIN + 29, yy + 54, MARGIN + 51, yy + 20), fill=GOLD, width=7)
        for i, line in enumerate(lines):
            d.text((MARGIN + 100, yy + i * lh), line, font=f, fill=WHITE)
        yy += len(lines) * lh + 48
    if yy > CTA_Y - 20:
        raise SpecError("shipped: items too long")
    return [done(c, spec, "shipped" + str(items), spec.get("cta") or "Update Ink Well Keeper · Free on iOS")]


def tpl_carousel(spec):
    """Cover + 2–6 numbered slides (a how-to, a list, a ranking)."""
    slides = spec.get("slides") or []
    if not 2 <= len(slides) <= 6:
        raise SpecError("carousel: 2–6 slides after the cover")
    cover = spec.get("cover") or {}
    images = []
    seed = cover.get("headline", "carousel")

    c = ink_bg({"ink": cover.get("ink") or spec.get("ink"), **cover}, seed)
    y = header(c, {"eyebrow": cover.get("eyebrow", "Collector guide"), **cover})
    swipe_y = CTA_Y + 10
    fan(c, cards_from(cover, limit=3), y + 30, swipe_y - 40, max_width=300)
    block(c, swipe_y, cover.get("swipe", "swipe for the list"), DEMI, 36, SOFT, max_lines=1)
    images.append(finish(c, sum(map(ord, seed)) % 10_000))

    for i, s in enumerate(slides, 1):
        c = ink_bg({"ink": s.get("ink") or INKS[(i + len(seed)) % len(INKS)]}, seed + str(i))
        d = ImageDraw.Draw(text_layer(c))
        d.text((MARGIN - 6, 24), str(i), font=font(HEAVY, 300), fill=GOLD)
        num_w = d.textlength(str(i), font=font(HEAVY, 300))
        tx = MARGIN + num_w + 30
        ty = block(c, 110, s.get("title", ""), HEAVY, 92, WHITE, max_width=W - tx - MARGIN, max_lines=2, align="left", x=tx, upper=True)
        if s.get("sub"):
            ty = block(c, ty + 4, s["sub"], ITALIC, 46, GOLD, max_width=W - tx - MARGIN, max_lines=2, align="left", x=tx)
        top_y = max(ty, 340) + 20
        body = s.get("body") or []
        if len(body) > 4:
            raise SpecError(f"carousel slide {i}: at most 4 body points")
        last = i == len(slides)
        bottom = (CTA_Y - 40) if last else (H - 70)
        slide_cards = cards_from(s, limit=3)
        if slide_cards:
            btop = bullets(c, bottom, body, size=38)
            fan(c, slide_cards, top_y, btop - 30, max_width=360)
        else:
            # No art: the points are the slide, so set them large in the open space.
            probe = Image.new("RGBA", (W, H))
            height = top_y + (bottom - top_y) // 2
            for size in (58, 52, 46, 40):
                try:
                    probe.info.clear()
                    t = bullets(probe, H, body, size=size, max_lines_each=3)
                    block_h = H - t
                    if block_h <= bottom - top_y - 40:
                        break
                except SpecError:
                    continue
            bullets(c, height + block_h // 2, body, size=size, max_lines_each=3)
        img = done(c, spec, seed + str(i), spec.get("cta") if last else False) if last else finish(c, sum(map(ord, seed + str(i))) % 10_000)
        images.append(img)
    return images


# ---------------------------------------------------------------------------
# Bento: a grid of rounded tiles (screens, cards, stats, text) in one image
# ---------------------------------------------------------------------------

BENTO_COLS = 3
BENTO_GAP = 22
BENTO_RADIUS = 34
BENTO_FILL = (18, 15, 38, 255)
BENTO_RIM = GOLD + (95,)
BENTO_KINDS = {"screen", "cards", "stat", "text"}


def _bento_pack(tiles):
    """First-fit pack tiles (each "WxH", W ≤ 3 columns) into a 3-column grid, row by row.
    Returns ([(col, row, w, h)], rows). The grid must come out with no holes."""
    grid, placed = {}, []
    for i, t in enumerate(tiles, 1):
        size = str(t.get("size", "1x1")).lower()
        try:
            w, h = (int(v) for v in size.split("x"))
        except ValueError:
            raise SpecError(f'bento tile {i}: size must look like "2x1" (columns x rows)')
        if not (1 <= w <= BENTO_COLS and 1 <= h <= 3):
            raise SpecError(f"bento tile {i}: size {size} is out of range (1–3 columns, 1–3 rows)")
        row = 0
        while True:
            spot = next((col for col in range(BENTO_COLS - w + 1)
                         if all((col + dx, row + dy) not in grid for dx in range(w) for dy in range(h))), None)
            if spot is not None:
                break
            row += 1
        for dx in range(w):
            for dy in range(h):
                grid[(spot + dx, row + dy)] = i
        placed.append((spot, row, w, h))
    rows = max(r + h for _, r, _, h in placed)
    holes = [(col, r) for r in range(rows) for col in range(BENTO_COLS) if (col, r) not in grid]
    if holes:
        raise SpecError(f"bento: the tiles leave {len(holes)} empty cell(s) in a {BENTO_COLS}-column grid; "
                        "adjust sizes so each row adds up to 3 columns")
    if not 2 <= rows <= 4:
        raise SpecError(f"bento: tiles fill {rows} rows; use 2–4")
    return placed, rows


def _tile_text(c, box, y, text, spec, size, fill, max_lines=2, pad=26):
    """Text centred in a tile's width, starting at y. Returns the y below it."""
    text = clean(text)
    if not text:
        return y
    x0, _, x1, _ = box
    f, lines, size = fit(text, spec, size, x1 - x0 - 2 * pad, max_lines, min_size=22)
    d = ImageDraw.Draw(text_layer(c))
    lh = round(size * 1.1)
    for i, line in enumerate(lines):
        lw = d.textlength(line, font=f)
        d.text(((x0 + x1 - lw) / 2, y + i * lh), line, font=f, fill=fill)
    return y + len(lines) * lh


def _text_height(text, spec, size, width, max_lines=2, pad=26):
    text = clean(text)
    if not text:
        return 0
    _, lines, size = fit(text, spec, size, width - 2 * pad, max_lines, min_size=22)
    return len(lines) * round(size * 1.1)


def _bento_screen(c, box, t, i):
    key = t.get("screen")
    if key not in SCREENS:
        raise SpecError(f'bento tile {i}: screen must be one of {", ".join(SCREENS)}')
    path, left, right = screen_source(key)
    img = Image.open(path).convert("RGBA")
    x0, y0, x1, y1 = (round(v) for v in box)
    tw, th = x1 - x0, y1 - y0
    # zoom: fraction of the capture's width to show (1 = full width). from: where the window starts (0 = top).
    zoom = max(0.35, min(float(t.get("zoom", 1)), 1.0))
    full_w = min(right, img.width) - left
    crop_w = round(full_w * zoom)
    crop_h = round(crop_w * th / tw)
    if crop_h > img.height:
        crop_h = img.height
        crop_w = round(crop_h * tw / th)
    cx = left + round((full_w - crop_w) * max(0.0, min(float(t.get("x", 0.5)), 1.0)))
    top = min(round(max(0.0, min(float(t.get("from", 0)), 1.0)) * img.height), img.height - crop_h)
    shot = img.crop((cx, top, cx + crop_w, top + crop_h)).resize((tw, th), Image.LANCZOS)
    label = clean(t.get("label", ""))
    if label:
        # Darken the bottom of the shot so the label reads over any UI.
        lab_h = _text_height(label, DEMI, 34, tw, 1) + 44
        fade = 70
        mask_ = Image.new("L", (tw, th), 0)
        mask_.paste(Image.linear_gradient("L").resize((tw, fade)), (0, th - lab_h - fade))
        mask_.paste(255, (0, th - lab_h, tw, th))
        shot.paste(Image.new("RGBA", (tw, th), (12, 10, 28, 255)), (0, 0), mask_)
    mask = Image.new("L", (tw, th), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, tw - 1, th - 1), radius=BENTO_RADIUS, fill=255)
    shot.putalpha(mask)
    c.alpha_composite(shot, (x0, y0))
    if label:
        _tile_text(c, box, y1 - lab_h + 14, label, DEMI, 34, WHITE, max_lines=1)


def _bento_cards(c, box, t, i):
    cards = cards_from(t, limit=3)
    if not cards:
        raise SpecError(f"bento tile {i}: a cards tile needs 1–3 cards")
    x0, y0, x1, y1 = box
    label = t.get("label", "")
    lab_h = _text_height(label, DEMI, 32, x1 - x0, 2) + 18 if clean(label) else 0
    band_top, band_bottom = y0 + 22, y1 - 22 - lab_h
    n = len(cards)
    width = int(min((band_bottom - band_top) / 1.42, (x1 - x0 - 40) / (n * 0.62 + 0.45)))
    if width < 90:
        raise SpecError(f"bento tile {i}: too small for {n} card(s); make it bigger or use fewer cards")
    cx, cy = (x0 + x1) / 2, (band_top + band_bottom) / 2
    spread = width * 0.62 if n > 1 else 0
    for k in sorted(range(n), key=lambda k: -abs(k - (n - 1) / 2)):
        off = k - (n - 1) / 2
        # Small cards: render big and scale down, so the ink halo isn't clipped into a square.
        big = max(width, 320)
        sprite = card_sprite(cards[k], big, rotate=-off * 8)
        if big != width:
            sprite = sprite.resize((round(sprite.width * width / big), round(sprite.height * width / big)), Image.LANCZOS)
        place_center(c, sprite, cx + off * spread, cy + abs(off) * 10 - sprite.height / 2)
    if lab_h:
        _tile_text(c, box, y1 - lab_h - 8, label, DEMI, 32, WHITE, max_lines=2)


def _bento_stat(c, box, t, i):
    big, label = clean(t.get("big", "")), clean(t.get("label", ""))
    if not big:
        raise SpecError(f"bento tile {i}: a stat tile needs `big`")
    x0, y0, x1, y1 = box
    tw = x1 - x0
    big_size = 112 if tw > 400 else 92
    bh = _text_height(big, HEAVY, big_size, tw, 1)
    lh = _text_height(label, DEMI, 32, tw, 2)
    total = bh + (14 + lh if lh else 0)
    if total > y1 - y0 - 30:
        raise SpecError(f"bento tile {i}: stat text doesn't fit the tile")
    y = (y0 + y1 - total) / 2
    y = _tile_text(c, box, y, big.upper(), HEAVY, big_size, GOLD, max_lines=1)
    if lh:
        _tile_text(c, box, y + 14, label, DEMI, 32, WHITE, max_lines=2)


def _bento_text(c, box, t, i):
    title, sub = clean(t.get("title", "")), clean(t.get("sub", ""))
    if not title:
        raise SpecError(f"bento tile {i}: a text tile needs `title`")
    x0, y0, x1, y1 = box
    tw = x1 - x0
    # Shrink the pair together until it fits the tile's height (short rows in a 4-row grid).
    for t_size, s_size in ((64, 40), (56, 36), (48, 32), (42, 30)):
        th_ = _text_height(title.upper(), HEAVY, t_size, tw, 2)
        sh = _text_height(sub, ITALIC, s_size, tw, 2)
        total = th_ + (10 + sh if sh else 0)
        if total <= y1 - y0 - 30:
            break
    else:
        raise SpecError(f"bento tile {i}: text doesn't fit the tile")
    y = (y0 + y1 - total) / 2
    y = _tile_text(c, box, y, title.upper(), HEAVY, t_size, WHITE, max_lines=2)
    if sh:
        _tile_text(c, box, y + 10, sub, ITALIC, s_size, GOLD, max_lines=2)


_BENTO_DRAW = {"screen": _bento_screen, "cards": _bento_cards, "stat": _bento_stat, "text": _bento_text}


def tpl_bento(spec):
    """Bento grid: a short header over 3–7 rounded tiles packed into a 3-column grid."""
    tiles = spec.get("tiles") or []
    if not 3 <= len(tiles) <= 7:
        raise SpecError("bento: 3–7 tiles")
    for i, t in enumerate(tiles, 1):
        if t.get("kind") not in BENTO_KINDS:
            raise SpecError(f'bento tile {i}: kind must be one of {", ".join(sorted(BENTO_KINDS))}')
    placed, rows = _bento_pack(tiles)
    seed = spec.get("headline", "bento")
    c = ink_bg(spec, seed)
    y = 56
    if spec.get("eyebrow"):
        y = block(c, y, spec["eyebrow"], DEMI, 32, SOFT, max_lines=1, upper=True) + 10
    y = block(c, y, spec.get("headline", ""), HEAVY, 96, WHITE, max_lines=1, upper=True)
    if spec.get("accent"):
        y = block(c, y + 2, spec["accent"], ITALIC, 46, GOLD, max_lines=1)
    left, right = 54, W - 54
    top, bottom = y + 30, CTA_Y - 34
    cell_w = (right - left - BENTO_GAP * (BENTO_COLS - 1)) / BENTO_COLS
    cell_h = (bottom - top - BENTO_GAP * (rows - 1)) / rows
    if cell_h < 150:
        raise SpecError("bento: too little height per row; use fewer rows or a shorter header")
    boxes = []
    for col, row, w, h in placed:
        box = (left + col * (cell_w + BENTO_GAP), top + row * (cell_h + BENTO_GAP),
               left + col * (cell_w + BENTO_GAP) + w * cell_w + (w - 1) * BENTO_GAP,
               top + row * (cell_h + BENTO_GAP) + h * cell_h + (h - 1) * BENTO_GAP)
        boxes.append(box)
        # Tile panels go on the canvas itself so finish() keeps sparkles off them.
        panel = Image.new("RGBA", c.size, (0, 0, 0, 0))
        ImageDraw.Draw(panel).rounded_rectangle(box, radius=BENTO_RADIUS, fill=BENTO_FILL)
        c.alpha_composite(panel)
        # The panel is close to the background colour, so mark it in the bare copy too:
        # finish() only keeps sparkles off pixels that differ from "bare".
        if "bare" in c.info:
            ImageDraw.Draw(c.info["bare"]).rounded_rectangle(box, radius=BENTO_RADIUS, fill=(255, 255, 255, 255))
    for i, (t, box) in enumerate(zip(tiles, boxes), 1):
        _BENTO_DRAW[t["kind"]](c, box, t, i)
    rim = Image.new("RGBA", c.size, (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim)
    for box in boxes:
        rd.rounded_rectangle(box, radius=BENTO_RADIUS, outline=BENTO_RIM, width=3)
    c.alpha_composite(rim)
    return [done(c, spec, seed)]


TEMPLATES = {
    "bento": tpl_bento,
    "tip": tpl_tip,
    "feature": tpl_feature,
    "card_spotlight": tpl_card_spotlight,
    "this_or_that": tpl_this_or_that,
    "shipped": tpl_shipped,
    "carousel": tpl_carousel,
}


def story_frame(feed_image, ink="amethyst", label=None, cta_text="New post · tap to see it"):
    """A 1080x1920 story that frames a 4:5 feed image on the brand background."""
    c = background(W, 1920, event_art.INK.get(ink, event_art.INK["amethyst"]), 1920 * 0.97)
    img = feed_image.convert("RGBA").resize((900, 1125), Image.LANCZOS)
    tile = brand["drop_shadowed"](_rounded(img, 36), blur=26, offset=20)
    pad = (tile.width - img.width) / 2
    c.alpha_composite(tile, (round((W - tile.width) / 2), round(330 - pad)))
    if label:
        block(c, 170, label, HEAVY, 84, WHITE, max_lines=1, upper=True)
    cta(c, 1600, cta_text)
    return finish(c, 7)


def _rounded(img, r):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=r, fill=255)
    out = img.copy()
    out.putalpha(mask)
    return out
