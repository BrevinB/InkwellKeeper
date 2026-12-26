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
      "type": "tip | carousel | feature | bento | card_spotlight | this_or_that | shipped | card_reel | guide_reel | screen_reel | app_reel | market_reel | market_chart",
      "spec": { ...depends on type, see below... },
      "caption": "Hook line first...\n\n...\n\nFree on iOS & Android · link in bio\n\n#DisneyLorcana #LorcanaTCG #LorcanaCollector #Lorcana",
      "story_reshare": true,
      "story_label": "2–4 words for the story header (optional)"
    }
  ]
}
```

## Rules (make_week.py enforces these; breaking one puts the week on hold)
- **Three feed posts a day**, at **12:00, 16:00 and 19:00**, posts at least 3 hours apart. Posts already in other queue files (e.g. `marketing/queue/app-reels.yaml`) fill some slots: fill exactly the slots the prompt lists (`make_week.py --open-days <monday>` prints them).
- **A reel every day** (`app_reel`, `card_reel`, `guide_reel`, `screen_reel`, `market_reel`), at most 2 a day. Reels reach the most people. Mix the reel types over the week; don't run the same type two days in a row. `app_reel` is the strongest, but there are only a few clips: cut a different moment or angle from one than the last plans did, or use another type.
- The three posts in a day should be different types and pillars. A good day: one reel, one image (tip, card_spotlight, this_or_that, feature) and one carousel or bento every other day.
- **At least 4 different types**, and **no type more than max(2, posts ÷ 5) times** (4 in a full 21-post week).
- **At most two market posts** (`market_reel` or `market_chart`) a week, on different days. Skip them if nothing credible moved.
- No pillar in more than 40% of posts. Over the week, cover feature, collector-tip, build-in-public and community. Community posts (this_or_that, questions in the caption) keep the comments going between the bigger posts.
- Every caption ends with the line `Free on iOS & Android · link in bio` followed by 4 hashtags. Hook on the first line. 2,200 characters max.
- Set `story_reshare: true` on at most one post a day (never a reel), 3–7 a week. They're reshared as a Story at 09:00 the next morning, so never on a post whose image names a day or date.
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
### Reels (1080x1920 video, 12–25 seconds)
Each reel opens on a title still (the eyebrow, headline and accent, which is also the grid cover) and closes on an end card with the app icon and CTA. Text rules are the same as for images. Instagram's licensed music can't be added through the API, so a royalty-free track from `marketing/brand/audio/` is baked in (picked automatically; `audio: "<file>.m4a"` picks one). Most people still watch muted, so **a reel has to make sense with the sound off**, and its caption should still read as a post.
**card_reel** (a list or countdown of cards, one per beat on hard cuts): `eyebrow?`, `headline`, `accent?`, `ink?`,
  `cards` (3–8; a card may be an object with `"line"`: ≤ 8 words shown under it), `countdown?` (true: numbered #N down to #1, and the last card stays up longer),
  `end?: {headline, accent}` (default "Track yours / in Ink Well Keeper").
  Use it for "every X in the set", "top 5 …", "rarest …" (only with facts you can check), or a set's highlights. Don't rank by price unless the numbers are in the drafts doc, and don't show prices on the image.
**guide_reel** (a how-to, cross-faded; each step holds long enough to read): `eyebrow?`, `headline`, `accent?`, `cards` (0–3, on the title),
  `steps` (2–5): `{title, sub?, body (0–3 points), cards (1–3)}`, `end?`. It's a carousel in motion, so don't post a guide_reel and a carousel on the same topic in one week.
**screen_reel** (an app tour: real screens with a caption each, cross-faded): `eyebrow?`, `headline`, `accent?`, `cards?` (0–3; without cards the title shows the first screen),
  `scenes` (2–4): `{screen, from? (0–1, like screen_from), title (≤ 4 words), sub?}`, `end?`.
  Screens are the same keys as **feature**. Open each capture first: it's shown large and moving, so a half-loaded screen
  (e.g. `import` caught mid-animation with garbled counts) is very noticeable. Pick another screen if it looks wrong.
**app_reel** (the app in motion: real screen recordings, each with a caption, cross-faded; the strongest way to show a feature): `eyebrow?`, `headline`, `accent?`, `cards?` (0–3, on the title), `end?`,
  `clips` (1–4): `{video, start?, end?, speed? (0.5–4), hold? (seconds to freeze the last frame, default 0.8), from? (0–1, which part of the screen shows), title (≤ 4 words), sub?}`.
  `video` is a file in `marketing/captures/clips/`, recorded fresh each Sunday; `index.json` there says what each one shows and when the action happens.
  **Open a few frames before using a clip** (`ffmpeg -ss <t> -i <clip> -frames:v 1 /tmp/f.png`): recordings start with a second or two of launch, and live-AI clips can be stuck on a spinner.
  Trim to the action with `start`/`end`, and speed it up so each clip plays in 4–10 seconds (`(end - start) / speed`; over 12s is refused). The caption must describe what's visible.
Every reel spec also takes `audio?: false` to force silence when royalty-free tracks are present in `marketing/brand/audio/`.

**market_reel** / **market_chart**: no spec. Uses this week's rendered market reel / chart. Caption numbers must match the drafts doc.

`ink` (optional background ribbon): amber, amethyst, emerald, ruby, sapphire, steel.
