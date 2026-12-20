#!/bin/bash
#
# Weekly marketing drafts — run Sunday evenings by ~/Developer/insta-scheduler/
# weekly/run_weekly.sh (LaunchAgent com.brevin.insta-weekly), dated for the
# coming Monday. Gathers real data (market movers, shipped work), has headless
# Claude write the drafts per marketing/PLAYBOOK.md, commits
# marketing/drafts/<date>.md to main, renders the market reel, and writes the
# week's Instagram queue (marketing/queue/<date>.yaml) for insta-scheduler.
#
# Env overrides for testing:
#   DRAFTS_DATE=test-run   write to marketing/drafts/test-run.md
#   NO_COMMIT=1            generate but don't commit/push
#
set -u
# launchd does not inherit the login shell PATH
# ~/.local/bin first: it has the current Claude Code (Homebrew's copy is older).
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
REPO="/Users/brevin/Developer/Inkwell Keeper"
LOG="$HOME/Library/Logs/inkwellkeeper-weekly-drafts.log"
# The coming Monday (today, if run on a Monday) — the week the posts are for.
DATE="${DRAFTS_DATE:-$(date -v+mon +%Y-%m-%d)}"
OUT="marketing/drafts/$DATE.md"

mkdir -p "$(dirname "$LOG")"
exec >> "$LOG" 2>&1
echo "=== run started $(date) ==="

cd "$REPO" || { echo "repo not found"; exit 1; }
git pull --rebase --autostash --quiet || echo "warn: git pull failed, continuing with local tree"

if [ -f "$OUT" ]; then
    echo "drafts for $DATE already exist — skipping"
    exit 0
fi

MARKET=$(python3 Scripts/market_report.py --days 7 --top 5 2>&1) || MARKET="MARKET REPORT FAILED — draft without market numbers and say so."
SHIPPED=$(git log --oneline --since="1 week ago" | head -25)

PROMPT="You are the weekly marketing-drafts writer for Ink Well Keeper, a free iOS Disney Lorcana collection tracker built by solo dev Brevin. Read marketing/PLAYBOOK.md in the current directory and follow it exactly — voice, content pillars, the rotation rules, per-platform formats, standing rules.

First, read the last 2-3 editions in marketing/drafts/ and pick this week's PRIMARY pillar per the playbook's rotation section: the market report must not lead two weeks in a row, and collection tracking / feature spotlights / collector tips / build-in-public should each get their turn leading. State the chosen primary pillar and why at the top of the document.

Use ONLY this data for numbers and claims. Feature claims must come from the playbook's topic bank, marketing/3.1/RELEASE_NOTES.md, or the git log — never invent prices or features:

=== MARKET REPORT (from our own pricing backend) ===
$MARKET

=== SHIPPED THIS WEEK (git log) ===
$SHIPPED

Write the complete weekly drafts markdown document: a title with today's date, the week's angle and pillars used, then sections for: X/Twitter Monday post (a thread or single post leading with the primary pillar), X/Twitter midweek post (a lighter single post from a different pillar — feature screenshot or a chart-worthy mover), Reddit r/Lorcana post (value-first, one app mention at the end), two TikTok script outlines covering two different pillars (hook/beats/CTA, 20-40s), and an Instagram/Threads caption with share-card suggestion. If market numbers appear anywhere, include the eyeball-the-numbers warning (big % swings can be thin-market blips — lead with credible movers, quarantine suspicious ones); when the market report is not the primary pillar, keep it to one short secondary slot or drop it.

Output ONLY the markdown document. No preamble, no commentary."

mkdir -p marketing/drafts
# Run headless Claude with a wall-clock timeout. (The Oct 26 / Nov 2 failures were
# the Mac sleeping mid-run with system sleep at 1 min; run_weekly.sh now holds a
# caffeinate assertion, and the limit is 30 min as a backstop.)
run_claude() {  # run_claude <prompt> <outfile> <minutes>
    claude -p "$1" --permission-mode dontAsk --allowedTools "Read Glob Grep" > "$2" &
    local pid=$! start=$SECONDS
    while kill -0 "$pid" 2>/dev/null; do
        if (( SECONDS - start > $3 * 60 )); then
            kill "$pid"
            echo "claude timed out after $3 minutes"
            break
        fi
        sleep 5
    done
    wait "$pid" 2>/dev/null
    echo "claude finished in $(( (SECONDS - start) / 60 ))m$(( (SECONDS - start) % 60 ))s"
}

run_claude "$PROMPT" "$OUT.tmp" 30

if [ -s "$OUT.tmp" ] && grep -q "^#" "$OUT.tmp"; then
    mv "$OUT.tmp" "$OUT"
    echo "drafts generated: $OUT"
else
    # Fallback: commit the raw data so Monday still delivers something useful
    rm -f "$OUT.tmp"
    {
        echo "# Weekly Marketing Data — $DATE"
        echo
        echo "> Draft generation failed this week — raw data below; write posts manually per marketing/PLAYBOOK.md."
        echo
        echo '```'
        echo "$MARKET"
        echo '```'
        echo
        echo "## Shipped this week"
        echo '```'
        echo "$SHIPPED"
        echo '```'
    } > "$OUT"
    echo "claude output invalid — wrote data-only fallback"
fi

if [ "${NO_COMMIT:-0}" = "1" ]; then
    echo "NO_COMMIT set — leaving $OUT uncommitted"
