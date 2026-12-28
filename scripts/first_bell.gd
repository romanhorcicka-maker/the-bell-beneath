extends Node2D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const SENTINEL_SCRIPT = preload("res://scripts/sentinel.gd")
const COMBAT_DEBUG_SCRIPT = preload("res://scripts/combat_debug_overlay.gd")
const BELL_POSITION := Vector2(580.0, 608.0)
const CHECKPOINT_POSITION := Vector2(580.0, 570.0)

var player
var sentinel
var backdrop_texture: Texture2D
var ornate_backdrop_texture: Texture2D
var stone_dragon_texture: Texture2D
var stone_floor_texture: Texture2D
var stone_ledge_texture: Texture2D
var bell_texture: Texture2D
var ornate_bell_texture: Texture2D
var intro_texture: Texture2D
var sound_effects: Dictionary = {}
var sound_players: Array[AudioStreamPlayer2D] = []
var ambience_player: AudioStreamPlayer
var intro_howl_player: AudioStreamPlayer
var checkpoint_activated := false
var victory := false
var combat_debug := false
var message_time := 0.0
var distant_bell_time := 16.0
var camera_shake := 0.0
var combat_camera: Camera2D
var impact_particles: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var damage_texts: Array[Dictionary] = []
var ground_cracks: Array[Dictionary] = []
var dust_particles: Array[Dictionary] = []
var flash_strength := 0.0
var boss_reveal_time := 0.0
var atmosphere_time := 0.0
var cinematic_active := true
var cinematic_time := 9.5
var cinematic_started := false

var combat_debug_overlay: Node2D
var objective_label: Label
var message_label: Label
var health_fill: ColorRect
var stamina_fill: ColorRect
var sentinel_title: Label
var sentinel_fill: ColorRect
var sentinel_bar_background: ColorRect
var style_label: Label
var sentinel_posture_fill: ColorRect
var sentinel_posture_label: Label
var sentinel_phase_label: Label
var boss_panel: ColorRect
var hud_layer: CanvasLayer
var second_level_unlocked := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MobileControls.button_pressed.connect(_on_mobile_button_pressed)
	backdrop_texture = load("res://art/sunken_nave_backdrop.png")
	if ResourceLoader.exists("res://art/ornate_nave_backdrop.png"):
		ornate_backdrop_texture = load("res://art/ornate_nave_backdrop.png") as Texture2D
		if ornate_backdrop_texture != null:
			backdrop_texture = ornate_backdrop_texture
	if ResourceLoader.exists("res://art/stone_dragon.png"):
		stone_dragon_texture = load("res://art/stone_dragon.png") as Texture2D
	if ResourceLoader.exists("res://art/stone_floor.png"):
		stone_floor_texture = load("res://art/stone_floor.png") as Texture2D
	if ResourceLoader.exists("res://art/stone_ledge.png"):
		stone_ledge_texture = load("res://art/stone_ledge.png") as Texture2D
	bell_texture = load("res://art/attunement_bell.png")
	if ResourceLoader.exists("res://art/ornate_bell.png"):
		ornate_bell_texture = load("res://art/ornate_bell.png") as Texture2D
	if ResourceLoader.exists("res://art/cathedral_intro.png"):
		intro_texture = load("res://art/cathedral_intro.png") as Texture2D
	_create_level()
	_create_hud()
	_create_audio()
	combat_camera = Camera2D.new()
	combat_camera.name = "CombatCamera"
	combat_camera.position = Vector2(640.0, 360.0)
	combat_camera.enabled = true
	add_child(combat_camera)

	player = PLAYER_SCRIPT.new()
	player.name = "Player"
	player.position = Vector2(145.0, 570.0)
	player.visible = false
	player.world = self
	add_child(player)
	player.health_changed.connect(_on_player_health_changed)
	player.stamina_changed.connect(_on_player_stamina_changed)
	player.combat_style_changed.connect(_on_combat_style_changed)
	player.died.connect(_on_player_died)

	sentinel = SENTINEL_SCRIPT.new()
	sentinel.name = "BellWarden"
	sentinel.position = Vector2(1090.0, 563.0)
	sentinel.visible = false
	sentinel.world = self
	sentinel.player = player
	add_child(sentinel)
	sentinel.health_changed.connect(_on_sentinel_health_changed)
	sentinel.died.connect(_on_sentinel_died)
	sentinel.warning.connect(_on_sentinel_warning)
	sentinel.phase_changed.connect(_on_sentinel_phase_changed)

	combat_debug_overlay = COMBAT_DEBUG_SCRIPT.new()
	combat_debug_overlay.world = self
	combat_debug_overlay.visible = false
	add_child(combat_debug_overlay)

	_update_player_bars(player.health, player.MAX_HEALTH, player.stamina, player.MAX_STAMINA)
	_update_sentinel_bar(sentinel.health, sentinel.MAX_HEALTH)
	_start_intro_howl()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if cinematic_active and key_event.pressed and not key_event.echo:
		if key_event.physical_keycode == KEY_ENTER or key_event.physical_keycode == KEY_SPACE:
			_finish_cinematic()
			return
	if key_event.physical_keycode == KEY_F3 and key_event.pressed and not key_event.echo:
		combat_debug = not combat_debug
		combat_debug_overlay.visible = combat_debug
		combat_debug_overlay.queue_redraw()


