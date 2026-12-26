#!/bin/bash
#
# Plan, render and check a week of Ink Well Keeper Instagram posts for insta-scheduler.
# Called by Scripts/weekly_drafts.sh every Sunday; run it by hand to top up a week:
#
#   Scripts/weekly_ig.sh 2026-12-21                       # the week's main file: marketing/queue/2026-12-21.yaml
#   Scripts/weekly_ig.sh 2026-12-21 2026-12-21-more.yaml  # fill the slots the week's other files leave open
#
#   1. headless Claude plans the open slots (make_week.py --open-days: PER_DAY posts a day,
#      a reel each day) → marketing/weekly/plans/<queue name>.json
#   2. make_week.py renders every image/reel and writes the queue file; one retry with
#      the problems fed back if it fails
#   3. headless Claude looks at every rendered image; a flagged post gets its own hold:
# `insta push` (run by run_weekly.sh after this) then schedules it.
#
# Env: DRAFTS=marketing/drafts/<date>.md (default: the week's, else the newest)
#      SKIP_CAPTURE=1 reuse the last simulator captures
set -u
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
REPO="/Users/brevin/Developer/Inkwell Keeper"
DATE="${1:?usage: weekly_ig.sh <monday> [queue-name.yaml]}"
QNAME="${2:-$DATE.yaml}"
cd "$REPO" || exit 1

QUEUE="marketing/queue/$QNAME"
PLAN="marketing/weekly/plans/${QNAME%.yaml}.json"
PY="$HOME/Developer/venv/bin/python3"   # Pillow with AVIF support (card art)
DRAFTS="${DRAFTS:-marketing/drafts/$DATE.md}"
[ -f "$DRAFTS" ] || DRAFTS=$(ls marketing/drafts/20*.md 2>/dev/null | sort | tail -1)

run_claude() {  # run_claude <prompt> <outfile> <minutes>
    claude -p "$1" --permission-mode dontAsk --allowedTools "Read Glob Grep Bash(ffmpeg:*)" > "$2" &
    local pid=$! start=$SECONDS
    while kill -0 "$pid" 2>/dev/null; do
        if (( SECONDS - start > $3 * 60 )); then kill "$pid"; echo "claude timed out after $3 minutes"; break; fi
        sleep 5
    done
    wait "$pid" 2>/dev/null
    echo "claude finished in $(( (SECONDS - start) / 60 ))m$(( (SECONDS - start) % 60 ))s"
}

if [ -f "$QUEUE" ]; then
    echo "queue $QUEUE already exists — leaving it alone"; exit 0
fi
[ -x "$PY" ] || { echo "ERROR: $PY not found — can't render the IG week"; exit 1; }
mkdir -p marketing/queue marketing/weekly/plans

if [ -z "${SKIP_CAPTURE:-}" ]; then
    "$PY" "$HOME/Developer/insta-scheduler/weekly/capture.py" inkwellkeeper \
        && echo "captures: fresh" || echo "WARNING: capture failed; using previous captures"
fi

