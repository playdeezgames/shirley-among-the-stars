// Thin browser layer: input, drawing and the frame loop. Rules and state live in package game.
#+build js
package main

import "base:runtime"
import "core:time"
import "sas:game"

foreign import canvas "canvas"
@(default_calling_convention = "contextless")
foreign canvas {
	// rgb is 0xRRGGBB; coordinates are logical pixels, y down.
	fill_rect :: proc(x, y, w, h: f32, rgb: u32, alpha: f32) ---
	// A crew member standing in the 12 by 12 tile whose top left is x, y. Looks are game indices.
	figure :: proc(x, y: f32, body, skin, hair, hair_col: i32, glasses: bool, facing: i32, bob: f32) ---
	// The player: a small green alien in the tile at x, y.
	alien :: proc(x, y: f32, facing: i32, bob: f32) ---
	// Sugar Pimp Dorsey's face centred at x, y. mood: 0 calm, 1 cross, 2 purge, 3 crashed.
	face :: proc(x, y: f32, mood: i32, t: f32) ---
	play_sound :: proc(sound: i32) ---
	// Bitmap text (m5x7). y is the baseline; scale is a whole number; x is the centre when centered.
	draw_text :: proc(x, y: f32, text: string, rgb: u32, scale: i32, centered: bool) ---
	text_width :: proc(text: string, scale: i32) -> f32 ---
}

SPACE :: 0x0d0b1a
HULL :: 0x4a3b33
INK :: 0xf4e9d0
DIM :: 0x9c8f7a
ORANGE :: 0xe07b28
MUSTARD :: 0xd9a92b
RED :: 0xd8402e
GREEN :: 0x7ccf5a
PANEL :: 0x241d2e

ROOM_FLOOR := [game.Room]u32 {
	.None       = SPACE,
	.Bridge     = 0x5b3a52,
	.Greenhouse = 0x4f6b2e,
	.Drones     = 0x3b5c66,
	.Galley     = 0x8a6a2a,
	.Hold       = 0x5e4632,
	.Corridor   = 0x8c7d68,
}

ctx: runtime.Context
state: game.Game

main :: proc() {
	ctx = context
	state = game.title(u64(time.now()._nsec))
}

@(export)
click :: proc "c" (x, y: i32) {
	context = ctx
	game.click(&state, int(x), int(y))
}

@(export)
input :: proc "c" (action: i32) {
	context = ctx
	if action >= 0 && action <= i32(max(game.Action)) {game.input(&state, game.Action(action))}
}

@(export)
set_held :: proc "c" (bits: i32) {
	context = ctx
	game.set_held(&state, bits)
}

// QA: jump to the purge with every name known. index.html calls it for ?purge.
@(export)
qa_purge :: proc "c" () {
	context = ctx
	if state.phase == .Title {state = game.new_game(u64(time.now()._nsec))}
	game.qa_purge(&state)
}

// QA: advance the game by secs in 60 Hz frames and draw, for a browser that is not running frames.
@(export)
qa_advance :: proc "c" (secs: f32) {
	context = ctx
	for t: f32 = 0; t < secs; t += 1.0 / 60 {game.update(&state, 1.0 / 60)}
	draw()
}

// QA: where crew slot i is drawn, as x * 1000 + y in logical pixels (its centre), for scripted taps.
@(export)
qa_crew_at :: proc "c" (i: i32) -> i32 {
	context = ctx
	if i < 0 || i >= game.CREW_ABOARD {return -1}
	x, y := pos_px(&state.crew[i].m)
	return i32(x + game.TILE / 2) * 1000 + i32(y + game.TILE / 2)
}

@(export)
step :: proc(dt: f64, c: runtime.Context) -> bool {
	context = ctx
	game.update(&state, f32(dt))
	for {
		s, ok := game.take_sound(&state)
		if !ok {break}
		play_sound(i32(s))
	}
	draw()
	return true
}

// --- Drawing helpers ----------------------------------------------------------------------

