#!/usr/bin/env python3
"""Hold only the posts a visual check flagged, so one bad image can't silence the week.

    hold_flagged.py <queue.yaml> <qa.txt>

qa.txt is "ISSUES" followed by one line per problem, each naming a wk-*.png file.
A flagged "-story.png" holds just that Story; any other image holds its post and the
Story made from it. Holds the whole file if the check is empty or a line can't be matched.
"""
import json
import re
import sys

STEM = r"wk-\d{4}-\d{2}-\d{2}-\d{4}-[a-z_]+"


def hold(queue, qa):
    """→ (new queue text, list of what was held)"""
    lines = [l.strip() for l in qa.splitlines() if l.strip()]
    lines = lines[1:] if lines and re.match(r"\W*ISSUES", lines[0]) else lines
    head, *blocks = re.split(r"\n(?=  - at: )", queue.rstrip("\n"))
    reasons, unmatched = {}, not lines
    for line in lines:
        hit = False
        for stem, rest in re.findall(rf"({STEM})(-story)?", line):
            for n, block in enumerate(blocks):
                if f"/{stem}" in block and re.search(rf"/{stem}[-.]", block):
                    if rest and "type: story" not in block:
                        continue
                    if line not in reasons.setdefault(n, []):
                        reasons[n].append(line)
                    hit = True
        unmatched |= not hit
    if unmatched:
        why = "Visual check: " + (" ".join(lines)[:600] or "it didn't run")
        head = re.sub(r"^(account: .*)$", lambda m: f"{m[1]}\nhold: {json.dumps(why, ensure_ascii=False)}", head, count=1, flags=re.M)
        return "\n".join([head, *blocks]) + "\n", ["the whole file"]
    for n, why in reasons.items():
        blocks[n] += "\n    hold: " + json.dumps("Visual check: " + "; ".join(why)[:400], ensure_ascii=False)
    return "\n".join([head, *blocks]) + "\n", [blocks[n].split("\n")[0].strip("- ") for n in reasons]


if __name__ == "__main__":
    qpath, qa = sys.argv[1:]
    text, held = hold(open(qpath).read(), open(qa).read())
    open(qpath, "w").write(text)
    print("held:", ", ".join(held))
