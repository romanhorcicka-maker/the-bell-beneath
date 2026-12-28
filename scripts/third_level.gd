extends Node2D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const SENTINEL_SCRIPT = preload("res://scripts/sentinel.gd")
const LEVEL_SYSTEM_SCRIPT = preload("res://scripts/level_system.gd")

var player
var warden
var sentinel
var victory := false
var cinematic_active := false
var level_system


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add_floor()
	level_system = LEVEL_SYSTEM_SCRIPT.new()
	level_system.name = "LevelSystem"
	add_child(level_system)
	level_system.create_hud(self, "CHOIR ASCENT", ["CHOIR WARDEN"])

	player = PLAYER_SCRIPT.new()
	player.name = "Player"
	player.position = Vector2(145.0, 570.0)
	player.world = self
	add_child(player)
	player.died.connect(_on_player_died)

	warden = SENTINEL_SCRIPT.new()
	warden.name = "ChoirWarden"
	warden.position = Vector2(900.0, 563.0)
	warden.spawn_position = warden.position
	warden.world = self
	warden.player = player
	add_child(warden)
	warden.died.connect(_on_warden_died)
	warden.warning.connect(_on_warden_warning)
	sentinel = warden
	warden.activate()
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


func _process(delta: float) -> void:
	if level_system != null:
		level_system.update_hud(player, [warden])
	queue_redraw()


func try_interact(actor: Node2D) -> void:
	if victory:
		if actor.global_position.distance_to(Vector2(1190.0, 570.0)) < 100.0:
			var error := get_tree().change_scene_to_file("res://scenes/fourth_level.tscn")
			if error != OK:
				push_error("Could not open the Ashen Citadel: " + error_string(error))
		else:
			show_message("The gate to the Ashen Citadel is open.", 2.0)
	else:
		show_message("Defeat the Choir Warden to open the gate.", 2.0)


func play_sound(_sound_name: String, _position: Vector2, _volume_db: float = -8.0, _pitch_scale: float = 1.0) -> void:
	level_system.play_sound(_sound_name, _position, _volume_db, _pitch_scale)


func spawn_damage_text(_position: Vector2, _value: int, _color: Color) -> void:
	level_system.spawn_damage_text(_position, _value, _color)


func spawn_impact(_position: Vector2, _color: Color, _count: int = 12) -> void:
	level_system.spawn_impact(_position, _color, _count)


func spawn_shockwave(_position: Vector2, _color: Color, _radius: float = 20.0,
		_speed: float = 180.0, _life: float = 0.55, _width: float = 3.0) -> void:
	level_system.spawn_shockwave(_position, _color, _radius, _speed, _life, _width)


func flash_screen(_strength: float) -> void:
	level_system.flash_screen(_strength)


func apply_hit_stop(_duration: float) -> void:
	level_system.apply_hit_stop(_duration)


func shake_camera(_strength: float) -> void:
	level_system.shake_camera(_strength)


func spawn_overhead_impact(_position: Vector2, _facing: int) -> void:
	level_system.spawn_overhead_impact(_position, _facing)


func spawn_sweep_dust(_position: Vector2, _facing: int) -> void:
	level_system.spawn_sweep_dust(_position, _facing)


func show_message(text: String, duration: float = 2.5) -> void:
	level_system.show_message(text, duration)


func _on_player_died() -> void:
	player.respawn(Vector2(145.0, 570.0))
	if not victory:
		warden.reset()
	queue_redraw()


func _on_warden_died() -> void:
	victory = true
	player.victorious = false
	player.velocity = Vector2.ZERO
	show_message("The Choir Warden falls. The Ashen Citadel gate opens.", 4.0)
	queue_redraw()


func _on_warden_warning(text: String) -> void:
	show_message(text, 1.0)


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
	if warden.dead:
		return
	if capsule_intersects_rect(
		warden.global_position,
		warden.COLLISION_RADIUS,
		warden.COLLISION_HEIGHT,
		attacker.get_attack_hitbox(direction)
	):
		warden.take_damage(damage)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)), Color(0.025, 0.035, 0.055))
	draw_rect(Rect2(0.0, 608.0, 1280.0, 112.0), Color(0.09, 0.10, 0.11))
	draw_line(Vector2(0.0, 608.0), Vector2(1280.0, 608.0), Color(0.34, 0.31, 0.25), 4.0)
	if victory:
		draw_rect(Rect2(1154.0, 510.0, 72.0, 98.0), Color(0.04, 0.05, 0.06))
		draw_arc(Vector2(1190.0, 510.0), 36.0, PI, TAU, 12, Color(0.68, 0.52, 0.29), 4.0)
	for index in range(6):
		draw_rect(Rect2(index * 210.0 + 40.0, 420.0 - (index % 2) * 35.0, 110.0, 188.0),
			Color(0.07, 0.08, 0.09))