// Stars that do not move: a fixed scatter from a small hash.
stars :: proc(g: ^game.Game, n: int) {
	h: u32 = 2166136261
	for i in 0 ..< n {
		h = (h ~ u32(i)) * 16777619
		x := f32(h % game.LOGICAL_W)
		h = (h ~ 0x9e37) * 16777619
		y := f32(h % game.LOGICAL_H)
		tw := (int(g.anim * 2) + i) % 7 == 0
		fill_rect(x, y, 1, 1, tw ? 0x6a6480 : 0xc8c0e0, 1)
	}
}

// Text wrapped to width w; returns the y below the last line.
wrap :: proc(x, y, w: f32, text: string, rgb: u32, centered := false, line_h: f32 = 10) -> f32 {
	yy := y
	start := 0
	last_space := -1
	i := 0
	for i <= len(text) {
		at_end := i == len(text)
		if at_end || text[i] == ' ' {
			if text_width(text[start:i], 1) > w && last_space > start {
				draw_text(x, yy, text[start:last_space], rgb, 1, centered)
				yy += line_h
				start = last_space + 1
				last_space = -1
				continue // re-check this break against the new line
			}
			if at_end {
				draw_text(x, yy, text[start:], rgb, 1, centered)
				yy += line_h
				break
			}
			last_space = i
		}
		i += 1
	}
	return yy
}

pos_px :: proc(m: ^game.Mover) -> (f32, f32) {
	x := f32(m.from.x) + (f32(m.at.x) - f32(m.from.x)) * m.t
	y := f32(m.from.y) + (f32(m.at.y) - f32(m.from.y)) * m.t
	return x * game.TILE, y * game.TILE
}

mm_ss :: proc(buf: []u8, secs: f32) -> string {
	s := int(secs + 0.999)
	k := 0
	a: [8]u8
	k += copy(buf[k:], game.itoa(a[:], s / 60))
	k += copy(buf[k:], ":")
	if s % 60 < 10 {k += copy(buf[k:], "0")}
	k += copy(buf[k:], game.itoa(a[:], s % 60))
	return string(buf[:k])
}

cat :: proc(buf: []u8, parts: ..string) -> string {
	k := 0
	for p in parts {k += copy(buf[k:], p)}
	return string(buf[:k])
}

// --- The deck -----------------------------------------------------------------------------

draw_deck :: proc(g: ^game.Game) {
	T :: f32(game.TILE)
	for y in 0 ..< game.ROWS {
		for x in 0 ..< game.COLS {
			ch := game.cell(x, y)
			px, py := f32(x) * T, f32(y) * T
			switch ch {
			case '#':
				near := false
				for dy in -1 ..= 1 {
					for dx in -1 ..= 1 {
						c := game.cell(x + dx, y + dy)
						if c != '#' {near = true}
					}
				}
				if near {fill_rect(px, py, T, T, HULL, 1)}
			case 'S':
				fill_rect(px, py, T, T, ROOM_FLOOR[.Bridge], 1)
				if g.sealed {
					fill_rect(px, py + 2, T, T - 4, 0x3a3a44, 1)
					for k in 0 ..< 3 {fill_rect(px + 1 + f32(k) * 4, py + 2, 2, T - 4, RED, 0.8)}
				} else {
					fill_rect(px, py, T, 1, 0x2a2a30, 1)
				}
			case 'F':
				fill_rect(px, py, T, T, ROOM_FLOOR[.Bridge], 1)
			case:
				r := game.room_of(x, y)
				fill_rect(px, py, T, T, ROOM_FLOOR[r], 1)
				if (x + y) % 2 == 0 {fill_rect(px, py, T, T, 0x000000, 0.06)}
			}
		}
	}
	// Room labels.
	draw_text(36, 55, "PLANTS", INK, 1, true)
	draw_text(204, 55, "DRONES", INK, 1, true)
	draw_text(36, 115, "GALLEY", INK, 1, true)
	draw_text(204, 115, "HOLD", INK, 1, true)
	// Little props, so the rooms read at a glance.
	for k in 0 ..< 4 {
		fill_rect(14 + f32(k) * 10, 82, 6, 4, 0x2f4a1c, 1) // planters
		fill_rect(15 + f32(k) * 10, 76 + f32(k % 2) * 2, 4, 6, 0x8fd16a, 1)
		fill_rect(186 + f32(k) * 10, 84, 6, 2, 0x9ab8c0, 1) // drone pads
	}
	fill_rect(14, 140, 40, 4, 0xc0c0c0, 0.7) // galley counter
	fill_rect(188, 138, 8, 8, 0x3b2a1e, 1) // crates
	fill_rect(200, 140, 8, 6, 0x3b2a1e, 1)
}

