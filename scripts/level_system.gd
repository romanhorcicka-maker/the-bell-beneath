extends Node

var sound_effects: Dictionary = {}
var sound_players: Array[AudioStreamPlayer2D] = []
var ambience_player: AudioStreamPlayer
var hud_layer: CanvasLayer
var health_fill: ColorRect
var stamina_fill: ColorRect
var enemy_panel: ColorRect
var boss_name_label: Label
var boss_health_fill: ColorRect
var second_boss_health_fill: ColorRect
var enemy_health_fills: Array[ColorRect] = []
var message_label: Label
var message_time := 0.0
var camera_shake := 0.0
var flash_strength := 0.0
var hit_stop_pending := 0.0
var hit_stop_active := false
var saved_time_scale := 1.0
var particles: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var damage_texts: Array[Dictionary] = []


func _ready() -> void:
	_create_audio()


func _exit_tree() -> void:
	if hit_stop_active:
		Engine.time_scale = saved_time_scale
		hit_stop_active = false
		hit_stop_pending = 0.0


func _create_audio() -> void:
	var ambience := load("res://audio/nave_ambience.wav") as AudioStreamWAV
	if ambience != null:
		ambience.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ambience_player = AudioStreamPlayer.new()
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
		"skeleton_windup": "res://audio/skeleton_windup.wav",
		"skeleton_attack": "res://audio/skeleton_attack.wav",
		"skeleton_hit": "res://audio/skeleton_hit.wav",
		"skeleton_death": "res://audio/skeleton_death.wav",
		"zombie_windup": "res://audio/zombie_windup.wav",
		"zombie_attack": "res://audio/zombie_attack.wav",
		"zombie_hit": "res://audio/zombie_hit.wav",
		"zombie_death": "res://audio/zombie_death.wav",
	}
	for sound_name in sound_paths:
		sound_effects[sound_name] = load(sound_paths[sound_name])
	for index in range(8):
		var sound_player := AudioStreamPlayer2D.new()
		sound_player.name = "LevelSoundEffect%d" % index
		sound_player.max_distance = 1600.0
		add_child(sound_player)
		sound_players.append(sound_player)


func play_sound(sound_name: String, source_position: Vector2, volume_db: float = -8.0, pitch_scale: float = 1.0) -> void:
	if not sound_effects.has(sound_name):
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


func _process(delta: float) -> void:
	if message_time > 0.0:
		message_time = maxf(0.0, message_time - delta)
		if message_time == 0.0 and message_label != null:
			message_label.text = ""
	flash_strength = move_toward(flash_strength, 0.0, 2.8 * delta)
	_update_effects(delta)


func _update_effects(delta: float) -> void:
	for index in range(particles.size() - 1, -1, -1):
		var particle: Dictionary = particles[index]
		particle.life -= delta
		if particle.life <= 0.0:
			particles.remove_at(index)
		else:
			particle.position += particle.velocity * delta
			particle.velocity.y += 520.0 * delta
			particles[index] = particle
	for index in range(shockwaves.size() - 1, -1, -1):
		var shockwave: Dictionary = shockwaves[index]
		shockwave.life -= delta
		if shockwave.life <= 0.0:
			shockwaves.remove_at(index)
		else:
			shockwave.radius += shockwave.speed * delta
			shockwaves[index] = shockwave
	for index in range(damage_texts.size() - 1, -1, -1):
		var damage_text: Dictionary = damage_texts[index]
		damage_text.life -= delta
		if damage_text.life <= 0.0:
			damage_texts.remove_at(index)
		else:
			damage_text.position.y -= 38.0 * delta
			damage_texts[index] = damage_text


func create_hud(parent: Node, title: String, boss_names: Array) -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "SharedLevelHUD"
	parent.add_child(hud_layer)

	var panel := ColorRect.new()
	panel.position = Vector2(28.0, 24.0)
	panel.size = Vector2(420.0, 126.0)
	panel.color = Color(0.025, 0.034, 0.052, 0.90)
	hud_layer.add_child(panel)
	create_label(hud_layer, title, Vector2(46.0, 34.0), 20, Color(0.88, 0.83, 0.68))
	create_label(hud_layer, "VITALITY", Vector2(48.0, 69.0), 11, Color(0.77, 0.75, 0.70))
	create_label(hud_layer, "STAMINA", Vector2(48.0, 96.0), 11, Color(0.77, 0.75, 0.70))
	health_fill = create_meter(hud_layer, Vector2(141.0, 71.0), Vector2(270.0, 12.0), Color(0.67, 0.21, 0.22))
	stamina_fill = create_meter(hud_layer, Vector2(141.0, 98.0), Vector2(270.0, 9.0), Color(0.32, 0.68, 0.61))

	message_label = create_label(hud_layer, "", Vector2(270.0, 192.0), 18, Color(0.92, 0.78, 0.57))
	set_enemy_names(boss_names)


