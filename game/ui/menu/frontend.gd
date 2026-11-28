class_name Frontend
extends CanvasLayer
## Every menu screen, in the game's espionage style (UiKit): the main menu (over the slowly
## swaying opening camera), the mission briefing (Briefing), SETTINGS, CONTROLS, the
## pause menu, and the end screens (the end-of-mission conversation, then the debrief). It keeps
## working while the game is paused. The level listens to its signals.

## A mission and setting picked in the mission select (open ones only): the level builds it and opens
## its briefing.
signal start_requested(mission: int, setting: String)
signal resume_requested
signal retry_requested
signal menu_requested
## Any button pressed (the level plays a blip for it).
signal clicked
## The end screen's tally: a count step (a tick), a row landing (a thunk).
signal tally_ticked
signal tally_landed
## A letter of the end screen or the briefing typed out (the level plays a tick).
signal typed
## The mission briefing closed (SKIP, or a tap after its last line): the opening pan comes next.
signal briefing_done
## A sound for the briefing (or the end-of-mission conversation) to play (the call, the codec
## opening and closing, static).
signal briefing_cue(sound: String, volume_db: float)
## The run's over and the debrief (the route map and the tally) has opened: after the end-of-mission
## conversation, or at once without one (the level plays the end's sting now).
signal debrief_opened(reason: StringName)
## The debrief's SCORE line: multiplied by the setting (a heavier thunk), and the line under it
## stamped in ("new_best", "entry" or "best").
signal score_multiplied
signal score_stamped(kind: String)
## UNLOCKS: the skin to show on the model behind now (Skins id), and whether it's a locked one (shown
## dark). On BACK, the active one again.
signal skin_shown(id: String, locked: bool)
## The debrief's call at the bottom (MeterCall): one coming in (the codec's ring), and a skin won with
## a fanfare (VESPER's top score: the extraction jingle again).
signal meter_called
signal skin_fanfare

## END_TALK: the end-of-mission conversation (a Briefing), between the run and the debrief (END).
## MISSIONS: the mission select, after MISSION SELECT; MISSION: one mission's screen after it (its
## EASY / MEDIUM / HARD, each with his best time). NAME: the name entry, when a run makes a board's
## top 10; BOARD: a mission's scoreboard (from the debrief, the mission's screen, HIGH SCORES).
## CREDITS: from the main menu (the maker, the engine, how it was made); LICENCES: the Godot Engine's
## licence and its third parties' notices, scrolling (from CREDITS); DEMO_END: the end-of-demo screen
## (once, after his first escape's debrief, between it and RETRY or MAIN MENU; from CREDITS after that).
## UNLOCKS: picking the operative's skin, over the menu's scene (the decision log's "UNLOCKS").
enum Screen { NONE, MAIN, SETTINGS, CONTROLS, PAUSE, END, BRIEFING, END_TALK, MISSIONS, MISSION, NAME, BOARD, CREDITS, LICENCES, DEMO_END, UNLOCKS }

## Where to follow the game, for the end-of-demo screen (user: fill it in, e.g. "ITCH.IO/HOT-EXFIL" or a
## social handle; nothing shows while it's empty).
const FOLLOW_AT := ""
## The game's maker, for CREDITS (the developer's name, from git).
const MADE_BY := "LUKE HUNT"

## SETTINGS' choices (each the id of its words: L10n).
const AIM_NAMES := {"auto": "AIM_AUTO", "auto_tap": "AIM_AUTO_TAP", "tap": "AIM_TAP"}
const TRIGGER_NAMES := {"right": "TRIGGER_RIGHT", "middle": "TRIGGER_MIDDLE", "left": "TRIGGER_LEFT"}
const SWIPE_NAMES := {"low": "SWIPE_LOW", "medium": "SWIPE_MEDIUM", "high": "SWIPE_HIGH"}
## SETTINGS' MOVE (the "controls" setting): swipes only, or the on-screen move buttons too.
const CONTROLS_NAMES := {"swipe": "MOVE_SWIPE", "buttons": "MOVE_BUTTONS"}
## Each ending's debrief title (its name: the scoreboard names it the same, BoardRow), the line under
## it, and its colour (the titles' ids: end_title() for the words).
const END_TITLES := {
	&"extracted": ["END_EXTRACTED", "END_EXTRACTED_SUB", UiKit.GREEN],
	&"killed": ["END_KILLED", "END_KILLED_SUB", UiKit.RED],
	&"captured": ["END_CAPTURED", "END_CAPTURED_SUB", UiKit.AMBER],
	&"chopper_left": ["END_CHOPPER_LEFT", "END_MISSION_FAILED", UiKit.RED],
	&"dead_end": ["END_DEAD_END", "END_MISSION_FAILED", UiKit.RED],
}


## An ending's debrief title and the line under it, in words, and its colour (END_TITLES).
static func end_title(reason: StringName) -> Array:
	var info: Array = END_TITLES.get(reason, ["END_MISSION_FAILED", "", UiKit.RED])
	var sub := L10n.t(info[1]) if info[1] != "" else String(reason).to_upper()
	return [L10n.t(info[0]), sub, info[2]]


## Mission n's name (Progress.MISSIONS), in words.
static func mission_name(n: int) -> String:
	if n < 1 or n > Progress.MISSIONS.size():
		return ""
	var m: Dictionary = Progress.MISSIONS[n - 1]
	return L10n.t_or("MISSION_NAME_" + String(m["id"]).to_upper(), String(m["name"]))


## The mission's title for the main menu and the opening pan (two lines: "MISSION 1", its name): a
## mission of the game's from its number and name (in words), another (the TEST RANGE) as its route
## file has it.
static func mission_title_of(mission: Dictionary) -> String:
	var n := Progress.mission_number(StringName(mission.get("mission", "")))
	if n < 1:
		return String(mission.get("title", ""))
	return L10n.f("MISSION_N", {"n": n}) + "\n" + mission_name(n)


## The level's mission (its route file's top: mission_title_of() names it on the main menu).
var mission: Dictionary = {}
var _screen := Screen.NONE
## The mission whose screen is (or was last) up.
var _mission := 1
## Where SETTINGS / CONTROLS go back to.
var _back_to := Screen.MAIN
## UNLOCKS: the one shown (Skins.LIST's index), and the parts of the screen that change with it.
var _skin_at := 0
var _skin_name: Label
var _skin_line: Label
var _skin_confirm: Button
var _skin_lock: Control
## UNLOCKS' hidden DEV row (the decision log's "The unlock rules": five taps on the title), its taps.
var _dev_taps := 0
var _dev_row: Array[Button] = []
## The debrief's call along the bottom (BISHOP's meter, VESPER's win), while it's up.
var _call: MeterCall
var _carousel: Control
## The scoreboard shown (or last shown): its mission and setting, where its BACK goes, and his entry
## to blink on it (its seq; 0: none).
var _board_mission := 1
var _board_setting := "easy"
var _board_back := Screen.MAIN
var _board_flash := 0
## The debrief's been seen to its end (back from the board or the name entry: shown at once), and
## whether the run's entry on its board still wants a name (the name entry opens after the tally).
var _end_done := false
var _name_pending := false
## The name entry's name so far, and whether it's still the one it was filled in with (the first
## key typed replaces it).
var _name := ""
var _name_fresh := true
var _root: Control
var _dim: ColorRect
## The end-of-demo screen after his first escape (false: never; the bots don't leave the debrief anyway).
var demo_end := true
## What the end-of-demo screen's CONTINUE does (RETRY or MAIN MENU, as pressed on the debrief), and
## whether it was opened from CREDITS instead (its button is BACK then).
var _demo_then: Callable
var _demo_from_credits := false
## The iPhone's ADD TO HOME SCREEN tip on the main menu: forced on (renders, tests), and whether it's
## up now.
static var force_ios_tip := false
var _ios_tip: IosTip = null


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.02, 0.03, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP  # nothing reaches the game under a menu
	add_child(_dim)
	_root = Control.new()
	_root.theme = UiKit.theme()
	_root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # (its words are put in translated: L10n)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_show(Screen.NONE)


func is_open() -> bool:
	return _screen != Screen.NONE


func show_main() -> void:
	_show(Screen.MAIN)


func show_pause() -> void:
	_show(Screen.PAUSE)


func hide_all() -> void:
	_show(Screen.NONE)


## A picked mission's briefing: the conversation in `script` (Briefing.load_file()).
func show_briefing(script: Dictionary) -> void:
	_briefing_script = script
	_show(Screen.BRIEFING)


func in_briefing() -> bool:
	return _screen == Screen.BRIEFING


## The mission select (after MISSION SELECT), up.
func in_missions() -> bool:
	return _screen == Screen.MISSIONS


## A mission's screen (its EASY / MEDIUM / HARD), up; which mission it is.
func in_mission() -> bool:
	return _screen == Screen.MISSION


func mission_shown() -> int:
	return _mission


## Opens mission n's screen (a tap on its row in the mission select; user: "There would be another
## screen after the mission select that shows the 3 difficulty options"): only a mission that's built
## with a setting open. False, and nothing happens, otherwise.
func open_mission(n: int) -> bool:
	if _screen != Screen.MISSIONS or not MissionRow.can_open(n):
		return false
	_mission = n
	_show(Screen.MISSION)
	return true


## Picks mission n on `setting` (a tap on its button on the mission's screen): only one that's open
## and built (Progress.is_playable; user: "they can only select a mission they have unlocked"). Then
## the level builds it and opens its briefing (start_requested). False, and nothing happens,
## otherwise.
func choose(n: int, setting: String) -> bool:
	if _screen != Screen.MISSION or n != _mission or not Progress.is_playable(n, setting):
		return false
	clicked.emit()
	start_requested.emit(n, setting)
	return true


## The mission's screen's button for mission n on `setting` (while it's up), else null.
func chip(n: int, setting: String) -> SettingChip:
	for c in _root.get_children():
		if c is SettingChip and not c.is_queued_for_deletion() and c.mission == n and c.setting == setting:
			return c
	return null


## The mission select's row for mission n (while it's up), else null.
func mission_row(n: int) -> MissionRow:
	for c in _root.get_children():
		if c is MissionRow and not c.is_queued_for_deletion() and c.number == n:
			return c
	return null


## The run's over: the end-of-mission conversation in `talk` (Briefing.conversation() for the end's
## reason) first, then, when it closes (SKIP, or a tap after its last line), the debrief; with no
## lines to play, the debrief at once. stats: the tally's numbers (Tally.rows_for), and for the route
## map graph, visited, discovered, end_into (how far into the last area it ended) and end_ramp (the
## stairs at its start).
func show_end(reason: StringName, stats: Dictionary, talk: Dictionary = {}) -> void:
	_end_reason = reason
	_end_stats = stats
	_end_done = false
	_name_pending = int(stats.get("rank", 0)) > 0 and int(stats.get("seq", 0)) > 0
	if Briefing.lines_of(talk).is_empty():
		_open_debrief()
		return
	_briefing_script = talk
	_show(Screen.END_TALK)


func in_end_talk() -> bool:
	return _screen == Screen.END_TALK


## The debrief (the end screen), up.
func in_debrief() -> bool:
	return _screen == Screen.END


## The debrief's lines for what an extraction opened ([n, setting] pairs: Progress.record_extraction)
## from mission `from`: this mission's next setting up ("MEDIUM UNLOCKED"), then the next mission's
## ("MISSION 2: EASY + MEDIUM UNLOCKED"); never one for a mission that isn't built yet (COMING SOON:
## Progress.is_built), so the demo promises no mission 2.
static func unlock_lines(news: Array, from: int) -> PackedStringArray:
	var same := PackedStringArray()
	var next := {}  # mission -> its settings opened
	for pair in news:
		if not Progress.is_built(int(pair[0])):
			continue
		if int(pair[0]) == from:
			same.append(L10n.f("DEBRIEF_UNLOCKED", {"setting": L10n.setting_name(String(pair[1]))}))
		else:
			if not next.has(int(pair[0])):
				next[int(pair[0])] = PackedStringArray()
			next[int(pair[0])].append(L10n.setting_name(String(pair[1])))
	for m in next:
		same.append(L10n.f("DEBRIEF_UNLOCKED_NEXT", {"n": m, "settings": " + ".join(next[m])}))
	return same


## A run time as the tally shows it (minutes, seconds, tenths: "1:21.4").
static func time_text(seconds: float) -> String:
	return Tally.value_text(["", "time", seconds], 1, 1)