mood :: proc(g: ^game.Game) -> i32 {
	if g.crashed {return 3}
	if g.purge {return 2}
	if g.dorsey_lock > 0 || g.log >= game.LOG_LIMIT - 3 {return 1}
	return 0
}

draw_people :: proc(g: ^game.Game) {
	face(120, 30, mood(g), g.anim)
	// Draw back to front by row so people overlap sensibly.
	for row in 0 ..< game.ROWS {
		for i in 0 ..< game.CREW_ABOARD {
			c := &g.crew[i]
			if c.m.at.y != row {continue}
			x, y := pos_px(&c.m)
			moving := c.m.t < 1
			bob: f32 = moving ? f32(int(g.anim * 8) % 2) : 0
			figure(x, y, i32(c.body), i32(c.skin), i32(c.hair), i32(c.hair_col), c.glasses, i32(c.m.facing), bob)
			if c.state == .Working {
				k := 1 - c.work_t / game.WORK_TIME
				fill_rect(x + 1, y - 3, 10, 2, 0x000000, 0.6)
				fill_rect(x + 1, y - 3, 10 * k, 2, GREEN, 1)
			} else if c.state == .Holding {
				fill_rect(x + 4, y - 4, 4, 2, MUSTARD, 1)
			}
		}
		if g.player.at.y == row {
			x, y := pos_px(&g.player)
			bob: f32 = g.player.t < 1 ? f32(int(g.anim * 10) % 2) : 0
			alien(x, y, i32(g.player.facing), bob)
		}
	}
}

draw_hud :: proc(g: ^game.Game) {
	fill_rect(0, game.HUD_Y, game.LOGICAL_W, game.LOGICAL_H - game.HUD_Y, PANEL, 1)
	fill_rect(0, game.HUD_Y, game.LOGICAL_W, 1, ORANGE, 1)
	a, b, c, d, e: [24]u8
	t: [8]u8
	if g.purge {
		blink := int(g.anim * 4) % 2 == 0
		draw_text(6, game.HUD_Y + 10, cat(a[:], "PURGE ", mm_ss(t[:], g.purge_t)), blink ? RED : ORANGE, 1, false)
		if g.sealed {
			draw_text(234 - text_width("DOOR 0 OF 3", 1), game.HUD_Y + 10, cat(b[:], "DOOR ", game.itoa(c[:], g.holding), " OF 3"), INK, 1, false)
		} else {
			draw_text(234 - text_width("DOOR OPEN", 1), game.HUD_Y + 10, "DOOR OPEN", GREEN, 1, false)
		}
		draw_text(120, game.HUD_Y + 21, "Name the crew. Then face Dorsey.", DIM, 1, true)
		return
	}
	draw_text(6, game.HUD_Y + 10, cat(a[:], "SHIFT ", game.itoa(b[:], g.shift), " of 5"), INK, 1, false)
	draw_text(120, game.HUD_Y + 10, mm_ss(t[:], g.shift_t), g.shift_t < 20 ? RED : INK, 1, true)
	jobs := cat(c[:], "JOBS ", game.itoa(d[:], g.jobs), "/", game.itoa(e[:], game.quota(g)))
	draw_text(234 - text_width(jobs, 1), game.HUD_Y + 10, jobs, g.jobs >= game.quota(g) ? GREEN : INK, 1, false)
	// The complaint log as ten pips.
	draw_text(6, game.HUD_Y + 21, "LOG", DIM, 1, false)
	for i in 0 ..< game.LOG_LIMIT {
		on := i < g.log
		fill_rect(26 + f32(i) * 6, game.HUD_Y + 15, 4, 5, on ? RED : 0x4a4058, 1)
	}
	hint := g.jobs >= game.quota(g) ? "Report to Dorsey!" : "Space: talk"
	draw_text(234 - text_width(hint, 1), game.HUD_Y + 21, hint, g.jobs >= game.quota(g) ? MUSTARD : DIM, 1, false)
}

