"""Instagram Reels in the Ink Well Keeper brand style.

Each reel type takes a plain dict `spec` (written by the weekly planner, see
PLAN_FORMAT.md), renders 1080x1920 stills with the same brand helpers as the
feed templates (templates.py), then assembles them with ffmpeg: every still
gets a slow push-in, and they're joined with hard cuts (card_reel, so the edit
lands on the beat of the audio) or cross-fades (guide_reel, screen_reel).

    from reels import render_reel
    mp4, cover = render_reel("card_reel", spec, out_dir, "wk-2026-12-28-card_reel")

Audio: Instagram's licensed music can't be added through the API, so a reel
posts silent unless audio is baked in. Drop royalty-free tracks (mp3/m4a/wav)
into marketing/brand/audio/ and one is mixed in per reel (picked from the
headline, faded out at the end). Set "audio": false in a spec to skip it, or
"audio": "<file name>" to pick the track.

Safe zone: Instagram's reel UI covers roughly the bottom 380px and a strip on
the right, and the grid shows the cover cropped to the middle 4:5. All text
stays between y=300 and y=1500.
"""

import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

import templates as T
from templates import SpecError, block, header, bullets, fan, cards_from, find_card, clean, measure

W, RH = 1080, 1920
TOP = 300          # first text line (inside the 4:5 grid crop)
SAFE_BOTTOM = 1500  # nothing important below this (reel UI)
CTA_Y = 1420
FPS = 30
AUDIO_DIR = T.ROOT / "marketing/brand/audio"
FFMPEG = shutil.which("ffmpeg") or "/opt/homebrew/bin/ffmpeg"
ICON = T.ROOT / "marketing/brand/x-profile-1024.png"


# ---------------------------------------------------------------------------
# Stills
# ---------------------------------------------------------------------------

def tall_bg(spec, seed_text):
    ink = spec.get("ink") if spec.get("ink") in T.INKS else T.INKS[sum(map(ord, seed_text)) % len(T.INKS)]
    # Ribbon low, under the CTA, where the reel UI sits anyway.
    return T.background(W, RH, T.event_art.INK[ink], RH * 0.86)


def seal(c, seed):
    return T.finish(c, sum(map(ord, seed)) % 10_000)


def big_card(c, card, top, bottom, max_width=640):
    """One card, as large as fits between top and bottom, centred. Fits the visible card;
    its glow (about 45% of the card's width on every side) is allowed to spill over."""
    width = int(min(max_width, (bottom - top) / 1.4))
    if width < 260:
        raise SpecError("not enough room for the card — shorten the text")
    sprite = T.card_sprite(card, width)
    box = sprite.getchannel("A").point(lambda v: 255 if v > 200 else 0).getbbox() or (0, 0, *sprite.size)
    visible = box[3] - box[1]
    T.place_center(c, sprite, W / 2, top + (bottom - top - visible) / 2 - box[1])


def app_icon(c, top, bottom, max_width=440):
    size = int(min(max_width, bottom - top - 60))
    if size < 160:
        return
    icon = Image.open(ICON).convert("RGBA").resize((size, size), Image.LANCZOS)
    tile = T.brand["drop_shadowed"](T._rounded(icon, round(size * 0.22)), blur=24, offset=16)
    T.place_center(c, tile, W / 2, top + (bottom - top - tile.height) / 2)


def still_title(spec, seed, default_eyebrow, cards=(), screen=None):
    c = tall_bg(spec, seed)
    y = header(c, {"eyebrow": spec.get("eyebrow", default_eyebrow), **spec}, y=TOP)
    if cards:
        fan(c, list(cards)[:3], y + 50, SAFE_BOTTOM - 20, max_width=400)
    elif screen:
        path, left, right = T.screen_source(screen)
        img = Image.open(path)
        width, crop_w = 620, min(right, img.width) - left
        crop_h = min(img.height, int((RH - 160 - (y + 60)) * crop_w / width))
        T.place_center(c, T.faded_screen(path, (left, 0, left + crop_w, crop_h), width, fade=0.3), W / 2, y + 60)
    else:
        app_icon(c, y + 40, SAFE_BOTTOM)
    return seal(c, seed)


