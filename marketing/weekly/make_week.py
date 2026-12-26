#!/usr/bin/env python3
"""Render a week of Instagram posts from a plan and write the insta-scheduler queue.

    ~/Developer/venv/bin/python3 marketing/weekly/make_week.py marketing/weekly/plans/2026-11-16.json
    make_week.py --open-days 2026-12-21     # print the slots the planner still has to fill
    make_week.py plan.json --queue-name 2026-12-21-more.yaml   # top up a week already queued

Reads the plan (written by the weekly planner; format in PLAN_FORMAT.md),
renders every post with templates.py into marketing/drafts/images/<week>/wk-*.png,
and writes marketing/queue/<week>.yaml.

Rules enforced here, not just requested of the planner:
  - PER_DAY feed posts on every day, Monday → Sunday, counting feed posts already in
    other queue files (e.g. marketing/queue/app-reels.yaml), at least 3 hours apart,
    with a reel every day (counting the other files too)
  - variety: at least 4 different post types; no type more than max(2, posts/5) times;
    at most two market posts; at most two reels a day
  - captions within Instagram limits and ending with the CTA line
A post whose image can't be rendered (unknown card, text that won't fit) is
dropped; if that leaves a day empty or breaks the variety rules, the queue file
gets a top-level `hold:` so nothing posts until a human looks.
"""

import argparse
import datetime as dt
import json
import math
import subprocess
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import templates as T  # noqa: E402
import reels as R  # noqa: E402

ROOT = T.ROOT
MARKET_TYPES = {"market_reel", "market_chart"}
REEL_TYPES = set(R.REELS) | {"market_reel"}
ALL_TYPES = set(T.TEMPLATES) | set(R.REELS) | MARKET_TYPES
PER_DAY = 3                    # feed posts a day; Story reshares come on top
SLOTS = ("12:00", "16:00", "19:00")
REELS_PER_DAY = 1              # at least this many reels a day (other queue files count)
INSTA = Path.home() / "Developer/insta-scheduler/bin/insta"


def taken_slots(week, except_name):
    """{"YYYY-MM-DD": [(time, type), ...]} for feed posts in the other queue files."""
    out = subprocess.run([str(INSTA), "days", "inkwellkeeper", "--from", str(week),
                          "--to", str(week + dt.timedelta(6)), "--except", except_name],
                         capture_output=True, text=True).stdout
    taken = {}
    for day, posts in json.loads(out or "{}").items():
        taken[day] = [(p[:5], p[6:].split(" ")[0]) for p in posts]
    return taken


def open_days(week, queue_name):
    """What the planner still has to fill, one line per day."""
    taken = taken_slots(week, queue_name)
    lines = []
    for i in range(7):
        d = week + dt.timedelta(i)
        have = taken.get(str(d), [])
        n = PER_DAY - len(have)
        if n <= 0 or d < dt.date.today():
            continue
        reel = any(t == "reel" for _, t in have)
        free = [t for t in SLOTS if all(abs(mins(t) - mins(h)) >= 180 for h, _ in have)]
        line = f"{d:%a} {d}: {n} post{'s' if n > 1 else ''} at {', '.join(free[:n]) or 'any free time'}"
        if have:
            line += f" (already has {', '.join(f'{h} {t}' for h, t in have)})"
        line += "; no reel needed" if reel else "; one must be a reel"
        lines.append(line)
    return lines


def mins(t):
    return int(t[:2]) * 60 + int(t[3:5])


def yaml_str(s):
    return json.dumps(s, ensure_ascii=False)  # JSON strings are valid YAML scalars


def caption_block(text):
    lines = str(text).strip("\n").split("\n")
    return "    caption: |\n" + "\n".join(("      " + l) if l.strip() else "" for l in lines)


