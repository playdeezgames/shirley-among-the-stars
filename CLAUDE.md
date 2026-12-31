# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**Shirley Among the Stars** is a browser game: an alien on a 1970s-styled space hauler learns crew names
only by calling them "Shirley" and being corrected; Sugar Pimp Dorsey, the ship's intelligence, demands
its full name and is beaten in the purge showdown by being called Shirley. Odin compiled to `js_wasm32`.
Started December 6, 2026. `DESIGN.md` separates the user's decisions from provisional choices; record any
new rule there with the date. The joke is the design: do not treat the Shirley gag, the name "Sugar Pimp
Dorsey" or the complaint-for-every-lesson loop as problems.

## Layout

- `game/`: all rules and state (deck, crew, names, menus, shifts, purge, a sound queue). No JS, no
  `core:os`. `game_test.odin` is `#+build !js`.
- `src/web/main.odin` (`#+build js`): drawing and input routing only; imports `sas:game` through
  `-collection:sas=.`.
- `web/index.html`: the canvas shim (crew figures, the alien and Dorsey's face drawn as shapes; m5x7
  bitmap text; Web Audio blips in `SOUNDS`, ordered like `game.Sound`), keyboard, touch and gamepad
  input, and the footer back links. No LootLocker yet.

## Build and run

```bash
tools/test.sh
tools/build.sh      # --size for shipping
python3 -m http.server -d build/web 8061
```

`?purge` calls the `qa_purge` export. The browser pane throttles frames between tool calls;
`memory.exports.qa_advance(secs)` steps the game, and `qa_crew_at(i)` gives a crew member's drawn
position (x * 1000 + y) for scripted taps.

## OpenGame (prepared December 31, 2026)

- `opengame.json` holds the page details; `tools/opengame.sh` builds `build/opengame/`: the shipping build
  without the footer (`pages:start` to `pages:end` in `web/index.html`), with stars filling the window. The
  credits and the AI statement are on the title's About screen (Down, or a tap on its line).
- `tools/make_art.sh` makes `assets/opengame/`: the banner and four gallery shots (`tools/make_art.mjs`,
  which replays the scenes of `tools/shots.js`).
- `opengame deploy` publishes by itself once review passes: it needs the user's yes every time.

## External resources

- **Vault:** `/home/yermom/git/bok-of-splorr/splorr` (read `Home.md` first for the standing rules, then
  `Tech/Odin wasm recipe.md`, `Tech/Release standard.md`, `Gotchas.md`). This game's note is
  `Games/Shirley Among the Stars.md`.

## Release and safety rules (from the vault's `Home.md`)

- Never `git push` or ship unless the user says so ("push" means `git push`; "ship" means itch.io).
- GitHub Pages: the repo is public (https://github.com/playdeezgames/shirley-among-the-stars) and Pages
  serves `main` `/docs` at https://playdeezgames.github.io/shirley-among-the-stars/ (since December 6,
  2026). To update it, run `tools/pages.sh`, commit `docs/`, and push only when the user says push.
- itch.io: first release December 19, 2026 (Coxswain #69, moved up from January 1, 2027). Release layout per the vault's
  Release standard: `ITCH_DESCRIPTION.md`, `assets/cover.png` and `assets/screenshots/` (both made by
  `tools/make_shots.sh`, which injects `tools/shots.js` into a copy of the build and uses headless Chrome
  and Pillow), `devlog/20261219/`, `tools/ship.sh` (TARGET `thegrumpygamedev/shirley-among-the-stars:html`)
  and the `shippit.sh` wrapper, which pushes only with `--push`. Drafts need the user's approval; ship only
  on the user's "ship", after `ship_today` in Coxswain. Anything an AI agent posts there says so.