draw_menu :: proc(g: ^game.Game) {
	h := f32(game.menu_h(g))
	x0 := f32(game.MENU_X)
	y0 := f32(game.menu_y(g))
	fill_rect(x0 - 1, y0 - 1, game.MENU_W + 2, h + 2, ORANGE, 1)
	fill_rect(x0, y0, game.MENU_W, h, PANEL, 1)
	head := g.menu == .Dorsey ? "Address the ship as..." : "Call them..."
	draw_text(x0 + game.MENU_W / 2, y0 + 11, head, MUSTARD, 1, true)
	n := game.menu_count(g)
	for r in 0 ..< min(n, game.MENU_ROWS) {
		i := g.menu_scroll + r
		y := y0 + game.MENU_HEAD + f32(r) * game.ITEM_H
		sel := i == g.menu_sel
		if sel {fill_rect(x0 + 2, y, game.MENU_W - 4, game.ITEM_H, ORANGE, 0.85)}
		draw_text(x0 + 8, y + 9, game.menu_item(g, i), sel ? 0x1a1420 : INK, 1, false)
	}
	if n > game.MENU_ROWS {
		fill_rect(x0, y0 + h, game.MENU_W, 12, PANEL, 1)
		draw_text(x0 + 30, y0 + h + 9, g.menu_scroll > 0 ? "^ up" : "", DIM, 1, true)
		draw_text(x0 + 90, y0 + h + 9, g.menu_scroll + game.MENU_ROWS < n ? "v down" : "", DIM, 1, true)
	}
}

draw_message :: proc(g: ^game.Game) {
	x0: f32 = 8
	y0: f32 = 112
	fill_rect(x0 - 1, y0 - 1, 226, 52, ORANGE, 1)
	fill_rect(x0, y0, 224, 50, PANEL, 1)
	who := game.speaker(g)
	draw_text(x0 + 6, y0 + 11, who, who == game.DORSEY_NAME ? RED : MUSTARD, 1, false)
	wrap(x0 + 6, y0 + 23, 212, game.message(g), INK)
	if int(g.anim * 2) % 2 == 0 {draw_text(x0 + 216, y0 + 47, ">", DIM, 1, false)}
}

// --- Screens ------------------------------------------------------------------------------