func _process(delta: float) -> void:
	atmosphere_time += delta
	if cinematic_active:
		cinematic_time -= delta
		cinematic_started = true
		if cinematic_time <= 0.0:
			_finish_cinematic()
	flash_strength = move_toward(flash_strength, 0.0, 1.8 * delta)
	boss_reveal_time = maxf(0.0, boss_reveal_time - delta)
	if message_time > 0.0:
		message_time -= delta
		if message_time <= 0.0 and not victory:
			message_label.text = ""
	distant_bell_time -= delta
	if camera_shake > 0.0:
		camera_shake = move_toward(camera_shake, 0.0, 18.0 * delta)
		if combat_camera != null:
			combat_camera.offset = Vector2(randf_range(-camera_shake, camera_shake),
				randf_range(-camera_shake * 0.55, camera_shake * 0.55))
	else:
		if combat_camera != null:
			combat_camera.offset = Vector2.ZERO
	for particle_index in range(impact_particles.size() - 1, -1, -1):
		var particle: Dictionary = impact_particles[particle_index]
		particle.life -= delta
		if particle.life <= 0.0:
			impact_particles.remove_at(particle_index)
		else:
			particle.position += particle.velocity * delta
			particle.velocity.y += 420.0 * delta
			impact_particles[particle_index] = particle

	for shockwave_index in range(shockwaves.size() - 1, -1, -1):
		var shockwave: Dictionary = shockwaves[shockwave_index]
		shockwave.life -= delta
		if shockwave.life <= 0.0:
			shockwaves.remove_at(shockwave_index)
		else:
			shockwave.radius += shockwave.speed * delta
			shockwaves[shockwave_index] = shockwave
	for text_index in range(damage_texts.size() - 1, -1, -1):
		var damage_text: Dictionary = damage_texts[text_index]
		damage_text.life -= delta
		if damage_text.life <= 0.0:
			damage_texts.remove_at(text_index)
		else:
			damage_text.position.y -= 34.0 * delta
			damage_texts[text_index] = damage_text
	for dust_index in range(dust_particles.size() - 1, -1, -1):
		var dust: Dictionary = dust_particles[dust_index]
		dust.life -= delta
		if dust.life <= 0.0:
			dust_particles.remove_at(dust_index)
		else:
			dust.position += dust.velocity * delta
			dust.velocity.y -= 18.0 * delta
			dust.velocity.x *= pow(0.88, delta * 60.0)
			dust_particles[dust_index] = dust
	for crack_index in range(ground_cracks.size() - 1, -1, -1):
		var crack: Dictionary = ground_cracks[crack_index]
		crack.life -= delta
		if crack.life <= 0.0:
			ground_cracks.remove_at(crack_index)
		else:
			ground_cracks[crack_index] = crack
	if sentinel_posture_fill != null and sentinel != null:
		sentinel_posture_fill.size.x = 310.0 * clampf(sentinel.posture / sentinel.MAX_POSTURE, 0.0, 1.0)
	queue_redraw()
	if distant_bell_time <= 0.0:
		play_sound("distant_bell", Vector2(1020.0, 185.0), -15.0, randf_range(0.94, 1.06))
		distant_bell_time = randf_range(22.0, 34.0)


func _on_mobile_button_pressed(button_name: String, _keycode: int) -> void:
	if button_name == "jump" and cinematic_active:
		_finish_cinematic()


func _finish_cinematic() -> void:
	if not cinematic_active:
		return
	_stop_intro_howl()
	cinematic_active = false
	hud_layer.visible = true
	player.visible = true
	sentinel.visible = true
	show_message("The road ends beneath the sunken nave.", 3.0)


func _create_level() -> void:
	_add_solid("WestFloor", Vector2(335.0, 654.0), Vector2(670.0, 92.0))
	_add_solid("EastFloor", Vector2(1045.0, 654.0), Vector2(470.0, 92.0))
	_add_solid("LowLedge", Vector2(338.0, 519.0), Vector2(120.0, 18.0))
	_add_solid("HighLedge", Vector2(495.0, 464.0), Vector2(126.0, 18.0))
	_add_solid("GapStone", Vector2(753.0, 530.0), Vector2(138.0, 20.0))