def check_caption(post):
    cap = str(post.get("caption", "")).strip()
    problems = []
    if not cap:
        problems.append("missing caption")
    if len(cap) > 2200:
        problems.append("caption over 2200 characters")
    if cap.count("#") > 30:
        problems.append("more than 30 hashtags")
    if "Free on iOS" not in cap:  # also matches "Free on iOS & Android"
        problems.append('caption is missing the "Free on iOS & Android" CTA')
    return problems


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("plan", nargs="?")
    ap.add_argument("--open-days", metavar="MONDAY", help="print the slots still to fill and exit")
    ap.add_argument("--queue-name", help="queue file to write (default <week>.yaml)")
    ap.add_argument("--only", help="render just this day (YYYY-MM-DD), for previews")
    args = ap.parse_args()
    if args.open_days:
        w = dt.date.fromisoformat(args.open_days)
        print("\n".join(open_days(w, args.queue_name or f"{w}.yaml")))
        return
    if not args.plan:
        ap.error("plan is required")

    plan_path = Path(args.plan)
    plan = json.loads(plan_path.read_text())
    week = dt.date.fromisoformat(plan["week"])
    if week.weekday() != 0:
        sys.exit(f"plan week {week} is not a Monday")
    days = [week + dt.timedelta(d) for d in range(7)]
    out_dir = ROOT / f"marketing/drafts/images/{week}"
    out_dir.mkdir(parents=True, exist_ok=True)
    reel = ROOT / f"marketing/drafts/reels/{week}/reel-market.mp4"
    chart = ROOT / f"marketing/drafts/images/{week}/ig-market-chart.png"
    queue_name = args.queue_name or f"{week}.yaml"
    taken = taken_slots(week, queue_name)

    issues, rendered = [], []
    for i, post in enumerate(plan.get("posts", []), 1):
        day = str(post.get("day", ""))
        if args.only and day != args.only:
            continue
        kind = post.get("type")
        label = f"post {i} ({day} {kind})"
        try:
            if dt.date.fromisoformat(day) not in days:
                raise T.SpecError(f"day {day} is outside the week of {week}")
            if len(taken.get(day, [])) >= PER_DAY:
                raise T.SpecError(f"{day} already has {PER_DAY} feed posts in other queue files")
            if kind not in ALL_TYPES:
                raise T.SpecError(f"unknown type {kind!r}; use one of {', '.join(sorted(ALL_TYPES))}")
            cap_problems = check_caption(post)
            if cap_problems:
                raise T.SpecError("; ".join(cap_problems))
            stem = f"wk-{day}-{post.get('time', '12:00').replace(':', '')}-{kind}"
            cover = None
            if kind in R.REELS:
                # Frames and cover land next to the week's images so the visual check sees them.
                mp4, cover, secs, audio = R.render_reel(kind, post.get("spec") or {}, out_dir, stem)
                files, ig_type = [mp4], "reel"
                print(f"        reel {secs:.1f}s, " + (f"audio: {audio.name}" if audio else "SILENT (no tracks in marketing/brand/audio/)"))
            elif kind == "market_reel":
                if not reel.exists():
                    raise T.SpecError("no market reel was rendered this week")
                files, ig_type = [reel], "reel"
            elif kind == "market_chart":
                if not chart.exists():
                    raise T.SpecError("no market chart was rendered this week")
                files, ig_type = [chart], "image"
            else:
                images = T.TEMPLATES[kind](post.get("spec") or {})
                files = []
                for n, img in enumerate(images, 1):
                    f = out_dir / (f"{stem}.png" if len(images) == 1 else f"{stem}-{n:02d}.png")
                    img.convert("RGB").save(f, optimize=True)
                    files.append(f)
                ig_type = "carousel" if len(files) > 1 else "image"
            story = None
            if post.get("story_reshare") and ig_type != "reel":
                from PIL import Image
                slabel = post.get("story_label")
                eyebrow = ((post.get("spec") or {}).get("eyebrow") or ((post.get("spec") or {}).get("cover") or {}).get("eyebrow") or "")
                if slabel and slabel.strip().lower().rstrip("?!.") == eyebrow.strip().lower().rstrip("?!."):
                    slabel = None  # the framed post already shows it right below
                s = T.story_frame(Image.open(files[0]), label=slabel)
                story = out_dir / f"{stem}-story.png"
                s.convert("RGB").save(story, optimize=True)
            rendered.append({**post, "_files": files, "_ig_type": ig_type, "_story": story, "_cover": cover})
            print(f"  ok    {label}: {len(files)} image(s)")
        except Exception as e:  # SpecError, bad image, network…
            issues.append(f"{label} dropped: {e}")
            print(f"  DROP  {label}: {e}")

    if args.only:
        return

    # Coverage: PER_DAY feed posts a day, counting the other queue files, a reel each day.
    gaps = []
    for d in days:
        if d < dt.date.today():
            continue
        day = str(d)
        mine = [p for p in rendered if p["day"] == day]
        have = taken.get(day, [])
        need = PER_DAY - len(have)
        if len(mine) < need:
            gaps.append(f"{d:%a %b %-d} has {len(mine)} new post(s), needs {need}")
        elif len(mine) > need:
            issues.append(f"{d:%a %b %-d} has {len(mine)} new feed posts (max {need})")
        reels_today = sum(p["_ig_type"] == "reel" for p in mine) + sum(t == "reel" for _, t in have)
        if reels_today < REELS_PER_DAY:
            gaps.append(f"{d:%a %b %-d} has no reel")
        elif reels_today > 2:
            issues.append(f"{d:%a %b %-d} has {reels_today} reels (max 2)")
        times = sorted([p.get("time", "12:00") for p in mine] + [h for h, _ in have])
        if any(mins(b) - mins(a) < 180 for a, b in zip(times, times[1:])):
            issues.append(f"{d:%a %b %-d} has posts less than 3 hours apart ({', '.join(times)})")
    # A few missing posts are no reason to hold the rest of the week; a lot are.
    wanted = sum(max(0, PER_DAY - len(taken.get(str(d), []))) for d in days if d >= dt.date.today())
    if wanted and len(rendered) < 0.6 * wanted:
        issues += gaps
        gaps = []
    kinds = Counter(p["type"] for p in rendered)
    if len(rendered) >= 5 and len(kinds) < 4:
        issues.append(f"only {len(kinds)} different post types ({', '.join(kinds)}); need at least 4")
    max_type = max(2, math.ceil(len(rendered) / 5))
    for k, n in kinds.items():
        if n > max_type:
            issues.append(f"{k} used {n} times (max {max_type})")
    if sum(kinds[k] for k in MARKET_TYPES) > 2:
        issues.append("more than two market posts")
    pillars = Counter(p.get("pillar", "?") for p in rendered)
    max_pillar = max(3, math.ceil(0.4 * len(rendered)))
    if pillars and pillars.most_common(1)[0][1] > max_pillar:
        k, n = pillars.most_common(1)[0]
        issues.append(f"pillar {k!r} used {n} times (max {max_pillar})")
    story_days = Counter(p["day"] for p in rendered if p["_story"])
    if any(n > 1 for n in story_days.values()):
        issues.append("more than one story_reshare on the same day")

    queue_dir = ROOT / "marketing/queue"
    queue_dir.mkdir(exist_ok=True)
    rel = lambda p: "../../" + str(Path(p).relative_to(ROOT))
    out = [
        f"# Generated by marketing/weekly/make_week.py from {plan_path.name}.",
        "# Review: insta review   ·   Edit captions/times here, then: insta push",
        "account: inkwellkeeper",
    ]
    if issues:
        out.append("hold: " + yaml_str("Weekly render problems — " + " | ".join(issues)))
    out += [f"# Gap: {g}" for g in gaps]
    out.append("posts:")
    for p in sorted(rendered, key=lambda p: (p["day"], p.get("time", "12:00"))):
        out.append(f"  - at: {p['day']} {p.get('time', '12:00')}")
        out.append(f"    type: {p['_ig_type']}")
        if len(p["_files"]) == 1:
            out.append(f"    media: {yaml_str(rel(p['_files'][0]))}")
        else:
            out.append("    media:")
            out += [f"      - {yaml_str(rel(f))}" for f in p["_files"]]
        if p.get("_cover"):
            out.append(f"    cover: {yaml_str(rel(p['_cover']))}")
        out.append(caption_block(p["caption"]))
        if p["_story"]:
            nxt = dt.date.fromisoformat(p["day"]) + dt.timedelta(1)
            out.append(f"  - at: {nxt} 09:00")
            out.append("    type: story")
            out.append(f"    media: {yaml_str(rel(p['_story']))}")
    queue = queue_dir / queue_name
    queue.write_text("\n".join(out) + "\n")
    print(f"\nwrote {queue.relative_to(ROOT)}: {len(rendered)} feed posts, types {dict(kinds)}")
    if gaps:
        print("GAPS (not held):\n  " + "\n  ".join(gaps))
    if issues:
        print("ON HOLD:\n  " + "\n  ".join(issues))
        sys.exit(2)


if __name__ == "__main__":
    main()