func set_enemy_names(enemy_names: Array) -> void:
	if enemy_panel != null:
		enemy_panel.queue_free()
	enemy_health_fills.clear()
	boss_health_fill = null
	second_boss_health_fill = null
	if hud_layer == null or enemy_names.is_empty():
		enemy_panel = null
		return

	enemy_panel = ColorRect.new()
	enemy_panel.position = Vector2(790.0, 24.0)
	enemy_panel.size = Vector2(440.0, 118.0 + maxi(0, enemy_names.size() - 2) * 38.0)
	enemy_panel.color = Color(0.025, 0.034, 0.052, 0.88)
	hud_layer.add_child(enemy_panel)

	for index in range(enemy_names.size()):
		create_label(enemy_panel, str(enemy_names[index]), Vector2(20.0, 14.0 + index * 40.0),
			13, Color(0.78, 0.61, 0.49))
		var fill := create_meter(
			enemy_panel,
			Vector2(20.0, 34.0 + index * 40.0),
			Vector2(390.0, 10.0),
			Color(0.65, 0.22, 0.20)
		)
		enemy_health_fills.append(fill)
		if index == 0:
			boss_health_fill = fill
		elif index == 1:
			second_boss_health_fill = fill


func create_label(parent: Node, text: String, position: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func create_meter(parent: Node, position: Vector2, size: Vector2, color: Color) -> ColorRect:
	var background := ColorRect.new()
	background.position = position
	background.size = size
	background.color = Color(0.13, 0.14, 0.16)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(background)
	var fill := ColorRect.new()
	fill.position = position
	fill.size = size
	fill.color = color
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fill)
	return fill


func update_hud(player, bosses: Array) -> void:
	if player == null:
		return
	health_fill.size.x = 270.0 * clampf(float(player.health) / float(player.MAX_HEALTH), 0.0, 1.0)
	stamina_fill.size.x = 270.0 * clampf(player.stamina / player.MAX_STAMINA, 0.0, 1.0)
	for index in range(mini(bosses.size(), enemy_health_fills.size())):
		var fill: ColorRect = enemy_health_fills[index]
		var enemy = bosses[index]
		var maximum_health: float = float(enemy.max_health) if "max_health" in enemy else float(enemy.MAX_HEALTH)
		fill.size.x = 390.0 * clampf(float(enemy.health) / maximum_health, 0.0, 1.0)


func show_message(text: String, duration: float = 2.5) -> void:
	if message_label == null:
		push_error("Cannot show a level message before the shared HUD is created.")
		return
	message_label.text = text
	message_time = duration


func spawn_damage_text(position: Vector2, value: int, color: Color) -> void:
	damage_texts.append({
		"position": position + Vector2(randf_range(-10.0, 10.0), -70.0),
		"value": value,
		"color": color,
		"life": 0.68,
		"max_life": 0.68,
	})


func spawn_impact(position: Vector2, color: Color, count: int = 12) -> void:
	for index in range(count):
		var angle := TAU * float(index) / float(count) + randf_range(-0.22, 0.22)
		var speed := randf_range(90.0, 260.0)
		particles.append({
			"position": position,
			"velocity": Vector2(cos(angle), sin(angle)) * speed,
			"life": randf_range(0.16, 0.38),
			"max_life": 0.38,
			"color": color,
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


func flash_screen(strength: float) -> void:
	flash_strength = maxf(flash_strength, clampf(strength, 0.0, 1.0))


func apply_hit_stop(duration: float) -> void:
	if duration <= 0.0:
		return
	if hit_stop_active:
		hit_stop_pending = maxf(hit_stop_pending, duration)
		return
	hit_stop_active = true
	saved_time_scale = Engine.time_scale
	Engine.time_scale = minf(saved_time_scale, 0.055)
	_queue_hit_stop_timer(duration)


func _queue_hit_stop_timer(duration: float) -> void:
	get_tree().create_timer(duration, true, false, true).timeout.connect(
		_on_hit_stop_timer_timeout,
		CONNECT_ONE_SHOT
	)


func _on_hit_stop_timer_timeout() -> void:
	if hit_stop_pending > 0.0:
		var duration := hit_stop_pending
		hit_stop_pending = 0.0
		_queue_hit_stop_timer(duration)
		return
	Engine.time_scale = saved_time_scale
	hit_stop_active = false


func shake_camera(strength: float) -> void:
	camera_shake = maxf(camera_shake, strength)


func draw_effects(canvas: CanvasItem) -> void:
	for particle in particles:
		var alpha := clampf(float(particle.life) / float(particle.max_life), 0.0, 1.0)
		var color: Color = particle.color
		color.a *= alpha
		var velocity: Vector2 = particle.velocity
		var direction := velocity.normalized() if velocity.length_squared() > 0.0 else Vector2.UP
		canvas.draw_line(
			particle.position,
			particle.position - direction * float(particle.length),
			color,
			2.0
		)
	for shockwave in shockwaves:
		var alpha := clampf(float(shockwave.life) / float(shockwave.max_life), 0.0, 1.0)
		var color: Color = shockwave.color
		color.a *= alpha
		canvas.draw_arc(
			shockwave.position,
			shockwave.radius,
			0.0,
			TAU,
			24,
			color,
			float(shockwave.width)
		)
	for damage_text in damage_texts:
		var alpha := clampf(float(damage_text.life) / float(damage_text.max_life), 0.0, 1.0)
		var color: Color = damage_text.color
		color.a *= alpha
		canvas.draw_string(
			ThemeDB.fallback_font,
			damage_text.position,
			str(damage_text.value),
			HORIZONTAL_ALIGNMENT_CENTER,
			42.0,
			17,
			color
		)
	if flash_strength > 0.0:
		canvas.draw_rect(
			Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)),
			Color(1.0, 0.78, 0.55, flash_strength * 0.20)
		)


func spawn_overhead_impact(_position: Vector2, _facing: int) -> void:
	pass


func spawn_sweep_dust(_position: Vector2, _facing: int) -> void:
	pass