func _add_solid(node_name: String, center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = node_name
	body.position = center

	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


func _create_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	hud_layer = layer
	layer.visible = false
	add_child(layer)

	var panel := ColorRect.new()
	panel.position = Vector2(28.0, 24.0)
	panel.size = Vector2(420.0, 126.0)
	panel.color = Color(0.025, 0.034, 0.052, 0.9)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)

	_make_label(layer, "THE BELL BENEATH", Vector2(46.0, 34.0), Vector2(370.0, 26.0), 20, Color(0.88, 0.83, 0.68))
	_make_label(layer, "VITALITY", Vector2(48.0, 69.0), Vector2(90.0, 18.0), 11, Color(0.77, 0.75, 0.7))
	_make_label(layer, "STAMINA", Vector2(48.0, 96.0), Vector2(90.0, 18.0), 11, Color(0.77, 0.75, 0.7))
	health_fill = _make_meter(layer, Vector2(141.0, 71.0), Vector2(270.0, 12.0), Color(0.67, 0.21, 0.22))
	stamina_fill = _make_meter(layer, Vector2(141.0, 98.0), Vector2(270.0, 9.0), Color(0.32, 0.68, 0.61))
	style_label = _make_label(
		layer,
		"STYLE: VANGUARD  [1] VANGUARD  [2] DUELIST  [3] BULWARK",
		Vector2(48.0, 121.0),
		Vector2(385.0, 18.0),
		11,
		Color(0.75, 0.79, 0.74)
	)

	objective_label = _make_label(layer, "Find the bell and attune it.", Vector2(520.0, 30.0), Vector2(240.0, 28.0), 15, Color(0.88, 0.83, 0.68))
	boss_panel = ColorRect.new()
	boss_panel.position = Vector2(790.0, 24.0)
	boss_panel.size = Vector2(440.0, 118.0)
	boss_panel.color = Color(0.025, 0.034, 0.052, 0.88)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(boss_panel)
	sentinel_title = _make_label(layer, "THE BELL-WARDEN", Vector2(810.0, 38.0), Vector2(390.0, 22.0), 15, Color(0.78, 0.61, 0.49))
	sentinel_bar_background = ColorRect.new()
	sentinel_bar_background.position = Vector2(810.0, 68.0)
	sentinel_bar_background.size = Vector2(390.0, 12.0)
	sentinel_bar_background.color = Color(0.12, 0.09, 0.1)
	sentinel_bar_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sentinel_bar_background)
	sentinel_fill = ColorRect.new()
	sentinel_fill.position = sentinel_bar_background.position
	sentinel_fill.size = sentinel_bar_background.size
	sentinel_fill.color = Color(0.65, 0.22, 0.2)
	sentinel_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sentinel_fill)
	sentinel_posture_label = _make_label(layer, "POSTURE", Vector2(810.0, 88.0), Vector2(80.0, 18.0), 10, Color(0.73, 0.57, 0.43))
	sentinel_posture_fill = ColorRect.new()
	sentinel_posture_fill.position = Vector2(890.0, 91.0)
	sentinel_posture_fill.size = Vector2(310.0, 5.0)
	sentinel_posture_fill.color = Color(0.93, 0.66, 0.28)
	sentinel_posture_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sentinel_posture_fill.visible = false
	layer.add_child(sentinel_posture_fill)
	sentinel_phase_label = _make_label(layer, "", Vector2(810.0, 112.0), Vector2(390.0, 16.0), 10, Color(0.88, 0.68, 0.44))
	sentinel_title.visible = false
	sentinel_bar_background.visible = false
	sentinel_fill.visible = false
	boss_panel.visible = false

	message_label = _make_label(layer, "", Vector2(270.0, 192.0), Vector2(740.0, 46.0), 18, Color(0.92, 0.78, 0.57))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var controls := _make_label(
		layer,
		"A/D MOVE   SPACE JUMP   SHIFT DODGE   Q GUARD   J STRIKE   1-3 STYLE",
		Vector2(30.0, 682.0),
		Vector2(980.0, 24.0),
		13,
		Color(0.62, 0.65, 0.66)
	)
	controls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _start_intro_howl() -> void:
	if not ResourceLoader.exists("res://audio/intro_wolf_howl.wav"):
		return
	var howl := load("res://audio/intro_wolf_howl.wav") as AudioStream
	if howl == null:
		return
	intro_howl_player = AudioStreamPlayer.new()
	intro_howl_player.name = "IntroWolfHowl"
	intro_howl_player.stream = howl
	intro_howl_player.volume_db = 0.0
	add_child(intro_howl_player)
	if DisplayServer.get_name() != "headless":
		intro_howl_player.play()


func _stop_intro_howl() -> void:
	if is_instance_valid(intro_howl_player):
		intro_howl_player.stop()
		intro_howl_player.queue_free()
		intro_howl_player = null