def still_end(spec, seed, card=None):
    end = spec.get("end") or {}
    c = tall_bg(spec, seed + "end")
    y = header(c, {"headline": end.get("headline", "Track yours"),
                   "accent": end.get("accent", "in Ink Well Keeper")}, y=TOP + 40)
    if card is not None:
        big_card(c, card, y + 50, CTA_Y - 50, max_width=520)
    else:
        y = block(c, y + 30, end.get("sub", "Scan · Track · Complete your sets"), T.DEMI, 44, T.SOFT, max_lines=2)
        app_icon(c, y + 20, CTA_Y - 30)
    T.cta(c, CTA_Y, clean(spec.get("cta") or T.DEFAULT_CTA))
    block(c, CTA_Y + 90, "link in bio", T.ITALIC, 40, T.GOLD, max_lines=1)
    return seal(c, seed + "end")


def still_card(spec, seed, card, n=None):
    """A card beat: optional big number, the card, its name, an optional line."""
    c = tall_bg({"ink": str(card.get("inkColor", "")).split("-")[0].lower()}, seed + card["name"])
    name, _, version = card["name"].partition(" - ")
    line = card.get("line")
    below = (measure(name, T.HEAVY, 76, max_lines=1, upper=True) + 8
             + (measure(version, T.ITALIC, 48, max_lines=1) if version else 0)
             + (measure(line, T.DEMI, 40, max_lines=2) + 18 if line else 0))
    top = TOP - 60
    if n is not None:
        d = ImageDraw.Draw(T.text_layer(c))
        f = T.font(T.HEAVY, 150)
        label = f"#{n}"
        d.text(((W - d.textlength(label, font=f)) / 2, TOP - 60), label, font=f, fill=T.GOLD)
        top = TOP + 120
    bottom = SAFE_BOTTOM - below - 20
    big_card(c, card, top, bottom, max_width=720)
    y = block(c, bottom + 16, name, T.HEAVY, 76, T.WHITE, max_lines=1, upper=True)
    if version:
        y = block(c, y, version, T.ITALIC, 48, T.GOLD, max_lines=1)
    if line:
        block(c, y + 18, line, T.DEMI, 40, T.WHITE, max_lines=2)
    return seal(c, seed + card["name"])


def still_step(seed, i, s):
    """A numbered guide step: big number, title, sub, cards, up to 3 points."""
    c = tall_bg({"ink": s.get("ink") or T.INKS[(i + len(seed)) % len(T.INKS)]}, seed + str(i))
    d = ImageDraw.Draw(T.text_layer(c))
    f = T.font(T.HEAVY, 300)
    d.text((T.MARGIN - 6, TOP - 90), str(i), font=f, fill=T.GOLD)
    tx = T.MARGIN + d.textlength(str(i), font=f) + 30
    ty = block(c, TOP, s.get("title", ""), T.HEAVY, 92, T.WHITE, max_width=W - tx - T.MARGIN, max_lines=2, align="left", x=tx, upper=True)
    if s.get("sub"):
        ty = block(c, ty + 4, s["sub"], T.ITALIC, 46, T.GOLD, max_width=W - tx - T.MARGIN, max_lines=2, align="left", x=tx)
    top = max(ty, TOP + 230) + 30
    body = s.get("body") or []
    if len(body) > 3:
        raise SpecError(f"guide_reel step {i}: at most 3 body points")
    btop = bullets(c, SAFE_BOTTOM, body, size=40)
    step_cards = cards_from(s, limit=3)
    if not step_cards:
        raise SpecError(f"guide_reel step {i}: needs 1–3 cards")
    fan(c, step_cards, top, btop - 40, max_width=420)
    return seal(c, seed + str(i))


def still_scene(seed, i, s):
    """A screen beat: title + sub on top, a real app capture below."""
    key = s.get("screen")
    if key not in T.SCREENS:
        raise SpecError(f'screen_reel: screen must be one of {", ".join(T.SCREENS)}')
    c = tall_bg({"ink": s.get("ink") or T.INKS[(i + len(seed)) % len(T.INKS)]}, seed + key)
    y = block(c, TOP, s.get("title", ""), T.HEAVY, 100, T.WHITE, max_lines=2, upper=True)
    if s.get("sub"):
        y = block(c, y + 6, s["sub"], T.ITALIC, 50, T.GOLD, max_lines=2)
    path, left, right = T.screen_source(key)
    img = Image.open(path)
    width = 720
    crop_w = min(right, img.width) - left
    region = RH - 120 - (y + 40)  # runs off under the reel UI, fading out
    crop_h = min(img.height, int(region * crop_w / width))
    top = int(max(0.0, min(float(s.get("from", 0)), 1.0)) * img.height)
    top = min(top, img.height - crop_h)
    tile = T.faded_screen(path, (left, top, left + crop_w, top + crop_h), width, fade=0.22)
    T.place_center(c, tile, W / 2, y + 40)
    return seal(c, seed + key)


