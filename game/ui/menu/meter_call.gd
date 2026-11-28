class_name MeterCall
extends Control
## A call across the top of the debrief (over its title box, in the room above it) (the decision log's "The unlock rules"): a cast member's
## card (Briefing.Portrait: their picture under the teal CRT), their name, and a line typed out.
##
## BISHOP's, "leave the meter running": CROSS caught, the debrief left open, the General calls every
## STEP seconds with the next of LINES; the last opens BISHOP. It counts only while the debrief is up
## and the game is in front: the call goes with the screen (the board, the name entry, a retry), and
## the game going to the background starts it again. VESPER's line when she's won: say().

## A call comes in (the level rings the codec), a letter is typed (a tick), a skin's opened.
signal called
signal typed
signal unlocked(id: String)

## Seconds between the General's calls (Progress.dev_fast_meter: DEV_STEP).
const STEP := 120.0
const DEV_STEP := 20.0
## His lines, in order (strings.csv); the last opens him.
const LINES := ["UNLOCKS_METER_1", "UNLOCKS_METER_2", "UNLOCKS_METER_3", "UNLOCKS_METER_4", "UNLOCKS_METER_5"]
## Their pictures (the conversations' own: briefing.json's cast).
const GENERAL := "res://assets/textures/portraits/general.jpg"
const BRIEFER := "res://assets/textures/portraits/briefer.jpg"
## Its height, the card's size, and the line's room (px).
const H := 64.0
const CARD := Vector2(40, 48)
const TEXT_W := 182.0
const PER_LETTER := 0.03

## The meter's running (start_meter), how long it's run (s) and how many lines he's said.
var running := false
var elapsed := 0.0
var said := 0
var _portrait: Briefing.Portrait
var _name: Label
var _text: Label
var _after: Label
var _typer: Typer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_portrait = Briefing.Portrait.new()
	_portrait.position = Vector2(5, 5)
	_portrait.size = CARD
	add_child(_portrait)
	_name = UiKit.label("", 8, UiKit.TEAL)
	_name.position = Vector2(CARD.x + 12, 4)
	add_child(_name)
	_text = UiKit.label("", 8, UiKit.PAPER)
	_text.position = Vector2(CARD.x + 12, 16)
	_text.add_theme_constant_override("line_spacing", 0)
	add_child(_text)
	_after = UiKit.label("", 8, UiKit.GREEN)
	add_child(_after)


## The seconds between his calls now.
func step() -> float:
	return DEV_STEP if _progress().dev_fast_meter else STEP


## The Progress autoload (looked up, so the tests' runner, compiled before the autoloads, can use this).
func _progress() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Progress")


## BISHOP's meter starts (from nothing).
func start_meter() -> void:
	running = true
	elapsed = 0.0
	said = 0
	visible = false


func _process(delta: float) -> void:
	if not running:
		return
	elapsed += delta / maxf(Engine.time_scale, 0.01)
	if elapsed < step() * (said + 1):
		return
	said += 1
	var last := said >= LINES.size()
	var opened: bool = last and _progress().earn_skin("bishop")
	say("BISHOP", GENERAL, L10n.t(LINES[said - 1]), L10n.f("DEBRIEF_OPERATIVE", {"name": "BISHOP"}) if opened else "")
	if last:
		running = false
		if opened:
			unlocked.emit("bishop")


## The game to the background: the meter starts again.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and running:
		start_meter()


## A call: `who`'s card (their picture at `picture`), the line typed out, then `after` (green: what
## it opened), if any.
func say(who: String, picture: String, line: String, after := "") -> void:
	visible = true
	_portrait.texture = load(picture) as Texture2D
	# Live, as on the conversations' cards (the decision log's "Live 3D portraits"); the picture's the
	# fallback.
	_portrait.facing = 1.0
	_portrait.room_top = 0.0  # (the head in the card: the screen's top is just over it)
	_portrait.model = who.to_lower() if Skins.has(who.to_lower()) else ""
	_portrait.power = 1.0
	_portrait.lit = 1.0
	_name.text = who
	_text.text = "\n".join(UiKit.wrap(line, TEXT_W))
	_after.text = after
	_after.position = Vector2(CARD.x + 12, 16 + 12 * _text.text.count("\n") + 12)
	if _typer != null:
		_typer.queue_free()
	_typer = Typer.new()
	_typer.add(_text.text, PER_LETTER, Typer.label_setter(_text))
	if after != "":
		_typer.add(after, PER_LETTER, Typer.label_setter(_after))
	_typer.typed.connect(func() -> void: typed.emit())
	add_child(_typer)
	queue_redraw()
	called.emit()


## The line, all of it at once (a tap on the debrief).
func finish() -> void:
	if _typer != null:
		_typer.finish()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.PANEL)
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.TEAL, false, 1.0)
