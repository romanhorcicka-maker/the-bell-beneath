extends Node2D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const SENTINEL_SCRIPT = preload("res://scripts/sentinel.gd")
const LEVEL_SYSTEM_SCRIPT = preload("res://scripts/level_system.gd")

var player
var wardens: Array = []
var victory := false
var elapsed := 0.0
var cinematic_active := false
var level_system
var hud_layer: CanvasLayer
var health_fill: ColorRect
var stamina_fill: ColorRect
var left_name_label: Label
var left_health_fill: ColorRect
var right_name_label: Label
var right_health_fill: ColorRect


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add_floor()
	level_system = LEVEL_SYSTEM_SCRIPT.new()
	level_system.name = "LevelSystem"
	add_child(level_system)
	level_system.create_hud(self, "THE DOUBLE TRIAL", ["WARDEN I", "WARDEN II"])

	player = PLAYER_SCRIPT.new()
	player.name = "Player"
	player.position = Vector2(145.0, 570.0)
	player.world = self
	add_child(player)
	player.health_changed.connect(_on_player_health_changed)
	player.stamina_changed.connect(_on_player_stamina_changed)
	player.died.connect(_on_player_died)

	_spawn_warden("WardenLeft", Vector2(760.0, 563.0), -1)
	_spawn_warden("WardenRight", Vector2(1110.0, 563.0), -1)

	var warden_index := 0
	for warden in wardens:
		warden.world = self
		warden.player = player
		warden.active = true
		warden.dead = false
		warden.state = "intro"
		warden.state_time = 1.45 + warden_index * 0.42
		warden.position.y = 608.0 - warden.COLLISION_HEIGHT * 0.5
		warden_index += 1

	queue_redraw()


func _add_floor() -> void:
	var floor_body := StaticBody2D.new()
	floor_body.name = "SecondLevelFloor"
	floor_body.position = Vector2(640.0, 654.0)
	var floor_collision := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(1280.0, 92.0)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	add_child(floor_body)


func _spawn_warden(warden_name: String, position: Vector2, facing: int) -> void:
	var warden = SENTINEL_SCRIPT.new()
	warden.name = warden_name
	warden.position = position
	warden.facing = facing
	add_child(warden)
	warden.died.connect(_on_warden_died.bind(warden))
	wardens.append(warden)


func _process(delta: float) -> void:
	elapsed += delta
	for warden in wardens:
		if warden != null and not warden.dead:
			warden.global_position.y = 608.0 - warden.COLLISION_HEIGHT * 0.5
			if elapsed > 2.0 and warden.state == "approach":
				warden.state_time = maxf(warden.state_time, 0.7)
	level_system.update_hud(player, wardens)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if victory and event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and key_event.physical_keycode == KEY_E:
			if player != null and player.global_position.distance_to(Vector2(1190.0, 570.0)) < 100.0:
				get_tree().change_scene_to_file("res://scenes/third_level.tscn")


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
	for warden in wardens:
		if not warden.dead and capsule_intersects_rect(
			warden.global_position,
			warden.COLLISION_RADIUS,
			warden.COLLISION_HEIGHT,
			attacker.get_attack_hitbox(direction)
		):
			warden.take_damage(damage)


func _on_player_health_changed(_current: int, _maximum: int) -> void:
	pass


func _on_player_stamina_changed(_current: float, _maximum: float) -> void:
	pass


func _on_player_died() -> void:
	player.respawn(Vector2(145.0, 570.0))
	for warden in wardens:
		warden.reset()


func _on_warden_died(_warden) -> void:
	var remaining := 0
	for warden in wardens:
		if not warden.dead:
			remaining += 1
	if remaining == 0:
		victory = true
		player.victorious = false
		player.velocity = Vector2.ZERO


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)), Color(0.035, 0.045, 0.062))
	draw_rect(Rect2(0.0, 608.0, 1280.0, 112.0), Color(0.10, 0.11, 0.12))
	draw_line(Vector2(0.0, 608.0), Vector2(1280.0, 608.0), Color(0.32, 0.31, 0.27), 4.0)
	if victory:
		draw_rect(Rect2(1154.0, 510.0, 72.0, 98.0), Color(0.04, 0.05, 0.06))
		draw_arc(Vector2(1190.0, 510.0), 36.0, PI, TAU, 12, Color(0.68, 0.52, 0.29), 4.0)

	for index in range(8):
		var x := 100.0 + index * 150.0
		draw_rect(Rect2(x - 32.0, 430.0 - (index % 3) * 38.0, 64.0, 178.0),
			Color(0.075, 0.085, 0.090))