def word_secs(*texts, base=1.6, per_word=0.28, lo=2.4, hi=5.0):
    words = sum(len(clean(t).split()) for t in texts if t)
    return max(lo, min(hi, base + words * per_word))


# ---------------------------------------------------------------------------
# Reel types: each returns (stills, seconds per still, cross-fade or None)
# ---------------------------------------------------------------------------

def reel_card(spec):
    """A list or countdown of 3–8 cards, one per beat, on hard cuts."""
    refs = spec.get("cards") or []
    if not 3 <= len(refs) <= 8:
        raise SpecError("card_reel: 3–8 cards")
    cards = []
    for r in refs:
        card = dict(find_card(r))
        if isinstance(r, dict) and r.get("line"):
            card["line"] = r["line"]
        cards.append(card)
    seed = spec.get("headline", "card reel")
    countdown = bool(spec.get("countdown"))
    stills, secs = [still_title(spec, seed, "Card list", cards)], [2.6]
    for i, card in enumerate(cards):
        n = len(cards) - i if countdown else None
        stills.append(still_card(spec, seed, card, n))
        secs.append(2.2 if card.get("line") else 1.4)
    if countdown:
        secs[-1] += 0.8  # the #1 lingers
    stills.append(still_end(spec, seed, cards[-1] if countdown else None))
    secs.append(2.8)
    return stills, secs, None


def reel_guide(spec):
    """A how-to: cover, then 2–5 numbered steps, cross-faded."""
    steps = spec.get("steps") or []
    if not 2 <= len(steps) <= 5:
        raise SpecError("guide_reel: 2–5 steps")
    seed = spec.get("headline", "guide")
    stills = [still_title(spec, seed, "Collector guide", cards_from(spec, limit=3))]
    secs = [2.6]
    for i, s in enumerate(steps, 1):
        stills.append(still_step(seed, i, s))
        secs.append(word_secs(s.get("title"), s.get("sub"), *(s.get("body") or [])))
    stills.append(still_end(spec, seed))
    secs.append(2.8)
    return stills, secs, 0.4


def reel_screen(spec):
    """An app tour: title, then 2–4 real screens with a caption each, cross-faded."""
    scenes = spec.get("scenes") or []
    if not 2 <= len(scenes) <= 4:
        raise SpecError("screen_reel: 2–4 scenes")
    seed = spec.get("headline", "tour")
    stills = [still_title(spec, seed, "Inside Ink Well Keeper", cards_from(spec, limit=3), screen=scenes[0].get("screen") if scenes[0].get("screen") in T.SCREENS else None)]
    secs = [2.4]
    for i, s in enumerate(scenes, 1):
        stills.append(still_scene(seed, i, s))
        secs.append(word_secs(s.get("title"), s.get("sub"), base=2.2, lo=2.8, hi=4.2))
    stills.append(still_end(spec, seed))
    secs.append(2.8)
    return stills, secs, 0.4


CLIPS = T.ROOT / "marketing/captures/clips"
CLIP_W = 760          # on-screen width of the recording
CLIP_RADIUS = 44


class Clip:
    """A beat that plays a screen recording: `still` is its background (title, sub, rim),
    the recording is overlaid at (x, y), masked by `mask` (rounded top, faded bottom)."""

    def __init__(self, still, video, start, end, speed, hold, x, y, mask, window_top):
        self.still, self.video, self.start, self.end = still, video, start, end
        self.speed, self.hold, self.x, self.y, self.mask, self.window_top = speed, hold, x, y, mask, window_top
        self.secs = (end - start) / speed + hold

    def poster(self, at=0.85):
        """The background with one frame of the recording on it, for review and QA."""
        with tempfile.TemporaryDirectory() as tmp:
            f = Path(tmp) / "f.png"
            t = self.start + (self.end - self.start) * at
            _run(["-ss", f"{t:.3f}", "-i", self.video, "-frames:v", "1", "-vf", self._screen_filter(), f])
            frame = Image.open(f).convert("RGBA")
        frame.putalpha(self.mask)
        out = self.still.copy()
        out.alpha_composite(frame, (self.x, self.y))
        return out

    def _screen_filter(self):
        return f"scale={CLIP_W}:-2,crop={CLIP_W}:{self.mask.height}:0:{self.window_top}"


