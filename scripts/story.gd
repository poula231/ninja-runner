extends "res://scripts/game.gd"
# The director: decides what happens and when. Runs, talks and boss fights all
# happen inside this one scene, so every moment flows into the next one.
#
# To change what people say, edit the lines in each chapter below.
# To make runs longer or shorter, edit RUN_GOALS (chapter 0 uses PORTAL_SCORE).

const BossShadow := preload("res://scripts/boss_shadow.gd")
const BossKeeper := preload("res://scripts/boss_keeper.gd")
const BossSerpent := preload("res://scripts/boss_serpent.gd")
const BossClock := preload("res://scripts/boss_clock.gd")
const BossHollow := preload("res://scripts/boss_hollow.gd")
const Echo := preload("res://scripts/echo.gd")
const GLOW := preload("res://art/glow.png")
const GROUND := 600.0
const RUN_GOALS := [0, 40, 45, 50]

const VIOLET := Color(0.62, 0.32, 1.0)
const GOLD := Color(1.0, 0.85, 0.3)

var _fresh := true              # first chapter after loading: no slow theme fade
var _dark_pulse := false
var _dark_on := false
var _pulse := 0.0
var _trail := 0.0


func _ready() -> void:
	super._ready()
	if Global.mode == "endless":
		_endless()
		return
	match Global.chapter:
		0:
			_prologue()
		1:
			_forest()
		2:
			_lake()
		3:
			_tower()
		_:
			_finale()


func _process(delta: float) -> void:
	super._process(delta)
	if arena and arena.boss and not arena.running:
		# bosses keep breathing while people talk
		if arena.boss.state == "intro":
			arena.boss.step(delta)
		if arena.boss.has_method("_follow"):
			arena.boss._follow()
	if _dark_pulse:
		_pulse -= delta
		if _pulse <= 0.0:
			_dark_on = not _dark_on
			_pulse = 3.0 if _dark_on else 4.5
			set_darkness(0.93 if _dark_on else 0.0)
			if _dark_on:
				Global.sfx("portal", -18.0, 0.5)
	if player.flying and player.alive:
		_trail -= delta
		if _trail <= 0.0:
			_trail = 0.05
			_golden_trail()


# ================================================================
#  ENDLESS
# ================================================================

func _endless() -> void:
	var stages := [
		["dusk", "", false, "run", "THE LONG ROAD"],
		["forest", "dark", false, "forest", "LIGHTS OUT"],
		["lake", "flip", true, "lake", "THE MIRROR TURNS"],
		["tower", "rewind", false, "clock", "TIME SLIPS"],
		["boss", "all", true, "boss", "THE HOLLOW HOUR"],
	]
	set_world("dusk", 0.0)
	Global.play_music("run")
	player.shadow_strength = 1.0
	show_run_hud(0)
	set_info("BEST  %d" % Global.best)
	banner("RUN", 1.2)
	runner.start("")
	var current := 0
	while not dead:
		await tick
		var n: int = runner.score / 40
		if n == current:
			continue
		current = n
		var s: Array = stages[n % stages.size()]
		set_world(s[0], 3.0)
		set_water(false, s[2])
		runner.set_gravity(1.0)
		runner.breathe()
		runner.penalty = s[1]
		runner.base_speed = 440.0 + 30.0 * (n / stages.size())
		_set_dark(s[1] == "dark" or s[1] == "all")
		Global.play_music(s[3], 2.0)
		banner(s[4], 2.0)


# ================================================================
#  PROLOGUE  -  the blade
# ================================================================

func _prologue() -> void:
	var retry := Global.checkpoint != "start"
	_powers(0)
	if retry:
		_world("boss")
		player.position = Vector2(300, GROUND)
		player.running = false
		runner.hide_decor()
	else:
		_world("dusk")
		Global.play_music("run")
		cinema.card("? ? ?", "", 1.2)
		banner("SPACE to jump  -  press twice to double jump", 3.0)
		if not await _run("", Global.PORTAL_SCORE):
			return
		await _portal_scene()
		Global.checkpoint = "boss"
	await _shadow_fight(retry)


func _portal_scene() -> void:
	Global.play_music("suspense", 2.5)
	set_world("night", 3.5)
	var blade := _blade(Vector2(690, 515))
	blade.modulate.a = 0.0
	create_tween().tween_property(blade, "modulate:a", 1.0, 1.0)
	var bob := blade.create_tween().set_loops()
	bob.tween_property(blade, "position:y", 500.0, 0.8).set_trans(Tween.TRANS_SINE)
	bob.tween_property(blade, "position:y", 525.0, 0.8).set_trans(Tween.TRANS_SINE)
	await wait(1.0)
	player.free_move = true
	player.controls = true
	banner("walk to it   ( A / D  or  arrows )", 3.0)
	while player.position.x < 640.0:
		await tick

	await _cine()
	look(Vector2(660, 500), 1.7, 0.9)
	await cinema.talk([["ren", "A kunai? Just... floating out here?"]])
	bob.kill()
	var grab := blade.create_tween().set_parallel()
	grab.tween_property(blade, "position", player.chest(), 0.35)
	grab.tween_property(blade, "scale", Vector2(0.4, 0.4), 0.35)
	await cinema.wait(0.4)
	blade.queue_free()
	Global.sfx("power", -4.0, 0.6)
	cinema.flash(Color(0.55, 0.2, 1.0, 0.75), 1.0)
	shake(0.55)
	_burst(player.chest(), VIOLET, 60)
	await cinema.wait(0.9)
	await cinema.talk([["voice", "...At last."], ["ren", "Okay. Who said that?"]])
	look(Vector2(880, 450), 1.35, 1.0)
	var portal := _portal(Vector2(1095, GROUND - 130))
	await cinema.wait(1.2)
	await cinema.talk([["ren", "And a door that wasn't there a second ago. Sure. Why not."]])
	look_reset()
	await _uncine()
	player.free_move = true
	banner("step into the portal", 2.4)
	while player.position.x < 1025.0:
		await tick

	# swallowed by the light: the new world is built while the screen is white
	player.controls = false
	player.frozen = true
	player.sprite.play("Jump")
	Global.sfx("portal")
	var pull := create_tween().set_parallel()
	pull.tween_property(player, "position", portal.position + Vector2(0, 50), 0.6).set_ease(Tween.EASE_IN)
	pull.tween_property(player.sprite, "scale", Vector2(0.05, 0.05), 0.6).set_ease(Tween.EASE_IN)
	pull.tween_property(player, "rotation", 3.0, 0.6)
	await wait(0.35)
	await cinema.fade_to(Color.WHITE, 0.4)
	portal.queue_free()
	set_world("boss", 0.0)
	runner.hide_decor()
	player.rotation = 0.0
	player.sprite.scale = Vector2(0.5, 0.5)
	_place(Vector2(300, GROUND))
	await wait(0.25)
	cinema.fade_back(1.0)


