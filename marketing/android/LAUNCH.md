# Android launch: out now on Google Play

Images: `marketing/drafts/images/android-launch/` (render with `marketing/android/src/make_launch.py`).
Instagram is queued, on hold, in `marketing/queue/android-launch.yaml`.

**Play link:** https://play.google.com/store/apps/details?id=co.brevinb.inkwellkeeper
**Site:** https://inkwellkeeper.app/android (switch it from the beta steps to "Get it on Google Play" on launch day)

## Launch-day checklist (in order)

1. **Confirm it's live.** Open the Play link in a private window, signed out. It should show an Install button, not "not available".
2. **Website:** have Claude switch `/android` to a launch page and add a Google Play button to the homepage.
3. **Instagram:** set the dates in `android-launch.yaml` to today and tomorrow, delete the `hold:` line, and run `insta push`. Add the link sticker to the story by hand.
4. **Instagram bio:** add the Play link next to the App Store link.
5. **Weekly generator CTA:** change "Free on iOS" to "Free on iOS & Android" in `marketing/weekly/templates.py` (`DEFAULT_CTA` and the update CTA) and the check in `make_week.py`. Also update the CTA line in `PLAYBOOK.md`.
6. **Post everywhere else** (below), spread over 2–3 days rather than all at once.
7. **Tester thank-you:** post in the Google Group and in every thread where you recruited.

## Claim check (keep these true)

- **True:** free, with the same core features as iOS: scan, collection value, price history, set completion, wishlist, decks, binders and boxes. AI deck builder and rules assistant are Pro.
- **True:** import from the official Disney Lorcana app, Dreamborn, Collectr, or an Ink Well Keeper iPhone backup.
- **Never say "sync between iPhone and Android."** iCloud doesn't cross platforms; it's export and import.
- **AI on Android:** the proxy is deployed (Nov 22). Only promise AI once a Pro account has run the rules assistant and deck builder in the version 3 production build.
- The official Google Play badge is fine now that the app is live. Download it from Google's badge generator; don't redraw it.

---

## X (@inkwellkeeper) · `x-out-now.png`

**Launch post:**

> Ink Well Keeper is out now on Android 🎉
>
> Scan your Lorcana cards, track value + price history, complete sets, build decks, organize binders. Free.
>
> Coming from iPhone? Export there, import on Android. Your collection comes with you.
>
> https://play.google.com/store/apps/details?id=co.brevinb.inkwellkeeper

**Build-in-public follow-up (2–3 days later):**

> Shipping an Android app as a solo iOS dev, by the numbers:
>
> • 1 native rewrite (Kotlin + Compose)
> • 1 bundled AVIF decoder, so Android 10 phones can see card art
> • 12+ testers × 14 days before Google allowed a launch
> • 0 regrets
>
> Thank you to everyone who tested. It's live: [Play link]

---

## Reddit r/Lorcana (one post; check the self-promo rules first)

**Title:** Ink Well Keeper (free collection tracker) is now on Android

> A few weeks ago I asked for Android beta testers here. Thank you to everyone who signed up! It's now live on Google Play for everyone.
>
> **What it does:** scan cards with your camera, track collection value with daily price history, set completion and wishlist, deck building, and binders and boxes.
>
> **Moving over:** import from the official Lorcana app, a Dreamborn or Collectr CSV, or an Ink Well Keeper backup from iPhone.
>
> It's free. Pro adds an AI deck builder and rules assistant, but everything above is free.
>
> https://play.google.com/store/apps/details?id=co.brevinb.inkwellkeeper
>
> I'm a solo dev, so bug reports and "this is confusing" comments are genuinely helpful. Reply here or use Send Feedback in the app.

## r/AndroidAppTesters (follow-up on your original post)

> Update: we made it through the 14 days and Ink Well Keeper is now live in production 🎉 Huge thanks to everyone who tested. If I'm testing your app, I'm keeping it installed until your 14 days are done.

---

## Discord (Lorcana servers, local game store servers, the tester group)

> 🎉 Ink Well Keeper is now on **Android**! Free Lorcana collection tracker: scan cards, price history, set completion, decks and binders. Bring your collection over from the official Lorcana app, Dreamborn, Collectr or iPhone.
> https://play.google.com/store/apps/details?id=co.brevinb.inkwellkeeper

**Google Group (to testers):**

> **Subject:** It's live, and thank you
>
> Ink Well Keeper is now on Google Play for everyone, and that happened because you installed it and kept it for two weeks. Thank you!
>
> You'll keep getting updates automatically. You can leave the testing program now if you'd like (on the opt-in page, choose "Leave the program") and you'll stay on the public version.
>
> If you've got a minute, a rating on Google Play helps a brand-new app more than almost anything.

---

## TikTok / Reel script (15–25s)

- **Hook (0–2s):** hold up an Android phone: "You asked for it."
- **Beat 1:** screen recording: open the app → scan a card → it lands in the collection.
- **Beat 2:** tap into the card → price history chart → set completion screen.
- **Beat 3:** on camera: "Ink Well Keeper is on Android now. Free."
- **CTA:** "Search Ink Well Keeper on Google Play." (TikTok has no bio link.)

## Email to creators you've talked to

**Subject:** Ink Well Keeper is on Android now

> Hey [name], quick one: Ink Well Keeper just launched on Android, so you can point your whole audience at it now, not just iPhone users. Free on both: https://inkwellkeeper.app. Thanks again for the support!
