extends Node2D

@export_range(4, 14) var level_number := 4

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const LEVEL_SYSTEM_SCRIPT = preload("res://scripts/level_system.gd")
const UNDEAD_SCRIPT = preload("res://scripts/undead_enemy.gd")
const MAX_ENEMIES_PER_WAVE := 4
const FINAL_TRIAL := 14

var player
var sentinel
var level_system
var enemies: Array = []
var pending_enemy_specs: Array[Dictionary] = []
var combat_camera: Camera2D
var skeleton_count := 0
var zombie_count := 0
var total_enemy_count := 0
var defeated_enemy_count := 0
var wave_number := 0
var wave_break_timer := 0.0
var victory := false
var cinematic_active := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add_floor()
	_add_camera()
	level_system = LEVEL_SYSTEM_SCRIPT.new()
	level_system.name = "LevelSystem"
	add_child(level_system)
	level_system.create_hud(self, _level_title(), [])

	player = PLAYER_SCRIPT.new()
	player.name = "Player"
	player.position = Vector2(145.0, 570.0)
	player.world = self
	add_child(player)
	player.died.connect(_on_player_died)
	_build_enemy_roster()
	_start_next_wave()
	queue_redraw()


func _add_floor() -> void:
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(640.0, 654.0)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1280.0, 92.0)
	collision.shape = shape
	floor_body.add_child(collision)
	add_child(floor_body)


func _add_camera() -> void:
	combat_camera = Camera2D.new()
	combat_camera.name = "UndeadCombatCamera"
	combat_camera.position = Vector2(640.0, 360.0)
	combat_camera.enabled = true
	add_child(combat_camera)


func _build_enemy_roster() -> void:
	pending_enemy_specs.clear()
	defeated_enemy_count = 0
	wave_number = 0
	skeleton_count = level_number - 1
	zombie_count = level_number - 2
	total_enemy_count = skeleton_count + zombie_count
	for index in range(maxi(skeleton_count, zombie_count)):
		if index < skeleton_count:
			pending_enemy_specs.append({
				"name": "SKELETON %02d" % (index + 1),
				"node_name": "Skeleton%02d" % (index + 1),
				"kind": UNDEAD_SCRIPT.Kind.SKELETON,
			})
		if index < zombie_count:
			pending_enemy_specs.append({
				"name": "ZOMBIE %02d" % (index + 1),
				"node_name": "Zombie%02d" % (index + 1),
				"kind": UNDEAD_SCRIPT.Kind.ZOMBIE,
			})


func _start_next_wave() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	if pending_enemy_specs.is_empty():
		return

	wave_number += 1
	var wave_size := mini(MAX_ENEMIES_PER_WAVE, pending_enemy_specs.size())
	var enemy_names: Array[String] = []
	for index in range(wave_size):
		var spec: Dictionary = pending_enemy_specs.pop_front()
		var spawn_x := lerpf(460.0, 1150.0, float(index + 1) / float(wave_size + 1))
		var spawn_position := Vector2(spawn_x, 570.0)
		_spawn_enemy(
			str(spec["node_name"]),
			int(spec["kind"]),
			str(spec["name"]),
			spawn_position
		)
		enemy_names.append(str(spec["name"]))
	level_system.set_enemy_names(enemy_names)
	show_message("WAVE %d / %d" % [wave_number, ceili(float(total_enemy_count) / MAX_ENEMIES_PER_WAVE)], 1.8)


func _spawn_enemy(enemy_node_name: String, kind: int, display_name: String, spawn_position: Vector2) -> void:
	var enemy = UNDEAD_SCRIPT.new()
	enemy.name = enemy_node_name
	enemy.configure(kind, display_name, -1, level_number - 4)
	enemy.position = spawn_position
	enemy.world = self
	enemy.player = player
	add_child(enemy)
	enemy.died.connect(_on_enemy_died.bind(enemy))
	enemies.append(enemy)


func _process(delta: float) -> void:
	if level_system != null:
		level_system.update_hud(player, enemies)
		level_system.camera_shake = move_toward(level_system.camera_shake, 0.0, 20.0 * delta)
		if level_system.camera_shake > 0.0:
			combat_camera.offset = Vector2(
				randf_range(-level_system.camera_shake, level_system.camera_shake),
				randf_range(-level_system.camera_shake * 0.55, level_system.camera_shake * 0.55)
			)
		else:
			combat_camera.offset = Vector2.ZERO
	if wave_break_timer > 0.0:
		wave_break_timer = maxf(0.0, wave_break_timer - delta)
		if wave_break_timer == 0.0 and not victory:
			_start_next_wave()
	queue_redraw()


func play_sound(sound_name: String, position: Vector2, volume_db: float = -8.0, pitch_scale: float = 1.0) -> void:
	level_system.play_sound(sound_name, position, volume_db, pitch_scale)


func spawn_damage_text(position: Vector2, value: int, color: Color) -> void:
	level_system.spawn_damage_text(position, value, color)


