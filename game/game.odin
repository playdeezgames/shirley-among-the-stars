// Shirley Among the Stars: rules and state. No drawing and no JS; the web layer reads this and draws it.
//
// You are an alien exchange officer on a 1970s-styled deep-space hauler. Your briefing tape was damaged
// and taught you one word for addressing humans: "Shirley". Crew only do a job for someone who uses
// their real name, and the only way to learn a name is to call them Shirley and be corrected. Every
// correction goes in the complaint log. Sugar Pimp Dorsey, the ship's master intelligence, answers only
// to its full name. When the log fills, or the last shift ends, Dorsey seals the bridge and starts a
// purge; crew who know you open the door, and calling Dorsey "Shirley" crashes it.
// Design record: DESIGN.md (which rules are the user's and which are provisional).
package game

LOGICAL_W :: 240
LOGICAL_H :: 192
TILE :: 12
COLS :: 20
ROWS :: 14
HUD_Y :: ROWS * TILE // 168: the HUD strip below the deck

// Tuning (provisional, first playable December 6, 2026).
SHIFTS :: 5
SHIFT_TIME :: 150.0 // seconds a shift lasts
CREW_ABOARD :: 5
TRANSFERS :: 2 // crew who leave (and are replaced) at each shift change after the first
WORK_TIME :: 6.0 // seconds a crew member works at their job
LOG_LIMIT :: 10 // complaints before Dorsey starts the purge early
PURGE_TIME :: 80.0
PURGE_PENALTY :: 10.0 // seconds lost when Dorsey is addressed any way but Shirley during the purge
OVERRIDES_NEEDED :: 3 // crew at the bridge door to open it
LOCK_TIME :: 3.0 // seconds Dorsey ignores you after being called "Dorsey"
PLAYER_SPEED :: 8.0 // tiles per second
CREW_SPEED :: 4.0
PATH_MAX :: 96
MAX_KNOWN :: 16
MAX_DT :: 0.05

QUOTAS := [SHIFTS]int{3, 3, 4, 4, 5}

// The deck. '#' hull, 'F' Dorsey's face (solid), 'S' the bridge door (sealed during the purge),
// '+' a doorway. Floor letters name the room: b bridge, g greenhouse, d drone bay, k galley, h hold,
// c corridor.
MAP := [ROWS]string {
	"####################",
	"#######bbbbbb#######",
	"#######bbFFbb#######",
	"#######bbbbbb#######",
	"#gggg####SS####dddd#",
	"#gggg#cccccccc#dddd#",
	"#gggg+cccccccc+dddd#",
	"#gggg#cccccccc#dddd#",
	"######cccccccc######",
	"#kkkk#cccccccc#hhhh#",
	"#kkkk+cccccccc+hhhh#",
	"#kkkk#cccccccc#hhhh#",
	"#kkkk##########hhhh#",
	"####################",
}

Room :: enum i32 {
	None,
	Bridge,
	Greenhouse,
	Drones,
	Galley,
	Hold,
	Corridor,
}

WORK_ROOMS := [4]Room{.Greenhouse, .Drones, .Galley, .Hold}
TASK_VERB := [Room]string {
	.None       = "",
	.Bridge     = "",
	.Greenhouse = "water the greenhouse",
	.Drones     = "fix the drones",
	.Galley     = "cook in the galley",
	.Hold       = "vent the hold",
	.Corridor   = "",
}

// Crew names: original, 1970s-flavoured, and never "Shirley".
NAMES := [?]string {
	"Gus", "Hal", "Dot", "Merv", "Lorna", "Vic", "Bev", "Irv", "Wanda", "Earl", "Fay", "Sid",
	"Opal", "Lyle", "June", "Ned", "Myrna", "Clem", "Dolores", "Rudy", "Gert", "Vern", "Edie", "Mort",
}

// Looks: indices the web layer turns into colours and shapes.
BODIES :: 6
SKINS :: 4
HAIRS :: 5 // bald, cap, beehive, headband, visor
HAIR_COLOURS :: 5

DORSEY_NAME :: "SUGAR PIMP DORSEY"
DORSEY_ITEMS := [3]string{"Sugar Pimp Dorsey", "Dorsey", "Shirley"}

// Order must match SOUNDS in web/index.html.
Sound :: enum i32 {
	Talk,
	Shirley,
	Learn,
	Assign,
	Job_Done,
	Complaint,
	Wrong,
	Dorsey,
	Alarm,
	Door,
	Win,
	Lose,
	Tick,
}

