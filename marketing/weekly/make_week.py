#!/usr/bin/env python3
"""Render a week of Instagram posts from a plan and write the insta-scheduler queue.

    ~/Developer/venv/bin/python3 marketing/weekly/make_week.py marketing/weekly/plans/2026-11-16.json

Reads the plan (written by the weekly planner; format in PLAN_FORMAT.md),
renders every post with templates.py into marketing/drafts/images/<week>/wk-*.png,
and writes marketing/queue/<week>.yaml.

Rules enforced here, not just requested of the planner:
  - one feed post on each of the 7 days, Monday → Sunday
  - variety: at least 4 different post types; no type more than twice;
    at most one market post
  - captions within Instagram limits and ending with the CTA line
A post whose image can't be rendered (unknown card, text that won't fit) is
dropped; if that leaves a day empty or breaks the variety rules, the queue file
gets a top-level `hold:` so nothing posts until a human looks.
"""

import argparse
import datetime as dt
import json
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import templates as T  # noqa: E402

ROOT = T.ROOT
MARKET_TYPES = {"market_reel", "market_chart"}
ALL_TYPES = set(T.TEMPLATES) | MARKET_TYPES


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
    ap.add_argument("plan")
    ap.add_argument("--only", help="render just this day (YYYY-MM-DD), for previews")
    args = ap.parse_args()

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
            if kind not in ALL_TYPES:
                raise T.SpecError(f"unknown type {kind!r}; use one of {', '.join(sorted(ALL_TYPES))}")
            cap_problems = check_caption(post)
            if cap_problems:
                raise T.SpecError("; ".join(cap_problems))
            stem = f"wk-{day}-{kind}"
            if kind == "market_reel":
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
                label = post.get("story_label")
                eyebrow = ((post.get("spec") or {}).get("eyebrow") or ((post.get("spec") or {}).get("cover") or {}).get("eyebrow") or "")
                if label and label.strip().lower().rstrip("?!.") == eyebrow.strip().lower().rstrip("?!."):
                    label = None  # the framed post already shows it right below
                s = T.story_frame(Image.open(files[0]), label=label)
                story = out_dir / f"{stem}-story.png"
                s.convert("RGB").save(story, optimize=True)
            rendered.append({**post, "_files": files, "_ig_type": ig_type, "_story": story})
            print(f"  ok    {label}: {len(files)} image(s)")
        except Exception as e:  # SpecError, bad image, network…
            issues.append(f"{label} dropped: {e}")
            print(f"  DROP  {label}: {e}")

    if args.only:
        return

    # Variety + coverage checks on what actually rendered.
    covered = Counter(p["day"] for p in rendered)
    for d in days:
        if covered[str(d)] == 0:
            issues.append(f"{d:%a %b %-d} has no post")
        elif covered[str(d)] > 1:
            issues.append(f"{d:%a %b %-d} has {covered[str(d)]} feed posts (max 1)")
    kinds = Counter(p["type"] for p in rendered)
    if len(kinds) < 4:
        issues.append(f"only {len(kinds)} different post types ({', '.join(kinds)}); need at least 4")
    for k, n in kinds.items():
        if n > 2:
            issues.append(f"{k} used {n} times (max 2)")
    if sum(kinds[k] for k in MARKET_TYPES) > 1:
        issues.append("more than one market post")
    pillars = Counter(p.get("pillar", "?") for p in rendered)
    if pillars.most_common(1) and pillars.most_common(1)[0][1] > 3:
        issues.append(f"pillar {pillars.most_common(1)[0][0]!r} used {pillars.most_common(1)[0][1]} times (max 3)")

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
    out.append("posts:")
    for p in sorted(rendered, key=lambda p: (p["day"], p.get("time", "12:00"))):
        out.append(f"  - at: {p['day']} {p.get('time', '12:00')}")
        out.append(f"    type: {p['_ig_type']}")
        if len(p["_files"]) == 1:
            out.append(f"    media: {yaml_str(rel(p['_files'][0]))}")
        else:
            out.append("    media:")
            out += [f"      - {yaml_str(rel(f))}" for f in p["_files"]]
        out.append(caption_block(p["caption"]))
        if p["_story"]:
            nxt = dt.date.fromisoformat(p["day"]) + dt.timedelta(1)
            out.append(f"  - at: {nxt} 09:00")
            out.append("    type: story")
            out.append(f"    media: {yaml_str(rel(p['_story']))}")
    queue = queue_dir / f"{week}.yaml"
    queue.write_text("\n".join(out) + "\n")
    print(f"\nwrote {queue.relative_to(ROOT)}: {len(rendered)} feed posts, types {dict(kinds)}")
    if issues:
        print("ON HOLD:\n  " + "\n  ".join(issues))
        sys.exit(2)


if __name__ == "__main__":
    main()
