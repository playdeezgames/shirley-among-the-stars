# Shirley Among the Stars

A SPLORR!! browser game. You are an alien exchange officer on a 1970s-styled deep-space hauler. Your
Earth briefing tape survived one word for addressing humans: **Shirley**. The crew only work for someone
who uses their real name, and the only way to learn a name is to call them Shirley and be put right,
which goes in the complaint log. The ship's master intelligence, Sugar Pimp Dorsey, answers only to its
full name, until the purge.

Odin compiled to `js_wasm32`, drawn on a 2D canvas. Started December 6, 2026; first playable.

**Play it:** https://playdeezgames.github.io/shirley-among-the-stars/

## Build and run

```bash
tools/test.sh       # native tests for the rules, wasm check of the web layer
tools/build.sh      # build/web (--size for the shipping build)
python3 -m http.server -d build/web 8061
```

`?purge` jumps straight to the showdown with every name known.

## Credits

- Design direction: TheGrumpyGameDev. Code, drawing and sound written by an AI agent (Claude Code) at the
  author's direction.
- Font: m5x7 by Daniel Linssen (CC0), see `assets/font/README.md`.