else
    git add "$OUT" && git commit -q -m "Weekly marketing drafts $DATE" && git push -q \
        && echo "committed and pushed" \
        || echo "ERROR: commit/push failed — drafts are in $OUT locally"
fi

# Weekly Instagram market reel (reels outperform statics — see PLAYBOOK.md).
# Non-fatal: a missing Chrome/ffmpeg or a blip-only week just skips the reel.
# Rendered media is gitignored (regenerable, and it bloated LFS), so the reel
# and chart stay local on this Mac — nothing to commit.
REEL="marketing/drafts/reels/$DATE/reel-market.mp4"
CHART="marketing/drafts/images/$DATE/ig-market-chart.png"
# --days 7 matches market_report.py above, so on-image numbers match the captions
if python3 Scripts/weekly_market_reel.py --days 7 --out "$REEL" --static-out "$CHART"; then
    echo "reel + chart written locally: $REEL, $CHART"
else
    echo "WARN: market reel generation skipped/failed"
fi

# Instagram week for insta-scheduler (marketing/weekly/):
#   1. headless Claude plans 7 varied posts → marketing/weekly/plans/<date>.json
#   2. make_week.py renders every image from brand templates and writes
#      marketing/queue/<date>.yaml (enforcing 1 post/day + variety); one retry
#      with the problems fed back if it fails
#   3. headless Claude looks at every rendered image; anything off → hold:
# `insta push` (run after this script by run_weekly.sh) then schedules it.
QUEUE="marketing/queue/$DATE.yaml"
PLAN="marketing/weekly/plans/$DATE.json"
PY="$HOME/Developer/venv/bin/python3"   # Pillow with AVIF support (card art)
if [ -f "$QUEUE" ]; then
    echo "queue $QUEUE already exists — leaving it alone"
elif [ ! -x "$PY" ]; then
    echo "ERROR: $PY not found — can't render the IG week"
else
    mkdir -p marketing/queue marketing/weekly/plans
    # Fresh screenshots from the simulator (non-fatal: falls back to the last ones).
    "$PY" "$HOME/Developer/insta-scheduler/weekly/capture.py" inkwellkeeper \
        && echo "captures: fresh" || echo "WARNING: capture failed; using previous captures"
    PREV_PLANS=$(ls marketing/weekly/plans/*.json 2>/dev/null | grep -v "$DATE" | sort | tail -2 | tr '\n' ' ')
    MARKET_MEDIA=$(ls "marketing/drafts/reels/$DATE/reel-market.mp4" "marketing/drafts/images/$DATE/ig-market-chart.png" 2>/dev/null | tr '\n' ' ')
    PPROMPT="You plan Ink Well Keeper's Instagram for the week of Monday $DATE (Mon $DATE through Sunday).

Read, in order: marketing/weekly/PLAN_FORMAT.md (the format and the rules), marketing/PLAYBOOK.md (voice, pillars, topic bank), $OUT (this week's drafts: the primary pillar, real market numbers and claim checks), marketing/3.6/release-notes.txt, marketing/captures/latest/index.json (this week's fresh app screenshots: open the ones you use), and the previous plans so you don't repeat them: ${PREV_PLANS:-none}.
This week's market media: ${MARKET_MEDIA:-NONE rendered, so do not use market_reel or market_chart}.

Plan 7 posts, one per day, with real variety: different types, different pillars, different cards. Lead the week with the drafts doc's primary pillar. Verify every card name exists by grepping Inkwell Keeper/Data/*.json for it. Never put a price in a spec. Only quote prices that are in the drafts doc.

Output ONLY the JSON plan. No code fences, no commentary."
    render_week() {
        sed -i '' -e '/^```/d' "$PLAN" 2>/dev/null || true
        "$PY" marketing/weekly/make_week.py "$PLAN"
    }
    run_claude "$PPROMPT" "$PLAN" 20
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
    if [ -f "$QUEUE" ]; then
        IMAGES=$(ls marketing/drafts/images/$DATE/wk-*.png 2>/dev/null | tr '\n' ' ')
        QAPROMPT="You are the last check before these Instagram images are published automatically for Ink Well Keeper. Open and look at every one of these images: $IMAGES

Check each for: text that is cut off, overlapping or running off the edge; cards or screenshots covering text; a layout that looks broken or mostly empty; misspellings; anything embarrassing or off-brand. Small stylistic preferences are fine. Only flag things a viewer would notice.

Reply with exactly OK on the first line if all are fine. Otherwise reply with ISSUES on the first line, then one line per problem naming the file."
        run_claude "$QAPROMPT" "$QUEUE.qa" 15
        if head -1 "$QUEUE.qa" | grep -q '^OK'; then
            echo "visual check: OK"
        else
            REASON=$(tail -n +2 "$QUEUE.qa" | tr '\n' ' ' | sed 's/"/\\"/g' | cut -c1-600)
            [ -s "$QUEUE.qa" ] || REASON="the visual check didn't run"
            "$PY" -c 'import sys,re; p=sys.argv[1]; s=open(p).read()
if not re.search(r"^hold:", s, re.M): s=s.replace("account: inkwellkeeper\n", "account: inkwellkeeper\nhold: \"Visual check: "+sys.argv[2]+"\"\n", 1)
open(p,"w").write(s)' "$QUEUE" "$REASON"
            echo "visual check flagged issues — queue put on hold: $REASON"
        fi
        rm -f "$QUEUE.qa"
    else
        echo "ERROR: no IG queue was written for $DATE"
    fi
fi

echo "=== run finished $(date) ==="
