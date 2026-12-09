extends CanvasLayer
# Cutscene tools: letterbox bars, dialogue box, title cards and flashes.
# All waits use our own "tick" signal, so leaving the scene stops them safely.

signal tick(delta: float)

const NAMES := {"ren": ["REN", Color("c79cff")], "kira": ["KIRA", Color("ff9db0")], "sora": ["MASTER SORA", Color("bfe6e0")],
	"shadow": ["SHADOW", Color("ff6670")], "keeper": ["THE LANTERN KEEPER", Color("ffbe68")], "serpent": ["MIZUCHI", Color("8ce6ff")],
	"clock": ["THE CLOCKMAKER", Color("e8c070")], "hollow": ["THE HOLLOW", Color("b080ff")], "gold": ["REN", Color("ffe060")],
	"voice": ["???", Color("c8a8ff")], "echo": ["SHADOW", Color("8fb4ff")]}

const BOX_Y := 605.0

var active := false
var skipping := false
var _bark := Panel.new()
var _bark_face := TextureRect.new()
var _bark_name: Label
var _bark_text: Label
var _bark_tween: Tween
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _box := Panel.new()
var _face := TextureRect.new()
var _name: Label
var _text: Label
var _more: Label
var _skip: Label
var _flash := ColorRect.new()
var _card: Label
var _card_sub: Label
var _pressed := false


func _ready() -> void:
	layer = 5
	for r in [_top, _bottom]:
		r.color = Color.BLACK
		r.size = Vector2(1280, 70)
		add_child(r)
	_bottom.size.y = 120.0
	_top.position.y = -70
	_bottom.position.y = 720

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.02, 0.11, 0.9)
	style.set_corner_radius_all(18)
	style.set_border_width_all(2)
	style.border_color = Color(1, 0.88, 0.66, 0.75)
	_box.add_theme_stylebox_override("panel", style)
	_box.position = Vector2(160, BOX_Y)
	_box.size = Vector2(960, 112)
	_box.modulate.a = 0.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.position = Vector2(8, 6)
	_face.size = Vector2(100, 100)
	_box.add_child(_face)
	_name = Global.label("", 26)
	_name.position = Vector2(124, 3)
	_box.add_child(_name)
	_text = Global.label("", 24, Color.WHITE, Global.text_font)
	_text.position = Vector2(124, 39)
	_text.size = Vector2(792, 70)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_text)
	_more = Global.label("▼", 20, Color(1, 0.88, 0.66), Global.text_font)
	_more.position = Vector2(928, 82)
	_box.add_child(_more)
	_build_bark(style)
	_skip = Global.label("SPACE next     TAB skip scene", 18, Color(1, 1, 1, 0.65), Global.text_font)
	_skip.position = Vector2(990, 22)
	_skip.modulate.a = 0.0
	add_child(_skip)
	_card = Global.centered("", 84, 250, Color(1, 0.92, 0.72))
	_card_sub = Global.centered("", 34, 360)
	_card.modulate.a = 0.0
	_card_sub.modulate.a = 0.0
	add_child(_card)
	add_child(_card_sub)
	_flash.size = Vector2(1280, 720)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	move_child(_flash, _card.get_index())


func _process(delta: float) -> void:
	tick.emit(delta)


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("skip"):
		skipping = true
	elif event.is_action_pressed("confirm"):
		_pressed = true


func wait(time: float) -> void:
	var left := time
	while left > 0.0 and not skipping:
		left -= await tick


func begin() -> void:
	if _bark_tween:
		_bark_tween.kill()
	_bark.modulate.a = 0.0
	active = true
	skipping = false
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(_top, "position:y", 0.0, 0.6)
	t.tween_property(_bottom, "position:y", 602.0, 0.6)
	t.tween_property(_skip, "modulate:a", 1.0, 0.6)
	await wait(0.4)


func end() -> void:
	active = false
	skipping = false
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(_top, "position:y", -70.0, 0.5)
	t.tween_property(_bottom, "position:y", 720.0, 0.5)
	t.tween_property(_skip, "modulate:a", 0.0, 0.3)
	t.tween_property(_box, "modulate:a", 0.0, 0.25)