func _create_audio() -> void:
	var ambience := load("res://audio/nave_ambience.wav") as AudioStreamWAV
	assert(ambience != null, "Missing nave ambience audio.")
	ambience.loop_mode = AudioStreamWAV.LOOP_FORWARD
	ambience_player = AudioStreamPlayer.new()
	ambience_player.name = "NaveAmbience"
	ambience_player.stream = ambience
	ambience_player.volume_db = -17.0
	add_child(ambience_player)
	if DisplayServer.get_name() != "headless":
		ambience_player.play()

	var sound_paths := {
		"distant_bell": "res://audio/distant_bell.wav",
		"stone_step": "res://audio/stone_step.wav",
		"blade_swing": "res://audio/blade_swing.wav",
		"dodge_whoosh": "res://audio/dodge_whoosh.wav",
		"warden_windup": "res://audio/warden_windup.wav",
		"warden_slam": "res://audio/warden_slam.wav",
		"warden_overhead": "res://audio/warden_overhead.wav",
		"warden_sweep": "res://audio/warden_sweep.wav",
		"warden_thrust": "res://audio/warden_thrust.wav",
		"guard_clang": "res://audio/guard_clang.wav",
		"armor_impact": "res://audio/armor_impact.wav",
		"player_hurt": "res://audio/player_hurt.wav",
		"death_fall": "res://audio/death_fall.wav",
	}
	for sound_name in sound_paths:
		var stream := load(sound_paths[sound_name]) as AudioStream
		assert(stream != null, "Missing audio effect: " + sound_paths[sound_name])
		sound_effects[sound_name] = stream

	for index in range(8):
		var sound_player := AudioStreamPlayer2D.new()
		sound_player.name = "SoundEffect%d" % index
		sound_player.max_distance = 1600.0
		sound_player.attenuation = 1.0
		add_child(sound_player)
		sound_players.append(sound_player)


func play_sound(sound_name: String, source_position: Vector2, volume_db: float = -8.0, pitch_scale: float = 1.0) -> void:
	if not sound_effects.has(sound_name):
		push_error("Unknown sound effect: " + sound_name)
		return
	for sound_player in sound_players:
		if not sound_player.playing:
			sound_player.stream = sound_effects[sound_name]
			sound_player.position = source_position
			sound_player.volume_db = volume_db
			sound_player.pitch_scale = pitch_scale
			if DisplayServer.get_name() != "headless":
				sound_player.play()
			return
	push_warning("Sound effect pool is full; skipped " + sound_name)


func _make_label(parent: Node, text: String, label_position: Vector2, label_size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = label_position
	label.size = label_size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _make_meter(parent: Node, meter_position: Vector2, meter_size: Vector2, color: Color) -> ColorRect:
	var background := ColorRect.new()
	background.position = meter_position
	background.size = meter_size
	background.color = Color(0.13, 0.14, 0.16)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(background)

	var fill := ColorRect.new()
	fill.position = meter_position
	fill.size = meter_size
	fill.color = color
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fill)
	return fill


func _draw() -> void:
	if cinematic_active:
		_draw_intro_cinematic()
		return
	draw_texture_rect(backdrop_texture, Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)), false)
	_draw_stone_dragon()
	_draw_next_level_gate()
	_draw_vertical_sanctuary()
	if ornate_backdrop_texture != null:
		_draw_gargoyle_eyes()

	_draw_platform_art(Rect2(0.0, 608.0, 670.0, 112.0))
	_draw_platform_art(Rect2(810.0, 608.0, 470.0, 112.0))
	_draw_platform_art(Rect2(278.0, 510.0, 120.0, 18.0))
	_draw_platform_art(Rect2(432.0, 455.0, 126.0, 18.0))
	_draw_platform_art(Rect2(684.0, 520.0, 138.0, 20.0))

	draw_rect(Rect2(670.0, 608.0, 140.0, 112.0), Color(0.018, 0.025, 0.035))
	draw_line(Vector2(678.0, 608.0), Vector2(678.0, 686.0), Color(0.23, 0.31, 0.31, 0.5), 2.0)
	draw_line(Vector2(802.0, 608.0), Vector2(802.0, 686.0), Color(0.23, 0.31, 0.31, 0.5), 2.0)
	_draw_bell()
	for particle in impact_particles:
		var alpha := clampf(particle.life / particle.max_life, 0.0, 1.0)
		var particle_color: Color = particle.color
		particle_color.a *= alpha
		draw_line(particle.position,
			particle.position - particle.velocity.normalized() * particle.length,
			particle_color,
			2.0)
	for shockwave in shockwaves:
		var alpha := clampf(shockwave.life / shockwave.max_life, 0.0, 1.0)
		draw_arc(shockwave.position, shockwave.radius, 0.0, TAU, 48,
		Color(shockwave.color.r, shockwave.color.g, shockwave.color.b, alpha * 0.9),
		shockwave.width)
	for damage_text in damage_texts:
		var alpha := clampf(damage_text.life / damage_text.max_life, 0.0, 1.0)
		var text_color: Color = damage_text.color
		text_color.a = alpha
		draw_string(ThemeDB.fallback_font, damage_text.position,
			str(damage_text.value), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, text_color)
	for crack in ground_cracks:
		var crack_alpha := clampf(crack.life / 8.0, 0.0, 1.0)
		for line in crack.lines:
			draw_line(line[0], line[1],
				Color(0.035, 0.027, 0.022, crack_alpha * 0.9), 2.0)
	for dust in dust_particles:
		var dust_alpha := clampf(dust.life / dust.max_life, 0.0, 1.0)
		draw_circle(dust.position, dust.radius,
			Color(0.58, 0.52, 0.40, dust_alpha * 0.42))
	if flash_strength > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)),
		Color(0.95, 0.82, 0.58, flash_strength))