SLOTS=$("$PY" marketing/weekly/make_week.py --open-days "$DATE" --queue-name "$QNAME")
if [ -z "$SLOTS" ]; then echo "no open slots in the week of $DATE"; exit 0; fi
# Same-week plans first (a top-up must not repeat its own week), then the two before.
PREV_PLANS=$( { ls marketing/weekly/plans/"$DATE"*.json 2>/dev/null; ls marketing/weekly/plans/20*.json | grep -v "$DATE" | sort | tail -2; } | grep -v "^$PLAN$" | tr '\n' ' ')
OTHER_QUEUES=$(ls marketing/queue/*.yaml | grep -v "^$QUEUE$" | tr '\n' ' ')
if [ "$DRAFTS" = "marketing/drafts/$DATE.md" ]; then
    MARKET_MEDIA=$(ls "marketing/drafts/reels/$DATE/reel-market.mp4" "marketing/drafts/images/$DATE/ig-market-chart.png" 2>/dev/null | tr '\n' ' ')
else
    MARKET_MEDIA=""   # an older week's drafts: its market numbers are stale
fi

PPROMPT="You plan Ink Well Keeper's Instagram posts for the week of Monday $DATE.

These are the slots to fill, and nothing else (other queue files already hold the rest of each day):
$SLOTS

Read, in order: marketing/weekly/PLAN_FORMAT.md (the format and the rules), marketing/PLAYBOOK.md (voice, pillars, topic bank), $DRAFTS (the drafts doc: primary pillar, real market numbers, claim checks), marketing/3.6/release-notes.txt, marketing/captures/latest/index.json (fresh app screenshots: open the ones you use), marketing/captures/clips/index.json (screen recordings for app_reel: check frames with ffmpeg before using one).
Don't repeat what's already planned or queued. Plans: ${PREV_PLANS:-none}. Queue files (captions show what each post covers): $OTHER_QUEUES
Market media for this week: ${MARKET_MEDIA:-NONE, so do not use market_reel or market_chart}.

Fill every slot listed, at the times listed, with real variety: different types, pillars and cards from the posts around them. Where a day says a reel is needed, make one of its posts a reel. Verify every card name exists by grepping Inkwell Keeper/Data/*.json for it. Never put a price in a spec. Only quote prices that are in the drafts doc.

Output ONLY the JSON plan (\"week\": \"$DATE\"). No code fences, no commentary."
render_week() {
    sed -i '' -e '/^```/d' "$PLAN" 2>/dev/null || true
    "$PY" marketing/weekly/make_week.py "$PLAN" --queue-name "$QNAME"
}
run_claude "$PPROMPT" "$PLAN" 30
RENDER_OUT=$(render_week 2>&1); RC=$?
echo "$RENDER_OUT"
if [ $RC -ne 0 ]; then
    echo "plan had problems — asking Claude to fix it once"
    FIXPROMPT="$PPROMPT

You already wrote $PLAN, and rendering it reported these problems:
$RENDER_OUT

Read $PLAN, fix every problem (swap unknown cards for ones that exist, shorten text that didn't fit, restore variety), and output the complete corrected JSON plan only."
    run_claude "$FIXPROMPT" "$PLAN.fixed" 20
    [ -s "$PLAN.fixed" ] && mv "$PLAN.fixed" "$PLAN"
    RENDER_OUT=$(render_week 2>&1); RC=$?
    echo "$RENDER_OUT"
fi
if [ ! -f "$QUEUE" ]; then
    echo "ERROR: no IG queue was written for $QNAME"; exit 2
fi

IMAGES=$(grep -o 'marketing/drafts/images/[^"]*\.png' "$QUEUE" | sort -u | tr '\n' ' ')
FRAMES=$(for m in $(grep -o 'marketing/drafts/images/[^"]*\.mp4' "$QUEUE"); do ls "${m%.mp4}"-frame-*.png 2>/dev/null; done | tr '\n' ' ')
QAPROMPT="You are the last check before these Instagram images are published automatically for Ink Well Keeper. Open and look at every one of these images: $IMAGES $FRAMES

Files named *-frame-NN.png are the stills of a reel, shown in that order; check them as one sequence.
Also read $QUEUE and check each caption matches its images.

Check each for: text that is cut off, overlapping or running off the edge; cards or screenshots covering text; a layout that looks broken or mostly empty; misspellings; a card that isn't in English; a date or weekday that's wrong for when the post or Story goes out (see its \`at:\`); anything embarrassing or off-brand. Small stylistic preferences are fine. Only flag things a viewer would notice.

Reply with exactly OK on the first line if all are fine. Otherwise reply with ISSUES on the first line, then exactly one line per problem, starting with the full image file name (for a caption problem, use that post's image)."
run_claude "$QAPROMPT" "$QUEUE.qa" 20
if head -1 "$QUEUE.qa" | grep -q '^OK'; then
    echo "visual check: OK"
else
    echo "visual check flagged:"; cat "$QUEUE.qa"
    "$PY" marketing/weekly/hold_flagged.py "$QUEUE" "$QUEUE.qa"   # holds just those posts
fi
rm -f "$QUEUE.qa"