// Keyboard and gamepad presses; the page maps keys and buttons to these. Held directions also arrive
// through set_held as a bit set (1 left, 2 right, 4 up, 8 down).
Action :: enum i32 {
	Up,
	Down,
	Left,
	Right,
	Confirm,
	Back,
}

Dir :: enum i32 {
	Down,
	Up,
	Left,
	Right,
}

Phase :: enum {
	Title,
	About, // credits and the AI statement, from the title
	Shift_Intro,
	Purge_Intro,
	Play,
	Won,
	Lost,
}

Menu :: enum {
	None,
	Crew,
	Dorsey,
}

// What happens when the current message is dismissed.
Then :: enum {
	None,
	End_Shift,
	Win,
}

Crew_State :: enum {
	Wander,
	Going, // walking to the job
	Working,
	Rushing, // purge: walking to the bridge door
	Holding, // purge: holding the door override
}

Pos :: struct {
	x, y: int,
}

Mover :: struct {
	at, from: Pos, // at is the tile it occupies or is stepping into; from is the tile it left
	t:        f32, // 0..1 progress from `from` to `at`
	facing:   Dir,
	path:     [PATH_MAX]Pos,
	npath:    int,
	ipath:    int,
}

Crew :: struct {
	m:        Mover,
	name:     int,
	body:     int,
	skin:     int,
	hair:     int,
	hair_col: int,
	glasses:  bool,
	task:     Room,
	job_done: bool,
	state:    Crew_State,
	work_t:   f32,
	idle_t:   f32,
}

Known :: struct {
	name: int,
	gone: int, // 0 while aboard; else the shift they left (the name lapses at the next shift change)
}

Rng :: struct {
	s: u64,
}

Game :: struct {
	phase:        Phase,
	rng:          Rng,
	anim:         f32, // seconds, for bobbing and blinking
	shift:        int, // 1..SHIFTS
	shift_t:      f32,
	jobs:         int, // done this shift
	log:          int, // complaints
	crew:         [CREW_ABOARD]Crew,
	used:         [len(NAMES)]bool, // names ever aboard, so nobody repeats
	known:        [MAX_KNOWN]Known,
	nknown:       int,
	departed:     [TRANSFERS]int, // names that left at the start of this shift, for the intro
	ndeparted:    int,
	player:       Mover,
	held:         i32,
	auto_talk:    bool, // talk to auto_target when the tapped path ends
	auto_crew:    int, // -1 for Dorsey
	auto_tries:   int,
	menu:         Menu,
	menu_crew:    int,
	menu_sel:     int,
	menu_scroll:  int,
	msg_on:       bool,
	msg:          [160]u8,
	msg_len:      int,
	who:          [24]u8,
	who_len:      int,
	then:         Then,
	toast:        [48]u8,
	toast_len:    int,
	toast_t:      f32,
	dorsey_lock:  f32,
	purge:        bool,
	purge_early:  bool,
	purge_t:      f32,
	sealed:       bool,
	overrides:    int, // crew sent to the door (and so their spot); the door opens at OVERRIDES_NEEDED holding
	holding:      int,
	crashed:      bool, // Dorsey after "Shirley"
	// Totals for the end screen.
	total_jobs:   int,
	shirleys:     int,
	learned:      int,
	sounds:       [16]Sound,
	nsounds:      int,
}

// --- Randomness ---------------------------------------------------------------------------

// splitmix64: every random choice goes through this, so a seed replays exactly.
next :: proc(r: ^Rng) -> u64 {
	r.s += 0x9E3779B97F4A7C15
	z := r.s
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	return z ~ (z >> 31)
}

below :: proc(r: ^Rng, n: int) -> int {
	return int(next(r) % u64(max(n, 1)))
}

unit :: proc(r: ^Rng) -> f32 {
	return f32(next(r) >> 40) / f32(1 << 24)
}

// --- Sounds, messages ---------------------------------------------------------------------

sound :: proc(g: ^Game, s: Sound) {
	if g.nsounds < len(g.sounds) {
		g.sounds[g.nsounds] = s
		g.nsounds += 1
	}
}

take_sound :: proc(g: ^Game) -> (s: Sound, ok: bool) {
	if g.nsounds == 0 {return}
	s = g.sounds[0]
	for i in 1 ..< g.nsounds {g.sounds[i - 1] = g.sounds[i]}
	g.nsounds -= 1
	return s, true
}

say :: proc(g: ^Game, who: string, parts: ..string) {
	g.who_len = copy(g.who[:], who)
	k := 0
	for p in parts {k += copy(g.msg[k:], p)}
	g.msg_len = k
	g.msg_on = true
}