func _draw_intro_cinematic() -> void:
	if intro_texture != null:
		var intro_progress := 1.0 - clampf(cinematic_time / 9.5, 0.0, 1.0)
		var zoom := 1.0 + intro_progress * 0.04
		var intro_size := Vector2(1280.0 * zoom, 720.0 * zoom)
		var intro_position := Vector2(
			-(intro_size.x - 1280.0) * 0.5,
			-(intro_size.y - 720.0) * 0.5
		)
		draw_texture_rect(intro_texture,
			Rect2(intro_position, intro_size), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)), Color(0.018, 0.028, 0.047))
		draw_rect(Rect2(520.0, 300.0, 360.0, 220.0), Color(0.105, 0.11, 0.11))
		draw_rect(Rect2(590.0, 230.0, 220.0, 290.0), Color(0.14, 0.15, 0.15))
		for tower_x in [520.0, 620.0, 720.0, 820.0, 920.0]:
			draw_rect(Rect2(tower_x - 32.0, 300.0, 64.0, 220.0), Color(0.09, 0.10, 0.10))
			draw_polyline([
				Vector2(tower_x - 32.0, 300.0),
				Vector2(tower_x, 250.0),
				Vector2(tower_x + 32.0, 300.0)
			], Color(0.18, 0.19, 0.18), 3.0)





func _draw_vertical_sanctuary() -> void:
	var pulse := (sin(atmosphere_time * 0.75) + 1.0) * 0.5
	var reveal := 1.0 - clampf(boss_reveal_time / 1.45, 0.0, 1.0)
	var third_phase_alpha := 0.0
	if sentinel != null and sentinel.boss_phase == 3:
		third_phase_alpha = 0.10 + pulse * 0.10
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0),
		Color(0.03, 0.045, 0.07, 0.10 + pulse * 0.015))
	if third_phase_alpha > 0.0:
		draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0),
			Color(0.18, 0.018, 0.012, third_phase_alpha))
	if reveal > 0.0:
		draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0),
			Color(0.32, 0.20, 0.12, reveal * 0.12))

	for chain_x in [610, 670, 730]:
		draw_line(Vector2(chain_x, 0.0), Vector2(chain_x, 174.0),
			Color(0.08, 0.10, 0.11, 0.55), 3.0)
		for chain_y in range(18, 168, 18):
			draw_arc(Vector2(chain_x, chain_y), 5.0, 0.0, TAU, 8,
				Color(0.30, 0.31, 0.28, 0.48), 1.0)

	draw_rect(Rect2(526.0, 252.0, 228.0, 356.0),
		Color(0.025, 0.028, 0.038, 0.28))
	draw_line(Vector2(640.0, 235.0), Vector2(640.0, 608.0),
		Color(0.75, 0.57, 0.34, 0.055 + pulse * 0.035), 28.0)

	for index in range(18):
		var phase := atmosphere_time * (7.0 + index % 4) + index * 1.7
		var dust_x := fmod(80.0 + index * 67.0 + sin(phase) * 34.0, 1280.0)
		var dust_y := fmod(240.0 + index * 27.0 - atmosphere_time * (3.0 + index % 3), 390.0) + 180.0
		draw_circle(Vector2(dust_x, dust_y), 0.8 + index % 2,
			Color(0.74, 0.71, 0.58, 0.12 + pulse * 0.10))


func _draw_stone_dragon() -> void:
	if ornate_backdrop_texture == null or stone_dragon_texture == null:
		return
	# A decorative statue, perched on the arch below the moon. No collision.
	draw_texture_rect(
		stone_dragon_texture,
		Rect2(Vector2(932.0, 267.0), stone_dragon_texture.get_size()),
		false,
		Color(0.90, 0.90, 0.90)
	)