func say(who: String, line: String) -> void:
	if skipping:
		return
	_face.texture = load("res://art/face_%s.png" % who)
	_name.text = NAMES[who][0]
	_name.add_theme_color_override("font_color", NAMES[who][1])
	_text.text = line
	_text.visible_characters = 0
	_more.visible = false
	if _box.modulate.a < 0.9:
		_box.position.y = BOX_Y + 24.0
		var t := create_tween().set_parallel()
		t.tween_property(_box, "modulate:a", 1.0, 0.22)
		t.tween_property(_box, "position:y", BOX_Y, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pressed = false
	var shown := 0.0
	var idle := 0.0
	var blip := 0
	while not skipping:
		var d: float = await tick
		if shown < line.length():
			shown += d * 52.0
			_text.visible_characters = int(shown)
			if int(shown) / 4 != blip:
				blip = int(shown) / 4
				Global.sfx("jump", -30.0, 2.6 if who in ["kira", "ren", "gold"] else 1.5)
			if _pressed:
				shown = line.length()
				_text.visible_characters = -1
				_pressed = false
		else:
			_text.visible_characters = -1
			_more.visible = true
			_more.position.y = 82.0 + sin(Time.get_ticks_msec() * 0.008) * 3.0
			idle += d
			# long safety timeout so a scene never gets stuck
			if _pressed or idle > 12.0:
				break
	_pressed = false


# a short line that does not stop the game, shown under the floor
func bark(who: String, line: String, time := 3.4) -> void:
	_bark_face.texture = load("res://art/face_%s.png" % who)
	_bark_name.text = NAMES[who][0]
	_bark_name.add_theme_color_override("font_color", NAMES[who][1])
	_bark_text.text = line
	if _bark_tween:
		_bark_tween.kill()
	_bark_tween = create_tween()
	_bark_tween.tween_property(_bark, "modulate:a", 1.0, 0.2)
	_bark_tween.tween_interval(time)
	_bark_tween.tween_property(_bark, "modulate:a", 0.0, 0.4)


func _build_bark(style: StyleBox) -> void:
	_bark.add_theme_stylebox_override("panel", style)
	_bark.position = Vector2(300, 626)
	_bark.size = Vector2(680, 88)
	_bark.modulate.a = 0.0
	_bark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bark)
	_bark_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bark_face.position = Vector2(7, 7)
	_bark_face.size = Vector2(74, 74)
	_bark.add_child(_bark_face)
	_bark_name = Global.label("", 20)
	_bark_name.position = Vector2(96, 2)
	_bark.add_child(_bark_name)
	_bark_text = Global.label("", 19, Color.WHITE, Global.text_font)
	_bark_text.position = Vector2(96, 30)
	_bark_text.size = Vector2(570, 54)
	_bark_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bark.add_child(_bark_text)


# a conversation: [[who, line], ...]
func talk(lines: Array) -> void:
	for l in lines:
		await say(l[0], l[1])
	create_tween().tween_property(_box, "modulate:a", 0.0, 0.2)


func card(title: String, sub: String, time := 2.2) -> void:
	_card.text = title
	_card_sub.text = sub
	var t := create_tween().set_parallel()
	t.tween_property(_card, "modulate:a", 1.0, 0.6)
	t.tween_property(_card_sub, "modulate:a", 1.0, 0.6).set_delay(0.4)
	var left := minf(time, 0.9) if skipping else time
	while left > 0.0:
		left -= await tick
	var t2 := create_tween().set_parallel()
	t2.tween_property(_card, "modulate:a", 0.0, 0.6)
	t2.tween_property(_card_sub, "modulate:a", 0.0, 0.6)


func flash(color := Color.WHITE, time := 0.7) -> void:
	_flash.color = color
	create_tween().tween_property(_flash, "color:a", 0.0, time)


func fade_to(color: Color, time := 0.8) -> void:
	_flash.color = Color(color, _flash.color.a)
	create_tween().tween_property(_flash, "color:a", color.a, time)
	await wait(time)


func fade_back(time := 0.8) -> void:
	create_tween().tween_property(_flash, "color:a", 0.0, time)
	await wait(time)
