#+build !js
package game

import "core:testing"

playing :: proc(seed: u64 = 7) -> Game {
	g := new_game(seed)
	input(&g, .Confirm) // past the shift intro
	return g
}

// Put the player beside crew slot i, facing them, with nobody else near.
beside :: proc(g: ^Game, i: int) {
	for j in 0 ..< CREW_ABOARD {place(&g.crew[j].m, {1 + j % 4, 9 + j / 4})} // the galley, out of the way
	place(&g.crew[i].m, {9, 6})
	place(&g.player, {9, 7})
	g.player.facing = .Up
}

index_of_known :: proc(g: ^Game, name: int) -> int {
	for i in 0 ..< g.nknown {if g.known[i].name == name {return i + 1}}
	return -1
}

@(test)
every_floor_tile_reaches_the_corridor :: proc(t: ^testing.T) {
	g := playing()
	m: Mover
	for y in 0 ..< ROWS {
		for x in 0 ..< COLS {
			if !walkable(&g, x, y) {continue}
			testing.expectf(t, find_path(&g, {x, y}, {9, 7}, &m), "no path from %d,%d", x, y)
		}
	}
}

@(test)
sealing_cuts_off_the_bridge :: proc(t: ^testing.T) {
	g := playing()
	g.sealed = true
	m: Mover
	testing.expect(t, !find_path(&g, {9, 7}, {8, 1}, &m))
	g.sealed = false
	testing.expect(t, find_path(&g, {9, 7}, {8, 1}, &m))
}

@(test)
crew_names_and_looks_are_unique :: proc(t: ^testing.T) {
	for seed in u64(1) ..< 40 {
		g := playing(seed)
		for s in 0 ..< SHIFTS {
			for i in 0 ..< CREW_ABOARD {
				for j in i + 1 ..< CREW_ABOARD {
					testing.expect(t, g.crew[i].name != g.crew[j].name)
					testing.expect(t, !same_look(&g.crew[i], &g.crew[j]))
				}
			}
			if s < SHIFTS - 1 {new_shift(&g)}
		}
	}
}

@(test)
shirley_teaches_the_name_and_logs_a_complaint :: proc(t: ^testing.T) {
	g := playing()
	beside(&g, 0)
	try_talk(&g)
	testing.expect_value(t, g.menu, Menu.Crew)
	testing.expect_value(t, menu_item(&g, 0), "Shirley")
	choose(&g, 0)
	testing.expect(t, knows(&g, g.crew[0].name))
	testing.expect_value(t, g.log, 1)
	testing.expect(t, g.msg_on)
	testing.expect_value(t, speaker(&g), NAMES[g.crew[0].name])
}

@(test)
the_right_name_gets_the_job_done :: proc(t: ^testing.T) {
	g := playing()
	beside(&g, 0)
	learn(&g, g.crew[0].name)
	try_talk(&g)
	choose(&g, index_of_known(&g, g.crew[0].name))
	testing.expect_value(t, g.crew[0].state, Crew_State.Going)
	testing.expect_value(t, g.log, 0)
	dismiss(&g)
	for _ in 0 ..< 60 * 30 {update(&g, 1.0 / 60)}
	testing.expect(t, g.crew[0].job_done)
	testing.expect_value(t, g.jobs, 1)
}

@(test)
a_wrong_name_costs_two :: proc(t: ^testing.T) {
	g := playing()
	beside(&g, 0)
	learn(&g, g.crew[1].name)
	try_talk(&g)
	choose(&g, index_of_known(&g, g.crew[1].name))
	testing.expect_value(t, g.log, 2)
	testing.expect(t, g.crew[0].state != .Going)
	testing.expect_value(t, speaker(&g), "???")
}

@(test)
a_full_log_starts_the_purge :: proc(t: ^testing.T) {
	g := playing()
	beside(&g, 0)
	g.log = LOG_LIMIT - 1
	try_talk(&g)
	choose(&g, 0)
	dismiss(&g)
	testing.expect(t, g.purge)
	testing.expect(t, g.purge_early)
	testing.expect(t, g.sealed)
	testing.expect_value(t, g.phase, Phase.Purge_Intro)
}

@(test)
calling_dorsey_dorsey_locks_you_out :: proc(t: ^testing.T) {
	g := playing()
	place(&g.player, {9, 3})
	g.player.facing = .Up
	try_talk(&g)
	testing.expect_value(t, g.menu, Menu.Dorsey)
	choose(&g, 1)
	testing.expect_value(t, g.log, 2)
	dismiss(&g)
	try_talk(&g)
	testing.expect_value(t, g.menu, Menu.None)
}