func _draw_gargoyle_eyes() -> void:
	# Two profile gargoyles and two front-facing stone faces.
	var eyes: Array[Vector2] = [
		Vector2(339.7, 333.0), Vector2(574.9, 332.5),
		Vector2(761.5, 320.0), Vector2(771.8, 320.0),
		Vector2(1132.0, 320.2), Vector2(1143.5, 320.2)
	]
	# Both eyes on each frontal face pulse in sync.
	var phases: Array[float] = [0.0, 0.9, 1.8, 1.8, 2.7, 2.7]
	for index in range(eyes.size()):
		var eye: Vector2 = eyes[index]
		var pulse := (sin(atmosphere_time * 1.65 + phases[index]) + 1.0) * 0.5
		var strength := 0.30 + 0.70 * pulse
		# Smaller halos for the close-set eyes on the frontal faces.
		var eye_scale := 1.0 if index < 2 else 0.70
		for ring in range(8, 1, -1):
			draw_circle(eye, float(ring) * eye_scale, Color(0.95, 0.025, 0.005, strength * 0.055), true, -1.0, true)
		draw_circle(eye, 2.4 * eye_scale, Color(1.0, 0.035, 0.012, strength * 0.85), true, -1.0, true)
		draw_circle(eye, 1.25 * eye_scale, Color(1.0, 0.28, 0.12, strength), true, -1.0, true)


func _draw_next_level_gate() -> void:
	if not victory:
		return
	var gate_position := Vector2(1190.0, 608.0)
	draw_rect(Rect2(gate_position + Vector2(-36.0, -92.0), Vector2(72.0, 92.0)),
		Color(0.035, 0.047, 0.052))
	draw_line(gate_position + Vector2(-28.0, -84.0), gate_position + Vector2(-28.0, -10.0),
		Color(0.68, 0.52, 0.29), 4.0)
	draw_line(gate_position + Vector2(28.0, -84.0), gate_position + Vector2(28.0, -10.0),
		Color(0.68, 0.52, 0.29), 4.0)
	draw_arc(gate_position + Vector2(0.0, -84.0), 28.0, PI, TAU, 12,
		Color(0.68, 0.52, 0.29), 4.0)
	for bar_x in [-18.0, 0.0, 18.0]:
		draw_line(gate_position + Vector2(bar_x, -78.0), gate_position + Vector2(bar_x, -10.0),
			Color(0.42, 0.33, 0.23), 3.0)


func _draw_platform_art(area: Rect2) -> void:
	# Draw stone only over the two large existing floor rectangles.
	if stone_floor_texture != null and area.size.y >= 100.0:
		# Crop the right floor from the same texture to preserve stone scale.
		draw_texture_rect_region(stone_floor_texture, area, Rect2(Vector2.ZERO, area.size))
		return
	if stone_ledge_texture != null and area.size.y < 100.0:
		# Keep the original rectangle and collision surface for all three ledges.
		draw_texture_rect(stone_ledge_texture, area, false)
		return
	draw_rect(area, Color(0.15, 0.16, 0.17))
	draw_rect(Rect2(area.position.x, area.position.y, area.size.x, 6.0), Color(0.36, 0.34, 0.29))
	var tile_width := 74.0
	var columns := int(ceil(area.size.x / tile_width))
	for column in range(columns):
		var x := area.position.x + column * tile_width
		draw_line(Vector2(x, area.position.y + 8.0), Vector2(x, area.end.y), Color(0.075, 0.084, 0.09, 0.65), 2.0)
	for row in range(1, int(area.size.y / 30.0) + 1):
		var y := area.position.y + row * 30.0
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(0.075, 0.084, 0.09, 0.55), 2.0)
	for x_offset in range(22, int(area.size.x), 113):
		draw_line(
			Vector2(area.position.x + x_offset, area.position.y + 12.0),
			Vector2(area.position.x + x_offset + 14.0, area.position.y + 20.0),
			Color(0.47, 0.39, 0.27, 0.45),
			2.0
		)


func _draw_bell() -> void:
	var glow := 0.11 if checkpoint_activated else 0.035
	draw_circle(BELL_POSITION + Vector2(0.0, -38.0), 75.0, Color(0.79, 0.6, 0.31, glow))
	if ornate_bell_texture != null:
		var bell_size := ornate_bell_texture.get_size()
		draw_texture_rect(
			ornate_bell_texture,
			Rect2(BELL_POSITION - Vector2(bell_size.x * 0.5, bell_size.y), bell_size),
			false,
			Color(1.0, 1.0, 1.0) if checkpoint_activated else Color(0.72, 0.72, 0.72)
		)
		return
	draw_texture_rect(
		bell_texture,
		Rect2(BELL_POSITION + Vector2(-24.0, -80.0), Vector2(48.0, 80.0)),
		false,
		Color(1.0, 1.0, 1.0) if checkpoint_activated else Color(0.72, 0.72, 0.72)
	)