toast :: proc(g: ^Game, parts: ..string) {
	k := 0
	for p in parts {k += copy(g.toast[k:], p)}
	g.toast_len = k
	g.toast_t = 2.5
}

message :: proc(g: ^Game) -> string {return string(g.msg[:g.msg_len])}
speaker :: proc(g: ^Game) -> string {return string(g.who[:g.who_len])}
toast_text :: proc(g: ^Game) -> string {return string(g.toast[:g.toast_len])}

// A small number as text, in a caller's buffer.
itoa :: proc(buf: []u8, n: int) -> string {
	tmp: [16]u8
	i := len(tmp)
	v := max(n, 0)
	if v == 0 {
		i -= 1
		tmp[i] = '0'
	}
	for v > 0 && i > 0 {
		i -= 1
		tmp[i] = u8('0' + v % 10)
		v /= 10
	}
	k := copy(buf, tmp[i:])
	return string(buf[:k])
}

// --- The deck -----------------------------------------------------------------------------

cell :: proc(x, y: int) -> u8 {
	if x < 0 || y < 0 || x >= COLS || y >= ROWS {return '#'}
	return MAP[y][x]
}

room_of :: proc(x, y: int) -> Room {
	switch cell(x, y) {
	case 'b', 'S': return .Bridge
	case 'g': return .Greenhouse
	case 'd': return .Drones
	case 'k': return .Galley
	case 'h': return .Hold
	case 'c', '+': return .Corridor
	}
	return .None
}

walkable :: proc(g: ^Game, x, y: int) -> bool {
	switch cell(x, y) {
	case '#', 'F': return false
	case 'S': return !g.sealed
	}
	return true
}

is_face :: proc(x, y: int) -> bool {return cell(x, y) == 'F'}

dir_vec :: proc(d: Dir) -> Pos {
	switch d {
	case .Down: return {0, 1}
	case .Up: return {0, -1}
	case .Left: return {-1, 0}
	case .Right: return {1, 0}
	}
	return {}
}

adjacent :: proc(a, b: Pos) -> bool {
	return abs(a.x - b.x) + abs(a.y - b.y) == 1
}

random_tile_in :: proc(g: ^Game, room: Room) -> (Pos, bool) {
	for _ in 0 ..< 400 {
		p := Pos{below(&g.rng, COLS), below(&g.rng, ROWS)}
		if room_of(p.x, p.y) == room && walkable(g, p.x, p.y) && cell(p.x, p.y) != 'S' {return p, true}
	}
	return {}, false
}

// Breadth-first path from `from` to `goal` (or, with next_to, to any walkable tile beside goal).
// Fills m's path; returns false when there is no way.
find_path :: proc(g: ^Game, from, goal: Pos, m: ^Mover, next_to := false) -> bool {
	is_goal :: proc(g: ^Game, p, goal: Pos, next_to: bool) -> bool {
		return next_to ? adjacent(p, goal) : p == goal
	}
	if is_goal(g, from, goal, next_to) {
		m.npath = 0
		m.ipath = 0
		return true
	}
	seen: [ROWS][COLS]bool
	prev: [ROWS][COLS]Pos
	queue: [ROWS * COLS]Pos
	head, tail := 0, 0
	queue[tail] = from
	tail += 1
	seen[from.y][from.x] = true
	dirs := [4]Pos{{0, 1}, {0, -1}, {-1, 0}, {1, 0}}
	end := Pos{-1, -1}
	for head < tail {
		p := queue[head]
		head += 1
		if is_goal(g, p, goal, next_to) {
			end = p
			break
		}
		for d in dirs {
			n := Pos{p.x + d.x, p.y + d.y}
			if n.x < 0 || n.y < 0 || n.x >= COLS || n.y >= ROWS {continue}
			if seen[n.y][n.x] || !walkable(g, n.x, n.y) {continue}
			seen[n.y][n.x] = true
			prev[n.y][n.x] = p
			queue[tail] = n
			tail += 1
		}
	}
	if end.x < 0 {return false}
	rev: [ROWS * COLS]Pos
	n := 0
	for p := end; p != from; p = prev[p.y][p.x] {
		rev[n] = p
		n += 1
	}
	if n > PATH_MAX {return false}
	for i in 0 ..< n {m.path[i] = rev[n - 1 - i]}
	m.npath = n
	m.ipath = 0
	return true
}

face_toward :: proc(m: ^Mover, p: Pos) {
	dx, dy := p.x - m.at.x, p.y - m.at.y
	if abs(dx) >= abs(dy) && dx != 0 {
		m.facing = dx < 0 ? .Left : .Right
	} else if dy != 0 {
		m.facing = dy < 0 ? .Up : .Down
	}
}

