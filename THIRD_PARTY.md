# Third-party assets

Everything in this game is made for it, except the items below. Only assets whose
licence clearly allows commercial use (CC0, MIT, BSD, OFL) are accepted. Each entry
records where it came from, what exactly is used, and how it was checked.

## plinkfx — sound effects

- Source: https://github.com/maximilianfeix/plinkfx (release v0.3.0, `plinkfx-wav-ogg.zip`, fetched 2026-12-06)
- Licence: sounds are CC0 1.0 (public domain, no credit required); the generator code is MIT and is not used here.
  The licence text shipped with the bundle is kept at `assets/third_party/plinkfx/LICENSE-SOUNDS.txt`.
- Used: 34 WAV files (48 kHz, 16-bit mono) under `assets/third_party/plinkfx/`, unmodified.
  Which sound plays for which game event is listed in `assets/audio/sfx_map.json`.
- Checks: every candidate was measured with `tools/audiocheck.gd` (length, peak, loudness, lead-in
  silence, clipping, DC offset): no clipping, no late starts, no DC offset. Peak levels differ by
  category (about -1.5 dB for clicks to -11 dB for jingles), so each event carries its own gain in the map.
- Not yet done: the choice by ear. The in-game sound test (Settings -> Sound Test) plays every mapped
  file so the selection can be reviewed and swapped by editing the map.

## Planned, not yet included

- pixelfx (https://github.com/patch-gg/pixelfx, MIT): procedural pixel effects (fire, smoke, rain, hits).
  To be exported to sprite sheets when fires, weather and battles are implemented. Its `gallery/fonts`
  (Patch Pixel font) is excluded from the MIT licence and will not be used.
- Noto fonts (OFL) for the release build; development builds use the system fonts.