func _shadow_fight(retry: bool) -> void:
	Global.play_music("suspense")
	var boss := BossShadow.new()
	_make_arena(boss)
	_add_ledges()
	boss.position = Vector2(960, GROUND)
	boss.sprite.scale = Vector2(0.62, 0.0)
	await _cine()
	if not retry:
		look(Vector2(420, 500), 1.55)
		await cinema.talk([["ren", "...Where is this place?"]])
		# his own shadow slides out from under him
		var pool := _pool(player.position)
		player.shadow_strength = 0.0
		Global.sfx("warn", -4.0, 0.6)
		pool.create_tween().tween_property(pool, "position:x", 960.0, 1.5).set_trans(Tween.TRANS_SINE)
		look(Vector2(860, 500), 1.5, 1.5)
		await cinema.wait(1.6)
		_rise(boss, pool)
		await cinema.wait(0.9)
		await cinema.talk([
			["shadow", "Put. It. Down."],
			["ren", "Did my own shadow just talk to me?"],
			["shadow", "That thing in your hand. Drop it, or I will make you."],
			["ren", "Finders keepers."],
			["shadow", "...Then I'm sorry."]])
	else:
		player.shadow_strength = 0.0
		_rise(boss, null)
		await cinema.wait(0.9)
		await cinema.talk([["shadow", "I said drop it."]])
	look_reset(0.7)
	Global.play_music("boss", 0.4)
	cinema.card("SHADOW", "it knows every move you make", 1.4)
	await _uncine()
	boss.sprite.scale = Vector2(0.62, 0.62)
	boss.go("rest", 1.0)
	banner("J or CLICK to throw  -  beware your own echo", 3.2)
	_later(14.0, func(): arena.add_echo("hostile"))     # the echo joins in a little later, so the opening is fair
	if not await _fight("SHADOW"):
		return

	await _cine()
	_fallen(boss)
	await _go_to(330.0, 0.7)
	look(Vector2(560, 480), 1.35)
	await cinema.talk([["shadow", "You... don't understand..."], ["shadow", "It will eat... everything..."]])
	# it breaks into three pieces that flee in three directions
	var at: Vector2 = boss.center()
	boss.visible = false
	cinema.flash(Color(0.7, 0.4, 1.0, 0.8), 1.0)
	Global.sfx("slam", -2.0, 0.8)
	shake(0.7)
	_burst(at, VIOLET, 80, 480.0)
	look_reset(1.2)
	for target in [Vector2(-160, 120), Vector2(640, -200), Vector2(1440, 150)]:
		var shard := _orb(at, VIOLET, 0.45)
		var t := shard.create_tween()
		t.tween_interval(0.35)
		t.tween_property(shard, "position", target, 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_callback(shard.queue_free)
	await cinema.wait(1.9)
	_drop_arena()
	await _beginning()


# the first real piece of the story
func _beginning() -> void:
	Global.stop_music(1.5)
	light_offset = Vector2(0, -60)
	light_radius = 200.0
	set_darkness(0.97)
	set_world("night", 2.0)
	player.facing = 1.0
	look(Vector2(430, 480), 1.5, 2.0)
	await cinema.wait(2.2)
	await cinema.talk([["ren", "...Hey. Where is my shadow?"]])
	await cinema.wait(0.9)
	await cinema.talk([["voice", "You beat it."], ["voice", "That is the worst thing you could have done."]])
	Global.play_music("story", 3.0)
	var sora := _actor("sora", Vector2(1000, GROUND), -1.0)
	sora.shadow = 0.0
	sora.modulate.a = 0.0
	_lantern_for(sora)
	create_tween().tween_property(sora, "modulate:a", 1.0, 1.0)
	set_darkness(0.4)
	light_radius = 330.0
	look(Vector2(600, 480), 1.3, 1.6)
	await _move(sora, 700.0, 1.9)
	var kira := _actor("kira", Vector2(500, -90), -1.0)
	await _drop_in(kira, Vector2(500, GROUND))
	kira.play("Attack")
	await cinema.talk([
		["kira", "Drop the kunai. Now."],
		["ren", "I'd love to. It won't let go of my hand."],
		["sora", "Lower your blade, Kira. It has already chosen him."]])
	kira.play("Idle")
	await cinema.talk([
		["ren", "Chosen me for what? What IS this thing?"],
		["sora", "A prison. What sleeps inside it, we call the Hollow. It eats shadows."],
		["sora", "Yours felt it the moment you touched the blade. It was not trying to kill you."],
		["sora", "It was trying to make you let go."]])
	look(Vector2(420, 480), 1.85, 1.4)
	await cinema.wait(1.5)
	await cinema.talk([["ren", "...And I broke it."]])
	look(Vector2(560, 480), 1.35, 1.0)
	await cinema.talk([
		["sora", "Into three pieces. They fled to the only ones strong enough to hide them."],
		["sora", "The forest. The lake. The tower. Reach them before the Hollow does."],
		["kira", "And if he can't?"],
		["sora", "A body without a shadow fades. The edges first. Then the rest."]])
	_flicker(player)
	await cinema.talk([["ren", "Great. Love that. How do you know so much about it?"]])
	# the camera sinks to the old man's feet
	look(Vector2(570, 600), 1.95, 2.2)
	await cinema.wait(2.6)
	await cinema.talk([["sora", "Because I held it once."]])
	Global.sfx("slam", -4.0, 0.5)
	await cinema.fade_to(Color.BLACK, 0.5)
	sora.queue_free()
	kira.queue_free()
	set_darkness(0.0)
	light_offset = Vector2(40, -60)
	light_radius = 280.0
	look_reset(0.1)
	cinema.end()
	await wait(0.6)
	Global.play_music("final", 0.5)
	await cinema.card("SHADOW ECHO", "your story begins", 2.8)
	await wait(0.5)
	Global.reach(1)
	_fresh = true
	_forest()


# ================================================================
#  CHAPTER 1  -  the lantern forest
# ================================================================

func _forest() -> void:
	var retry := Global.checkpoint != "start"
	_open_chapter(1, "THE LANTERN FOREST", "forest", false, "forest")
	if not retry:
		await _banter("kira", [
			["kira", "Stay close. The Lantern Keeper doesn't like visitors."],
			["ren", "Does anyone out here like visitors?"],
			["kira", "He's holding a piece of your shadow, and he never gives anything back."],
			["ren", "Any advice?"],
			["kira", "When the lights go out, don't stop running."]])
		if not await _run("dark", RUN_GOALS[1], [
				["kira", "Jump early. You can't trust your eyes in here."],
				["voice", "...you don't need her. you have me..."]]):
			return
		Global.checkpoint = "boss"
	await _keeper_fight(retry)


func _keeper_fight(retry: bool) -> void:
	Global.play_music("suspense")
	await _cine()
	await _go_to(270.0, 0.5)
	runner.hide_decor()
	var boss := BossKeeper.new()
	_make_arena(boss)
	boss.position = Vector2(790, -60)
	boss.create_tween().tween_property(boss, "position", Vector2(790, 490), 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	set_darkness(0.55)
	await cinema.wait(1.8)
	if not retry:
		await cinema.talk([
			["keeper", "Another one who walks without a shadow."],
			["ren", "You've got a piece of mine. I'd like it back."],
			["keeper", "Would you? While you carry the very thing that eats them?"],
			["keeper", "Tell me, child. Do you not hear it?"]])
		cinema.flash(Color(0.5, 0.2, 1.0, 0.45), 0.8)
		await cinema.talk([
			["voice", "...he is old. strike first..."],
			["ren", "...No. I don't hear a thing."],
			["keeper", "Liar. Then find me in the dark."]])
	else:
		await cinema.talk([["keeper", "Once more. Light your way."]])
	look_reset()
	set_darkness(0.74)
	Global.play_music("boss", 0.4)
	cinema.card("THE LANTERN KEEPER", "light the lanterns  -  strike his shadow", 1.8)
	await _uncine()
	boss.go("rest", 1.6)
	if not await _fight("THE LANTERN KEEPER"):
		return

	set_darkness(0.35)
	await _cine()
	await _go_to(300.0, 0.7)
	boss.create_tween().tween_property(boss, "position", Vector2(760, GROUND - 10), 1.0).set_trans(Tween.TRANS_SINE)
	look(Vector2(560, 450), 1.15)
	await cinema.talk([
		["keeper", "Enough. Your light is steadier than I thought."],
		["keeper", "Your shadow came to my lanterns shaking. It begged me to hide it."],
		["ren", "From me?"],
		["keeper", "From what you carry. This time, listen to it."]])
	await _return_piece(boss.center(), 1, "DASH", "press K or SHIFT")
	Global.play_music("story")
	var ghost := _ghost(Vector2(430, GROUND), -1.0)
	look(Vector2(370, 490), 1.7)
	await cinema.talk([
		["echo", "Still reckless."],
		["ren", "...I'm sorry. I didn't know."],
		["echo", "Be sorry later. For now, I fight beside you."]])
	_absorb(ghost)
	banner("your echo now strikes with you, 3 seconds behind", 2.2)
	await wait(3.0)
	set_darkness(0.0)
	_drop_arena()
	look_reset()
	Global.reach(2)
	_lake()


# ================================================================
#  CHAPTER 2  -  the mirror lake
# ================================================================

func _lake() -> void:
	var retry := Global.checkpoint != "start"
	_open_chapter(2, "THE MIRROR LAKE", "lake", true, "lake")
	if not retry:
		await _banter("kira", [
			["kira", "Still in one piece. I'm almost impressed."],
			["kira", "Master Sora says the Hollow talks to whoever holds it. Does it talk to you?"],
			["ren", "...Now and then."],
			["kira", "If it ever starts sounding like a good idea, you tell me."],
			["ren", "And then you'll help?"],
			["kira", "Then I take your hand off."],
			["ren", "Comforting."]])
		banner("THE MIRROR TURNS THE WORLD OVER", 2.4)
		if not await _run("flip", RUN_GOALS[2], [
				["kira", "The lake can't tell up from down. Neither will you."],
				["voice", "...she is waiting for her chance. strike first..."]]):
			return
		Global.checkpoint = "boss"
	await _serpent_fight(retry)


func _serpent_fight(retry: bool) -> void:
	Global.play_music("suspense")
	runner.set_gravity(1.0)
	await _cine()
	await _go_to(190.0, 0.5)
	var boss := BossSerpent.new()
	_make_arena(boss)
	var rects: Array[Rect2] = [Rect2(70, 515, 240, 16), Rect2(375, 455, 200, 16), Rect2(705, 455, 200, 16), Rect2(970, 515, 240, 16)]
	arena.add_planks(rects)
	for p in arena.planks:
		var y: float = p.node.position.y
		p.node.position.y = 800.0
		p.node.create_tween().tween_property(p.node, "position:y", y, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	set_water(true)
	player.floor_y = 800.0
	player.platforms.assign(rects)
	await _hop(Vector2(190, 515), 0.7)
	boss.position = Vector2(900, 900)
	Global.sfx("slam", -4.0, 0.7)
	arena.splash(900.0)
	shake(0.5)
	boss.create_tween().tween_property(boss, "position", Vector2(880, 330), 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	look(Vector2(640, 400), 1.12, 1.4)
	await cinema.wait(1.8)
	if not retry:
		await cinema.talk([
			["serpent", "Little shadowless thing. You walk upon my mirror."],
			["serpent", "Look down. What looks back at you?"],
			["ren", "...Nothing."],
			["serpent", "Nothing. The Hollow has already started eating."],
			["ren", "Then give me my piece before it finishes."],
			["serpent", "Stand on my lake long enough to take it."]])
	else:
		await cinema.talk([["serpent", "Back already? The water remembers you."]])
	look_reset()
	Global.play_music("boss", 0.4)
	cinema.card("MIZUCHI", "strike while it is in the air  -  don't fall in", 1.8)
	await _uncine()
	boss.go("wait", 1.2)
	arena.water = true
	arena.echo_mode = "ally"
	arena.echo_power = 0.5
	if not await _fight("MIZUCHI"):
		return

	await _cine()
	var spot := Vector2(clampf(boss.position.x, 620.0, 960.0), 350.0)
	boss.create_tween().tween_property(boss, "position", spot, 0.9).set_trans(Tween.TRANS_SINE)
	boss.head.rotation = 0.0
	boss.head.flip_h = false
	await _hop(Vector2(190, 515), 0.7)
	look(Vector2(540, 420), 1.2)
	await cinema.talk([
		["serpent", "...Enough, little one. Take it."],
		["serpent", "But hear this. Your old master once stood where you stand."],
		["serpent", "He was offered the choice you will be offered. He chose the blade."]])
	await _return_piece(boss.center(), 2, "PARRY", "press L or C to send attacks back")
	arena.splash(boss.position.x)
	boss.create_tween().tween_property(boss, "position:y", 1100.0, 1.4).set_ease(Tween.EASE_IN)
	await cinema.wait(1.2)
	set_water(false, true)
	player.floor_y = GROUND
	player.platforms.clear()
	await _hop(Vector2(300, GROUND), 0.7)
	_drop_arena()
	Global.play_music("story")
	var kira := _actor("kira", Vector2(470, -90), -1.0)
	look(Vector2(390, 480), 1.55)
	await _drop_in(kira, Vector2(470, GROUND))
	await cinema.talk([
		["kira", "'He chose the blade.' What did she mean by that?"],
		["ren", "Ask him."],
		["kira", "...He raised me. I'm not sure I want the answer."]])
	_leap_away(kira)
	await cinema.wait(0.7)
	look_reset()
	Global.reach(3)
	_tower()


# ================================================================
#  CHAPTER 3  -  the clock tower
# ================================================================

func _tower() -> void:
	var retry := Global.checkpoint != "start"
	_open_chapter(3, "THE CLOCK TOWER", "tower", false, "clock")
	if not retry:
		await _banter("sora", [
			["sora", "The serpent talks too much."],
			["ren", "Was she wrong?"],
			["sora", "No. Forty years ago my shadow tried to take that blade from me. I won."],
			["sora", "I enjoyed winning. By the time I understood, the Hollow had eaten every piece."],
			["ren", "And you've been fading ever since."],
			["sora", "Slowly. Now listen. Near the tower, what you have passed may come back."]])
		banner("TIME SLIPS BACKWARDS", 2.2)
		if not await _run("rewind", RUN_GOALS[3], [
				["clock", "Tick. Tock. Running only makes you more punctual."],
				["voice", "...one more. then we will be whole..."]]):
			return
		Global.checkpoint = "boss"
	await _clock_fight(retry)


func _clock_fight(retry: bool) -> void:
	Global.play_music("suspense")
	await _cine()
	await _go_to(270.0, 0.5)
	runner.hide_decor()
	var boss := BossClock.new()
	_make_arena(boss)
	boss.position = Vector2(940, -220)
	boss.create_tween().tween_property(boss, "position", Vector2(940, 320), 1.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	look(Vector2(660, 420), 1.15, 1.2)
	await cinema.wait(1.6)
	if not retry:
		await cinema.talk([
			["clock", "Right on time. They always are."],
			["clock", "Two pieces with you, one inside my clock. Do you know what happens when all three meet?"],
			["ren", "I get my shadow back."],
			["clock", "Someone gets a shadow. Yes."],
			["ren", "...Move."]])
	else:
		await cinema.talk([["clock", "I have wound the hour back. Try again."]])
	look_reset()
	Global.play_music("boss", 0.4)
	cinema.card("THE CLOCKMAKER", "parry his gears back at him  ( L )", 2.0)
	await _uncine()
	boss.go("rest", 1.6)
	arena.echo_mode = "ally"
	arena.echo_power = 0.5
	banner("your shadow now blocks shots that hit it", 3.0)
	if not await _fight("THE CLOCKMAKER"):
		return

	await _cine()
	boss._beam.visible = false
	await _go_to(300.0, 0.7)
	boss.create_tween().tween_property(boss, "position", Vector2(920, 440), 0.9).set_trans(Tween.TRANS_SINE)
	look(Vector2(600, 450), 1.2)
	await cinema.talk([["clock", "Very well. Don't say I never asked."]])
	await _return_piece(boss.center(), 3, "SLOW TIME", "press I or Q")
	await _twist()


func _twist() -> void:
	Global.play_music("story")
	var ghost := _ghost(Vector2(430, GROUND), -1.0)
	var kira := _actor("kira", Vector2(580, -90), -1.0)
	look(Vector2(420, 480), 1.55)
	await _drop_in(kira, Vector2(580, GROUND))
	await cinema.talk([
		["kira", "All three. You actually did it. I really thought you'd..."],
		["ren", "Careful. That almost sounded nice."],
		["echo", "Ren. Drop the blade. Now, while I am whole."],
		["ren", "I've been trying to..."]])
	Global.stop_music(0.1)
	Global.sfx("slam", -2.0, 0.45)
	cinema.flash(Color(0.55, 0.15, 1.0, 0.9), 1.2)
	shake(0.9)
	light_offset = Vector2(40, -80)
	light_radius = 340.0
	set_darkness(0.85)
	var blade := _blade(player.chest())
	blade.create_tween().tween_property(blade, "position", Vector2(660, 360), 1.2).set_trans(Tween.TRANS_SINE)
	spot = Vector3(660, 360, 240.0)
	look(Vector2(520, 420), 1.35, 1.2)
	await cinema.wait(1.4)
	Global.play_music("suspense", 0.2)
	await cinema.talk([
		["hollow", "Thank you."],
		["hollow", "Three little pieces, hidden in three little places. I could never reach them."],
		["hollow", "So I let you do it."],
		["clock", "I did ask."]])
	# the blade drinks the whole shadow
	player.shadow_strength = 0.0
	Global.sfx("portal", -2.0, 0.5)
	var drag := ghost.create_tween().set_parallel()
	drag.tween_property(ghost, "position", blade.position + Vector2(0, 30), 1.1).set_ease(Tween.EASE_IN)
	drag.tween_property(ghost, "scale", Vector2(0.05, 0.05), 1.1).set_ease(Tween.EASE_IN)
	drag.chain().tween_callback(ghost.queue_free)
	_flicker(player)
	await cinema.talk([["echo", "REN!"]])
	cinema.flash(Color(0.55, 0.15, 1.0, 0.9), 1.4)
	shake(0.8)
	blade.queue_free()
	_drop_arena()
	kira.play("Attack")
	set_world("void", 2.5)
	set_darkness(0.0)
	spot = Vector3.ZERO
	# it climbs out wearing his face
	var copy := _actor("ren", Vector2(900, GROUND), -1.0)
	copy.shadow = 0.0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/hollow.gdshader")
	copy.sprite.material = paint
	copy.modulate.a = 0.0
	create_tween().tween_property(copy, "modulate:a", 1.0, 1.2)
	_burst(Vector2(900, 530), VIOLET, 70)
	look(Vector2(640, 460), 1.25, 1.2)
	await cinema.wait(1.4)
	await cinema.talk([["hollow", "Forty years. And at last, a shape I like."]])
	await cinema.fade_to(Color.BLACK, 0.8)
	copy.queue_free()
	kira.queue_free()
	light_offset = Vector2(40, -60)
	light_radius = 280.0
	look_reset(0.1)
	cinema.end()
	await wait(0.3)
	await cinema.card("FINAL CHAPTER", "your own face", 2.4)
	await wait(0.4)
	Global.reach(4)
	_fresh = true
	_finale()


# ================================================================
#  FINAL CHAPTER
# ================================================================

func _finale() -> void:
	var at_giant := Global.checkpoint == "final"
	var retry := Global.checkpoint != "start"
	_powers(4)
	_world("void")
	runner.hide_decor()
	_place(Vector2(300, GROUND))
	cinema.fade_back(1.0)
	if not at_giant:
		if not await _mirror_fight(retry):
			return
		Global.checkpoint = "final"
	await _giant_fight(at_giant)


func _mirror_fight(retry: bool) -> bool:
	Global.play_music("suspense")
	var boss := BossShadow.new()
	_make_arena(boss)
	boss.become_hollow()
	_add_ledges()
	boss.position = Vector2(960, GROUND)
	await _cine()
	look(Vector2(640, 480), 1.2)
	if not retry:
		var m: Dictionary = Global.moves
		var taunt := "You love to jump, don't you? Up and away from everything."
		if m.dash * 2 > m.jump:
			taunt = "Always dashing off. There is nowhere left to dash to."
		elif m.parry * 3 > m.jump:
			taunt = "You like to throw things back. Try throwing back yourself."
		await cinema.talk([
			["hollow", "I watched you the whole way here."],
			["hollow", taunt],
			["ren", "Give it back."],
			["hollow", "Come and take it. You're so good at taking."]])
	else:
		await cinema.talk([["hollow", "Again? You really are just like me."]])
	look_reset()
	Global.play_music("final", 0.4)
	cinema.card("THE HOLLOW", "it fights the way you do", 1.6)
	await _uncine()
	boss.go("rest", 1.2)
	arena.can_slow = true
	boss.angry.connect(_shadow_breaks_free)
	_later(22.0, func(): _shadow_breaks_free(2))         # help arrives early even if the fight is going slowly
	if not await _fight("THE HOLLOW"):
		return false
	await _cine()
	_fallen(boss)
	await _go_to(320.0, 0.7)
	look(Vector2(560, 480), 1.35)
	await cinema.talk([["hollow", "...Good. I was getting tired of being small."]])
	cinema.flash(Color(0.6, 0.2, 1.0, 0.9), 1.2)
	shake(0.9)
	_burst(boss.center(), VIOLET, 90, 560.0)
	_drop_arena()
	look_reset(1.0)
	return true


# runs `what` after some seconds of the fight, only if the same arena is still running
func _later(seconds: float, what: Callable) -> void:
	var mine := arena
	await get_tree().create_timer(seconds, false).timeout
	if arena != null and arena == mine and arena.running:
		what.call()


func _shadow_breaks_free(phase: int) -> void:
	if phase != 2 or arena == null or arena.echo != null:
		return
	arena.echo_power = 0.6
	arena.add_echo("ally")
	player.shadow_strength = 1.0
	cinema.flash(Color(0.45, 0.65, 1.0, 0.55), 0.8)
	Global.sfx("power", -2.0, 1.1)
	banner("YOUR SHADOW BREAKS FREE", 2.2)
	cinema.bark("echo", "Did you think I would stay swallowed? I'm with you.", 3.6)


func _giant_fight(retry: bool) -> void:
	Global.play_music("suspense", 0.5)
	player.shadow_strength = 1.0
	runner.hide_decor()
	var boss := BossHollow.new()
	_make_arena(boss)
	await _cine()
	await _go_to(300.0, 0.5)
	boss.create_tween().tween_property(boss, "position", Vector2(1000, 330), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	Global.sfx("slam", -4.0, 0.4)
	shake(1.2)
	look(Vector2(660, 400), 1.1, 2.0)
	await cinema.wait(2.4)
	var kira := _actor("kira", Vector2(430, -90))
	var sora := _actor("sora", Vector2(-90, GROUND))
	sora.shadow = 0.0
	_lantern_for(sora)
	if not retry:
		await cinema.talk([["hollow", "Forty years I waited for a whole one."], ["hollow", "Kneel."]])
		# one blow, and he is down
		cinema.flash(Color(0.6, 0.2, 1.0, 0.9), 0.8)
		shake(1.0)
		Global.sfx("slam")
		Global.sfx("dead", -4.0)
		_burst(player.chest(), VIOLET, 60)
		player.frozen = true
		player.sprite.play("Dead")
		Global.stop_music(0.8)
		light_offset = Vector2(0, -40)
		light_radius = 260.0
		set_darkness(0.7)
		look(Vector2(330, 500), 1.8, 1.0)
		await cinema.wait(1.8)
		await cinema.talk([["ren", "...I can't. It's too big."]])
		set_darkness(0.35)
		look(Vector2(420, 480), 1.45)
		await _drop_in(kira, Vector2(450, GROUND))
		await cinema.talk([["kira", "Get up. You still owe me a hand."]])
		Global.play_music("story", 2.0)
		await _move(sora, 170.0, 1.3)
		await cinema.talk([["sora", "I knelt, forty years ago. You will not."]])
		look(Vector2(480, 430), 1.2)
		for gift in [["keeper", "My lanterns are yours, child.", Vector2(-80, 80), Color(1.0, 0.62, 0.2)],
				["serpent", "Take my tide.", Vector2(700, 760), Color(0.35, 0.8, 1.0)],
				["clock", "And a little time. Do not waste it.", Vector2(1000, -80), Color(1.0, 0.82, 0.45)]]:
			var light := _orb(gift[2], gift[3], 0.5)
			light.create_tween().tween_property(light, "position", player.chest() + Vector2(0, 20), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			Global.sfx("portal", -10.0, 1.3)
			await cinema.talk([[gift[0], gift[1]]])
			light.queue_free()
			_burst(player.chest(), gift[3], 34, 240.0)
			Global.sfx("crystal", -4.0, 0.7)
		await cinema.talk([["echo", "On your feet. Together this time?"]])
		player.sprite.play("Idle")
		player.frozen = false
		await cinema.talk([["ren", "...Together."]])
	else:
		await _drop_in(kira, Vector2(450, GROUND))
		await _move(sora, 170.0, 1.0)
		await cinema.talk([["ren", "Round two. Together."]])
	await _transform()
	await cinema.talk([["gold", "My turn."]])
	_leap_away(kira, -1.0)
	_leap_away(sora, -1.0)
	set_darkness(0.0)
	light_offset = Vector2(40, -60)
	light_radius = 280.0
	set_world("gold", 2.0)
	bg.floor_visible(false, 1.2)
	bg.clouds_below(true)
	runner.cruise = 640.0
	player.frozen = false
	player.flying = true
	player.velocity = Vector2(0, -420)
	look_reset(1.0)
	await _uncine()
	boss.go("rest", 1.4)
	arena.flight = true
	arena.can_slow = true
	arena.echo_mode = "ally"
	arena.echo_power = 0.6
	banner("ARROWS / WASD to fly   -   hold J to strike", 3.4)
	_assists()
	if not await _fight("THE HOLLOW, UNMASKED"):
		return
	await _ending(boss)


# the golden form
func _transform() -> void:
	Global.stop_music(0.3)
	look(player.chest() + Vector2(30, 0), 2.1, 0.9)
	Global.sfx("portal", -2.0, 0.7)
	for i in 14:
		var from: Vector2 = player.chest() + Vector2.from_angle(TAU * i / 14.0) * 260.0
		var mote := _orb(from, GOLD, 0.2)
		var t := mote.create_tween()
		t.tween_property(mote, "position", player.chest(), 0.8).set_ease(Tween.EASE_IN)
		t.tween_callback(mote.queue_free)
	shake(0.5)
	await cinema.wait(0.85)
	cinema.flash(Color(1.0, 0.92, 0.55, 1.0), 1.3)
	player.go_gold(true)
	shake(1.0)
	Global.sfx("slam", -2.0, 1.3)
	Global.sfx("win", -4.0)
	_burst(player.chest(), GOLD, 110, 620.0)
	Global.play_music("super", 0.1)
	look(player.chest() + Vector2(40, 10), 1.6, 0.8)
	await cinema.wait(1.4)


# friends help from outside while he fights
func _assists() -> void:
	var fight := arena
	var turn := 0
	while true:
		await wait(5.5)
		if dead or arena != fight or not fight.running:
			return
		match turn % 5:
			0:
				cinema.bark("kira", "Eyes on the big one! I've got your side.", 2.4)
				_volley([Vector2(-40, 200), Vector2(-40, 290), Vector2(-40, 380), Vector2(-40, 470), Vector2(-40, 560), Vector2(-40, 330), Vector2(-40, 420)], Color(1.8, 0.7, 0.9))
			1:
				cinema.bark("keeper", "I will burn away its tricks.", 2.4)
				for s in fight.shots.duplicate():
					fight.spark(s.node.position, Color(1.0, 0.7, 0.25))
					fight._remove(fight.shots, s)
				cinema.flash(Color(1.0, 0.7, 0.3, 0.35), 0.7)
				Global.sfx("power", -6.0)
			2:
				cinema.bark("sora", "Breathe. You are not alone out there.", 2.4)
				if fight.hearts < 5:
					fight.hearts += 1
					set_hearts(fight.hearts)
					popup("+1", player.chest(), Color(1.0, 0.5, 0.6))
					Global.sfx("crystal", -4.0, 0.8)
			3:
				cinema.bark("serpent", "The tide fights for you.", 2.4)
				_volley([Vector2(200, 760), Vector2(330, 760), Vector2(460, 760), Vector2(590, 760), Vector2(720, 760), Vector2(850, 760)], Color(0.6, 1.4, 2.0))
			4:
				cinema.bark("clock", "Borrow a few seconds. I will want them back.", 2.4)
				fight.slow = 3.5
				tint(Color(0.35, 0.55, 1.0, 0.2), 3.5)
				Global.sfx("portal", -6.0, 0.55)
		turn += 1


func _volley(origins: Array, color: Color) -> void:
	var fight := arena
	for p in origins:
		if arena != fight or not fight.running:
			return
		var aim: Vector2 = (fight.boss.center() - p).normalized()
		fight._make_kunai(p, aim, false)
		fight.kunai.back().node.modulate = color
		Global.sfx("throw", -14.0)
		await wait(0.1)


func _ending(boss: Node2D) -> void:
	no_pause = true
	Global.finished = true
	Global.save()
	await _cine()
	look(Vector2(760, 380), 1.2, 1.0)
	Global.stop_music(2.0)
	await cinema.talk([["hollow", "No... I was so close... to being someone."]])
	for i in 7:
		_burst(boss.position + Vector2(randf_range(-130, 130), randf_range(-130, 130)), VIOLET if i % 2 == 0 else GOLD, 40)
		Global.sfx("slam", -8.0, 0.8 + i * 0.1)
		shake(0.4 + i * 0.08)
		await wait(0.22)
	await cinema.fade_to(Color.WHITE, 1.4)

	# morning
	_drop_arena()
	runner.cruise = 0.0
	player.flying = false
	player.go_gold(false)
	player.sprite.rotation = 0.0
	player.shadow_strength = 0.0
	player.floor_y = GROUND
	set_world("dawn", 0.0)
	bg.floor_visible(true, 0.0)
	bg.clouds_below(false, 0.0)
	set_darkness(0.0)
	_place(Vector2(400, GROUND))
	var kira := _actor("kira", Vector2(640, GROUND), -1.0)
	var sora := _actor("sora", Vector2(800, GROUND), -1.0)
	sora.shadow = 0.0
	var blade := _blade(Vector2(522, 560))
	look_reset(0.1)
	await wait(0.8)
	Global.play_music("ending", 2.0)
	cinema.fade_back(2.4)
	look(Vector2(560, 480), 1.45, 3.0)
	await cinema.wait(2.8)
	await cinema.talk([["ren", "Is it over?"], ["sora", "The blade is empty. Look."]])
	_burst(blade.position, Color(0.8, 0.75, 0.9), 50, 200.0)
	Global.sfx("hit", -6.0, 0.6)
	blade.queue_free()
	await cinema.wait(1.2)
	create_tween().tween_property(sora, "shadow", 1.0, 2.0)
	look(Vector2(760, 600), 2.0, 1.6)
	await cinema.wait(2.4)
	await cinema.talk([["sora", "...Oh. There you are, old friend."]])
	look(Vector2(520, 480), 1.5)
	await cinema.talk([
		["kira", "So. You get to keep both hands."],
		["ren", "Disappointed?"],
		["kira", "A little."]])
	await _go_to(320.0, 0.8)
	look(Vector2(330, 480), 1.8)
	var echo := Echo.new()
	echo.player = player
	stage.add_child(echo)
	await cinema.talk([["ren", "Hey. You still in there?"]])
	player._jump(820.0)
	await wait(3.4)
	await cinema.talk([["echo", "Three seconds behind you. Always."]])
	echo.queue_free()
	create_tween().tween_property(player, "shadow_strength", 1.0, 1.0)
	await cinema.wait(1.2)

	# and off they run
	look_reset(1.5)
	await _to_run_spot()
	player.running = true
	runner.decor_on = true
	runner.cruise = 420.0
	kira.play("Run")
	kira.sprite.flip_h = false
	create_tween().tween_property(kira, "position:x", 400.0, 1.6).set_trans(Tween.TRANS_SINE)
	_leap_away(sora, 1.0)
	cinema.end()
	await _credits()
	overlay.open("THE END", "thank you for playing", [["ENDLESS", _play_endless], ["MENU", Global.go.bind("menu")]])


func _play_endless() -> void:
	Global.mode = "endless"
	Global.go("game")


func _credits() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var roll := Control.new()
	layer.add_child(roll)
	var y := 0.0
	for line in [["NINJA RUNNER", 92], ["SHADOW ECHO", 46], ["", 60], ["a game by", 28], ["POULA", 54], ["", 60],
			["ninja art", 28], ["GameArt2D.com  (CC0)", 40], ["", 40], ["fonts", 28], ["Bangers  and  Nunito  (OFL)", 40], ["", 40],
			["music", 28], ["composed with FluidSynth  /  FluidR3 GM", 40], ["", 40], ["effects, interface and scenery", 28], ["made with Claude  (Anthropic)", 40], ["", 90],
			["THANK YOU FOR PLAYING", 56]]:
		var l := Global.centered(line[0], line[1], y, Color(1, 0.93, 0.76))
		roll.add_child(l)
		y += line[1] * 1.35
	roll.position.y = 740.0
	var t := roll.create_tween()
	t.tween_property(roll, "position:y", -y - 40.0, 16.0)
	await wait(16.2)
	layer.queue_free()


# ================================================================
#  building blocks used by the chapters
# ================================================================

# what Ren can do at the start of chapter n
func _powers(n: int) -> void:
	player.shadow_strength = [1.0, 0.0, 0.34, 0.67, 0.0][n]
	player.can_dash = n >= 2
	player.can_parry = n >= 3
	echo_blocks = n >= 3


func _world(theme: String, mirror := false) -> void:
	set_world(theme, 0.0 if _fresh else 3.0)
	set_water(false, mirror)
	runner.decor_on = true
	_fresh = false


func _open_chapter(n: int, title: String, theme: String, mirror: bool, music: String) -> void:
	_powers(n)
	if _fresh:
		_place(Vector2(240, GROUND))
	_world(theme, mirror)
	Global.play_music(music, 1.5)
	cinema.fade_back(1.2)
	cinema.card("CHAPTER %d" % n, title, 2.0)


func _set_dark(on: bool) -> void:
	_dark_pulse = on
	_dark_on = false
	_pulse = 2.5
	set_darkness(0.0)
	light_offset = Vector2(190, -60) if on else Vector2(40, -60)
	light_radius = 440.0 if on else 280.0


# a run until the score reaches goal. barks: lines said on the way
func _run(penalty: String, goal: int, barks := []) -> bool:
	await _to_run_spot()
	runner.score = 0
	runner.decor_on = true
	player.running = true
	player.free_move = false
	player.controls = true
	show_run_hud(goal)
	_set_dark(penalty == "dark")
	runner.start(penalty)
	var said := 0
	while runner.score < goal:
		await tick
		if dead:
			return false
		if said < barks.size() and runner.score >= goal * (said + 1) / (barks.size() + 1):
			cinema.bark(barks[said][0], barks[said][1])
			said += 1
	_set_dark(false)
	runner.stop()
	runner.set_gravity(1.0)
	hide_hud()
	while not runner.obstacles.is_empty() or not runner.items.is_empty():
		await tick
		if dead:
			return false
	player.running = false
	return true


# a talk on the move: the world keeps scrolling while they speak
func _banter(friend: String, lines: Array) -> void:
	hide_hud()
	player.controls = false
	player.free_move = false
	runner.cruise = 380.0
	cinema.begin()
	await _to_run_spot()
	player.running = true
	var a := _actor(friend, Vector2(-90, GROUND))
	if friend == "sora":
		a.shadow = 0.0
	a.play("Run")
	a.create_tween().tween_property(a, "position:x", 410.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	look(Vector2(420, 470), 1.3, 1.4)
	await cinema.wait(1.4)
	await cinema.talk(lines)
	_leap_away(a)
	look_reset(0.9)
	await _uncine()


func _cine() -> void:
	hide_hud()
	player.controls = false
	player.free_move = false
	player.running = false
	await cinema.begin()


func _uncine() -> void:
	cinema.end()
	# a short pause, so the key that closed the last line does not also jump
	await wait(0.2)
	player.controls = true


func _make_arena(boss: Node2D) -> void:
	arena = Arena.new()
	arena.game = self
	arena.player = player
	arena.invincible = invincible
	add_child(arena)
	move_child(arena, player.get_index())
	arena.attach(boss)


func _fight(title: String) -> bool:
	player.free_move = true
	player.controls = true
	player.running = false
	player.invulnerable = 0.6
	arena.start()
	show_fight_hud(title)
	var won: bool = await arena.finished
	if not won:
		return false
	await tick
	player.controls = false
	await _finisher()
	player.invulnerable = 0.0
	return true


# slow motion on the last hit
func _finisher() -> void:
	hide_hud()
	var at: Vector2 = arena.boss.center()
	Global.stop_music(1.0)
	Engine.time_scale = 0.3
	look(at, 1.45, 0.2)
	cinema.flash(Color(1, 1, 1, 0.9), 0.3)
	Global.sfx("slam")
	shake(0.6)
	_burst(at, Color(1.0, 0.9, 0.75), 70, 520.0)
	await wait(0.55)
	Engine.time_scale = 1.0
	Global.sfx("win", -8.0)
	look_reset(0.9)
	await wait(0.9)


func _drop_arena() -> void:
	var old := arena
	arena = null
	player.platforms.clear()
	player.invulnerable = 0.0
	var t := old.create_tween()
	t.tween_property(old, "modulate:a", 0.0, 0.7)
	t.tween_callback(old.queue_free)


func _add_ledges() -> void:
	var rects: Array[Rect2] = [Rect2(60, 455, 250, 20), Rect2(970, 455, 250, 20)]
	for r in rects:
		var s := Sprite2D.new()
		s.texture = preload("res://art/ledge.png")
		s.centered = false
		s.scale = Vector2(r.size.x / 440.0, 0.62)
		s.position = r.position - Vector2(0, 12.4)
		s.modulate = Color(0.86, 0.68, 0.8, 0.0)
		arena.add_child(s)
		arena.move_child(s, 0)
		s.create_tween().tween_property(s, "modulate:a", 1.0, 0.8)
	player.platforms.assign(rects)


# the three rewards: a piece flies home, and a new move comes with it
func _return_piece(from: Vector2, n: int, move: String, how: String) -> void:
	var piece := _orb(from, Color(0.55, 0.5, 1.0), 0.55)
	Global.sfx("portal", -6.0, 1.2)
	piece.create_tween().tween_property(piece, "position", player.chest(), 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await wait(1.2)
	piece.queue_free()
	cinema.flash(Color(0.6, 0.55, 1.0, 0.7), 0.9)
	shake(0.35)
	_burst(player.chest(), Color(0.65, 0.55, 1.0), 60)
	Global.sfx("win", -10.0, 1.2)
	player.shadow_strength = n / 3.0
	await cinema.card("SHADOW PIECE  %d / 3" % n, "NEW:  %s  -  %s" % [move, how], 2.4)


func _place(at: Vector2) -> void:
	player.position = at
	player.velocity = Vector2.ZERO
	player.facing = 1.0
	player.on_floor = true
	player.frozen = false
	player.sprite.flip_h = false


func _go_to(x: float, time := 0.8) -> void:
	var from: float = player.position.x
	if absf(x - from) < 8.0 and absf(player.position.y - GROUND) < 8.0:
		_place(Vector2(x, GROUND))
		return
	player.frozen = true
	player.sprite.flip_h = x < from
	player.sprite.flip_v = false
	player.sprite.play("Run")
	var t := create_tween()
	t.tween_property(player, "position", Vector2(x, GROUND), time)
	await cinema.wait(time)
	t.kill()
	_place(Vector2(x, GROUND))
	player.sprite.play("Idle")


func _to_run_spot() -> void:
	await _go_to(240.0, 0.6)


func _hop(to: Vector2, time := 0.7) -> void:
	player.frozen = true
	var from: Vector2 = player.position
	player.sprite.flip_h = to.x < from.x
	player.sprite.play("Jump")
	Global.sfx("jump", -10.0)
	var t := create_tween()
	t.tween_method(func(k: float): player.position = from.lerp(to, k) + Vector2(0, -sin(k * PI) * 130.0), 0.0, 1.0, time)
	await cinema.wait(time)
	t.kill()
	_place(to)
	player.sprite.play("Idle")


func _actor(who: String, at: Vector2, facing := 1.0) -> Node2D:
	var a := Actor.create(who, at, facing)
	stage.add_child(a)
	return a


func _move(a: Node2D, x: float, time := 1.0) -> void:
	var t: Tween = a.walk_to(x, time)
	await cinema.wait(time)
	t.kill()
	a.position.x = x
	a.play("Idle")


func _drop_in(a: Node2D, to: Vector2) -> void:
	a.position = Vector2(to.x, -90)
	a.play("Jump")
	var t := a.create_tween()
	t.tween_property(a, "position", to, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await cinema.wait(0.45)
	t.kill()
	a.position = to
	a.play("Idle")
	shake(0.2)
	Global.sfx("slam", -14.0, 1.6)
	_burst(to, Color(1.0, 0.92, 0.8, 0.7), 18, 200.0)


func _leap_away(a: Node2D, dir := 1.0) -> void:
	a.play("Jump")
	a.sprite.flip_h = dir < 0.0
	var t := a.create_tween().set_parallel()
	t.tween_property(a, "position", a.position + Vector2(320.0 * dir, -460.0), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(a, "modulate:a", 0.0, 0.7)
	t.chain().tween_callback(a.queue_free)


# the blue shape of his shadow
func _ghost(at: Vector2, facing: float) -> Node2D:
	var a := _actor("ren", at, facing)
	a.shadow = 0.0
	a.sprite.self_modulate = Color(0.3, 0.45, 1.5, 0.8)
	a.modulate.a = 0.0
	create_tween().tween_property(a, "modulate:a", 1.0, 0.8)
	_burst(at + Vector2(0, -60), Color(0.5, 0.65, 1.0), 30, 200.0)
	return a


func _absorb(ghost: Node2D) -> void:
	var t := ghost.create_tween().set_parallel()
	t.tween_property(ghost, "position", player.position, 0.7).set_trans(Tween.TRANS_SINE)
	t.tween_property(ghost, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(ghost.queue_free)
	Global.sfx("portal", -10.0, 1.5)


func _lantern_for(a: Node2D) -> void:
	var glow := Sprite2D.new()
	glow.texture = GLOW
	glow.position = Vector2(44, -56)
	glow.scale = Vector2(0.8, 0.8)
	glow.modulate = Color(1.0, 0.72, 0.3, 0.6)
	a.add_child(glow)
	var lamp := Sprite2D.new()
	lamp.texture = preload("res://art/lantern.png")
	lamp.position = Vector2(44, -52)
	lamp.scale = Vector2(0.45, 0.45)
	a.add_child(lamp)
	if a.sprite.flip_h:
		glow.position.x = -44.0
		lamp.position.x = -44.0


func _blade(at: Vector2) -> Node2D:
	var b := Node2D.new()
	var halo := Sprite2D.new()
	halo.texture = GLOW
	halo.scale = Vector2(0.65, 0.65)
	halo.modulate = Color(0.55, 0.2, 1.0, 0.85)
	b.add_child(halo)
	var k := Sprite2D.new()
	k.texture = preload("res://art/kunai.png")
	k.rotation = PI
	k.scale = Vector2(0.65, 0.65)
	b.add_child(k)
	b.position = at
	stage.add_child(b)
	return b


func _portal(at: Vector2) -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.add_animation("spin")
	frames.set_animation_speed("spin", 14.0)
	for i in 12:
		var tex := AtlasTexture.new()
		tex.atlas = preload("res://art/portal_sheet.png")
		tex.region = Rect2(i * 220, 0, 220, 320)
		frames.add_frame("spin", tex)
	var p := AnimatedSprite2D.new()
	p.sprite_frames = frames
	p.position = at
	p.scale = Vector2.ZERO
	stage.add_child(p)
	p.play("spin")
	p.create_tween().tween_property(p, "scale", Vector2(0.85, 0.85), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Global.sfx("portal")
	return p


# the dark shape that slides across the floor
func _pool(at: Vector2) -> Polygon2D:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(Vector2(cos(a) * 50.0, sin(a) * 11.0))
	p.polygon = pts
	p.color = Color(0.02, 0.0, 0.05, 0.85)
	p.position = at + Vector2(0, 2)
	stage.add_child(p)
	return p


func _rise(boss: Node2D, pool: Polygon2D) -> void:
	Global.sfx("portal", -6.0, 0.6)
	shake(0.4)
	boss.sprite.create_tween().tween_property(boss.sprite, "scale", Vector2(0.62, 0.62), 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst(boss.position + Vector2(0, -20), Color(0.5, 0.0, 0.1), 50, 300.0)
	if pool:
		var t := pool.create_tween()
		t.tween_property(pool, "modulate:a", 0.0, 0.8)
		t.tween_callback(pool.queue_free)


func _fallen(boss: Node2D) -> void:
	boss.sprite.scale = Vector2(0.62, 0.62)
	boss.sprite.modulate = Color.WHITE
	boss.sprite.flip_h = true
	boss.sprite.play("Dead")
	boss.create_tween().tween_property(boss, "position", Vector2(720, GROUND), 0.6).set_trans(Tween.TRANS_SINE)


func _flicker(node: Node2D) -> void:
	var t := node.create_tween()
	for i in 6:
		t.tween_property(node, "modulate:a", 0.25, 0.07)
		t.tween_property(node, "modulate:a", 1.0, 0.12)


func _orb(at: Vector2, color: Color, size := 0.35) -> Node2D:
	var holder := Node2D.new()
	holder.position = at
	holder.z_index = 6
	var trail := CPUParticles2D.new()
	trail.local_coords = false
	trail.amount = 26
	trail.lifetime = 0.45
	trail.spread = 180.0
	trail.gravity = Vector2.ZERO
	trail.initial_velocity_min = 5.0
	trail.initial_velocity_max = 40.0
	trail.scale_amount_min = 3.0
	trail.scale_amount_max = 8.0
	trail.color = Color(color, 0.8)
	Global.fx(trail, "dot", true, 2.4)
	holder.add_child(trail)
	for part in [[size, color], [size * 0.4, Color.WHITE]]:
		var s := Sprite2D.new()
		s.texture = GLOW
		s.scale = Vector2.ONE * part[0]
		s.modulate = part[1]
		holder.add_child(s)
		# the glow breathes a little instead of being a flat disc
		var pulse := s.create_tween().set_loops()
		pulse.tween_property(s, "scale", s.scale * randf_range(1.08, 1.2), randf_range(0.35, 0.6)).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(s, "scale", s.scale, randf_range(0.35, 0.6)).set_trans(Tween.TRANS_SINE)
	add_child(holder)
	return holder


func _burst(at: Vector2, color: Color, amount := 40, power := 380.0) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.9
	p.spread = 180.0
	p.gravity = Vector2(0, 220)
	p.initial_velocity_min = power * 0.3
	p.initial_velocity_max = power
	p.scale_amount_min = 3.0
	p.scale_amount_max = 9.0
	p.color = color
	p.z_index = 6
	Global.fx(p, "spark" if amount > 30 else "dot", true, 2.8)
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _golden_trail() -> void:
	var s := Sprite2D.new()
	s.texture = player.sprite.sprite_frames.get_frame_texture(player.sprite.animation, player.sprite.frame)
	s.centered = false
	s.offset = player.sprite.offset
	s.scale = player.sprite.scale
	s.rotation = player.sprite.rotation
	s.position = player.position
	s.modulate = Color(1.0, 0.75, 0.15, 0.45)
	add_child(s)
	move_child(s, player.get_index())
	var t := s.create_tween().set_parallel()
	t.tween_property(s, "position:x", s.position.x - 140.0, 0.3)
	t.tween_property(s, "modulate:a", 0.0, 0.3)
	t.chain().tween_callback(s.queue_free)