step_to :: proc(m: ^Mover, n: Pos) {
	face_toward(m, n)
	m.from = m.at
	m.at = n
	m.t = 0
}

arrived :: proc(m: ^Mover) -> bool {return m.t >= 1 && m.ipath >= m.npath}

stop :: proc(m: ^Mover) {m.ipath = m.npath}

place :: proc(m: ^Mover, p: Pos) {
	m.at = p
	m.from = p
	m.t = 1
	stop(m)
}

mover_update :: proc(g: ^Game, m: ^Mover, dt, speed: f32) {
	if m.t < 1 {m.t = min(1, m.t + dt * speed)}
	if m.t >= 1 && m.ipath < m.npath {
		n := m.path[m.ipath]
		if !walkable(g, n.x, n.y) {
			stop(m) // a door sealed in front of it
			return
		}
		m.ipath += 1
		step_to(m, n)
	}
}

// --- Crew and names -----------------------------------------------------------------------

knows :: proc(g: ^Game, name: int) -> bool {
	for i in 0 ..< g.nknown {if g.known[i].name == name {return true}}
	return false
}

learn :: proc(g: ^Game, name: int) {
	if knows(g, name) {return}
	if g.nknown == MAX_KNOWN {
		for i in 1 ..< MAX_KNOWN {g.known[i - 1] = g.known[i]} // drop the oldest
		g.nknown -= 1
	}
	g.known[g.nknown] = {name = name}
	g.nknown += 1
	g.learned += 1
}

same_look :: proc(a, b: ^Crew) -> bool {
	return a.body == b.body && a.hair == b.hair && a.hair_col == b.hair_col
}

// Fill slot i with a stranger: a name never used aboard and a look nobody aboard shares.
new_crew :: proc(g: ^Game, i: int) {
	c := &g.crew[i]
	c^ = {}
	for {
		n := below(&g.rng, len(NAMES))
		if !g.used[n] {
			c.name = n
			g.used[n] = true
			break
		}
	}
	for _ in 0 ..< 200 {
		c.body = below(&g.rng, BODIES)
		c.hair = below(&g.rng, HAIRS)
		c.hair_col = below(&g.rng, HAIR_COLOURS)
		clash := false
		for j in 0 ..< CREW_ABOARD {
			if j != i && same_look(c, &g.crew[j]) {clash = true}
		}
		if !clash {break}
	}
	c.skin = below(&g.rng, SKINS)
	c.glasses = below(&g.rng, 3) == 0
}

wander :: proc(g: ^Game, c: ^Crew) {
	c.state = .Wander
	c.idle_t = 0.5 + unit(&g.rng) * 2.5
}

// --- Game flow ----------------------------------------------------------------------------

title :: proc(seed: u64) -> Game {
	g: Game
	g.rng.s = seed
	g.phase = .Title
	return g
}

new_game :: proc(seed: u64) -> Game {
	g: Game
	g.rng.s = seed
	for i in 0 ..< CREW_ABOARD {
		g.crew[i].body = -1 // so the look check ignores empty slots
		g.crew[i].hair = -1
	}
	for i in 0 ..< CREW_ABOARD {new_crew(&g, i)}
	new_shift(&g)
	return g
}

new_shift :: proc(g: ^Game) {
	g.shift += 1
	g.jobs = 0
	g.shift_t = SHIFT_TIME
	g.ndeparted = 0

	// Names of crew who left at an earlier change lapse now.
	k := 0
	for i in 0 ..< g.nknown {
		if g.known[i].gone == 0 || g.known[i].gone >= g.shift {
			g.known[k] = g.known[i]
			k += 1
		}
	}
	g.nknown = k

	if g.shift > 1 {
		replaced: [CREW_ABOARD]bool
		for _ in 0 ..< TRANSFERS {
			i := below(&g.rng, CREW_ABOARD)
			for replaced[i] {i = (i + 1) % CREW_ABOARD}
			replaced[i] = true
			old := g.crew[i].name
			g.departed[g.ndeparted] = old
			g.ndeparted += 1
			for j in 0 ..< g.nknown {if g.known[j].name == old {g.known[j].gone = g.shift}}
			new_crew(g, i)
		}
	}

	for i in 0 ..< CREW_ABOARD {
		c := &g.crew[i]
		c.task = WORK_ROOMS[below(&g.rng, len(WORK_ROOMS))]
		c.job_done = false
		rooms := [5]Room{.Greenhouse, .Drones, .Galley, .Hold, .Corridor}
		p, _ := random_tile_in(g, rooms[below(&g.rng, len(rooms))])
		place(&c.m, p)
		wander(g, c)
	}
	place(&g.player, {9, 7})
	g.player.facing = .Up
	g.menu = .None
	g.msg_on = false
	g.auto_talk = false
	g.dorsey_lock = 0
	g.phase = .Shift_Intro
}

