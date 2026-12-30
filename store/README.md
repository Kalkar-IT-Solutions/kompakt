# Store entries

Texts, pictures and beta notes for the App Store and Google Play, laid out as
in `tool/werkbank/STANDARD.md`.

- `raw/` holds plain screenshots (simulator and emulator, light, 9:41).
  `tool/store/shots.sh ios` and `android` take them all in both languages;
  run it by day, the app shows live data.
- `python3 tool/store/render.py` sets them into the scene of
  the header (`hero/strip.html`, texts in `frames.json`; needs Pillow and
  Chrome) and writes
  `ios/screenshots/` and `android/metadata/<lang>/images/`.
- `tool/werkbank/bin/werkbank hero` draws the two header pictures for Apple
  (`hero/hero.html`) from the same screenshots.
- The review contact is not kept here; it is entered in App Store Connect.
- Every description says that this is not an offer by the town of Kalkar and
  names the sources. Keep both: Google asks for them in apps with
  information from public bodies.