def clip_mask(w, h, radius=CLIP_RADIUS, fade=0.24):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h + radius), radius=radius, fill=255)
    return Image.composite(m, Image.new("L", m.size, 0), T._fade_mask((w, h), fade))


def video_info(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                          "stream=width,height:format=duration", "-of", "json", str(path)],
                         capture_output=True, text=True, check=True).stdout
    import json
    j = json.loads(out)
    return j["streams"][0]["width"], j["streams"][0]["height"], float(j["format"]["duration"])


def clip_scene(seed, i, s):
    """A clip beat: title + sub on top, the recording below, running off under the reel UI."""
    name = str(s.get("video", ""))
    video = (CLIPS / name) if not Path(name).is_absolute() else Path(name)
    if not video.exists():
        raise SpecError(f"app_reel: no recording {name!r} in marketing/captures/clips/")
    vw, vh, dur = video_info(video)
    start = float(s.get("start", 0))
    end = min(float(s.get("end", dur)), dur)
    speed = float(s.get("speed", 1))
    if not 0 <= start < end or not 0.5 <= speed <= 4:
        raise SpecError(f"app_reel clip {i}: bad start/end/speed")
    if (end - start) / speed > 12:
        raise SpecError(f"app_reel clip {i}: plays {(end - start) / speed:.1f}s; keep each clip under 12s (raise speed or trim)")
    c = tall_bg({"ink": s.get("ink") or T.INKS[(i + len(seed)) % len(T.INKS)]}, seed + name + str(i))
    y = block(c, TOP, s.get("title", ""), T.HEAVY, 100, T.WHITE, max_lines=2, upper=True)
    if s.get("sub"):
        y = block(c, y + 6, s["sub"], T.ITALIC, 50, T.GOLD, max_lines=2)
    top = y + 44
    x = (W - CLIP_W) // 2
    scaled_h = round(CLIP_W * vh / vw)
    h = min(RH - top, scaled_h)
    window_top = int(max(0.0, min(float(s.get("from", 0)), 1.0)) * (scaled_h - h))
    mask = clip_mask(CLIP_W, h)
    # Gold rim, faded like the screen, and keep sparkles out from behind the recording.
    rim = Image.new("RGBA", (CLIP_W + 6, h + 3), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((0, 0, CLIP_W + 5, h + CLIP_RADIUS + 3), radius=CLIP_RADIUS + 3, fill=T.GOLD + (110,))
    rim.putalpha(Image.composite(rim.getchannel("A"), Image.new("L", rim.size, 0), T._fade_mask(rim.size, 0.24)))
    c.alpha_composite(rim, (x - 3, top - 3))
    ImageDraw.Draw(T.text_layer(c)).rectangle((x, top, x + CLIP_W, top + h), fill=(0, 0, 0, 9))
    still = seal(c, seed + name + str(i))
    return Clip(still, video, start, end, speed, float(s.get("hold", 0.8)), x, top, mask, window_top)


def reel_app(spec):
    """Screen recordings of the app in motion, each with a caption, cross-faded."""
    clips = spec.get("clips") or []
    if not 1 <= len(clips) <= 4:
        raise SpecError("app_reel: 1–4 clips")
    seed = spec.get("headline", "app")
    beats = [clip_scene(seed, i, s) for i, s in enumerate(clips, 1)]
    stills = [still_title(spec, seed, "Inside Ink Well Keeper", cards_from(spec, limit=3))]
    secs = [2.2]
    for b in beats:
        stills.append(b)
        secs.append(b.secs)
    stills.append(still_end(spec, seed))
    secs.append(2.8)
    return stills, secs, 0.4


REELS = {"card_reel": reel_card, "guide_reel": reel_guide, "screen_reel": reel_screen, "app_reel": reel_app}


# ---------------------------------------------------------------------------
# Video
# ---------------------------------------------------------------------------

def _run(args):
    r = subprocess.run([FFMPEG, "-y", "-loglevel", "error", *map(str, args)], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"ffmpeg failed: {r.stderr.strip()[-400:]}")


def _segment(still, secs, out):
    frames = round(secs * FPS)
    _run(["-loop", "1", "-i", still, "-t", f"{secs:.3f}", "-vf",
          f"scale=2160:3840:flags=lanczos,zoompan=z='1+0.05*on/{frames}':x='iw/2-(iw/zoom/2)'"
          f":y='ih/2-(ih/zoom/2)':d={frames}:s={W}x{RH}:fps={FPS},format=yuv420p",
          "-c:v", "libx264", "-preset", "medium", "-crf", "18", out])


def _clip_segment(clip, out):
    secs = clip.secs
    with tempfile.TemporaryDirectory() as tmp:
        bg, mask = Path(tmp) / "bg.png", Path(tmp) / "mask.png"
        clip.still.convert("RGB").save(bg)
        clip.mask.save(mask)
        _run(["-loop", "1", "-framerate", str(FPS), "-i", bg,
              "-ss", f"{clip.start:.3f}", "-to", f"{clip.end:.3f}", "-i", clip.video,
              "-loop", "1", "-framerate", str(FPS), "-i", mask,
              "-filter_complex",
              f"[1:v]setpts=(PTS-STARTPTS)/{clip.speed},fps={FPS},{clip._screen_filter()},"
              f"tpad=stop_mode=clone:stop_duration={clip.hold},format=rgba[v];"
              f"[2:v]format=gray[m];[v][m]alphamerge[s];"
              f"[0:v][s]overlay={clip.x}:{clip.y}:shortest=1,format=yuv420p[o]",
              "-map", "[o]", "-t", f"{secs:.3f}", "-r", str(FPS), "-an",
              "-c:v", "libx264", "-preset", "medium", "-crf", "18", out])


def _audio_track(seed):
    tracks = sorted(p for p in AUDIO_DIR.glob("*") if p.suffix.lower() in {".mp3", ".m4a", ".wav", ".aac"}) if AUDIO_DIR.exists() else []
    return tracks[sum(map(ord, seed)) % len(tracks)] if tracks else None


def assemble(stills, secs, xfade, out, audio=None):
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        segs = []
        for i, (img, s) in enumerate(zip(stills, secs)):
            png, seg = tmp / f"{i:02d}.png", tmp / f"{i:02d}.mp4"
            if isinstance(img, Clip):
                _clip_segment(img, seg)
            else:
                img.convert("RGB").save(png)
                _segment(png, s, seg)
            segs.append(seg)
        silent = tmp / "silent.mp4"
        if xfade:
            inputs, chain, prev, offset = [], [], "0:v", 0.0
            for seg in segs:
                inputs += ["-i", seg]
            for n in range(1, len(segs)):
                offset += secs[n - 1] - xfade
                chain.append(f"[{prev}][{n}:v]xfade=transition=fade:duration={xfade}:offset={offset:.3f}[v{n}]")
                prev = f"v{n}"
            total = sum(secs) - xfade * (len(segs) - 1)
            _run([*inputs, "-filter_complex", ";".join(chain), "-map", f"[{prev}]",
                  "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", silent])
        else:
            listing = tmp / "list.txt"
            listing.write_text("".join(f"file '{s}'\n" for s in segs))
            total = sum(secs)
            _run(["-f", "concat", "-safe", "0", "-i", listing,
                  "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", silent])
        if audio:
            fade = min(1.5, total / 4)
            _run(["-i", silent, "-i", audio, "-map", "0:v", "-map", "1:a", "-c:v", "copy",
                  "-af", f"afade=t=in:d=0.3,afade=t=out:st={total - fade:.3f}:d={fade:.3f}",
                  "-c:a", "aac", "-b:a", "192k", "-t", f"{total:.3f}", "-movflags", "+faststart", out])
        else:
            _run(["-i", silent, "-c", "copy", "-movflags", "+faststart", out])
    return total


def render_reel(kind, spec, out_dir, stem):
    """Render a reel → (mp4 path, cover png path, seconds, audio track or None)."""
    if kind not in REELS:
        raise SpecError(f"unknown reel type {kind!r}")
    stills, secs, xfade = REELS[kind](spec)
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    cover = out_dir / f"{stem}-cover.png"
    stills[0].convert("RGB").save(cover, optimize=True)
    for i, img in enumerate(stills):  # kept for review (the QA pass looks at these)
        if isinstance(img, Clip):
            img = img.poster()
        img.convert("RGB").save(out_dir / f"{stem}-frame-{i:02d}.png", optimize=True)
    audio = spec.get("audio", True)
    if isinstance(audio, str):  # a file name in marketing/brand/audio/
        audio = AUDIO_DIR / audio if (AUDIO_DIR / audio).exists() else _audio_track(spec.get("headline", kind))
    else:
        audio = _audio_track(spec.get("headline", kind)) if audio is not False else None
    mp4 = out_dir / f"{stem}.mp4"
    total = assemble(stills, secs, xfade, mp4, audio)
    return mp4, cover, total, audio