quota :: proc(g: ^Game) -> int {return QUOTAS[clamp(g.shift - 1, 0, SHIFTS - 1)]}

end_shift :: proc(g: ^Game) {
	if g.shift >= SHIFTS {
		start_purge(g, false)
	} else {
		new_shift(g)
	}
}

start_purge :: proc(g: ^Game, early: bool) {
	g.purge = true
	g.purge_early = early
	g.purge_t = PURGE_TIME
	g.sealed = true
	g.overrides = 0
	g.holding = 0
	if room_of(g.player.at.x, g.player.at.y) == .Bridge {place(&g.player, {9, 6})}
	for i in 0 ..< CREW_ABOARD {
		c := &g.crew[i]
		if room_of(c.m.at.x, c.m.at.y) == .Bridge {
			p, _ := random_tile_in(g, .Corridor)
			place(&c.m, p)
		}
		stop(&c.m)
		wander(g, c)
	}
	g.menu = .None
	g.auto_talk = false
	g.phase = .Purge_Intro
	sound(g, .Alarm)
}

add_complaint :: proc(g: ^Game, n: int) {
	if g.purge {return} // the log no longer matters
	g.log += n
	sound(g, .Complaint)
}

dismiss :: proc(g: ^Game) {
	g.msg_on = false
	then := g.then
	g.then = .None
	switch then {
	case .None:
	case .End_Shift:
		end_shift(g)
		return
	case .Win:
		g.phase = .Won
		sound(g, .Win)
		return
	}
	if g.phase == .Play && !g.purge && g.log >= LOG_LIMIT {start_purge(g, true)}
}

// --- Talking ------------------------------------------------------------------------------

// Who the player would talk to now: the crew member or face in front, else anyone beside them.
// Returns kind .None when nobody is in reach; idx is the crew slot.
talk_target :: proc(g: ^Game) -> (kind: Menu, idx: int) {
	p := g.player.at
	f := p
	d := dir_vec(g.player.facing)
	f.x += d.x
	f.y += d.y
	for i in 0 ..< CREW_ABOARD {if g.crew[i].m.at == f {return .Crew, i}}
	if is_face(f.x, f.y) {return .Dorsey, -1}
	for i in 0 ..< CREW_ABOARD {
		a := g.crew[i].m.at
		if a == p || adjacent(a, p) {return .Crew, i}
	}
	dirs := [4]Pos{{0, 1}, {0, -1}, {-1, 0}, {1, 0}}
	for dd in dirs {if is_face(p.x + dd.x, p.y + dd.y) {return .Dorsey, -1}}
	return .None, 0
}

open_talk :: proc(g: ^Game, kind: Menu, idx: int) {
	switch kind {
	case .None:
		return
	case .Crew:
		c := &g.crew[idx]
		face_toward(&g.player, c.m.at)
		face_toward(&c.m, g.player.at)
		stop(&c.m)
		g.menu_crew = idx
	case .Dorsey:
		if g.dorsey_lock > 0 {
			toast(g, "Dorsey is not listening.")
			return
		}
		g.menu_crew = -1
	}
	g.menu = kind
	g.menu_sel = 0
	g.menu_scroll = 0
	sound(g, .Talk)
}

try_talk :: proc(g: ^Game) {
	kind, idx := talk_target(g)
	if kind == .None {
		toast(g, "Nobody to talk to here.")
		return
	}
	open_talk(g, kind, idx)
}

menu_count :: proc(g: ^Game) -> int {
	switch g.menu {
	case .Crew: return 1 + g.nknown
	case .Dorsey: return len(DORSEY_ITEMS)
	case .None:
	}
	return 0
}

menu_item :: proc(g: ^Game, i: int) -> string {
	switch g.menu {
	case .Crew: return i == 0 ? "Shirley" : NAMES[g.known[i - 1].name]
	case .Dorsey: return DORSEY_ITEMS[i]
	case .None:
	}
	return ""
}

choose :: proc(g: ^Game, item: int) {
	kind := g.menu
	g.menu = .None
	switch kind {
	case .None:
	case .Crew: choose_crew(g, g.menu_crew, item)
	case .Dorsey: choose_dorsey(g, item)
	}
}

