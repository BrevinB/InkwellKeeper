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

# Instagram week for insta-scheduler: plan, render, visual check → marketing/queue/<date>.yaml
# (3 feed posts a day with a daily reel; see Scripts/weekly_ig.sh and marketing/weekly/PLAN_FORMAT.md).
# `insta push` (run after this script by run_weekly.sh) then schedules it.
DRAFTS="$OUT" /bin/bash Scripts/weekly_ig.sh "$DATE" || echo "WARN: Instagram week failed (exit $?)"

echo "=== run finished $(date) ==="