func spawn_impact(position: Vector2, color: Color, count: int = 12) -> void:
	level_system.spawn_impact(position, color, count)


func spawn_shockwave(position: Vector2, color: Color, radius: float = 20.0,
		speed: float = 180.0, life: float = 0.55, width: float = 3.0) -> void:
	level_system.spawn_shockwave(position, color, radius, speed, life, width)


func shake_camera(strength: float) -> void:
	level_system.shake_camera(strength)


func flash_screen(strength: float) -> void:
	level_system.flash_screen(strength)


func apply_hit_stop(duration: float) -> void:
	level_system.apply_hit_stop(duration)


func spawn_overhead_impact(position: Vector2, facing: int) -> void:
	level_system.spawn_overhead_impact(position, facing)


func spawn_sweep_dust(position: Vector2, facing: int) -> void:
	level_system.spawn_sweep_dust(position, facing)


func show_message(text: String, duration: float = 2.5) -> void:
	level_system.show_message(text, duration)


func try_interact(actor: Node2D) -> void:
	if not victory:
		show_message("Defeat the skeletons and zombies.", 1.5)
		return
	if actor.global_position.distance_to(Vector2(1190.0, 570.0)) >= 100.0:
		show_message("The next gate is open. Press E beside it.", 2.0)
		return
	var next_level_path := _next_level_path()
	if next_level_path.is_empty():
		show_message("All ten Ashen Citadel trials are complete.", 4.0)
		return
	var error := get_tree().change_scene_to_file(next_level_path)
	if error != OK:
		push_error("Could not load the next Ashen Citadel trial: " + error_string(error))


func _level_title() -> String:
	return "ASHEN CITADEL  /  TRIAL %02d" % level_number


func _next_level_path() -> String:
	if level_number >= FINAL_TRIAL:
		return ""
	return "res://scenes/ashen_trial_%02d.tscn" % (level_number + 1)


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


func player_attack(attacker: Node2D, direction: int, damage: int) -> void:
	if victory:
		return
	var attack_rect: Rect2 = attacker.get_attack_hitbox(direction)
	for enemy in enemies:
		if not enemy.dead and capsule_intersects_rect(
			enemy.global_position,
			enemy.COLLISION_RADIUS,
			enemy.COLLISION_HEIGHT,
			attack_rect
		):
			enemy.take_damage(damage, attacker.global_position.x)


func _on_enemy_died(_enemy) -> void:
	for enemy in enemies:
		if not enemy.dead:
			return
	if defeated_enemy_count + enemies.size() >= total_enemy_count:
		victory = true
		player.victorious = false
		show_message("Trial %02d clear. Go to the gate and press E." % level_number, 4.0)
		return
	defeated_enemy_count += enemies.size()
	wave_break_timer = 1.25
	show_message("Wave %d broken. More undead are coming." % wave_number, 2.0)


func _on_player_died() -> void:
	player.respawn(Vector2(145.0, 570.0))
	victory = false
	wave_break_timer = 0.0
	_build_enemy_roster()
	_start_next_wave()


func _draw() -> void:
	var level_progress := clampf(float(level_number - 4) / 10.0, 0.0, 1.0)
	var background_color := Color(0.025, 0.034, 0.050).lerp(Color(0.055, 0.019, 0.025), level_progress)
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)), background_color)
	draw_rect(Rect2(0.0, 608.0, 1280.0, 112.0), Color(0.09, 0.10, 0.11))
	draw_line(Vector2(0.0, 608.0), Vector2(1280.0, 608.0), Color(0.34, 0.31, 0.25), 4.0)
	for index in range(6):
		var x := 100.0 + index * 210.0
		draw_rect(Rect2(x - 38.0, 355.0 + (index % 2) * 22.0, 76.0, 253.0),
			Color(0.045, 0.052, 0.061).lerp(Color(0.09, 0.025, 0.025), level_progress))
		draw_rect(Rect2(x - 42.0, 349.0 + (index % 2) * 22.0, 84.0, 7.0),
			Color(0.26, 0.20, 0.14))
	if victory:
		draw_rect(Rect2(1154.0, 510.0, 72.0, 98.0), Color(0.04, 0.05, 0.06))
		draw_arc(Vector2(1190.0, 510.0), 36.0, PI, TAU, 12, Color(0.68, 0.52, 0.29), 4.0)
		draw_string(ThemeDB.fallback_font, Vector2(430.0, 302.0),
			"TRIAL %02d COMPLETE - E AT THE GATE" % level_number,
			HORIZONTAL_ALIGNMENT_LEFT, 720.0, 22,
			Color(0.88, 0.77, 0.57))
	if level_system != null:
		level_system.draw_effects(self)
	draw_string(ThemeDB.fallback_font, Vector2(390.0, 100.0),
		"ACT II  /  ASHEN CITADEL  /  TRIAL %02d" % level_number,
		HORIZONTAL_ALIGNMENT_LEFT, 860.0, 24,
		Color(0.82, 0.76, 0.62))