choose_crew :: proc(g: ^Game, ci, item: int) {
	c := &g.crew[ci]
	me := NAMES[c.name]
	if item == 0 {
		g.shirleys += 1
		sound(g, .Shirley)
		if knows(g, c.name) {
			say(g, me, "I told you already. Don't call me Shirley. It's ", me, ".")
		} else {
			learn(g, c.name)
			sound(g, .Learn)
			say(g, me, "Don't call me Shirley. It's ", me, ".")
		}
		add_complaint(g, 1)
		resume(g, c)
		return
	}
	called := NAMES[g.known[item - 1].name]
	label := knows(g, c.name) ? me : "???"
	if g.known[item - 1].name != c.name {
		sound(g, .Wrong)
		say(g, label, "Who's ", called, "? That's not me.")
		add_complaint(g, 2)
		resume(g, c)
		return
	}
	if g.purge {
		#partial switch c.state {
		case .Rushing, .Holding:
			say(g, me, "I'm on the door already!")
		case:
			spot := Pos{8 + g.overrides % 4, 5}
			g.overrides += 1
			if find_path(g, c.m.at, spot, &c.m) {
				c.state = .Rushing
				sound(g, .Assign)
				say(g, me, "A purge? I'll get on the bridge door!")
			} else {
				say(g, me, "I can't get to the bridge door from here!")
			}
		}
		return
	}
	if c.job_done {
		say(g, me, "Already did my bit this shift.")
	} else if c.state == .Going || c.state == .Working {
		say(g, me, "I'm on it, I'm on it.")
		resume(g, c)
	} else {
		p, ok := random_tile_in(g, c.task)
		if ok && find_path(g, c.m.at, p, &c.m) {
			c.state = .Going
			sound(g, .Assign)
			say(g, me, "Right. I'll ", TASK_VERB[c.task], ".")
		} else {
			say(g, me, "Can't get there.")
		}
	}
}

// After a talk, a crew member who was walking to their job carries on.
resume :: proc(g: ^Game, c: ^Crew) {
	if c.state == .Going {
		p, ok := random_tile_in(g, c.task)
		if !ok || !find_path(g, c.m.at, p, &c.m) {wander(g, c)}
	}
}

choose_dorsey :: proc(g: ^Game, item: int) {
	buf_a, buf_b, buf_c: [8]u8
	sound(g, .Dorsey)
	switch item {
	case 0: // the full name
		if g.purge {
			g.purge_t = max(0, g.purge_t - PURGE_PENALTY)
			say(g, DORSEY_NAME, "ACKNOWLEDGED. PURGE CONTINUES.")
		} else if g.jobs >= quota(g) {
			say(g, DORSEY_NAME, "QUOTA MET. SHIFT ", itoa(buf_a[:], g.shift), " ENDS.")
			g.then = .End_Shift
		} else {
			say(g, DORSEY_NAME, "JOBS: ", itoa(buf_b[:], g.jobs), " OF ", itoa(buf_c[:], quota(g)), ". CARRY ON.")
		}
	case 1: // "Dorsey"
		if g.purge {
			g.purge_t = max(0, g.purge_t - PURGE_PENALTY)
			say(g, DORSEY_NAME, "ADDRESS ME PROPERLY. PURGE CONTINUES.")
		} else {
			g.dorsey_lock = LOCK_TIME
			say(g, DORSEY_NAME, "ADDRESS ME PROPERLY. THAT IS A COMPLAINT.")
			add_complaint(g, 2)
		}
	case: // "Shirley"
		g.shirleys += 1
		if g.purge {
			g.crashed = true
			g.then = .Win
			say(g, DORSEY_NAME, "SHIRLEY? NO SUCH NAME. NO SUCH... WHO IS SHIRLEY? AM I SHIRLEY?")
		} else {
			say(g, DORSEY_NAME, "NO SHIRLEY ABOARD. LOGGED.")
			add_complaint(g, 2)
		}
	}
}

// --- Input --------------------------------------------------------------------------------

input :: proc(g: ^Game, a: Action) {
	switch g.phase {
	case .About:
		if a == .Confirm || a == .Back {g.phase = .Title}
	case .Title, .Won, .Lost:
		if g.phase == .Title && a == .Down {
			g.phase = .About
			return
		}
		if a == .Confirm {
			g^ = new_game(next(&g.rng))
		}
	case .Shift_Intro, .Purge_Intro:
		if a == .Confirm {g.phase = .Play}
	case .Play:
		if g.msg_on {
			if a == .Confirm || a == .Back {dismiss(g)}
			return
		}
		if g.menu != .None {
			n := menu_count(g)
			#partial switch a {
			case .Up:
				g.menu_sel = (g.menu_sel + n - 1) % n
				sound(g, .Tick)
			case .Down:
				g.menu_sel = (g.menu_sel + 1) % n
				sound(g, .Tick)
			case .Confirm:
				choose(g, g.menu_sel)
			case .Back, .Left:
				g.menu = .None
				if g.menu_crew >= 0 && g.menu_crew < CREW_ABOARD {resume(g, &g.crew[g.menu_crew])}
			}
			keep_sel_visible(g)
			return
		}
		#partial switch a {
		case .Confirm:
			try_talk(g)
		case .Up:
			try_step(g, .Up)
		case .Down:
			try_step(g, .Down)
		case .Left:
			try_step(g, .Left)
		case .Right:
			try_step(g, .Right)
		}
	}
}