func _on_player_health_changed(current: int, maximum: int) -> void:
	_update_player_bars(current, maximum, player.stamina, player.MAX_STAMINA)


func _on_player_stamina_changed(current: float, maximum: float) -> void:
	_update_player_bars(player.health, player.MAX_HEALTH, current, maximum)


func _on_combat_style_changed(style_name: String) -> void:
	match style_name:
		"DUELIST":
			style_label.text = "DUELIST  [2]  CHAIN / FAST"
		"BULWARK":
			style_label.text = "BULWARK  [3]  HEAVY / GUARD"
		_:
			style_label.text = "VANGUARD  [1]  BALANCED"


func _update_player_bars(health: int, max_health: int, stamina: float, max_stamina: float) -> void:
	health_fill.size.x = 270.0 * clampf(float(health) / float(max_health), 0.0, 1.0)
	stamina_fill.size.x = 270.0 * clampf(stamina / max_stamina, 0.0, 1.0)


func _on_sentinel_health_changed(current: int, maximum: int) -> void:
	_update_sentinel_bar(current, maximum)


func _update_sentinel_bar(current: int, maximum: int) -> void:
	if sentinel_fill == null:
		return
	sentinel_title.visible = checkpoint_activated
	sentinel_bar_background.visible = checkpoint_activated
	sentinel_fill.visible = checkpoint_activated
	boss_panel.visible = checkpoint_activated
	sentinel_fill.size.x = 390.0 * clampf(float(current) / float(maximum), 0.0, 1.0)
	if sentinel_posture_fill != null:
		sentinel_posture_fill.visible = checkpoint_activated
		sentinel_posture_label.visible = checkpoint_activated
		sentinel_posture_fill.size.x = 310.0 * clampf(sentinel.posture / sentinel.MAX_POSTURE, 0.0, 1.0)
	if sentinel_phase_label != null:
		sentinel_phase_label.visible = checkpoint_activated
		if sentinel.boss_phase == 1:
			sentinel_phase_label.text = "PHASE I  /  THE WARDEN"


func _on_sentinel_warning(text: String) -> void:
	show_message(text, 1.15)
	play_sound("warden_windup", sentinel.global_position, -8.0)


func _on_sentinel_phase_changed(phase: int) -> void:
	if phase == 2:
		shake_camera(14.0)
		flash_screen(0.32)
		spawn_shockwave(sentinel.global_position, Color(0.72, 0.18, 0.12), 30.0, 260.0, 0.85, 5.0)
		play_sound("warden_slam", sentinel.global_position, -4.0, 0.82)
		show_message("The Warden breaks from its restraint.", 2.4)
		sentinel_phase_label.text = "PHASE II  /  THE IRON BELL"
	elif phase == 3:
		shake_camera(20.0)
		flash_screen(0.42)
		spawn_shockwave(sentinel.global_position, Color(1.0, 0.22, 0.10), 38.0, 320.0, 1.0, 7.0)
		play_sound("distant_bell", sentinel.global_position, -2.0, 0.68)
		show_message("The bellblade consumes the final light.", 2.8)
		sentinel_phase_label.text = "PHASE III  /  RED HOUR"


func try_interact(actor: Node2D) -> void:
	if victory and actor.global_position.distance_to(Vector2(1190.0, 566.0)) < 100.0:
		second_level_unlocked = true
		show_message("The gate opens. Two Wardens await below.", 2.0)
		await get_tree().create_timer(1.2).timeout
		get_tree().change_scene_to_file("res://scenes/second_level.tscn")
		return
	if actor.global_position.distance_to(BELL_POSITION + Vector2(0.0, -35.0)) > 100.0:
		show_message("The bell is too far away.")
		return
	if checkpoint_activated:
		show_message("The bell remembers you.")
		return

	checkpoint_activated = true
	player.restore()
	sentinel.activate()
	_update_sentinel_bar(sentinel.health, sentinel.MAX_HEALTH)
	boss_reveal_time = 1.45
	flash_screen(0.28)
	spawn_shockwave(BELL_POSITION + Vector2(0.0, -30.0), Color(0.88, 0.66, 0.38), 18.0, 210.0, 0.75, 4.0)
	play_sound("distant_bell", BELL_POSITION, -3.0, 1.0)
	objective_label.text = "Defeat the Bell-Warden."
	_update_sentinel_bar(sentinel.health, sentinel.MAX_HEALTH)
	show_message("The bell answers. Something stirs in the nave.", 3.0)
	queue_redraw()


