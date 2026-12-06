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

## External resources

- **Vault:** `/home/yermom/git/bok-of-splorr/splorr` (read `Home.md` first for the standing rules, then
  `Tech/Odin wasm recipe.md`, `Tech/Release standard.md`, `Gotchas.md`). This game's note is
  `Games/Shirley Among the Stars.md`.

## Release and safety rules (from the vault's `Home.md`)

- Never `git push` or ship unless the user says so ("push" means `git push`; "ship" means itch.io).
- GitHub Pages: the repo is public (https://github.com/playdeezgames/shirley-among-the-stars) and Pages
  serves `main` `/docs` at https://playdeezgames.github.io/shirley-among-the-stars/ (since December 6,
  2026). To update it, run `tools/pages.sh`, commit `docs/`, and push only when the user says push.
- itch.io material (`ITCH_DESCRIPTION.md`, cover, screenshots, `tools/ship.sh`, `shippit.sh`) is made
  only when the user decides the game goes to itch.io. Anything an AI agent posts there says so.