MENU_ROWS :: 7
MENU_W :: 120
MENU_X :: (LOGICAL_W - MENU_W) / 2
MENU_Y_CREW :: 24
MENU_Y_DORSEY :: 58 // below the face, so the showdown is visible
MENU_HEAD :: 16 // the "Call them..." line above the items
ITEM_H :: 12

keep_sel_visible :: proc(g: ^Game) {
	if g.menu_sel < g.menu_scroll {g.menu_scroll = g.menu_sel}
	if g.menu_sel >= g.menu_scroll + MENU_ROWS {g.menu_scroll = g.menu_sel - MENU_ROWS + 1}
}

menu_y :: proc(g: ^Game) -> int {return g.menu == .Dorsey ? MENU_Y_DORSEY : MENU_Y_CREW}

menu_h :: proc(g: ^Game) -> int {
	return MENU_HEAD + min(menu_count(g), MENU_ROWS) * ITEM_H + 4
}

set_held :: proc(g: ^Game, bits: i32) {
	g.held = bits
	if bits != 0 {g.auto_talk = false}
}

try_step :: proc(g: ^Game, d: Dir) {
	m := &g.player
	if !arrived(m) && m.ipath < m.npath {stop(m)} // a key cancels a tapped path
	if m.t < 1 {return}
	g.auto_talk = false
	m.facing = d
	v := dir_vec(d)
	n := Pos{m.at.x + v.x, m.at.y + v.y}
	if walkable(g, n.x, n.y) {step_to(m, n)}
}

ABOUT_Y :: 177 // the title's "About" line: a tap from here down opens it

// A tap or click in logical pixels.
click :: proc(g: ^Game, x, y: int) {
	switch g.phase {
	case .Title, .About, .Won, .Lost, .Shift_Intro, .Purge_Intro:
		if g.phase == .Title && y >= ABOUT_Y {
			input(g, .Down)
			return
		}
		input(g, .Confirm)
		return
	case .Play:
	}
	if g.msg_on {
		dismiss(g)
		return
	}
	if g.menu != .None {
		row := (y - menu_y(g) - MENU_HEAD) / ITEM_H
		inside := x >= MENU_X && x < MENU_X + MENU_W && y >= menu_y(g) + MENU_HEAD && row >= 0 && row < min(menu_count(g), MENU_ROWS)
		if inside {
			g.menu_sel = g.menu_scroll + row
			choose(g, g.menu_sel)
		} else if y >= menu_y(g) + menu_h(g) && y < menu_y(g) + menu_h(g) + 12 && menu_count(g) > MENU_ROWS {
			// The scroll arrows under a long list.
			if x < LOGICAL_W / 2 {g.menu_sel = max(0, g.menu_sel - MENU_ROWS)} else {g.menu_sel = min(menu_count(g) - 1, g.menu_sel + MENU_ROWS)}
			keep_sel_visible(g)
		} else {
			input(g, .Back)
		}
		return
	}
	if y >= HUD_Y {return}
	t := Pos{x / TILE, y / TILE}
	p := g.player.at
	// A crew member is hit where they are drawn (they may be mid-step), with a little slack.
	best, best_d := -1, f32(9 * 9)
	for i in 0 ..< CREW_ABOARD {
		m := &g.crew[i].m
		cx := (f32(m.from.x) + (f32(m.at.x) - f32(m.from.x)) * m.t) * TILE + TILE / 2
		cy := (f32(m.from.y) + (f32(m.at.y) - f32(m.from.y)) * m.t) * TILE + TILE / 2
		d := (cx - f32(x)) * (cx - f32(x)) + (cy - f32(y)) * (cy - f32(y))
		if d < best_d {
			best = i
			best_d = d
		}
	}
	if best >= 0 {
		i := best
		c := g.crew[i].m.at
		{
			if c == p || adjacent(c, p) {
				open_talk(g, .Crew, i)
			} else if find_path(g, p, c, &g.player, true) {
				g.auto_talk = true
				g.auto_crew = i
				g.auto_tries = 3
			}
			return
		}
	}
	if is_face(t.x, t.y) {
		if adjacent(t, p) {
			open_talk(g, .Dorsey, -1)
		} else if find_path(g, p, t, &g.player, true) {
			g.auto_talk = true
			g.auto_crew = -1
			g.auto_tries = 1
		}
		return
	}
	if walkable(g, t.x, t.y) {
		g.auto_talk = false
		find_path(g, p, t, &g.player)
	}
}