## The debrief's lines for the skins a run opened (Skins ids: Progress.record_run "skins"): "SKIN
## UNLOCKED: MIDNIGHT"; the other operatives "BISHOP UNLOCKED".
static func skin_lines(ids: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		var name := String(Skins.info(String(id))["name"])
		out.append(L10n.f("DEBRIEF_OPERATIVE" if Skins.OPERATIVES.has(String(id)) else "DEBRIEF_SKIN", {"name": name}))
	return out


## The debrief's line for a new best time (Progress.record_run): "NEW BEST TIME" for his first time
## out on it, "NEW BEST TIME - WAS 1:30.2" when it beat his old one; "" if it isn't one.
static func best_line(new_best: bool, was: float) -> String:
	if not new_best:
		return ""
	return L10n.t("DEBRIEF_NEW_BEST_TIME") if was < 0.0 else L10n.f("DEBRIEF_NEW_BEST_TIME_WAS", {"time": time_text(was)})


## The line under the debrief's SCORE (from the run's stats: Progress.record_run): ["new_best",
## "NEW BEST" (and its place: "NEW BEST #2")] when it beat his own best there; ["entry", "NEW ENTRY
## #4"] when it made the board but isn't his best; ["best", "BEST 161,000"] (his best there, dim)
## otherwise; ["", ""] with no board (the TEST RANGE, or no score).
static func score_outcome(stats: Dictionary) -> Array:
	var rank := int(stats.get("rank", 0))
	if bool(stats.get("new_best_score", false)):
		return ["new_best", L10n.f("SCORE_NEW_BEST_RANK", {"rank": rank}) if rank > 0 else L10n.t("SCORE_NEW_BEST")]
	if rank > 0:
		return ["entry", L10n.f("NEW_ENTRY", {"rank": rank})]
	var best := maxi(int(stats.get("score_was", -1)), -1)
	if best >= 0 and int(stats.get("mission", 0)) >= 1:
		return ["best", L10n.f("SCORE_BEST", {"score": Score.format(best)})]
	return ["", ""]


## The name entry (a run made the top 10), up; the name in it so far.
func in_name_entry() -> bool:
	return _screen == Screen.NAME


func name_text() -> String:
	return _name


## A scoreboard, up; which one ([mission, setting]).
func in_board() -> bool:
	return _screen == Screen.BOARD


func board_shown() -> Array:
	return [_board_mission, _board_setting]


## Opens mission n's scoreboard on `setting` (BACK goes to `back`), his entry `flash` blinking on it
## (0: none). False, and nothing happens, for a mission that isn't built or a setting that isn't one.
func open_board(n: int, setting: String, back: Screen = Screen.MAIN, flash: int = 0) -> bool:
	if not Progress.is_built(n) or not setting in RouteGraph.SETTINGS:
		return false
	_board_mission = n
	_board_setting = setting
	_board_back = back
	_board_flash = flash
	_show(Screen.BOARD)
	return true


## The name entry's keys: a letter, a number, " ", "." or "-" types it (up to the longest name; the
## first replaces the name it was filled in with); "DEL" takes the last off; "OK" saves it
## (Progress.rename) and opens the board with the entry blinking. False if the name entry isn't up.
func press_key(key: String) -> bool:
	if _screen != Screen.NAME:
		return false
	match key:
		"OK":
			_name_ok()
		"DEL":
			_name_fresh = false
			_name = _name.substr(0, maxi(0, _name.length() - 1))
		_:
			if key.length() != 1 or not Progress.NAME_CHARS.contains(key.to_upper()):
				return false
			if _name_fresh:
				_name = ""
				_name_fresh = false
			if _name.length() < Progress.NAME_MAX:
				_name += key.to_upper()
	for c in _root.get_children():
		if c is NameSlots:
			c.text = _name
			c.queue_redraw()
	return true


func _name_ok() -> void:
	var n := int(_end_stats.get("mission", 0))
	var which := String(_end_stats.get("setting", ""))
	var seq := int(_end_stats.get("seq", 0))
	Progress.rename(n, which, seq, _name)
	_name_pending = false
	open_board(n, which, Screen.END, seq)


## The name entry's key at `key` ("A", "DEL", "OK"...), while it's up; else null.
func key_cap(key: String) -> Button:
	for c in _root.get_children():
		if c is KeyCap and not c.is_queued_for_deletion() and c.key == key:
			return c
	return null


func _open_debrief() -> void:
	_end_guard = _screen == Screen.END_TALK
	_show(Screen.END)
	debrief_opened.emit(_end_reason)


var _end_reason: StringName = &"extracted"
## Straight after an end conversation: the debrief's buttons wait END_GUARD s before they take a tap
## or Enter, so one meant for the conversation's last line can't retry or quit before the debrief's
## been seen (a tap on them meanwhile reaches the screen behind: the debrief shown at once).
const END_GUARD := 0.6
var _end_guard := false
var _end_stats: Dictionary = {}
var _briefing_script: Dictionary = {}


func _show(s: Screen) -> void:
	_screen = s
	for c in _root.get_children():
		c.queue_free()
	_dim.visible = s != Screen.NONE
	# (The briefing darkens the screen behind itself as it opens, from the main menu's dim; the end
	# conversation the same, over the run's last moment.)
	_dim.color = Color(0.0, 0.02, 0.03, 0.35 if s in [Screen.MAIN, Screen.BRIEFING, Screen.END_TALK] else 0.7)
	if s == Screen.UNLOCKS:
		_dim.color = Color(0.0, 0.02, 0.03, 0.12)  # (he's what you're looking at)
	match s:
		Screen.MAIN:
			_build_main()
		Screen.SETTINGS:
			_build_settings()
		Screen.CONTROLS:
			_build_controls()
		Screen.MISSIONS:
			_build_missions()
		Screen.MISSION:
			_build_mission()
		Screen.PAUSE:
			_build_pause()
		Screen.END:
			_build_end()
		Screen.NAME:
			_build_name()
		Screen.BOARD:
			_build_board()
		Screen.BRIEFING, Screen.END_TALK:
			_build_briefing()
		Screen.CREDITS:
			_build_credits()
		Screen.LICENCES:
			_build_licences()
		Screen.DEMO_END:
			_build_demo_end()
		Screen.UNLOCKS:
			_build_unlocks()
	_fit_hits()


# --- Screens --------------------------------------------------------------------------

## The room left above and below the main menu's logo (px).
const LOGO_ROOM := 10.0


## The main menu's title, down the screen (px): the logo's top (LOGO_ROOM under the tag), the
## mission line (LOGO_ROOM under the logo), and the red rule under that (CROSS's head stays under
## it: the tests).
static func logo_top() -> float:
	return 78.0 + LOGO_ROOM


static func mission_line() -> float:
	return logo_top() + Logo.height() + LOGO_ROOM


static func title_rule() -> float:
	return mission_line() + 15.0


func _build_main() -> void:
	_back_to = Screen.MAIN
	_root.add_child(Reticle.new())
	var tag := UiKit.label(L10n.t("MENU_CLASSIFIED"), 8, UiKit.RED, HORIZONTAL_ALIGNMENT_CENTER)
	_place_wide(tag, 70)
	var logo := Logo.new()
	# Room round the logo (user: "it needs a bit of padding around the logo as the other texts are too
	# close"): see logo_top.
	_place_wide(logo, logo_top())
	logo.offset_bottom = logo_top() + Logo.height()
	_place_wide(UiKit.label(mission_title_of(mission).replace("\n", ": ") if not mission.is_empty() else "", 8, UiKit.DIM,
			HORIZONTAL_ALIGNMENT_CENTER), mission_line())
	Reticle.rule_bottom = title_rule()
	Reticle.ring_y = roundf(logo_top() + Logo.height() / 2.0)
	# (30 px apart, CREDITS a little further: each one's tap area 30 px tall, clear of the next: MIN_TAP)
	var first := _button(L10n.t("MENU_MISSION_SELECT"), 290, func() -> void: _open(Screen.MISSIONS))
	# UNLOCKS: his skins (the decision log's "UNLOCKS").
	_button(L10n.t("MENU_UNLOCKS"), 320, func() -> void: _open(Screen.UNLOCKS))
	# HIGH SCORES: the scoreboard of the mission and setting last picked.
	_button(L10n.t("MENU_HIGH_SCORES"), 350, func() -> void:
		var n := int(Progress.last.get_slice(":", 0))
		open_board(n if Progress.is_built(n) else 1, Progress.last.get_slice(":", 1), Screen.MAIN))
	_button(L10n.t("MENU_SETTINGS"), 380, func() -> void: _open(Screen.SETTINGS))
	_button(L10n.t("MENU_CONTROLS"), 410, func() -> void: _open(Screen.CONTROLS))
	# CREDITS: a small text button under the five (user: keep the menu uncrowded).
	var credits := _button(L10n.t("MENU_CREDITS"), 443, func() -> void: _open(Screen.CREDITS))
	credits.theme_type_variation = "CompactButton"
	credits.offset_left = -36
	credits.offset_right = 36
	credits.offset_bottom = 443 + 15
	_place_wide(UiKit.label(L10n.t("MENU_DEMO"), 8, Color(UiKit.DIM, 0.7), HORIZONTAL_ALIGNMENT_CENTER), 459)
	_place_wide(UiKit.label(build_label(), 8, Color(UiKit.DIM, 0.55), HORIZONTAL_ALIGNMENT_CENTER), 469)
	_ios_tip = null
	if not Progress.ios_tip_seen and (force_ios_tip or ios_tip_here()):
		# Once (user: the first time the menu shows in Safari on an iPhone), then remembered.
		Progress.mark_ios_tip()
		_ios_tip = IosTip.new()
		_root.add_child(_ios_tip)
		_ios_tip.pressed.connect(func() -> void:
			clicked.emit()
			_ios_tip.queue_free()
			_ios_tip = null)
	first.grab_focus()


## Which build this is: the commit the live site was built from and when (UTC), written by the
## CI into game/build_info.json, so you can tell a fresh version from a cached old one. "DEV"
## when run from the editor.
static func build_label() -> String:
	var path := "res://game/build_info.json"
	if not FileAccess.file_exists(path):
		return "BUILD DEV"
	var info = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not info is Dictionary:
		return "BUILD DEV"
	return ("BUILD %s - %s" % [info.get("commit", "?"), info.get("built", "")]).strip_edges().to_upper()

## The mission briefing (or the end-of-mission conversation): its own screen (Briefing), its typing
## ticking like the end screen's. The briefing closing starts the pan (briefing_done); the end
## conversation closing opens the debrief.
func _build_briefing() -> void:
	var b := Briefing.new()
	b.data = _briefing_script
	b.typed.connect(func() -> void: typed.emit())
	b.cue.connect(func(sound: String, db: float) -> void: briefing_cue.emit(sound, db))
	b.finished.connect(func() -> void:
		if _screen == Screen.END_TALK:
			_open_debrief()
		else:
			briefing_done.emit())
	_root.add_child(b)  # (connected first: it calls as it opens)
	b.skip_button.pressed.connect(func() -> void: clicked.emit())  # (a button's click, like the rest)


func _build_pause() -> void:
	_back_to = Screen.PAUSE
	_header(L10n.t("PAUSE_TITLE"), L10n.t("PAUSE_SUB"))
	var first := _button(L10n.t("PAUSE_RESUME"), 170, func() -> void: resume_requested.emit())
	_button(L10n.t("MENU_SETTINGS"), 200, func() -> void: _open(Screen.SETTINGS))
	_button(L10n.t("MENU_CONTROLS"), 230, func() -> void: _open(Screen.CONTROLS))
	_button(L10n.t("PAUSE_QUIT"), 272, func() -> void: menu_requested.emit())
	first.grab_focus()


## CONTROLS' two columns: where each starts (px, in the 270-wide column), and how wide each can be (a
## longer one wraps onto a second line, and the row takes the room: CONTROLS_LINE a line).
const CONTROLS_A := 26.0
const CONTROLS_B := 132.0
const CONTROLS_A_W := 100.0
const CONTROLS_B_W := 118.0
const CONTROLS_STEP := 18.0
const CONTROLS_LINE := 10.0


func _build_controls() -> void:
	_header(L10n.t("MENU_CONTROLS"), L10n.t("CONTROLS_SUB"))
	var col := _column()
	var y := 104.0
	for row in controls_lines(String(Settings.get_value("aim")), String(Settings.get_value("controls")) == "buttons"):
		var a_lines := UiKit.wrap(row[0], CONTROLS_A_W)
		var b_lines := UiKit.wrap(row[1], CONTROLS_B_W)
		var a := UiKit.label("\n".join(a_lines), 8, UiKit.TEAL)
		a.position = Vector2(CONTROLS_A, y)
		col.add_child(a)
		var b := UiKit.label("\n".join(b_lines), 8, UiKit.PAPER)
		b.position = Vector2(CONTROLS_B, y)
		col.add_child(b)
		for l: Label in [a, b]:
			l.add_theme_constant_override("line_spacing", int(CONTROLS_LINE) - 9)
		y += CONTROLS_STEP + (maxi(a_lines.size(), b_lines.size()) - 1) * CONTROLS_LINE
	_button(L10n.t("COMMON_BACK"), 430, func() -> void: _open(_back_to)).grab_focus()


## CONTROLS' lines ([what you do, what it does], in words) for the AIM setting `aim` (Settings:
## "auto", "auto_tap" or "tap"): FIRE aims itself unless it's TAP ONLY (then it shoots the enemy
## tapped), and a tap on an enemy targets it unless it's AUTO. (No dogs line: the demo's mission has
## none.) With MOVE on BUTTONS (`buttons`), the moves are the on-screen buttons' (and swipes still do
## them).
static func controls_lines(aim: String, buttons: bool = false) -> Array:
	var lines := [["CONTROLS_SWIPE_LR", "CONTROLS_DODGE"], ["CONTROLS_SWIPE_UP", "CONTROLS_JUMP"], ["CONTROLS_SWIPE_DOWN", "CONTROLS_SLIDE"]]
	if buttons:
		lines = [["CONTROLS_TAP_LR", "CONTROLS_DODGE"], ["CONTROLS_TAP_UP", "CONTROLS_JUMP"], ["CONTROLS_TAP_DOWN", "CONTROLS_SLIDE"],
				["CONTROLS_OR_SWIPE", "CONTROLS_SAME_MOVES"]]
	if aim == "tap":
		lines.append_array([["CONTROLS_TAP_ENEMY", "CONTROLS_TARGET_IT"], ["CONTROLS_HOLD_FIRE", "CONTROLS_SHOOT_TARGET"]])
	else:
		lines.append(["CONTROLS_HOLD_FIRE", "CONTROLS_SHOOT_AUTO"])
		if aim != "auto":
			lines.append(["CONTROLS_TAP_ENEMY", "CONTROLS_TARGET_IT"])
	lines.append_array([
		["CONTROLS_RUN_INTO_COVER", "CONTROLS_HIDE"],
		[">CONTROLS_TAP_LR" if buttons else ">CONTROLS_SWIPE_LR", "CONTROLS_LEAVE_COVER"],  # (">": indented, under cover's)
		["CONTROLS_OUTER_LANES", "CONTROLS_SIDE_EXITS"],
		["CONTROLS_TRIPWIRES", "CONTROLS_RAISE_ALERT"],
		["CONTROLS_ALARM_BOXES", "CONTROLS_ALERT_DOWN"],
		["CONTROLS_CHOPPER", "CONTROLS_REACH"],
	])
	return lines.map(func(r: Array) -> Array:
		var a: String = r[0]
		return ["  " + L10n.t(a.substr(1)) if a.begins_with(">") else L10n.t(a), L10n.t(r[1])])


## Where the mission select's rows start, and the least and most room each takes (px): 9 rows fit a
## 480-high screen; a taller one spreads them out a little, up to the most.
const MISSION_TOP := 88.0
const MISSION_ROW_MIN := 36.0
const MISSION_ROW_MAX := 44.0
## The gap between two rows (px).
const MISSION_GAP := 6.0


## How far apart the mission select's rows are (px) on a screen `height` high (BACK under the last).
static func mission_step(height: float) -> float:
	return clampf(floorf((height - MISSION_TOP - 62.0) / Progress.MISSIONS.size()), MISSION_ROW_MIN, MISSION_ROW_MAX)


## The mission select (user: "a mission select where the player can click to see all missions but
## they can only select a mission they have unlocked"; then "The menu is too cramped": the settings
## moved to each mission's own screen): all nine missions as file tabs down the screen, each with its
## number, its name, under that his best time on each setting ("E 1:21  M --  H --"; user: "it
## could display the best time for that mission"), and a small mark for each setting (E, M, H:
## green once he's got out on it, a padlock while it's locked). A tap on one that's built with a setting open opens its screen
## (open_mission); a locked one is greyed with a padlock and does nothing, and the missions not built
## yet say COMING SOON. BACK: the main menu.
func _build_missions() -> void:
	_header(L10n.t("MENU_MISSION_SELECT"), L10n.t("MISSIONS_SUB"))
	var size := _root.get_viewport_rect().size
	var count := Progress.MISSIONS.size()
	var step := mission_step(size.y)
	var focus: MissionRow = null
	var last_n := int(Progress.last.get_slice(":", 0))
	for i in count:
		var n := i + 1
		var row := MissionRow.new()
		row.number = n
		row.title = mission_name(n)
		row.built = Progress.is_built(n)
		for s in RouteGraph.SETTINGS:
			row.unlocked.append(Progress.is_unlocked(n, s))
			row.cleared.append(Progress.is_cleared(n, s))
			row.best.append(Progress.best_time(n, s))
		row.position = Vector2(14, MISSION_TOP + i * step)
		row.size = Vector2(size.x - 28, step - MISSION_GAP)
		row.pressed.connect(func() -> void:
			clicked.emit()
			open_mission(n))
		_root.add_child(row)
		if row.playable() and (focus == null or n == last_n):
			focus = row
	var back := _button(L10n.t("COMMON_BACK"), MISSION_TOP + count * step + 6.0, func() -> void: _open(Screen.MAIN))
	(focus if focus != null else back).grab_focus()


## The mission screen's setting buttons: where the first starts (under the header), their height
## and the gap between (px). On a screen taller than 480 the block moves down by half the extra (up
## to MISSION_SHIFT_MAX), so it sits nearer the middle.
const SETTING_TOP := 104.0
const SETTING_H := 76.0
const SETTING_GAP := 12.0
const MISSION_SHIFT_MAX := 60.0


## The mission screen's first setting button's top on a screen `height` high.
static func setting_top(height: float) -> float:
	return SETTING_TOP + clampf(floorf((height - 480.0) / 2.0), 0.0, MISSION_SHIFT_MAX)


## A mission's screen (user: "another screen after the mission select that shows the 3 difficulty
## options with the players best time if it's been set. They click the difficulty they want to play
## and the game starts."): its name, EASY / MEDIUM / HARD as big buttons, each with his best time
## there (his fastest extraction's run time; "--" if none), a locked one greyed with its padlock (and
## what clears it). A tap on an open one starts it (choose: the briefing, then the run). BACK: the
## mission select.
func _build_mission() -> void:
	var n := _mission
	_header(mission_name(n), L10n.f("MISSION_PICK", {"n": "%02d" % n}))
	var size := _root.get_viewport_rect().size
	var top := setting_top(size.y)
	var focus: SettingChip = null
	for s in RouteGraph.SETTINGS.size():
		var which: String = RouteGraph.SETTINGS[s]
		var c := SettingChip.new()
		c.mission = n
		c.setting = which
		c.built = Progress.is_built(n)
		c.open = Progress.is_unlocked(n, which)
		c.cleared = Progress.is_cleared(n, which)
		c.best = Progress.best_time(n, which)
		c.score = Progress.best_score(n, which)
		c.needs = L10n.setting_name(RouteGraph.SETTINGS[s - 1]) if s > 0 else ""
		c.position = Vector2(14, top + s * (SETTING_H + SETTING_GAP))
		c.size = Vector2(size.x - 28, SETTING_H)
		c.pressed.connect(func() -> void: choose(n, which))
		_root.add_child(c)
		if c.playable() and (focus == null or Progress.key(n, which) == Progress.last):
			focus = c
	var end := top + 3.0 * SETTING_H + 2.0 * SETTING_GAP
	_place_wide(_wrapped(L10n.t("MISSION_BEST_NOTE"), 254.0, Color(UiKit.DIM, 0.8)), end + 12.0)
	# The mission's scoreboard (on the setting last picked here, else EASY), and BACK, side by side.
	var on := Progress.last.get_slice(":", 1) if int(Progress.last.get_slice(":", 0)) == n else "easy"
	var board := _button(L10n.t("COMMON_BOARD"), end + 36.0, func() -> void: open_board(n, on, Screen.MISSION))
	board.offset_left = -112
	board.offset_right = -8
	board.disabled = not Progress.is_built(n)
	var back := _button(L10n.t("COMMON_BACK"), end + 36.0, func() -> void: _open(Screen.MISSIONS))
	back.offset_left = 8
	back.offset_right = 112
	(focus if focus != null else back).grab_focus()


## SETTINGS' spacing (px) between a section and the row above it, from a section's title to its first
## row, from one row to the next, and from the last row to RESET and BACK: roomy, or on a screen under
## ROOMY_FROM high a little closer (every row, RESET and BACK then fit a 480-high one, the rows 21 apart).
const SECTION_GAP := {true: 4.0, false: 0.0}
const SECTION_STEP := {true: 17.0, false: 14.0}
const ROW_STEP := {true: 22.0, false: 21.0}
const BUTTONS_GAP := {true: 10.0, false: 6.0}
## Where the first section starts, and a slider's top in its row (on a short screen level with the
## row's buttons, so every tap area keeps its height).
const SETTINGS_TOP := {true: 90.0, false: 88.0}
const SLIDER_Y := {true: 2.0, false: -1.0}
const ROOMY_FROM := 520.0
var _roomy := true
## Where SETTINGS' rows end on the right (px, in the column), and the least room between a row's name
## and its control.
const ROW_END := 240.0
const ROW_GAP := 6.0


func _build_settings() -> void:
	_header(L10n.t("MENU_SETTINGS"), L10n.t("SETTINGS_SUB"))
	_column()
	_roomy = _root.get_viewport_rect().size.y >= ROOMY_FROM
	var gap: float = SECTION_GAP[_roomy]
	var y: float = SETTINGS_TOP[_roomy]
	y = _section(L10n.t("SETTINGS_AUDIO"), y)
	y = _toggle_row(L10n.t("SETTINGS_SOUND"), "sound_on", y)
	y = _slider_row(L10n.t("SETTINGS_MASTER"), "master_volume", y)
	y = _slider_row(L10n.t("SETTINGS_MUSIC"), "music_volume", y)
	y = _slider_row(L10n.t("SETTINGS_EFFECTS"), "effects_volume", y)
	y = _slider_row(L10n.t("SETTINGS_AMBIENCE"), "ambience_volume", y)
	y = _section(L10n.t("SETTINGS_DISPLAY"), y + gap)
	y = _language_row(y)
	y = _slider_row(L10n.t("SETTINGS_BRIGHTNESS"), "brightness", y, 50, 150)
	y = _toggle_row(L10n.t("SETTINGS_SCREEN_SHAKE"), "screen_shake", y)
	y = _toggle_row(L10n.t("SETTINGS_BLOOD"), "blood", y)
	y = _section(L10n.t("MENU_CONTROLS"), y + gap)
	y = _choice_row(L10n.t("SETTINGS_AIM"), "aim", AIM_NAMES, y)
	y = _choice_row(L10n.t("SETTINGS_TRIGGER"), "fire_side", TRIGGER_NAMES, y)
	y = _choice_row(L10n.t("SETTINGS_SWIPE_SPEED"), "swipe", SWIPE_NAMES, y)
	y = _choice_row(L10n.t("SETTINGS_MOVE"), "controls", CONTROLS_NAMES, y)
	y = _tips_row(y)
	y += BUTTONS_GAP[_roomy]
	# RESET and BACK side by side, under the rows.
	var reset := _button(L10n.t("SETTINGS_RESET"), y, func() -> void:
		Settings.reset()
		_show(Screen.SETTINGS))
	reset.offset_left = -112
	reset.offset_right = -8
	var back := _button(L10n.t("COMMON_BACK"), y, func() -> void: _open(_back_to))
	back.offset_left = 8
	back.offset_right = 112
	back.grab_focus()


func _build_end() -> void:
	var info: Array = end_title(_end_reason)
	var col: Color = info[2]
	_root.add_child(Stamp.new(col))
	# (a title too long for the stamp in big letters is in small ones, in the middle of its line)
	var big := UiKit.fit_size(info[0], 16, STAMP_TEXT_W)
	var title := UiKit.label(info[0], big, col, HORIZONTAL_ALIGNMENT_CENTER)
	var sub := UiKit.label(info[1], 8, UiKit.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_place_wide(title, 80 if big == 16 else 85)
	_place_wide(sub, 104)
	# The debrief (the LOCKED post-run route record): the route map, then the tally under it, with
	# the SCORE line (Tally.setup) at its foot.
	var w := _root.get_viewport_rect().size.x
	var panel := DebriefPanel.new()
	var tally := Tally.new()
	var outcome := score_outcome(_end_stats)
	tally.setup(_end_stats, outcome[0], outcome[1])
	panel.rect = Rect2(14, DEBRIEF_TOP, w - 28, TALLY_TOP + tally.needed_height() + 6.0 - DEBRIEF_TOP)
	_root.add_child(panel)
	var x := panel.rect.position.x + 10.0
	var inner := panel.rect.size.x - 20.0
	var typer := Typer.new()
	var area_typer := Typer.new()
	var map: RouteMap = null
	var graph = _end_stats.get("graph")
	if graph is RouteGraph:
		map = RouteMap.new()
		map.graph = graph
		var run: Array[StringName] = []
		for id in _end_stats.get("visited", []):
			run.append(StringName(id))
		map.visited = run
		map.discovered = _end_stats.get("discovered", {})
		map.end_reason = _end_reason
		map.end_into = float(_end_stats.get("end_into", 0.0))
		map.end_ramp = float(_end_stats.get("end_ramp", 0.0))
		map.position = Vector2(x, 156)
		map.size = Vector2(inner, 52)
		_root.add_child(map)
		if not run.is_empty():
			var where := UiKit.label("▶ " + area_name(graph, run[-1]), 8, col)
			where.position = Vector2(x, 213)
			_root.add_child(where)
			area_typer.add(where.text, 0.035, Typer.label_setter(where))
	# The title, subtitle and DEBRIEF type out (user: MGS-style, a tick a letter); the area's name as
	# the route map's line reaches it.
	typer.add(info[0], 0.05, Typer.label_setter(title))
	typer.add(info[1], 0.03, Typer.label_setter(sub))
	panel.header = L10n.t("DEBRIEF_HEADER")
	panel.shown = panel.header.length()
	typer.add(panel.header, 0.04, func(n: int) -> void: panel.shown = n)
	# Which mission and setting it was, across from DEBRIEF (its number for its name, if that's too
	# long to fit by DEBRIEF).
	var n := int(_end_stats.get("mission", 0))
	var which := String(_end_stats.get("setting", ""))
	if n >= 1 and n <= Progress.MISSIONS.size() and which != "":
		panel.tag = "%s / %s" % [mission_name(n), L10n.setting_name(which)]
		if UiKit.text_w(panel.header) + 8.0 + UiKit.text_w(panel.tag) > inner:
			panel.tag = "%02d / %s" % [n, L10n.setting_name(which)]
	# A new best time (user: the best for each setting), then what getting out opened (user: the
	# unlocks), under the buttons, typed out after DEBRIEF (a line too long for the screen on two).
	var buttons_y := panel.rect.end.y + 4.0
	var y := buttons_y + 28.0
	var lines := PackedStringArray()
	var best := best_line(bool(_end_stats.get("new_best", false)), float(_end_stats.get("was_best", -1.0)))
	if best != "":
		lines.append(best)
	lines.append_array(unlock_lines(_end_stats.get("unlocked", []), n))
	lines.append_array(skin_lines(_end_stats.get("skins", [])))
	for line in lines:
		for part in UiKit.wrap(line, END_LINE_W):
			var l := UiKit.label(part, 8, UiKit.AMBER if line == best else UiKit.GREEN, HORIZONTAL_ALIGNMENT_CENTER)
			_place_wide(l, y)
			typer.add(part, 0.03, Typer.label_setter(l))
			y += 12.0
	area_typer.delay = RouteMap.DRAW_TIME if map != null else 0.0
	for t in [typer, area_typer]:
		_root.add_child(t)
	tally.delay = maxf(RouteMap.DRAW_TIME + 0.3 if map != null else 0.3, typer.length() + 0.1)
	tally.position = Vector2(x, TALLY_TOP)
	tally.size = Vector2(inner, tally.needed_height())
	_root.add_child(tally)
	# A tap anywhere but the buttons shows it all at once.
	var skip := SkipArea.new()
	var show_all := func() -> void:
		typer.finish()
		area_typer.finish()
		if map != null:
			map.finish()
		tally.skip()
		if _call != null and is_instance_valid(_call):
			_call.finish()
	skip.pressed.connect(show_all)
	_root.add_child(skip)
	if _end_done:
		show_all.call()  # (back from the board or the name entry: as it was left, nothing again)
	# (its sounds after that, so it's quiet when it's shown at once)
	for t in [typer, area_typer, tally]:
		t.typed.connect(func() -> void: typed.emit())
	tally.ticked.connect(func() -> void: tally_ticked.emit())
	tally.landed.connect(func() -> void: tally_landed.emit())
	tally.multiplied.connect(func() -> void: score_multiplied.emit())
	tally.stamped.connect(func() -> void: score_stamped.emit(tally.outcome_kind))
	# Once it's all shown: the name entry after a beat, if the run made the board and has no name yet
	# (user: up to 8 letters on big keys, filled in with CROSS); else it's simply done.
	# Across the top, above the title box: BISHOP's meter (caught, and he's not earned yet), or
	# VESPER's win once it's all shown (the decision log's "The unlock rules").
	_call = MeterCall.new()
	_call.position = Vector2(14, 3)
	_call.size = Vector2(w - 28, MeterCall.H)
	_root.add_child(_call)
	_call.called.connect(func() -> void: meter_called.emit())
	_call.typed.connect(func() -> void: typed.emit())
	if _end_reason == &"captured" and not Progress.skin_earned("bishop"):
		_call.start_meter()
	var won_vesper: bool = (_end_stats.get("skins", []) as Array).has("vesper")
	tally.finished.connect(func() -> void:
		_end_done = true
		if won_vesper and not _call.visible:
			skin_fanfare.emit()
			_call.say("VESPER", MeterCall.BRIEFER, L10n.t("UNLOCKS_VESPER_WON"), L10n.f("DEBRIEF_OPERATIVE", {"name": "VESPER"}))
		if not _name_pending:
			return
		var beat := Timer.new()
		beat.one_shot = true
		beat.wait_time = NAME_BEAT
		beat.ignore_time_scale = true
		beat.process_mode = Node.PROCESS_MODE_ALWAYS
		tally.add_child(beat)  # (it goes with the screen if that's closed first)
		beat.timeout.connect(func() -> void:
			if _screen == Screen.END and _name_pending:
				_open_name())
		beat.start())
	if tally.is_done():
		_end_done = true
	# RETRY, BOARD and MAIN MENU side by side (the run's board: the name entry first if its entry has
	# no name yet; none for a run with no board, the TEST RANGE).
	var first := _button(L10n.t("DEBRIEF_RETRY"), buttons_y, func() -> void: _leave_debrief(func() -> void: retry_requested.emit()))
	var second := _button(L10n.t("COMMON_BOARD"), buttons_y, func() -> void:
		if _name_pending:
			_open_name()
		else:
			open_board(n, which, Screen.END, int(_end_stats.get("seq", 0)) if int(_end_stats.get("rank", 0)) > 0 else 0))
	var third := _button(L10n.t("DEBRIEF_MAIN_MENU"), buttons_y, func() -> void: _leave_debrief(func() -> void: menu_requested.emit()))
	var widths := row_widths([first.text, second.text, third.text])
	var left := -126.0
	for i in 3:
		var b: Button = [first, second, third][i]
		b.offset_left = left
		b.offset_right = left + widths[i]
		left += widths[i] + 6.0
	var has_board := Progress.is_built(n) and which in RouteGraph.SETTINGS
	second.disabled = not has_board
	if _end_guard and not _end_done:
		for b: Button in [first, second, third]:
			b.disabled = true
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# (the wait is the button's own: it goes with the screen if that's closed first)
		var wait := Timer.new()
		wait.one_shot = true
		wait.wait_time = END_GUARD
		wait.ignore_time_scale = true
		wait.process_mode = Node.PROCESS_MODE_ALWAYS
		first.add_child(wait)
		wait.timeout.connect(func() -> void:
			for b: Button in [first, second, third]:
				b.disabled = b == second and not has_board
				b.mouse_filter = Control.MOUSE_FILTER_STOP
			first.grab_focus())
		wait.start()
	else:
		first.grab_focus()


## The name entry, for the run's entry on its board.
func _open_name() -> void:
	_name = Progress.last_name
	_name_fresh = true
	_show(Screen.NAME)


## The debrief's panel's top and the tally's (px); the pause after the tally before the name entry
## opens (s).
const DEBRIEF_TOP := 132.0
const TALLY_TOP := 236.0
const NAME_BEAT := 1.0
## The room for the debrief's title on its stamp, and for each line under its buttons (px).
const STAMP_TEXT_W := 236.0
const END_LINE_W := 246.0
## The debrief's three buttons side by side: each one's width (80 px, or wider for a longer word, the
## others giving up room for it), and the room they share (px, with 6 between each).
const ROW_BUTTON_W := 80.0
const ROW_BUTTONS_W := 252.0


## The widths of the debrief's three buttons for their `texts`: ROW_BUTTON_W each when they fit;
## otherwise each as wide as its words need (a button's padding, 20 px, round them), the room left
## over shared out.
static func row_widths(texts: Array) -> Array:
	var need := []
	var total := 0.0
	for t in texts:
		need.append(UiKit.text_w(String(t)) + 20.0)
		total += need[-1]
	var room := ROW_BUTTONS_W - 6.0 * (texts.size() - 1)
	if need.all(func(w: float) -> bool: return w <= ROW_BUTTON_W):
		return need.map(func(_w: float) -> float: return ROW_BUTTON_W)
	var spare := maxf(0.0, room - total) / texts.size()
	return need.map(func(w: float) -> float: return floorf(w + spare))


## An area's name (in words: AREA_ and its id; one with none, the TEST RANGE's, as its route file has
## it).
static func area_name(graph: RouteGraph, id: StringName) -> String:
	return L10n.t_or("AREA_" + String(id).to_upper(), graph.display_name(id))
## The name entry's keys (user: "A-Z 0-9 space . -, DEL, OK"), 7 across, as they're laid out; " " is
## the space key, and OK takes two keys' room.
const KEY_ROWS := [["A", "B", "C", "D", "E", "F", "G"], ["H", "I", "J", "K", "L", "M", "N"], ["O", "P", "Q", "R", "S", "T", "U"],
		["V", "W", "X", "Y", "Z", "0", "1"], ["2", "3", "4", "5", "6", "7", "8"], ["9", ".", "-", " ", "DEL", "OK"]]
## A key's size and the gap between keys (px).
const KEY_SIZE := Vector2(34, 30)
const KEY_GAP := 2.0


## The name entry's keys' top on a screen `height` high: low on the screen, where a thumb reaches
## (60 px clear of the bottom), but never up into the name above them.
static func name_grid_top(height: float) -> float:
	var grid_h := KEY_ROWS.size() * (KEY_SIZE.y + KEY_GAP) - KEY_GAP
	return maxf(88.0 + tall_shift(height, 50.0) + 72.0, height - 60.0 - grid_h)


## How far down a tall screen moves a menu block (px): half the extra height over 480, up to `most`.
static func tall_shift(height: float, most: float = 60.0) -> float:
	return clampf(floorf((height - 480.0) / 2.0), 0.0, most)


## The name entry (a run made the board's top 10; user: "names up to 8 letters on big on-screen keys
## pre-filled with CROSS (last name used after that)"): NEW ENTRY #N, the score, the name in eight
## slots, and a grid of big keys (A-Z, 0-9, space, full stop, hyphen; DEL, OK), never the phone's
## own keyboard (it covers half the screen in Safari). A computer's keyboard types too. OK saves the
## name and opens the board, the entry blinking on it. Skipped (RETRY or MAIN MENU before it opened),
## the entry keeps the name it was filled in with.
func _build_name() -> void:
	var rank := int(_end_stats.get("rank", 0))
	_header(L10n.f("NEW_ENTRY", {"rank": rank}), L10n.t("NAME_ENTER"))
	var size := _root.get_viewport_rect().size
	var top := name_grid_top(size.y) - 72.0  # (the score and the name just above the keys)
	var n := int(_end_stats.get("mission", 0))
	var which := String(_end_stats.get("setting", ""))
	_place_wide(UiKit.label(Score.format(int(_end_stats.get("score", 0))), 16, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER), top)
	if n >= 1 and n <= Progress.MISSIONS.size():
		_place_wide(UiKit.label("%s / %s" % [mission_name(n), L10n.setting_name(which)], 8, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER), top + 20.0)
	var slots := NameSlots.new()
	slots.text = _name
	slots.position = Vector2(roundf((size.x - NameSlots.width()) / 2.0), top + 36.0)
	slots.size = Vector2(NameSlots.width(), NameSlots.H)
	_root.add_child(slots)
	var grid_top := name_grid_top(size.y)
	var left := roundf((size.x - (7.0 * KEY_SIZE.x + 6.0 * KEY_GAP)) / 2.0)
	var ok: KeyCap = null
	for r in KEY_ROWS.size():
		var col := 0
		for k: String in KEY_ROWS[r]:
			var cap := KeyCap.new()
			cap.key = k
			var cells := 2 if k == "OK" else 1
			cap.position = Vector2(left + col * (KEY_SIZE.x + KEY_GAP), grid_top + r * (KEY_SIZE.y + KEY_GAP))
			cap.size = Vector2(KEY_SIZE.x * cells + KEY_GAP * (cells - 1), KEY_SIZE.y)
			cap.pressed.connect(func() -> void:
				clicked.emit()
				press_key(k))
			_root.add_child(cap)
			if k == "OK":
				ok = cap
			col += cells
	var keys := NameKeys.new()
	keys.typed.connect(func(k: String) -> void:
		clicked.emit()
		press_key(k))
	_root.add_child(keys)
	ok.grab_focus()


## The scoreboard: mission n's top 10 on a setting (the cast's entries and his: Progress.board), each
## with its place, name, score, ending and the highest alert in its colour; never the route (LOCKED:
## areas you haven't found stay unknown). EASY / MEDIUM / HARD switch it; his entries are teal, the one
## just entered blinks. BACK goes where it was opened from.
func _build_board() -> void:
	var n := _board_mission
	_header(L10n.t("MENU_HIGH_SCORES"), L10n.f("MISSION_LINE", {"n": "%02d" % n, "mission": mission_name(n)}))
	var size := _root.get_viewport_rect().size
	var tab_w := floorf((size.x - 28.0 - 2.0 * 6.0) / 3.0)
	var focus: Button = null
	for i in RouteGraph.SETTINGS.size():
		var s: String = RouteGraph.SETTINGS[i]
		var tab := BoardTab.new()
		tab.setting = s
		tab.on = s == _board_setting
		tab.position = Vector2(14.0 + i * (tab_w + 6.0), BOARD_TABS)
		tab.size = Vector2(tab_w, 16)
		tab.pressed.connect(func() -> void:
			clicked.emit()
			if s != _board_setting:
				_board_setting = s
				_board_flash = 0 if _board_back != Screen.END or s != String(_end_stats.get("setting", "")) else _board_flash
				_show(Screen.BOARD)
				var again := board_tab(s)
				if again != null:
					again.grab_focus())
		_root.add_child(tab)
		if tab.on:
			focus = tab
	var step := board_step(size.y)
	var entries := Progress.board(n, _board_setting)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var row := BoardRow.new()
		row.rank = i + 1
		row.entry = e
		row.mine = not e["house"]
		row.flash = row.mine and _board_flash > 0 and int(e["seq"]) == _board_flash
		row.position = Vector2(14, BOARD_ROWS + i * step)
		row.size = Vector2(size.x - 28, step - 4.0)
		_root.add_child(row)
	var back := _button(L10n.t("COMMON_BACK"), BOARD_ROWS + Progress.BOARD_SIZE * step + 4.0, func() -> void:
		if _board_back == Screen.END:
			_show(Screen.END)  # (as it was left: _end_done)
		else:
			_open(_board_back))
	(focus if focus != null else back).grab_focus()


## The board's switch and its first row (px).
const BOARD_TABS := 88.0
const BOARD_ROWS := 112.0


## How far apart the board's rows are (px) on a screen `height` high (BACK under the last).
static func board_step(height: float) -> float:
	return clampf(floorf((height - BOARD_ROWS - 40.0) / Progress.BOARD_SIZE), 28.0, 40.0)


## The board's switch for `setting` (while it's up), else null.
func board_tab(setting: String) -> Button:
	for c in _root.get_children():
		if c is BoardTab and not c.is_queued_for_deletion() and c.setting == setting:
			return c
	return null


## The board's rows (while it's up), top first.
func board_rows() -> Array:
	return _root.get_children().filter(func(c: Node) -> bool: return c is BoardRow and not c.is_queued_for_deletion())


# --- The demo: the end-of-demo screen, CREDITS, LICENCES, the iPhone's saves tip ----------

## RETRY or MAIN MENU on the debrief: on an escape's debrief (on any setting), the end-of-demo screen
## first, once (its CONTINUE then does what was pressed); otherwise straight on. Only from an escape's
## debrief: a death's or a capture's never opens it, even when the game was closed on his first
## escape's debrief before it showed (it waits for his next escape).
func _leave_debrief(then: Callable) -> void:
	if demo_end and _end_reason == &"extracted" and Progress.demo_end_due():
		Progress.mark_demo_end()
		open_demo_end(then)
		return
	then.call()


## The end-of-demo screen: CONTINUE does `then` (from the debrief); with no `then`, it's from CREDITS
## and its button goes BACK there.
func open_demo_end(then: Callable = Callable()) -> void:
	_demo_then = then
	_demo_from_credits = not then.is_valid()
	_show(Screen.DEMO_END)


func in_demo_end() -> bool:
	return _screen == Screen.DEMO_END


func in_credits() -> bool:
	return _screen == Screen.CREDITS


func in_licences() -> bool:
	return _screen == Screen.LICENCES


## The end-of-demo screen (the decision log's "The demo pass"): THANKS FOR PLAYING THE HOT EXFIL DEMO,
## that more missions are coming (the eight jobs still to come for CONDOR, by name, from the mission
## select's list), where to follow the game (FOLLOW_AT; nothing while it's empty), and CONTINUE (or
## BACK, from CREDITS).
func _build_demo_end() -> void:
	var size := _root.get_viewport_rect().size
	var top := tall_shift(size.y, 40.0)
	var heads := demo_end_lines()
	# THANKS FOR PLAYING / THE HOT EXFIL DEMO in the dossier header, the game's logo under it.
	_root.add_child(HeaderBar.new())
	var big := UiKit.fit_size(heads[0], 16, HEADER_W)
	_place_wide(UiKit.label(heads[0], big, UiKit.TEAL, HORIZONTAL_ALIGNMENT_CENTER), 44 if big == 16 else 48)
	_place_wide(UiKit.label(heads[1], 8, UiKit.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 66)
	var logo := Logo.new()
	_place_wide(logo, 86 + top)
	logo.offset_bottom = 86 + top + Logo.height()
	var y := 86.0 + top + Logo.height() + 14.0
	_place_wide(UiKit.label(heads[2], 8, UiKit.PAPER, HORIZONTAL_ALIGNMENT_CENTER), y)
	_place_wide(UiKit.label(heads[3], 8, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER), y + 13.0)
	# The jobs to come, on a codec panel, each COMING SOON.
	var coming := coming_missions()
	var box := Box.new()
	box.position = Vector2(26, y + 30.0)
	box.size = Vector2(size.x - 52, 12.0 + coming.size() * 12.0)
	_root.add_child(box)
	for i in coming.size():
		var l := UiKit.label(String(coming[i]), 8, UiKit.DIM)
		l.position = box.position + Vector2(12, 8 + i * 12.0)
		_root.add_child(l)
		var soon := UiKit.label(L10n.t("DEMO_SOON"), 8, Color(UiKit.TEAL, 0.7))
		soon.position = box.position + Vector2(box.size.x - 12 - UiKit.text_w(soon.text), 8 + i * 12.0)
		_root.add_child(soon)
	y = box.position.y + box.size.y + 14.0
	var follow := follow_lines()
	for i in follow.size():
		_place_wide(UiKit.label(follow[i], 8, UiKit.PAPER if i == 0 else UiKit.TEAL, HORIZONTAL_ALIGNMENT_CENTER), y)
		y += 12.0
	var button_y := maxf(y + 12.0, 410.0 + top)
	var b := _button(L10n.t("COMMON_BACK") if _demo_from_credits else L10n.t("COMMON_CONTINUE"), button_y, func() -> void:
		if _demo_from_credits:
			_open(Screen.CREDITS)
		elif _demo_then.is_valid():
			_demo_then.call())
	b.grab_focus()


## The lines across the end-of-demo screen's top (the tests read them).
static func demo_end_lines() -> PackedStringArray:
	return PackedStringArray([L10n.t("DEMO_THANKS"), L10n.t("DEMO_THE_DEMO"), L10n.t("DEMO_MORE"), L10n.t("DEMO_JOBS")])


## The missions still to come, as the end-of-demo screen lists them ("02 SHORT LEASH"...): every one
## not built yet.
static func coming_missions() -> PackedStringArray:
	var out := PackedStringArray()
	for i in Progress.MISSIONS.size():
		if not Progress.is_built(i + 1):
			out.append("%02d %s" % [i + 1, mission_name(i + 1)])
	return out


## Where to follow the game (FOLLOW_AT): its two lines, or none while it's empty.
static func follow_lines(at: String = FOLLOW_AT) -> PackedStringArray:
	if at.strip_edges() == "":
		return PackedStringArray()
	return PackedStringArray([L10n.t("DEMO_FOLLOW"), at.strip_edges().to_upper()])


## CREDITS (from the main menu): who made it, the engine it's made with (its licence under
## LICENCES, as the Godot licence asks), how its art and sound were made; LICENCES, ABOUT THE DEMO
## (the end-of-demo screen again) and BACK.
func _build_credits() -> void:
	_header(L10n.t("MENU_CREDITS"), L10n.t("CREDITS_SUB"))
	var top := tall_shift(_root.get_viewport_rect().size.y, 40.0)
	var y := 92.0 + top
	for block: Array in credit_blocks():
		_place_wide(UiKit.label(String(block[0]), 8, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER), y)
		_place_wide(UiKit.label(String(block[1]), UiKit.fit_size(String(block[1]), 16, HEADER_W), UiKit.TEAL, HORIZONTAL_ALIGNMENT_CENTER), y + 12.0)
		y += 34.0
		for extra in block.slice(2):
			_place_wide(UiKit.label(String(extra), 8, UiKit.PAPER, HORIZONTAL_ALIGNMENT_CENTER), y)
			y += 12.0
		y += 10.0
	# (30 px apart: each button's tap area is 30 px tall, clear of the next one's)
	_button(L10n.t("CREDITS_LICENCES"), y + 6.0, func() -> void: _open(Screen.LICENCES))
	_button(L10n.t("CREDITS_ABOUT"), y + 36.0, func() -> void: open_demo_end())
	_button(L10n.t("COMMON_BACK"), y + 66.0, func() -> void: _open(Screen.MAIN)).grab_focus()


## UNLOCKS (the decision log's "UNLOCKS: picking the operative's skin"): over the menu's scene, his
## model behind in full view; the carousel of skins along the bottom (UnlockCarousel), the name of the
## one shown over it, and under it CONFIRM (an unlocked one) or what unlocks it (a locked one, shown
## dark with a padlock in front of him); BACK. Opens on the active one.
func _build_unlocks() -> void:
	_back_to = Screen.MAIN
	var v := _root.get_viewport_rect().size
	_header(L10n.t("MENU_UNLOCKS"), L10n.t("UNLOCKS_SUB"))
	_skin_at = Skins.index_of(Progress.skin)
	_skin_lock = Padlock.new()
	_root.add_child(_skin_lock)
	_skin_name = UiKit.label("", 16, UiKit.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_place_wide(_skin_name, v.y - UNLOCKS_NAME_UP)
	_skin_line = UiKit.label("", 8, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_skin_line.add_theme_constant_override("line_spacing", 0)
	_place_wide(_skin_line, v.y - UNLOCKS_NAME_UP + 20.0)
	_carousel = UnlockCarousel.new(self)
	_root.add_child(_carousel)
	var left := _button("<", 0.0, func() -> void: show_skin(_skin_at - 1))
	left.set_anchors_preset(Control.PRESET_TOP_LEFT)
	left.offset_left = 6
	left.offset_right = 30
	left.offset_top = v.y - UNLOCKS_TILES_UP + 14.0
	left.offset_bottom = left.offset_top + 20
	var right := _button(">", 0.0, func() -> void: show_skin(_skin_at + 1))
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -30
	right.offset_right = -6
	right.offset_top = v.y - UNLOCKS_TILES_UP + 14.0
	right.offset_bottom = right.offset_top + 20
	_skin_confirm = _button(L10n.t("UNLOCKS_CONFIRM"), v.y - 66.0, confirm_skin)
	_button(L10n.t("COMMON_BACK"), v.y - 34.0, leave_unlocks).grab_focus()
	# The hidden DEV row: five taps on the title (DevTaps over it) show it under the subtitle.
	_dev_taps = 0
	_dev_row.clear()
	var taps := DevTaps.new(dev_tap)
	taps.position = Vector2(0, 28)
	taps.size = Vector2(v.x, 30)
	_root.add_child(taps)
	for i in 2:
		var b := _button("", 80.0, dev_toggle_all if i == 0 else dev_toggle_meter)
		b.offset_left = -126.0 if i == 0 else 2.0
		b.offset_right = -2.0 if i == 0 else 126.0
		b.visible = false
		_dev_row.append(b)
	if Progress.dev_all or Progress.dev_fast_meter:
		_show_dev_row()
	show_skin(_skin_at)


## UNLOCKS' title as a tap area for the hidden DEV row (it takes the taps, shows nothing).
class DevTaps extends Control:
	var on_tap: Callable

	func _init(c: Callable) -> void:
		on_tap = c
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			on_tap.call()
			accept_event()


## UNLOCKS, from the bottom of the screen up (px): the name's line, and the carousel's top.
const UNLOCKS_NAME_UP := 152.0
const UNLOCKS_TILES_UP := 116.0


func in_unlocks() -> bool:
	return _screen == Screen.UNLOCKS


## UNLOCKS: shows the `i`th (round the ends): on the model (skin_shown), its name, CONFIRM or what
## unlocks it, the padlock.
func show_skin(i: int) -> void:
	if _screen != Screen.UNLOCKS:
		return
	var n := Skins.LIST.size()
	_skin_at = ((i % n) + n) % n
	var id := String(Skins.LIST[_skin_at]["id"])
	var open := Progress.skin_unlocked(id)
	_skin_name.text = String(Skins.LIST[_skin_at]["name"])
	if open:
		_skin_line.text = L10n.t("UNLOCKS_ACTIVE") if id == Progress.skin else ""
		_skin_line.add_theme_color_override("font_color", UiKit.GREEN)
	else:
		_skin_line.text = "\n".join(UiKit.wrap(how_text(id), 240.0))
		_skin_line.add_theme_color_override("font_color", UiKit.AMBER)
	_skin_confirm.visible = open
	_skin_lock.visible = not open
	_carousel.queue_redraw()
	skin_shown.emit(id, not open)
	_fit_hits()


## What opens a locked skin, and how far he's got (the decision log's "The unlock rules"): "DOWN 500
## ENEMIES (137/500)", "SCORE OVER 123,456 IN ONE MISSION (BEST 98,750)".
func how_text(id: String) -> String:
	var r := Skins.rule_of(id)
	if r.is_empty():
		return ""
	var have := Progress.rule_progress(id)
	var args := {"need": Score.format(int(r.get("need", 0))), "have": Score.format(int(have[0])) if not have.is_empty() else "",
			"n": int(r.get("mission", 0)), "setting": L10n.setting_name(String(r.get("setting", "hard")))}
	return L10n.f(String(r["how"]), args)


## UNLOCKS' hidden DEV row (user: "need to add a dev button so i can unlock and test all in game"):
## a tap on the title; the fifth shows it (and it's there from the start while a switch is on).
func dev_tap() -> void:
	_dev_taps += 1
	if _dev_taps >= 5:
		_show_dev_row()


func _show_dev_row() -> void:
	for b in _dev_row:
		b.visible = true
	_dev_text()


func _dev_text() -> void:
	if _dev_row.size() == 2:
		_dev_row[0].text = L10n.t("UNLOCKS_DEV_LOCK" if Progress.dev_all else "UNLOCKS_DEV_ALL")
		_dev_row[1].text = L10n.t("UNLOCKS_DEV_SLOW" if Progress.dev_fast_meter else "UNLOCKS_DEV_FAST")


## DEV: every skin open, or locked again (back to what he's earned).
func dev_toggle_all() -> void:
	Progress.set_dev_all(not Progress.dev_all)
	_dev_text()
	show_skin(_skin_at)


## DEV: BISHOP's meter lines every 20 s, or every 2 minutes again.
func dev_toggle_meter() -> void:
	Progress.set_dev_fast_meter(not Progress.dev_fast_meter)
	_dev_text()


## The one shown in UNLOCKS (its Skins id).
func skin_showing() -> String:
	return String(Skins.LIST[_skin_at]["id"])


## UNLOCKS' CONFIRM: the one shown is his from now on (saved), back to the main menu.
func confirm_skin() -> void:
	if _screen != Screen.UNLOCKS or not Progress.choose_skin(skin_showing()):
		return
	_open(Screen.MAIN)


## UNLOCKS' BACK: the one he had on before, back on him, and the main menu.
func leave_unlocks() -> void:
	if _screen != Screen.UNLOCKS:
		return
	skin_shown.emit(Progress.skin, false)
	_open(Screen.MAIN)


## What CREDITS says, a block at a time: [its label, its headline, any lines under it].
static func credit_blocks() -> Array:
	return [
		[L10n.t("CREDITS_BY"), MADE_BY],
		[L10n.t("CREDITS_MADE_WITH"), "GODOT ENGINE", "GODOTENGINE.ORG", L10n.t("CREDITS_MIT")],
		[L10n.t("CREDITS_IN_CODE_WHAT"), L10n.t("CREDITS_IN_CODE"), L10n.t("CREDITS_BLENDER")],
	]


## LICENCES: as the Godot licence asks of a game made with it, its notice ("THIS GAME USES GODOT
## ENGINE, AVAILABLE UNDER THE FOLLOWING LICENSE:" and the licence text, from the engine itself, so it
## stays right whatever version it's exported with), then the third parties' notices inside the
## engine (each component's name, its copyright lines and its licence: Engine.get_copyright_info())
## and their licences' full texts (Engine.get_license_info()), scrolling (a drag, or the wheel).
## Built a few paragraphs a frame (LicenceView), so it opens at once.
func _build_licences() -> void:
	_header(L10n.t("CREDITS_LICENCES"), L10n.t("LICENCES_SUB"))
	var size := _root.get_viewport_rect().size
	var view := LicenceView.new()
	view.position = Vector2(12, 84)
	view.size = Vector2(size.x - 24, size.y - 84 - 34)
	_root.add_child(view)
	_button(L10n.t("COMMON_BACK"), size.y - 28, func() -> void: _open(Screen.CREDITS)).grab_focus()


## The licence screen's text, paragraph by paragraph ([text, colour] pairs): the Godot notice and
## licence, the third parties' notices, then their licences' texts. In the pixel font's letters
## (licence_text()).
static func licence_paragraphs() -> Array:
	var out: Array = []
	out.append(["THIS GAME USES GODOT ENGINE, AVAILABLE UNDER THE FOLLOWING LICENSE:", UiKit.TEAL])
	for p in Engine.get_license_text().split("\n\n"):
		if p.strip_edges() != "":
			out.append([licence_text(p), UiKit.PAPER])
	out.append(["THIRD-PARTY NOTICES", UiKit.TEAL])
	out.append([licence_text("Godot Engine includes software by third parties under their own licences, compatible with the MIT licence:"), UiKit.DIM])
	for c: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray([String(c.get("name", ""))])
		for part: Dictionary in c.get("parts", []):
			for who in part.get("copyright", []):
				lines.append("(C) " + String(who) + ".")
			lines.append("LICENCE: " + String(part.get("license", "")) + ".")
		out.append([licence_text(" ".join(lines)), UiKit.PAPER])
	out.append(["LICENCE TEXTS", UiKit.TEAL])
	var info := Engine.get_license_info()
	var names := info.keys()
	names.sort()
	for k in names:
		out.append([licence_text(String(k)), UiKit.AMBER])
		for p in String(info[k]).split("\n\n"):
			if p.strip_edges() != "":
				out.append([licence_text(p), UiKit.PAPER])
	return out


## Text as the pixel font draws it: the copyright sign as (C), a backtick as ', a backslash as /, the lines inside a paragraph joined
## (the label wraps it to the screen), and anything else it has no letter for left out.
static func licence_text(t: String) -> String:
	var s := t.replace("©", "(C)").replace("`", "'").replace("\\", "/").replace("\r", "")
	var lines := s.split("\n")
	for i in lines.size():
		lines[i] = lines[i].strip_edges()
	s = " ".join(lines).strip_edges()
	var out := ""
	for ch in s:
		var code := ch.unicode_at(0)
		if code >= 32 and code <= 126:
			out += ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out


## The iPhone's saves tip (user): only in Safari on an iPhone or iPad, and never once it's running
## from the Home Screen (there it keeps its saves: Safari can clear a site's saves after about a week
## unvisited). What the browser says about itself, read through JavaScriptBridge; never on any other
## platform or browser.
static func ios_tip_here() -> bool:
	if not OS.has_feature("web"):
		return false
	var js := "JSON.stringify({ua: navigator.userAgent || '', sa: navigator.standalone === true, " \
			+ "dm: !!(window.matchMedia && window.matchMedia('(display-mode: standalone)').matches), tp: navigator.maxTouchPoints || 0})"
	var got = JavaScriptBridge.eval(js, true)
	var info = JSON.parse_string(String(got)) if got is String else null
	if not info is Dictionary:
		return false
	return ios_tip_wanted(String(info.get("ua", "")), bool(info.get("sa", false)), bool(info.get("dm", false)), int(info.get("tp", 0)))


## The tip's rule, from what the browser says: `ua` its user agent, `standalone` navigator.standalone
## (true from the Home Screen), `display_standalone` the display-mode: standalone media query, and
## `touch_points` navigator.maxTouchPoints. Safari on iOS only: an iPhone, iPod or iPad (an iPad asks
## for the desktop site with a Mac's user agent, so a "Macintosh" with a touch screen counts), with
## Safari's Version/ and Safari/ marks and none of the other iOS browsers' or apps' (Chrome, Firefox,
## Edge, Opera, DuckDuckGo, Google, Yandex, and the in-app ones of Facebook, Instagram and others);
## and not from the Home Screen.
static func ios_tip_wanted(ua: String, standalone: bool, display_standalone: bool, touch_points: int) -> bool:
	if standalone or display_standalone:
		return false
	var ios := ua.contains("iPhone") or ua.contains("iPad") or ua.contains("iPod") or (ua.contains("Macintosh") and touch_points > 1)
	if not ios or not ua.contains("Safari/") or not ua.contains("Version/"):
		return false
	for other in ["CriOS", "FxiOS", "EdgiOS", "OPiOS", "OPT/", "DuckDuckGo", "GSA/", "YaBrowser", "FBAN", "FBAV", "Instagram",
			"Line/", "Twitter", "Snapchat", "TikTok", "musical_ly", "Pinterest", "LinkedInApp"]:
		if ua.contains(other):
			return false
	return true


## The iPhone's saves tip, up on the main menu.
func ios_tip_up() -> bool:
	return _ios_tip != null and is_instance_valid(_ios_tip) and not _ios_tip.is_queued_for_deletion()


# --- Building blocks ------------------------------------------------------------------

func _open(s: Screen) -> void:
	if s in [Screen.MAIN, Screen.PAUSE]:
		_back_to = s
	_show(s)


## The header's room for its title (big letters; a longer one is in small ones) and for the line
## under it ("// ..."; a longer one goes onto two lines, the title moving up for it).
const HEADER_W := 240.0
const HEADER_SUB_W := 240.0


func _header(title: String, sub: String) -> void:
	var bar := HeaderBar.new()
	_root.add_child(bar)
	var subs := UiKit.wrap("// " + sub, HEADER_SUB_W)
	var big := UiKit.fit_size(title, 16, HEADER_W)
	var two := subs.size() > 1
	_place_wide(UiKit.label(title, big, UiKit.TEAL, HORIZONTAL_ALIGNMENT_CENTER), (38.0 if two else 44.0) + (0.0 if big == 16 else 4.0))
	var s := UiKit.label("\n".join(subs.slice(0, 2)), 8, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	s.add_theme_constant_override("line_spacing", 0)
	_place_wide(s, 59.0 if two else 66.0)


func _place_wide(c: Control, y: float) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_WIDE)
	c.offset_top = y
	_root.add_child(c)


## A centred label across the screen, wrapped to `width` (8 px letters, 12 px a line).
func _wrapped(text: String, width: float, color: Color) -> Label:
	return UiKit.label("\n".join(UiKit.wrap(text, width)), 8, color, HORIZONTAL_ALIGNMENT_CENTER)


## A COLUMN_W-wide column for a screen's rows (SETTINGS, CONTROLS), centred on the screen however wide
## it is (Column), so the rows sit under the centred header and buttons. The rows go in it at their
## places on a 270-wide screen.
const COLUMN_W := 270.0
## The rows' column on the screen up now (SETTINGS, CONTROLS).
var _col: Control


func _column() -> Control:
	_col = Column.new()
	_root.add_child(_col)
	return _col


## The least height of a button's tap area (px; user: "tap areas of at least 30 px ... with the same
## look"): a button or slider drawn smaller takes taps above and below it too (TapButton, TapSlider,
## BoardTab: its `hit`), but only up to halfway to the next one above or below it, so two never share
## a spot (SETTINGS' rows are 21 px apart to fit a 480-high screen: theirs are 20 to 28 px).
const MIN_TAP := 30.0


## Sets every growable control's tap area on the screen up now (see MIN_TAP). Called once a screen's
## built; the areas are each control's own (they move with it as the screen's resized).
func _fit_hits() -> void:
	var all: Array[Control] = []
	for top in _root.get_children():
		if top.is_queued_for_deletion():
			continue
		for c in [top] + top.find_children("*", "Control", true, false):
			if (c is BaseButton or c is Slider) and (c as Control).is_visible_in_tree():
				all.append(c)
	for c in all:
		if not "hit" in c:
			continue
		var r := c.get_global_rect()
		var grow := maxf(0.0, (MIN_TAP - r.size.y) / 2.0)
		var top := r.position.y - grow
		var bottom := r.end.y + grow
		for o in all:
			var q := o.get_global_rect()
			if o == c or q.end.x <= r.position.x or q.position.x >= r.end.x:
				continue  # (itself, or beside it: never in its way)
			# (the line between them: halfway between their middles, never into either one as drawn)
			var halfway := (q.get_center().y + r.get_center().y) / 2.0
			if q.end.y <= r.position.y:
				top = maxf(top, clampf(halfway, q.end.y, r.position.y))
			elif q.position.y >= r.end.y:
				bottom = minf(bottom, clampf(halfway, r.end.y, q.position.y))
		c.set("hit", Rect2(0.0, top - r.position.y, r.size.x, bottom - top))


## Whether `p` (in `c`'s own pixels) is in its tap area `hit` (its own rect while that's unset).
static func in_hit(c: Control, hit: Rect2, p: Vector2) -> bool:
	return (hit if hit.has_area() else Rect2(Vector2.ZERO, c.size)).has_point(p)


func _button(text: String, y: float, action: Callable) -> Button:
	var b := TapButton.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.set_anchors_preset(Control.PRESET_CENTER_TOP)
	b.offset_left = -78
	b.offset_right = 78
	b.offset_top = y
	b.offset_bottom = y + 20
	b.pressed.connect(func() -> void:
		clicked.emit()
		action.call())
	_root.add_child(b)
	return b


func _section(title: String, y: float) -> float:
	var l := UiKit.label(title, 8, UiKit.RED)
	l.position = Vector2(20, y)
	_col.add_child(l)
	var w := UiKit.text_w(title)
	var line := ColorRect.new()
	line.color = Color(UiKit.RED, 0.5)
	line.position = Vector2(20 + w + 4, y + 4)
	line.size = Vector2(230 - w - 4, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(line)
	return y + SECTION_STEP[_roomy]


func _row_label(text: String, y: float) -> void:
	var l := UiKit.label(text, 8, UiKit.PAPER)
	l.position = Vector2(26, y + 3)
	_col.add_child(l)


## ON / OFF, in words.
static func on_off(on: bool) -> String:
	return L10n.t("SETTINGS_ON") if on else L10n.t("SETTINGS_OFF")


## A settings row's small button (CompactButton), `w` px wide, its right end at `right` (in the
## column), level with the row's label.
func _row_button(text: String, y: float, w: float, right: float = ROW_END) -> TapButton:
	var b := TapButton.new()
	b.text = text
	b.theme_type_variation = "CompactButton"
	_col.add_child(b)  # in the menu first, so its theme (and small size) applies
	b.position = Vector2(right - w, y - 1)  # level with the label
	b.size = Vector2(w, 15)
	return b


## The width a settings row's small button needs for the longest of `texts`: `least`, or more for a
## longer word (its padding, 6 px each side, round it).
static func row_button_w(texts: Array, least: float) -> float:
	var w := least
	for t in texts:
		w = maxf(w, ceilf(UiKit.text_w(String(t)) + 12.0))
	return w


func _toggle_row(text: String, key: String, y: float) -> float:
	_row_label(text, y)
	var b := _row_button(on_off(Settings.get_value(key)), y, row_button_w([on_off(true), on_off(false)], 48.0))
	b.pressed.connect(func() -> void:
		clicked.emit()
		Settings.set_value(key, not bool(Settings.get_value(key)))
		b.text = on_off(Settings.get_value(key)))
	return y + ROW_STEP[_roomy]


## SETTINGS' TIPS row (the first-time tips: FirstTips): ON / OFF, and SHOW AGAIN, which brings every
## tip back for the next run (and turns them on).
func _tips_row(y: float) -> float:
	_row_label(L10n.t("SETTINGS_TIPS"), y)
	var toggle_w := row_button_w([on_off(true), on_off(false)], 48.0)
	var toggle := _row_button(on_off(Settings.get_value("tips")), y, toggle_w)
	toggle.pressed.connect(func() -> void:
		clicked.emit()
		Settings.set_value("tips", not bool(Settings.get_value("tips")))
		toggle.text = on_off(Settings.get_value("tips")))
	var again := _row_button(L10n.t("SETTINGS_SHOW_AGAIN"), y, row_button_w([L10n.t("SETTINGS_SHOW_AGAIN"), L10n.t("SETTINGS_DONE")], 80.0),
			ROW_END - toggle_w - 8.0)
	again.pressed.connect(func() -> void:
		clicked.emit()
		Progress.reset_tips()
		Settings.set_value("tips", true)
		toggle.text = on_off(true)
		again.text = L10n.t("SETTINGS_DONE"))
	return y + ROW_STEP[_roomy]


func _slider_row(text: String, key: String, y: float, lo: float = 0, hi: float = 100) -> float:
	_row_label(text, y)
	var s := TapSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 5
	s.value = float(Settings.get_value(key))
	s.position = Vector2(140, y + SLIDER_Y[_roomy])
	s.size = Vector2(80, 10)
	_col.add_child(s)
	var v := UiKit.label(str(int(s.value)), 8, UiKit.TEAL)
	v.position = Vector2(226, y + 3)
	_col.add_child(v)
	s.value_changed.connect(func(val: float) -> void:
		v.text = str(int(val))
		Settings.set_value(key, int(val)))
	return y + ROW_STEP[_roomy]


## A choice's words on its button: "< AUTO >".
static func choice_text(words: String) -> String:
	return "< %s >" % words


## A row that steps through a setting's choices (`names`: each choice's id of its words), its button
## as wide as its longest choice needs (at least 94 px), its right end at the row's.
func _choice_row(text: String, key: String, names: Dictionary, y: float) -> float:
	_row_label(text, y)
	var words := names.values().map(func(id: String) -> String: return choice_text(L10n.t(id)))
	var b := _row_button(choice_text(L10n.t(names.get(Settings.get_value(key), "?"))), y, row_button_w(words, 94.0))
	b.pressed.connect(func() -> void:
		clicked.emit()
		var keys := names.keys()
		var i := (keys.find(Settings.get_value(key)) + 1) % keys.size()
		Settings.set_value(key, keys[i])
		b.text = choice_text(L10n.t(names[keys[i]])))
	return y + ROW_STEP[_roomy]


## SETTINGS' LANGUAGE row (the decision log's "Languages: Luxembourgish first"): each language in its
## own name (L10n.LANGUAGES: ENGLISH, LËTZEBUERGESCH), never translated; until one's picked, the phone's
## own is shown (L10n.detect). A press picks the next, and every screen is in it at once: SETTINGS is
## built again in it, the button still under the finger.
func _language_row(y: float) -> float:
	_row_label(L10n.t("SETTINGS_LANGUAGE"), y)
	var langs := L10n.LANGUAGES.keys()
	var now := L10n.language_for(String(Settings.get_value("language")))
	var words := L10n.LANGUAGES.values().map(func(n: String) -> String: return choice_text(n))
	var b := _row_button(choice_text(L10n.LANGUAGES.get(now, "?")), y, row_button_w(words, 94.0))
	b.pressed.connect(func() -> void:
		clicked.emit()
		Settings.set_value("language", langs[(langs.find(now) + 1) % langs.size()])
		_show(Screen.SETTINGS)
		var again := language_button()
		if again != null:
			again.grab_focus())
	_language_button = b
	return y + ROW_STEP[_roomy]


var _language_button: Button


## SETTINGS' LANGUAGE button (while SETTINGS is up), else null.
func language_button() -> Button:
	return _language_button if _screen == Screen.SETTINGS and is_instance_valid(_language_button) and not _language_button.is_queued_for_deletion() else null


## The main menu's backdrop: a gun-barrel reticle (a GoldenEye nod) behind the title.
## The game's name (user: "Hot exfil sounds cool"; the slanted-block logo from the mockups, in the
## game's own pixel font): HOT on a solid red block, EXFIL on a dark block outlined in teal, one
## over the other, both leaning like the game's other slanted blocks, a hard shadow under each.
class Logo extends Control:
	## The letters' size (the pixel font is crisp at 8, 16 or 24), a block's padding round them, how far
	## its top leans right of its bottom, the gap between the two, and the whole logo's height.
	const SIZE := 24
	const PAD := Vector2(9, 3)
	const SLANT := 7.0
	const GAP := 4.0
	const SHADOW := Vector2(3, 3)
	## HOT and EXFIL side by side on one row (else one over the other).
	static var one_row := false
	static func height() -> float:
		return SIZE + PAD.y * 2.0 + SHADOW.y if one_row else (SIZE + PAD.y * 2.0) * 2.0 + GAP + SHADOW.y

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := UiKit.font()
		var parts := [["HOT", UiKit.RED, UiKit.INK, false], ["EXFIL", UiKit.PANEL_SOLID, UiKit.TEAL, true]]
		var widths := []
		for row in parts:
			widths.append(f.get_string_size(String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + PAD.x * 2.0 + SLANT)
		var x := roundf((size.x - (float(widths[0]) + GAP * 1.5 + float(widths[1]))) / 2.0)
		var y := 0.0
		for i in parts.size():
			var row: Array = parts[i]
			var text: String = row[0]
			var r := Rect2(x if one_row else roundf((size.x - float(widths[i])) / 2.0), y, widths[i], SIZE + PAD.y * 2.0)
			draw_colored_polygon(_lean(Rect2(r.position + SHADOW, r.size)), Color(UiKit.INK, 0.9))
			draw_colored_polygon(_lean(r), row[1])
			if row[3]:
				var edge := _lean(r)
				edge.append(edge[0])
				draw_polyline(edge, UiKit.TEAL, 2.0)
			draw_string(f, Vector2(r.position.x + PAD.x + SLANT * 0.5, r.position.y + PAD.y + f.get_ascent(SIZE)), text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, row[2])
			if one_row:
				x += r.size.x + GAP * 1.5
			else:
				y += r.size.y + GAP

	## A block's shape: the box with its top leaning SLANT right of its bottom.
	static func _lean(r: Rect2) -> PackedVector2Array:
		return PackedVector2Array([r.position + Vector2(SLANT, 0.0), Vector2(r.end.x, r.position.y),
				r.end - Vector2(SLANT, 0.0), Vector2(r.position.x, r.end.y)])


class Reticle extends Control:
	## The lower red rule's height (under the mission line: the main menu sets it).
	static var rule_bottom := 166.0
	## The rings' centre height (behind the logo: the main menu sets it).
	static var ring_y := 122.0
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # added already: size it now

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(get_viewport_rect().size.x / 2.0, ring_y)
		for i in 4:
			draw_arc(c, 34.0 + i * 16.0, 0, TAU, 40, Color(UiKit.TEAL, 0.18 - i * 0.03), 1.0)
		var a := _t * 0.4
		for k in 4:
			var d := Vector2(cos(a + k * PI / 2.0), sin(a + k * PI / 2.0))
			draw_line(c + d * 26.0, c + d * 98.0, Color(UiKit.TEAL, 0.12), 1.0)
		draw_rect(Rect2(0, 62, get_viewport_rect().size.x, 1), Color(UiKit.RED, 0.4))
		draw_rect(Rect2(0, rule_bottom, get_viewport_rect().size.x, 1), Color(UiKit.RED, 0.4))


## A dossier header strip across the top of a menu screen.
class HeaderBar extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # added already: size it now

	func _draw() -> void:
		var w := get_viewport_rect().size.x
		UiKit.panel(self, Rect2(12, 34, w - 24, 46), UiKit.TEAL, UiKit.PANEL_SOLID, 8.0)


## The end screen's stamp: a big angled frame in the result's colour.
class Stamp extends Control:
	var col: Color

	func _init(c: Color) -> void:
		col = c

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # added already: size it now

	func _draw() -> void:
		var w := get_viewport_rect().size.x
		UiKit.panel(self, Rect2(14, 70, w - 28, 50), col, UiKit.PANEL_SOLID, 10.0)


## The debrief's codec panel: its header, and a rule between the route map and the tally (which
## are their own controls, laid over it: RouteMap and Tally).
class DebriefPanel extends Control:
	var rect := Rect2()
	## Its header (DEBRIEF, in words), and the mission and setting played (right of it), once the
	## header has typed out.
	var header := "DEBRIEF"
	var tag := ""
	## Letters of its header shown (it types out).
	var shown := 7:
		set(n):
			shown = n
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # added already: size it now

	func _draw() -> void:
		UiKit.panel(self, rect, UiKit.TEAL, UiKit.PANEL_SOLID, 8.0)
		var x := rect.position.x + 10.0
		draw_string(UiKit.font(), Vector2(x, rect.position.y + 16), header.substr(0, shown), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.RED)
		if tag != "" and shown >= header.length():
			var w := UiKit.font().get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(UiKit.font(), Vector2(rect.end.x - 10.0 - w, rect.position.y + 16), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.DIM)
		draw_rect(Rect2(x, rect.position.y + 96, rect.size.x - 20.0, 1), Color(UiKit.TEAL_DIM, 0.8))


## The end screen behind its buttons: a tap on it skips the route map and tally to the end.
class SkipArea extends Control:
	signal pressed

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # added already: size it now

	func _gui_input(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			pressed.emit()
			accept_event()


## A mission's file tab in the mission select, a button: its number on a slanted block, its name,
## and on the right a small mark for each of its settings (E, M, H: green once he's got out on it,
## teal while it's open, a padlock while it's locked), or COMING SOON for one not built yet. Pickable
## (it opens the mission's screen) when it's built and a setting is open; greyed otherwise.
class MissionRow extends Button:
	const MARK := Vector2(13.0, 11.0)
	const MARK_GAP := 3.0
	var number := 1
	var title := ""
	var built := true
	## Per setting (RouteGraph.SETTINGS' order): open, and got out of.
	var unlocked := []
	var cleared := []
	## His best time on each (s; < 0: none yet).
	var best := []

	## A best time on a mission row, to the second (never shown better than he did): "1:21"; "--"
	## for none.
	static func best_text(t: float) -> String:
		if t < 0.0:
			return "--"
		var s := floori(t)
		return "%d:%02d" % [s / 60, s % 60]

	## Whether mission n's row can be picked now: built, with a setting open.
	static func can_open(n: int) -> bool:
		if not Progress.is_built(n):
			return false
		for s in RouteGraph.SETTINGS:
			if Progress.is_unlocked(n, s):
				return true
		return false

	func playable() -> bool:
		return built and unlocked.has(true)

	func _ready() -> void:
		flat = true
		text = ""
		disabled = not playable()
		focus_mode = Control.FOCUS_ALL if playable() else Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var mode := get_draw_mode()
		var on := playable()
		var accent := UiKit.TEAL_DIM if on else Color(UiKit.DIM, 0.45)
		var fill := UiKit.PANEL_SOLID if on else Color(0.02, 0.04, 0.05, 0.9)
		if on and mode in [DRAW_PRESSED, DRAW_HOVER_PRESSED]:
			accent = UiKit.RED
			fill = Color(0.2, 0.05, 0.04, 0.95)
		elif on and (has_focus() or mode == DRAW_HOVER):
			accent = UiKit.TEAL
			fill = Color(0.04, 0.12, 0.12, 0.95)
		UiKit.panel(self, r, accent, fill, 6.0)
		var f := UiKit.font()
		var mid := roundf(size.y / 2.0)
		var block := Rect2(9.0, mid - 7.0, 23.0, 13.0)
		draw_colored_polygon(SettingChip.lean(block, 3.0), UiKit.RED if built else Color("3a2a28"))
		draw_string(f, Vector2(block.position.x + 5.0, mid + 3.0), "%02d" % number, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
				UiKit.INK if built else Color(UiKit.DIM, 0.8))
		var ink := UiKit.PAPER if on else UiKit.DIM
		if on and (has_focus() or mode == DRAW_HOVER):
			ink = UiKit.TEAL
		if not built:
			# Its name, COMING SOON at the right (under the name, if both don't fit on one line).
			var soon := L10n.t("COMING_SOON")
			var w := f.get_string_size(soon, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var one := 40.0 + UiKit.text_w(title) + 8.0 <= size.x - w - 10.0
			draw_string(f, Vector2(40.0, mid + 3.0 if one else mid - 2.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
			draw_string(f, Vector2(size.x - w - 10.0, mid + 3.0 if one else mid + 9.0), soon, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(UiKit.AMBER, 0.75))
			return
		# Built: its name, and under it his best time on each setting (user: "it could display the
		# best time for that mission ... E for easy, M for medium, H for hard"): "E 1:21  M --  H --".
		draw_string(f, Vector2(40.0, mid - 2.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
		var bx := 40.0
		for s in RouteGraph.SETTINGS.size():
			var t: float = best[s] if s < best.size() else -1.0
			var letter := L10n.setting_letter(RouteGraph.SETTINGS[s])
			draw_string(f, Vector2(bx, mid + 9.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(UiKit.DIM, 0.9))
			var v := best_text(t)
			draw_string(f, Vector2(bx + 12.0, mid + 9.0), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
					UiKit.AMBER if t >= 0.0 else Color(UiKit.DIM, 0.6))
			bx += 12.0 + f.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10.0
		# The marks, one per setting, right-aligned.
		var x := size.x - 10.0 - 3.0 * MARK.x - 2.0 * MARK_GAP
		for s in RouteGraph.SETTINGS.size():
			var m := Rect2(x + s * (MARK.x + MARK_GAP), mid - floorf(MARK.y / 2.0) - 1.0, MARK.x, MARK.y)
			var open: bool = s < unlocked.size() and unlocked[s]
			var done: bool = s < cleared.size() and cleared[s]
			var shape := SettingChip.lean(m, 2.0)
			if done:
				draw_colored_polygon(shape, UiKit.GREEN)
			else:
				draw_colored_polygon(shape, Color(0.03, 0.07, 0.08, 0.9))
				var edge := shape.duplicate()
				edge.append(shape[0])
				draw_polyline(edge, UiKit.TEAL_DIM if open else Color("2a3a3a"), 1.0)
			if open or done:
				var letter := L10n.setting_letter(RouteGraph.SETTINGS[s])
				draw_string(f, Vector2(m.position.x + 4.0, m.position.y + 9.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
						UiKit.INK if done else UiKit.PAPER)
			else:
				UiKit.draw_padlock(self, Vector2(m.position.x + 4.0, m.position.y + 2.0), Color(UiKit.DIM, 0.6))


## One setting of one mission on the mission's screen (EASY, MEDIUM or HARD), a big slanted block
## like the game's other buttons: the setting's name, whether he's got out on it, and his best time
## there on the right ("--" until he has one). Teal-edged and pickable when it's open and its mission
## is built; greyed with a big padlock while it's locked (user: "locked ones greyed with a padlock"),
## saying what clears it, and not pickable.
class SettingChip extends Button:
	const SLANT := 8.0
	var mission := 1
	var setting := "easy"
	var built := true
	var open := false
	var cleared := false
	## His best time on it (s; < 0: none yet), and his top score on its board (< 0: none yet).
	var best := -1.0
	var score := -1
	## The setting to clear to open it ("" for EASY).
	var needs := ""

	func playable() -> bool:
		return built and open

	func _ready() -> void:
		flat = true
		text = ""
		disabled = not playable()
		focus_mode = Control.FOCUS_ALL if playable() else Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var mode := get_draw_mode()
		var fill := Color(0.03, 0.08, 0.09, 0.92)
		var edge := UiKit.TEAL_DIM
		var ink := UiKit.PAPER
		if not playable():
			fill = Color(0.03, 0.05, 0.05, 0.8)
			edge = Color("223333")
			ink = Color(UiKit.DIM, 0.6)
		elif mode in [DRAW_PRESSED, DRAW_HOVER_PRESSED]:
			fill = Color(0.35, 0.08, 0.05, 0.95)
			edge = UiKit.RED
		elif has_focus() or mode == DRAW_HOVER:
			fill = Color(0.05, 0.16, 0.16, 0.95)
			edge = UiKit.TEAL
			ink = UiKit.TEAL
		var shape := lean(r, SLANT)
		draw_colored_polygon(shape, fill)
		var y := 2.0
		while y < size.y - 1.0:  # (faint scanlines, like the codec panels)
			draw_line(Vector2(SLANT * (1.0 - y / size.y) + 2.0, y), Vector2(size.x - SLANT * y / size.y - 1.0, y), Color(edge, 0.07), 1.0)
			y += 2.0
		var line := shape.duplicate()
		line.append(shape[0])
		draw_polyline(line, edge, 1.0)
		draw_line(shape[3] + Vector2(1, 0), shape[0] + Vector2(1, 0), edge, 3.0)  # the heavier leading edge, like a tab
		var f := UiKit.font()
		# Left: the setting's name (16 px), and under it whether he's got out on it (or what opens it).
		var top := roundf(size.y / 2.0) - 14.0
		var right := size.x - SLANT - 12.0
		# (a name too long for the big letters, by his time, is in small ones)
		var name := L10n.setting_name(setting)
		var big := UiKit.fit_size(name, 16, right - 72.0 - 8.0 - (SLANT + 12.0))
		draw_string(f, Vector2(SLANT + 12.0, top + (14.0 if big == 16 else 10.0)), name, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
		var status := L10n.t("CHIP_CLEARED") if cleared else L10n.t("CHIP_NOT_CLEARED")
		var status_col := UiKit.GREEN if cleared else Color(UiKit.DIM, 0.9)
		if not open:
			status = L10n.f("CHIP_CLEAR_TO_UNLOCK", {"setting": needs}) if needs != "" else L10n.t("CHIP_LOCKED")
			status_col = Color(UiKit.DIM, 0.7)
		elif not built:
			status = L10n.t("COMING_SOON")
			status_col = Color(UiKit.AMBER, 0.75)
		draw_string(f, Vector2(SLANT + 8.0, top + 28.0), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, status_col)
		# Right: a big padlock while it's locked; else BEST over his time.
		if not open:
			UiKit.draw_padlock(self, Vector2(right - 15.0, roundf(size.y / 2.0) - 10.0), ink, 3)
			return
		var label := L10n.t("CHIP_BEST")
		var t := Frontend.time_text(best) if best >= 0.0 else "--"
		draw_string(f, Vector2(right - f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, top + 4.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(UiKit.DIM, 0.9))
		draw_string(f, Vector2(right - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, top + 26.0), t,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.AMBER if best >= 0.0 else Color(UiKit.DIM, 0.6))
		# Under it, his top score on its board (the scoreboard: "--" until he has one).
		var pts := L10n.f("CHIP_PTS", {"score": Score.format(score) if score >= 0 else "--"})
		draw_string(f, Vector2(right - f.get_string_size(pts, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, top + 40.0), pts,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.TEAL if score >= 0 else Color(UiKit.DIM, 0.6))

	## A block's shape: the box with its top leaning `slant` right of its bottom.
	static func lean(r: Rect2, slant: float) -> PackedVector2Array:
		return PackedVector2Array([r.position + Vector2(slant, 0.0), Vector2(r.end.x, r.position.y),
				r.end - Vector2(slant, 0.0), Vector2(r.position.x, r.end.y)])


## The name entry's name: eight slots in a row, a letter (16 px) in each so far, the next slot's
## underline blinking (the cursor).
class NameSlots extends Control:
	const SLOT := Vector2(20, 22)
	const GAP := 4.0
	const H := 22.0
	var text := ""
	var _t := 0.0

	static func width() -> float:
		return Progress.NAME_MAX * (SLOT.x + GAP) - GAP

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var f := UiKit.font()
		for i in Progress.NAME_MAX:
			var r := Rect2(i * (SLOT.x + GAP), 0, SLOT.x, SLOT.y)
			draw_rect(r, Color(0.03, 0.08, 0.09, 0.92))
			var cursor := i == text.length()
			var line := UiKit.TEAL if cursor and fmod(_t, 0.8) < 0.5 else UiKit.TEAL_DIM
			draw_rect(Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), line)
			if i < text.length():
				var ch := text[i]
				var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				draw_string(f, Vector2(r.position.x + roundf((r.size.x - w) / 2.0) + 1.0, r.position.y + 17.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.PAPER)


## One of the name entry's big keys: a slanted block like the game's other buttons, its letter in
## 16 px (SP for the space; DEL; OK in red).
class KeyCap extends Button:
	const SLANT := 3.0
	var key := "A"

	func _ready() -> void:
		flat = true
		text = ""
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	func _draw() -> void:
		var mode := get_draw_mode()
		var fill := Color(0.03, 0.08, 0.09, 0.92)
		var edge := UiKit.TEAL_DIM
		var ink := UiKit.PAPER
		if key == "OK":
			fill = Color(0.24, 0.06, 0.04, 0.95)
			edge = UiKit.RED
		if mode in [DRAW_PRESSED, DRAW_HOVER_PRESSED]:
			fill = Color(0.35, 0.08, 0.05, 0.95)
			edge = UiKit.RED
		elif has_focus() or mode == DRAW_HOVER:
			fill = Color(0.45, 0.1, 0.06, 0.95) if key == "OK" else Color(0.05, 0.16, 0.16, 0.95)
			edge = UiKit.PAPER if key == "OK" else UiKit.TEAL
			ink = UiKit.PAPER if key == "OK" else UiKit.TEAL
		var shape := SettingChip.lean(Rect2(Vector2.ZERO, size), SLANT)
		draw_colored_polygon(shape, fill)
		var line := shape.duplicate()
		line.append(shape[0])
		draw_polyline(line, edge, 1.0)
		var f := UiKit.font()
		var label: String = {" ": L10n.t("KEY_SPACE"), "DEL": L10n.t("KEY_DEL"), "OK": L10n.t("KEY_OK")}.get(key, key)
		var px := 16 if label.length() == 1 and key.length() == 1 and key != " " else 8
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2(roundf((size.x - w) / 2.0) + 1.0, roundf(size.y / 2.0) + (7.0 if px == 16 else 4.0)), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


## A computer's keyboard on the name entry: letters, numbers, space, full stop and hyphen type;
## Backspace is DEL, Enter is OK.
class NameKeys extends Node:
	signal typed(key: String)

	func _input(event: InputEvent) -> void:
		var k := event as InputEventKey
		if k == null or not k.pressed or k.echo:
			return
		var out := ""
		match k.keycode:
			KEY_BACKSPACE, KEY_DELETE:
				out = "DEL"
			KEY_ENTER, KEY_KP_ENTER:
				out = "OK"
			_:
				var ch := String.chr(k.unicode).to_upper() if k.unicode > 0 else ""
				if ch.length() == 1 and Progress.NAME_CHARS.contains(ch):
					out = ch
		if out != "":
			get_viewport().set_input_as_handled()
			typed.emit(out)


## The board's EASY / MEDIUM / HARD switch: a small slanted tab, filled teal when it's the one shown.
class BoardTab extends Button:
	var setting := "easy"
	var on := false
	## Its tap area (taller than it's drawn: Frontend's _fit_hits).
	var hit := Rect2()

	func _has_point(p: Vector2) -> bool:
		return Frontend.in_hit(self, hit, p)

	func _ready() -> void:
		flat = true
		text = ""
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	func _draw() -> void:
		var mode := get_draw_mode()
		var fill := UiKit.TEAL if on else Color(0.03, 0.08, 0.09, 0.92)
		var edge := UiKit.TEAL if on else UiKit.TEAL_DIM
		var ink := UiKit.INK if on else UiKit.PAPER
		if mode in [DRAW_PRESSED, DRAW_HOVER_PRESSED]:
			fill = Color(0.35, 0.08, 0.05, 0.95)
			edge = UiKit.RED
			ink = UiKit.PAPER
		elif not on and (has_focus() or mode == DRAW_HOVER):
			edge = UiKit.TEAL
			ink = UiKit.TEAL
		var shape := SettingChip.lean(Rect2(Vector2.ZERO, size), 4.0)
		draw_colored_polygon(shape, fill)
		var line := shape.duplicate()
		line.append(shape[0])
		draw_polyline(line, edge, 1.0)
		if has_focus() and on:
			draw_polyline(line, UiKit.PAPER, 1.0)
		var f := UiKit.font()
		var label := L10n.setting_name(setting)
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(f, Vector2(roundf((size.x - w) / 2.0) + 1.0, 11.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)


## One place on the board: its number on a slanted block, the name and the score; under them, how
## the run ended and its highest alert (in its colour). His own entries are teal; the one just
## entered blinks. Never the route (LOCKED).
class BoardRow extends Control:
	## How an ending reads, [its name, its colour]: as the debrief names it (Frontend.END_TITLES).
	static func ending(id: String) -> Array:
		if not Frontend.END_TITLES.has(StringName(id)):
			return [id.to_upper(), UiKit.DIM]
		var info: Array = Frontend.end_title(StringName(id))
		return [info[0], info[2]]

	var rank := 1
	var entry := {}
	var mine := false
	var flash := false
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if flash:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiKit.panel(self, r, UiKit.TEAL if mine else UiKit.TEAL_DIM, Color(0.04, 0.12, 0.12, 0.95) if mine else UiKit.PANEL_SOLID, 6.0)
		var f := UiKit.font()
		var mid := roundf(size.y / 2.0)
		var block := Rect2(8.0, mid - 7.0, 23.0, 13.0)
		draw_colored_polygon(SettingChip.lean(block, 3.0), UiKit.TEAL if mine else UiKit.RED)
		draw_string(f, Vector2(block.position.x + 5.0, mid + 3.0), "%02d" % rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.INK)
		var lit := not flash or fmod(_t, 0.6) < 0.4
		var ink := UiKit.TEAL if mine else UiKit.PAPER
		if lit:
			draw_string(f, Vector2(40.0, mid - 2.0), String(entry.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
			var score := Score.format(int(entry.get("score", 0)))
			draw_string(f, Vector2(0, mid - 2.0), score, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10.0, 8, UiKit.AMBER)
		var end: Array = ending(String(entry.get("ending", "")))
		draw_string(f, Vector2(40.0, mid + 9.0), end[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(end[1], 0.8))
		# The highest alert in its colour (its number, if a long ending's words leave no room for its name).
		var alert := clampi(int(entry.get("alert", 1)), 1, 3)
		var word := Tally.alert_name(alert)
		if 40.0 + UiKit.text_w(end[0]) + 6.0 + UiKit.text_w(word) > size.x - 10.0:
			word = str(alert)
		draw_string(f, Vector2(0, mid + 9.0), word, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10.0, 8, Tally.ALERT_COLORS[alert])


## A menu button whose tap area can be taller than it's drawn (`hit`, in its own pixels: Frontend's
## _fit_hits), so a small one still takes a thumb.
class TapButton extends Button:
	var hit := Rect2()

	func _has_point(p: Vector2) -> bool:
		return Frontend.in_hit(self, hit, p)


## SETTINGS' sliders, the same (a tap or a drag anywhere in `hit` moves it: only across counts).
class TapSlider extends HSlider:
	var hit := Rect2()

	func _has_point(p: Vector2) -> bool:
		return Frontend.in_hit(self, hit, p)


## The rows' column (Frontend.COLUMN_W wide, as tall as the screen), centred across the screen to the
## pixel, and again whenever the screen's resized (a phone turned, Safari's bars).
class Column extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		get_viewport().size_changed.connect(_place)
		_place()

	func _place() -> void:
		var v := get_viewport_rect().size
		position = Vector2(maxf(0.0, floorf((v.x - Frontend.COLUMN_W) / 2.0)), 0.0)
		size = Vector2(Frontend.COLUMN_W, v.y)


## UNLOCKS' carousel (the decision log's "UNLOCKS"): a row of tiles along the bottom of the screen,
## each a small portrait of one (assets/ui/skins/<id>.png, made by art_source/operative/tools/
## skin_portraits.gd), the one shown in the middle, bigger and outlined; locked ones dark with a
## padlock. A tap on a tile shows it; a swipe across moves one along.
class UnlockCarousel extends Control:
	const TILE := 36.0
	const BIG := 48.0
	const STEP := 44.0
	var _fe: Frontend
	var _press := Vector2.ZERO
	var _down := false
	var _pics: Array[Texture2D] = []

	func _init(fe: Frontend) -> void:
		_fe = fe
		for s: Dictionary in Skins.LIST:
			_pics.append(load("res://assets/ui/skins/%s.png" % s["id"]) as Texture2D)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		var v := get_viewport_rect().size
		position = Vector2(34.0, v.y - Frontend.UNLOCKS_TILES_UP - 2.0)
		size = Vector2(v.x - 68.0, BIG + 4.0)
		clip_contents = true

	## Where the `k`th tile from the shown one (0) is centred, in its own pixels.
	func centre(k: int) -> Vector2:
		return Vector2(size.x / 2.0 + k * STEP + signf(k) * (BIG - TILE) / 2.0, size.y / 2.0)

	func _draw() -> void:
		var n := Skins.LIST.size()
		var reach := int(ceilf(size.x / 2.0 / STEP)) + 1
		for k in range(-reach, reach + 1):
			var i := ((_fe._skin_at + k) % n + n) % n
			var id := String(Skins.LIST[i]["id"])
			var open := Progress.skin_unlocked(id)
			var s := BIG if k == 0 else TILE
			var c := centre(k)
			var r := Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s))
			draw_rect(r.grow(1.0), UiKit.INK)
			draw_rect(r, Color(0.09, 0.11, 0.13))
			var tint := Color.WHITE if open else Color(0.09, 0.1, 0.12)
			if k != 0:
				tint = tint * Color(0.75, 0.75, 0.75)
			draw_texture_rect(_pics[i], r, false, tint)
			if not open:
				Padlock.draw_lock(self, c + Vector2(0, 2), 0.5 if k != 0 else 0.7, UiKit.AMBER if k == 0 else UiKit.DIM)
			if k == 0:
				draw_rect(r.grow(1.0), UiKit.TEAL, false, 2.0)
			if id == Progress.skin:
				draw_rect(Rect2(r.position + Vector2(2, s - 5), Vector2(s - 4, 3)), UiKit.GREEN)

	func _gui_input(event: InputEvent) -> void:
		var p := Vector2.ZERO
		var pressed := false
		var touch := false
		if event is InputEventScreenTouch:
			p = (event as InputEventScreenTouch).position
			pressed = (event as InputEventScreenTouch).pressed
			touch = true
		elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			p = (event as InputEventMouseButton).position
			pressed = (event as InputEventMouseButton).pressed
			touch = true
		if not touch:
			return
		accept_event()
		if pressed:
			_press = p
			_down = true
			return
		if not _down:
			return
		_down = false
		release(p)

	## A press let go at `p` (its own pixels): a swipe across moves one along (left: the next); a tap
	## on a tile shows it.
	func release(p: Vector2) -> void:
		var dx := p.x - _press.x
		if absf(dx) >= 16.0:
			_fe.clicked.emit()
			_fe.show_skin(_fe._skin_at + (1 if dx < 0.0 else -1))
			return
		var best := 0
		var near := INF
		for k in range(-4, 5):
			var d := absf(centre(k).x - p.x)
			if d < near:
				near = d
				best = k
		if best != 0 and near <= TILE / 2.0 + 2.0:
			_fe.clicked.emit()
			_fe.show_skin(_fe._skin_at + best)

	## A press at `p` (tests).
	func press(p: Vector2) -> void:
		_press = p
		_down = true


## UNLOCKS: the padlock in front of a locked skin's dark model (and on its tile: draw_lock).
class Padlock extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var v := get_viewport_rect().size
		# (in front of his chest under the menu, between the title and the name)
		draw_lock(self, Vector2(v.x / 2.0, minf(250.0, v.y - Frontend.UNLOCKS_NAME_UP - 50.0)), 1.6, UiKit.AMBER)

	## A pixel padlock centred on `c`, `k` times its 20 x 24 size: the shackle, the body, the keyhole.
	static func draw_lock(ci: CanvasItem, c: Vector2, k: float, col: Color) -> void:
		var body := Rect2(c + Vector2(-10, -2) * k, Vector2(20, 14) * k)
		var w := maxf(2.0, roundf(3.0 * k))
		var h := 11.0 * k
		var lx := c.x - 7.0 * k
		var rx := c.x + 7.0 * k - w
		var top := c.y - 12.0 * k
		for pass_ in 2:
			var g := 1.0 if pass_ == 0 else 0.0
			var col_ := UiKit.INK if pass_ == 0 else col
			ci.draw_rect(Rect2(lx - g, top - g, w + 2.0 * g, h + 2.0 * g), col_)
			ci.draw_rect(Rect2(rx - g, top - g, w + 2.0 * g, h + 2.0 * g), col_)
			ci.draw_rect(Rect2(lx - g, top - g, rx + w - lx + 2.0 * g, w + 2.0 * g), col_)
		ci.draw_rect(body.grow(1.0), UiKit.INK)
		ci.draw_rect(body, col)
		ci.draw_rect(Rect2(body.position, Vector2(body.size.x, maxf(1.0, 2.0 * k))), col.lightened(0.35))
		ci.draw_rect(Rect2(c + Vector2(-1.5, 2.0) * k, Vector2(3.0, 3.0) * k), UiKit.INK)
		ci.draw_rect(Rect2(c + Vector2(-0.75, 4.5) * k, Vector2(1.5, 4.0) * k), UiKit.INK)


## A plain codec panel (the end-of-demo screen's list of the jobs to come).
class Box extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		UiKit.panel(self, Rect2(Vector2.ZERO, size), UiKit.TEAL_DIM, UiKit.PANEL, 6.0)


## The iPhone's saves tip on the main menu (user: "ADD TO HOME SCREEN TO KEEP YOUR PROGRESS", with the
## share icon): a small codec panel across the top of the screen, over the swaying camera and clear of
## the title and the buttons, with an X; a tap on it closes it.
class IosTip extends Button:
	const TOP := 6.0
	const H := 50.0
	var _t := 0.0

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		text = ""
		var w := get_viewport_rect().size.x
		position = Vector2(8, TOP)
		size = Vector2(w - 16, H)
		add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	## Its lines (the tests read them): the headline, then how.
	static func lines() -> PackedStringArray:
		return PackedStringArray([L10n.t("IOS_ADD"), L10n.t("IOS_KEEP"), L10n.t("IOS_TAP"), L10n.t("IOS_THEN")])

	func _draw() -> void:
		var f := UiKit.font()
		var r := Rect2(Vector2.ZERO, size)
		UiKit.panel(self, r, UiKit.AMBER, Color(UiKit.PANEL, 0.94), 6.0)
		var ls := lines()
		# ADD TO HOME SCREEN / TO KEEP YOUR PROGRESS, an X to close it (a tap anywhere on it does).
		draw_string(f, Vector2(10, 13), ls[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.AMBER)
		draw_string(f, Vector2(size.x - 16, 13), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.DIM)
		draw_string(f, Vector2(10, 25), ls[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.PAPER)
		# TAP [share] THEN ADD TO HOME SCREEN: Safari's share icon, a box with an arrow up out of it.
		var x := 10.0
		draw_string(f, Vector2(x, 41), ls[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.DIM)
		x += f.get_string_size(ls[2] + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		share_icon(self, Vector2(x + 5, 37), UiKit.TEAL, 0.5 + 0.5 * sin(_t * 4.0))
		x += 16.0
		draw_string(f, Vector2(x, 41), ls[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.DIM)

	## Safari's share icon round `c`: an open-topped box with an arrow rising out of it (bob: 0..1,
	## the arrow's lift).
	static func share_icon(ci: CanvasItem, c: Vector2, col: Color, bob: float = 0.0) -> void:
		var box := PackedVector2Array([c + Vector2(-2, -3), c + Vector2(-5, -3), c + Vector2(-5, 5), c + Vector2(5, 5), c + Vector2(5, -3), c + Vector2(2, -3)])
		ci.draw_polyline(box, col, 1.0)
		var lift := -roundf(bob)
		ci.draw_line(c + Vector2(0, 2 + lift), c + Vector2(0, -7 + lift), col, 1.0)
		ci.draw_polyline(PackedVector2Array([c + Vector2(-3, -4 + lift), c + Vector2(0, -7 + lift), c + Vector2(3, -4 + lift)]), col, 1.0)


## The licence screen's text (Frontend.licence_paragraphs()), in a scrolling column: a drag (touch, or
## the mouse) or the wheel scrolls it; its paragraphs are added a few a frame so the screen opens at
## once.
class LicenceView extends ScrollContainer:
	const PER_FRAME := 12
	var _box: VBoxContainer
	var _todo: Array = []

	func _ready() -> void:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		_box = VBoxContainer.new()
		_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_theme_constant_override("separation", 6)
		add_child(_box)
		_todo = Frontend.licence_paragraphs()
		_add(PER_FRAME * 2)

	func _process(_delta: float) -> void:
		if not _todo.is_empty():
			_add(PER_FRAME)

	func _add(n: int) -> void:
		for i in mini(n, _todo.size()):
			var p: Array = _todo.pop_front()
			var l := UiKit.label(String(p[0]), 8, p[1])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(size.x - 10.0, 0)
			_box.add_child(l)

	## Whether every paragraph is in (the tests).
	func is_built() -> bool:
		return _todo.is_empty()

	## All of it, as shown.
	func text() -> String:
		var out := PackedStringArray()
		for l in _box.get_children():
			out.append((l as Label).text)
		return "\n".join(out)
