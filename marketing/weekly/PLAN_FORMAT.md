# Weekly Instagram plan format

The planner writes `marketing/weekly/plans/<monday>.json`. Then
`marketing/weekly/make_week.py` renders every image and writes `marketing/queue/<monday>.yaml`.
Look at `plans/2026-11-16.json` for a complete example week.

```json
{
  "week": "2026-11-23",
  "notes": "one line: primary pillar and why",
  "posts": [
    {
      "day": "2026-11-23", "time": "19:00",
      "pillar": "feature | collector-tip | build-in-public | market | community",
      "type": "tip | carousel | feature | bento | card_spotlight | this_or_that | shipped | market_reel | market_chart",
      "spec": { ...depends on type, see below... },
      "caption": "Hook line first...\n\n...\n\nFree on iOS & Android · link in bio\n\n#DisneyLorcana #LorcanaTCG #LorcanaCollector #Lorcana",
      "story_reshare": true,
      "story_label": "2–4 words for the story header (optional)"
    }
  ]
}
```

## Rules (make_week.py enforces these; breaking one puts the week on hold)
- Exactly **one feed post per day, Monday to Sunday**: 7 posts. Times: 12:00 or 19:00 (19:00 on Mon/Thu/Sun works well).
- **At least 4 different types**, and **no type more than twice**.
- **At most one market post** (`market_reel` or `market_chart`). Skip it if nothing credible moved.
- No pillar more than 3 times. Over the week, cover feature, collector-tip, build-in-public and community.
- Every caption ends with the line `Free on iOS & Android · link in bio` followed by 4 hashtags. Hook on the first line. 2,200 characters max.
- Set `story_reshare: true` on 2–3 posts (never the reel). They're reshared as a Story at 09:00 the next morning.
- **Facts:** features only from the PLAYBOOK topic bank, release notes in `marketing/3.6/`, or the git log. Prices only from this week's drafts doc, or let `card_spotlight` fetch them (`show_price: true`). Never type a price into a spec.
- **Foils:** card art is the same image for a normal and a foil. Never show two different printings (e.g. normal vs Enchanted) as "the same card in foil".
- **Don't repeat** a headline, card or topic from the last two plans.
- Text on images is short: headlines ≤ 6 words, accents ≤ 8 words, points ≤ 12 words. Emoji are fine in captions but are stripped from images.

## Cards
A card is `"Name - Version"`, exactly as in `Inkwell Keeper/Data/<set>.json` (`"name"` field), e.g.
`"Elsa - Spirit of Winter"`, `"Remember Me"`. Songs and items have no version.
To pick a specific printing or set, use an object:
`{"name": "Remember Me", "variant": "Enchanted"}` or `{"name": "Elsa - Spirit of Winter", "set": "The First Chapter"}`.
Variants: `Normal` (default), `Enchanted`, `Epic`, `Iconic`, `Promo`.
Check a card exists before using it: grep the Data folder for `"name": "Exact Name"`.

## Types

**tip** (collector tip): `eyebrow?`, `headline`, `accent?`, `points` (1–4), `cards` (0–3), `ink?`
**carousel** (a guide or list, 3–7 images):
`cover: {eyebrow?, headline, accent?, cards (0–3), swipe?}`, then
`slides: [{title, sub?, body (1–4 points), cards (1–3)}]` (2–6 slides). Every slide needs at least one card, or it looks empty. `cta?` goes on the last slide.
**feature** (one feature with a real screen): `eyebrow?`, `headline`, `accent?`, `screen`, `screen_from?` (0–1: where the visible part starts; e.g. `stats` with 0.38 shows the value chart), `points` (0–2), `ink?`
  The headline must match what the visible part of the screen shows.
  Fresh simulator captures of every screen are in `marketing/captures/latest/` (made each
  Sunday; `index.json` describes them). **Open the capture before choosing it and
  `screen_from`**, and make the headline match what's visible. `screen` is one of:
  - `bookshelf`: binders and storage boxes on shelves, with cards stored and total value
  - `import`: bulk import finished, with total/unique/normal/foil counts (official Lorcana app, Dreamborn, Collectr CSV)
  - `stats`: collection overview plus a collection value chart over time. **Open it first:** the demo
    collection's chart has been red and crashing (Nov 23 and Dec 14 weeks were held for it). Don't use
    the chart part unless it's rising or steady.
  - `sets`: completion % per set with progress bars
  - `deck`: deck builder, 60-card deck with ink colors, average cost, value, and missing cards
  - `rules`: Rules Assistant answering a rules question with citations (live AI; check the capture isn't blank)
  - `collection`: binder grid of cards with their values
**bento** (several features or facts in one image, as a grid of rounded tiles): `eyebrow?`, `headline` (1 line), `accent?` (1 line), `ink?`, `tiles` (3–7).
  Tiles pack left to right, top to bottom, into a **3-column grid of 2–4 rows with no gaps**: each row's tiles must add up to 3 columns.
  Every tile has `kind` and `size` (`"WxH"` in columns x rows, e.g. `"2x2"`, `"1x2"`, `"2x1"`, `"1x1"`). Kinds:
  - `screen`: `screen` (same keys as **feature**), `from` (0–1, where the window starts), `zoom?` (0.35–1, share of the capture's width shown; use ~0.5 for a 1-column tile), `x?` (0–1, which side to keep when zoomed; 0 = left), `label?` (1 line)
  - `cards`: `cards` (1–3), `label?`
  - `stat`: `big` (a short number or word, e.g. "7", "80%"), `label?`. The number must be true and checkable, same rules as captions.
  - `text`: `title` (≤ 4 words), `sub?`
  Good layouts: hero `2x2` + two `1x1` + a `2x1` + a `1x1` (3 rows); or `2x1` + `1x1`, then `1x2` + `1x1` + `1x1`, then a `2x1` beside the `1x2` (3 rows).
  Wide screens (`sets`) read best in `2x1`/`2x2` tiles; tall narrow `1x2` tiles suit `bookshelf` with `zoom` 0.5, `x` 0.
  Use a bento for an overview ("everything the app does"), a recap (a year, a release), or a short plan. Don't use it for a single feature.
**card_spotlight** (one card, big): `eyebrow?`, `headline?`, `card`, `lines` (0–3), `show_price?` (fetches today's market price)
**this_or_that** (engagement): `eyebrow?`, `headline` (the question), `cards` (2–4, labelled A–D), `sub?` (e.g. "Comment A, B or C")
**shipped** (build in public): `eyebrow?`, `headline?` (default "Shipped this week"), `items` (1–5 short lines)
**market_reel** / **market_chart**: no spec. Uses this week's rendered market reel / chart. Caption numbers must match the drafts doc.

`ink` (optional background ribbon): amber, amethyst, emerald, ruby, sapphire, steel.