func player_attack(attacker: Node2D, direction: int, damage: int) -> void:
	if not checkpoint_activated or victory or sentinel.dead:
		return
	if capsule_intersects_rect(
		sentinel.global_position,
		sentinel.COLLISION_RADIUS,
		sentinel.COLLISION_HEIGHT,
		attacker.get_attack_hitbox(direction)
	):
		sentinel.take_damage(damage)


func capsule_intersects_rect(center: Vector2, radius: float, height: float, rect: Rect2) -> bool:
	var segment_half_length := maxf(0.0, height * 0.5 - radius)
	var closest_x := clampf(center.x, rect.position.x, rect.end.x)
	var horizontal_gap := center.x - closest_x
	var segment_top := center.y - segment_half_length
	var segment_bottom := center.y + segment_half_length
	var vertical_gap := 0.0
	if rect.end.y < segment_top:
		vertical_gap = segment_top - rect.end.y
	elif rect.position.y > segment_bottom:
		vertical_gap = rect.position.y - segment_bottom
	return horizontal_gap * horizontal_gap + vertical_gap * vertical_gap <= radius * radius


func show_message(text: String, duration: float = 2.5) -> void:
	message_label.text = text
	message_time = duration


func shake_camera(strength: float) -> void:
	camera_shake = maxf(camera_shake, strength)


func apply_hit_stop(duration: float) -> void:
	Engine.time_scale = 0.04
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func spawn_impact(position: Vector2, color: Color, count: int = 12) -> void:
	for index in range(count):
		var angle := TAU * float(index) / float(count) + randf_range(-0.22, 0.22)
		var speed := randf_range(90.0, 260.0)
		impact_particles.append({
			"position": position,
			"velocity": Vector2(cos(angle), sin(angle)) * speed,
			"color": color,
			"life": randf_range(0.16, 0.38),
			"max_life": 0.38,
			"length": randf_range(5.0, 12.0),
		})


func spawn_shockwave(position: Vector2, color: Color, radius: float = 20.0,
		speed: float = 180.0, life: float = 0.55, width: float = 3.0) -> void:
	shockwaves.append({
		"position": position,
		"radius": radius,
		"speed": speed,
		"life": life,
		"max_life": life,
		"width": width,
		"color": color,
	})


func spawn_damage_text(position: Vector2, value: int, color: Color) -> void:
	damage_texts.append({
		"position": position + Vector2(randf_range(-10.0, 10.0), -70.0),
		"value": value,
		"color": color,
		"life": 0.68,
		"max_life": 0.68,
	})


func spawn_overhead_impact(position: Vector2, facing: int) -> void:
	var lines: Array = []
	for branch in range(5):
		var start := position + Vector2((branch - 2) * 8.0 * facing, 0.0)
		var end := start + Vector2((branch - 2) * 24.0 * facing, randf_range(-12.0, 4.0))
		lines.append([start, end])
		lines.append([end, end + Vector2(randf_range(-18.0, 18.0), randf_range(-8.0, 8.0))])
	ground_cracks.append({"lines": lines, "life": 8.0})
	for index in range(18):
		spawn_sweep_dust(position + Vector2(randf_range(-18.0, 18.0), 4.0), facing)


func spawn_sweep_dust(position: Vector2, facing: int) -> void:
	for index in range(8):
		dust_particles.append({
			"position": position + Vector2(randf_range(-8.0, 8.0), randf_range(-4.0, 4.0)),
			"velocity": Vector2(facing * randf_range(38.0, 120.0), randf_range(-34.0, -5.0)),
			"radius": randf_range(3.0, 8.0),
			"life": randf_range(0.28, 0.65),
			"max_life": 0.65,
		})


func flash_screen(strength: float) -> void:
	flash_strength = maxf(flash_strength, clampf(strength, 0.0, 0.55))


func _on_player_died() -> void:
	show_message("The nave falls silent. The bell calls you back.", 1.6)
	await get_tree().create_timer(1.6).timeout
	player.respawn(CHECKPOINT_POSITION if checkpoint_activated else Vector2(145.0, 570.0))
	if checkpoint_activated:
		sentinel.reset()


func _on_sentinel_died() -> void:
	victory = true
	second_level_unlocked = true
	player.victorious = false
	player.velocity = Vector2.ZERO
	player.guarding = false
	player.attack_timer = 0.0
	player.sprite_clip = ""
	objective_label.text = "The first bell is yours."
	play_sound("death_fall", sentinel.global_position, -4.0, 0.72)
	play_sound("distant_bell", BELL_POSITION, -8.0, 0.88)
	flash_screen(0.42)
	spawn_shockwave(sentinel.global_position, Color(0.92, 0.72, 0.42), 28.0, 240.0, 1.1, 6.0)
	show_message("The Bell-Warden falls. Far below, another bell answers.", 8.0)
	_update_sentinel_bar(0, sentinel.MAX_HEALTH)