@(test)
reporting_a_met_quota_ends_the_shift :: proc(t: ^testing.T) {
	g := playing()
	place(&g.player, {9, 3})
	g.player.facing = .Up
	g.jobs = quota(&g)
	try_talk(&g)
	choose(&g, 0)
	dismiss(&g)
	testing.expect_value(t, g.shift, 2)
	testing.expect_value(t, g.phase, Phase.Shift_Intro)
	testing.expect_value(t, g.ndeparted, TRANSFERS)
}

@(test)
departed_names_lapse_after_one_shift :: proc(t: ^testing.T) {
	g := playing()
	for i in 0 ..< CREW_ABOARD {learn(&g, g.crew[i].name)}
	new_shift(&g)
	gone := g.departed[0]
	testing.expect(t, knows(&g, gone)) // still in the list this shift, as a distractor
	new_shift(&g)
	testing.expect(t, !knows(&g, gone))
}

@(test)
the_last_shift_ends_in_the_purge :: proc(t: ^testing.T) {
	g := playing()
	for g.shift < SHIFTS {new_shift(&g)}
	end_shift(&g)
	testing.expect(t, g.purge)
	testing.expect(t, !g.purge_early)
}

@(test)
three_crew_open_the_door_and_shirley_wins :: proc(t: ^testing.T) {
	g := playing()
	qa_purge(&g)
	input(&g, .Confirm)
	for i in 0 ..< OVERRIDES_NEEDED {
		beside(&g, i)
		// keep the ones already sent where they are
		try_talk(&g)
		choose(&g, index_of_known(&g, g.crew[i].name))
		testing.expect_value(t, g.crew[i].state, Crew_State.Rushing)
		dismiss(&g)
		for _ in 0 ..< 60 * 10 {update(&g, 1.0 / 60)}
		testing.expect_value(t, g.crew[i].state, Crew_State.Holding)
	}
	testing.expect(t, !g.sealed)
	m: Mover
	testing.expect(t, find_path(&g, g.player.at, {9, 3}, &m))
	place(&g.player, {9, 3})
	g.player.facing = .Up
	try_talk(&g)
	choose(&g, 0) // the full name only costs time
	testing.expect(t, g.purge_t < PURGE_TIME - PURGE_PENALTY + 1)
	dismiss(&g)
	try_talk(&g)
	before := g.shirleys
	choose(&g, 2)
	dismiss(&g)
	testing.expect_value(t, g.phase, Phase.Won)
	testing.expect_value(t, g.shirleys, before + 1) // calling Dorsey Shirley counts
}

@(test)
the_purge_clock_running_out_loses :: proc(t: ^testing.T) {
	g := playing()
	qa_purge(&g)
	input(&g, .Confirm)
	for _ in 0 ..< 60 * 90 {update(&g, 1.0 / 60)}
	testing.expect_value(t, g.phase, Phase.Lost)
}

@(test)
a_shift_times_out_with_a_complaint :: proc(t: ^testing.T) {
	g := playing()
	for _ in 0 ..< 60 * 160 {
		update(&g, 1.0 / 60)
		if g.msg_on {break}
	}
	testing.expect(t, g.msg_on)
	testing.expect_value(t, g.log, 2)
	dismiss(&g)
	testing.expect_value(t, g.shift, 2)
}

@(test)
tapping_a_distant_crew_member_walks_over_and_talks :: proc(t: ^testing.T) {
	g := playing()
	for j in 0 ..< CREW_ABOARD {place(&g.crew[j].m, {1 + j % 4, 9 + j / 4})}
	for j in 0 ..< CREW_ABOARD {g.crew[j].idle_t = 99}
	place(&g.player, {9, 7})
	c := g.crew[0].m.at
	click(&g, c.x * TILE + 4, c.y * TILE + 4)
	for _ in 0 ..< 60 * 5 {
		update(&g, 1.0 / 60)
		if g.menu != .None {break}
	}
	testing.expect_value(t, g.menu, Menu.Crew)
	testing.expect_value(t, g.menu_crew, 0)
}

@(test)
about_opens_from_the_title_and_goes_back :: proc(t: ^testing.T) {
	g := title(7)
	input(&g, .Down)
	testing.expect_value(t, g.phase, Phase.About)
	input(&g, .Down) // nothing further down
	testing.expect_value(t, g.phase, Phase.About)
	input(&g, .Back)
	testing.expect_value(t, g.phase, Phase.Title)
	click(&g, LOGICAL_W / 2, ABOUT_Y)
	testing.expect_value(t, g.phase, Phase.About)
	click(&g, LOGICAL_W / 2, ABOUT_Y) // a tap anywhere closes it
	testing.expect_value(t, g.phase, Phase.Title)
	click(&g, LOGICAL_W / 2, ABOUT_Y - 1) // above the line starts the game
	testing.expect_value(t, g.phase, Phase.Shift_Intro)
}
