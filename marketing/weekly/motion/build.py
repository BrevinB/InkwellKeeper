#!/usr/bin/env python3
"""Build motion reels from marketing/weekly/motion/specs/*.json.

    ~/Developer/venv/bin/python3 marketing/weekly/motion/build.py <name> [<name>...] [--stills]

A spec: {"page": "guess|foil|chat|hilo", "audio": "<track>" or null, "art": {"<id>": "Name - Version"
or {"name", "variant", "set"}}, "spec": {...what the page reads as window.SPEC...}}.
Card art is exported from the app's data. hilo prices are fetched live, never typed.
Writes reel-<name>.mp4 and reel-<name>-cover.png to marketing/drafts/images/motion-samples/.
--stills writes review frames to a temp folder instead. Three reels render at a time.
"""
import datetime as dt, json, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import templates as T
from PIL import Image

OUT = T.ROOT / "marketing/drafts/images/motion-samples"
ASSETS = OUT / "assets"
COVER_AT = {"guess": 1.2, "foil": 1.7, "chat": 4.2, "hilo": 1.0}
STILLS = {"guess": "1,3.6,5.2,7.6,9.2,11.6,14", "foil": "0.2,1.6,4,6.4,8.8,10,12", "chat": "1.5,4.2,5.6,7.6,9.3,12,14.5", "hilo": "0.5,2.9,3.55,6.6,8,10.4,13"}


def build(name, stills):
    s = json.loads((HERE / "specs" / f"{name}.json").read_text())
    page, spec = s["page"], s["spec"]
    for key, ref in s.get("art", {}).items():
        card = T.find_card(ref)
        want = ref.get("variant") if isinstance(ref, dict) else None
        if want and card.get("variant") != want:
            raise SystemExit(f"{name}: {ref['name']} has no {want} printing")
        Image.open(card["image"]).convert("RGBA").save(ASSETS / f"{key}.png")
        if page == "hilo":
            price = T.latest_price(card)
            if not price:
                raise SystemExit(f"{name}: no price for {ref}")
            spec.setdefault("cards", []).append({"id": key, "name": card["name"].split(" - ")[0], "price": price, "ink": card["inkColor"].split("-")[0].lower()})
    if page == "hilo":
        today = dt.date.today()
        spec["source"] = f"market price, {today:%b} {today.day}, {today.year}"
    with tempfile.TemporaryDirectory() as tmp:
        f = Path(tmp) / "spec.json"
        f.write_text(json.dumps(spec))
        mp4 = OUT / f"reel-{name}.mp4"
        cmd = ["node", HERE / "render.mjs", HERE / f"{page}.html", ASSETS, mp4, "--spec", f, "--workers", "2"]
        if stills:
            d = Path(tempfile.gettempdir()) / "iwk-stills" / name
            cmd += ["--stills", STILLS[page], d]
        elif s.get("audio"):
            cmd += ["--audio", T.ROOT / "marketing/brand/audio" / s["audio"]]
        subprocess.run([str(c) for c in cmd], check=True, timeout=400)
        if stills:
            return f"{d}  {[(c['name'], c['price']) for c in spec['cards']] if page == 'hilo' else ''}"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", str(COVER_AT[page]), "-i", mp4, "-frames:v", "1", OUT / f"reel-{name}-cover.png"], check=True)
    return str(mp4)


if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    ASSETS.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(3) as ex:
        for line in ex.map(lambda n: build(n, "--stills" in sys.argv), names):
            print(line, flush=True)