// --- The frame ----------------------------------------------------------------------------

update :: proc(g: ^Game, dt_in: f32) {
	dt := min(dt_in, MAX_DT)
	g.anim += dt
	if g.toast_t > 0 {g.toast_t -= dt}
	if g.phase != .Play || g.msg_on || g.menu != .None {return}

	if g.dorsey_lock > 0 {g.dorsey_lock -= dt}
	if g.purge {
		g.purge_t -= dt
		if g.purge_t <= 0 {
			g.purge_t = 0
			g.phase = .Lost
			sound(g, .Lose)
			return
		}
	} else {
		g.shift_t -= dt
		if g.shift_t <= 0 {
			g.shift_t = 0
			if g.jobs >= quota(g) {
				say(g, DORSEY_NAME, "SHIFT OVER. QUOTA MET.")
			} else {
				say(g, DORSEY_NAME, "SHIFT OVER. QUOTA MISSED. LOGGED.")
				add_complaint(g, 2)
			}
			sound(g, .Dorsey)
			g.then = .End_Shift
			return
		}
	}

	// The player: held directions step; a tapped path walks itself.
	if g.held != 0 && g.player.t >= 1 {
		switch {
		case g.held & 1 != 0: try_step(g, .Left)
		case g.held & 2 != 0: try_step(g, .Right)
		case g.held & 4 != 0: try_step(g, .Up)
		case g.held & 8 != 0: try_step(g, .Down)
		}
	}
	mover_update(g, &g.player, dt, PLAYER_SPEED)
	if g.auto_talk && arrived(&g.player) {
		g.auto_talk = false
		if g.auto_crew < 0 {
			kind, _ := talk_target(g)
			if kind == .Dorsey {open_talk(g, .Dorsey, -1)}
		} else {
			c := g.crew[g.auto_crew].m.at
			if c == g.player.at || adjacent(c, g.player.at) {
				open_talk(g, .Crew, g.auto_crew)
			} else if g.auto_tries > 0 && find_path(g, g.player.at, c, &g.player, true) {
				g.auto_tries -= 1
				g.auto_talk = true // they moved; follow
			}
		}
	}

	for i in 0 ..< CREW_ABOARD {
		c := &g.crew[i]
		mover_update(g, &c.m, dt, CREW_SPEED)
		switch c.state {
		case .Wander:
			if arrived(&c.m) {
				c.idle_t -= dt
				if c.idle_t <= 0 {
					rooms := [6]Room{.Greenhouse, .Drones, .Galley, .Hold, .Corridor, .Bridge}
					r := rooms[below(&g.rng, len(rooms))]
					if p, ok := random_tile_in(g, r); ok {find_path(g, c.m.at, p, &c.m)}
					c.idle_t = 0.8 + unit(&g.rng) * 2.5
				}
			}
		case .Going:
			if arrived(&c.m) {
				if room_of(c.m.at.x, c.m.at.y) == c.task {
					c.state = .Working
					c.work_t = WORK_TIME
				} else {
					resume(g, c)
				}
			}
		case .Working:
			c.work_t -= dt
			if c.work_t <= 0 {
				c.job_done = true
				g.jobs += 1
				g.total_jobs += 1
				sound(g, .Job_Done)
				buf: [8]u8
				toast(g, NAMES[c.name], " finished. Jobs ", itoa(buf[:], g.jobs))
				wander(g, c)
			}
		case .Rushing:
			if arrived(&c.m) {
				c.state = .Holding
				g.holding += 1
				if g.holding >= OVERRIDES_NEEDED && g.sealed {
					g.sealed = false
					sound(g, .Door)
					toast(g, "The bridge door grinds open!")
				} else {
					buf: [8]u8
					toast(g, NAMES[c.name], " is on the door. ", itoa(buf[:], g.holding), " of 3")
				}
			}
		case .Holding:
		}
	}
}

// --- QA -----------------------------------------------------------------------------------

// Jump to the purge with every crew name known (for testing the showdown).
qa_purge :: proc(g: ^Game) {
	for i in 0 ..< CREW_ABOARD {learn(g, g.crew[i].name)}
	start_purge(g, false)
}