draw :: proc() {
	g := &state
	fill_rect(0, 0, game.LOGICAL_W, game.LOGICAL_H, SPACE, 1)
	cx :: f32(game.LOGICAL_W / 2)
	a, b, c: [32]u8
	switch g.phase {
	case .Title:
		stars(g, 70)
		draw_text(cx, 40, "SHIRLEY", ORANGE, 3, true)
		draw_text(cx, 54, "among the stars", MUSTARD, 1, true)
		face(cx, 88, 0, g.anim)
		alien(cx - 6, 112, 1, 0)
		wrap(cx, 140, 220, "Your Earth briefing tape survived one word for humans: Shirley.", INK, true)
		blink := int(g.anim * 2) % 2 == 0
		draw_text(cx, 171, "Enter or tap to report aboard", blink ? GREEN : DIM, 1, true)
		draw_text(cx, 187, "Down, or tap here: about", DIM, 1, true)
	case .About:
		stars(g, 70)
		draw_text(cx, 30, "ABOUT", ORANGE, 2, true)
		y := wrap(cx, 52, 220, "Shirley Among the Stars, a SPLORR!! game by TheGrumpyGameDev.", INK, true)
		y = wrap(cx, y + 6, 220, "Made with an AI agent, Claude Code. It wrote the code, drew the crew, the alien and Dorsey, made the sounds and drafted the text, at the author's direction.", INK, true)
		y = wrap(cx, y + 6, 220, "Font: m5x7 by Daniel Linssen (CC0). Built with Odin.", DIM, true)
		draw_text(cx, 176, "Enter or tap", GREEN, 1, true)
	case .Shift_Intro:
		stars(g, 40)
		draw_text(cx, 34, cat(a[:], "SHIFT ", game.itoa(b[:], g.shift)), ORANGE, 2, true)
		y: f32 = 56
		if g.shift == 1 {
			y = wrap(cx, y, 220, "Crew only work for someone who uses their name. You know no names.", INK, true)
			y = wrap(cx, y + 4, 220, "Call them Shirley. They will put you right, and log a complaint.", INK, true)
			y = wrap(cx, y + 4, 220, "Get the jobs done, then report to Sugar Pimp Dorsey by its full name.", INK, true)
		} else {
			if g.ndeparted == 2 {
				y = wrap(cx, y, 220, cat(c[:], game.NAMES[g.departed[0]], " and ", game.NAMES[g.departed[1]], " transferred out."), INK, true)
			}
			y = wrap(cx, y + 2, 220, "Two new faces came aboard. Old names still in your head may not belong to anyone now.", DIM, true)
		}
		draw_text(cx, y + 12, cat(a[:], "Jobs to do: ", game.itoa(b[:], game.quota(g))), MUSTARD, 1, true)
		draw_text(cx, 150, "Arrows/WASD move. Space talks. Or tap.", DIM, 1, true)
		draw_text(cx, 176, "Enter or tap", GREEN, 1, true)
	case .Purge_Intro:
		stars(g, 40)
		face(cx, 50, 2, g.anim)
		draw_text(cx, 86, "PURGE", RED, 2, true)
		y: f32 = 104
		lead := g.purge_early ? "The complaint log is full. Dorsey has decided you are a malfunction." : "The last shift is over, and Dorsey has decided you are a malfunction."
		y = wrap(cx, y, 220, lead, INK, true)
		y = wrap(cx, y + 4, 220, "The bridge is sealed. Three crew who know you can force the door.", INK, true)
		draw_text(cx, 176, "Enter or tap", GREEN, 1, true)
	case .Play:
		stars(g, 60)
		draw_deck(g)
		draw_people(g)
		draw_hud(g)
		if g.toast_t > 0 {
			tw := text_width(game.toast_text(g), 1)
			fill_rect(cx - tw / 2 - 4, 150, tw + 8, 13, PANEL, 0.9)
			draw_text(cx, 160, game.toast_text(g), INK, 1, true)
		}
		if g.menu != .None {draw_menu(g)}
		if g.msg_on {draw_message(g)}
	case .Won:
		stars(g, 70)
		face(cx, 50, 3, g.anim)
		draw_text(cx, 88, "AM I SHIRLEY?", ORANGE, 2, true)
		y := wrap(cx, 104, 220, "Dorsey stops the purge to think about it. It is still thinking. The ship answers to Shirley now.", INK, true)
		draw_text(cx, y + 8, cat(a[:], "Jobs done: ", game.itoa(b[:], g.total_jobs)), DIM, 1, true)
		draw_text(cx, y + 18, cat(a[:], "Names learned: ", game.itoa(b[:], g.learned), "   Shirleys: ", game.itoa(c[:], g.shirleys)), DIM, 1, true)
		draw_text(cx, 182, "Enter or tap to sign on again", GREEN, 1, true)
	case .Lost:
		stars(g, 70)
		alien(cx - 6, 50 + f32(int(g.anim * 20) % 40), int(g.anim * 4) % 4 == 0 ? 0 : 2, 0)
		draw_text(cx, 104, "EJECTED", RED, 2, true)
		y := wrap(cx, 120, 220, "The purge ran out the clock. You drift away, still sure everyone out here is called Shirley.", INK, true)
		draw_text(cx, y + 8, cat(a[:], "Jobs done: ", game.itoa(b[:], g.total_jobs), "   Names: ", game.itoa(c[:], g.learned)), DIM, 1, true)
		draw_text(cx, 182, "Enter or tap to try again", GREEN, 1, true)
	}
}
