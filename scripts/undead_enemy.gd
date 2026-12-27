extends CharacterBody2D

signal died

enum Kind { SKELETON, ZOMBIE }

const GRAVITY := 1550.0
const COLLISION_RADIUS := 14.0
const COLLISION_HEIGHT := 74.0

var kind := Kind.SKELETON
var enemy_name := "Skeleton"
var health := 100
var max_health := 100
var move_speed := 72.0
var attack_damage := 15
var attack_range := 72.0
var windup_duration := 0.72
var attack_cooldown := 0.45
var world
var player
var facing := -1
var dead := false
var active := true
var state := "approach"
var state_time := 0.0
var animation_time := 0.0
var death_time := 0.0
var attack_checked := false
var flash_time := 0.0
var collision_shape: CollisionShape2D
var attack_pattern := "thrust"
var attack_index := 0
var difficulty_rank := 0


func configure(
		enemy_kind: Kind,
		display_name: String,
		spawn_facing: int = -1,
		difficulty: int = 0
) -> void:
	kind = enemy_kind
	enemy_name = display_name
	facing = spawn_facing
	difficulty_rank = maxi(0, difficulty)
	if kind == Kind.ZOMBIE:
		max_health = 210 + difficulty_rank * 14
		move_speed = 54.0 + difficulty_rank * 1.2
		attack_damage = 31 + difficulty_rank * 2
		attack_range = 96.0
		windup_duration = maxf(0.84, 1.02 - difficulty_rank * 0.012)
		attack_cooldown = maxf(0.62, 0.88 - difficulty_rank * 0.018)
	else:
		max_health = 150 + difficulty_rank * 11
		move_speed = 80.0 + difficulty_rank * 1.5
		attack_damage = 22 + difficulty_rank
		attack_range = 92.0
		windup_duration = maxf(0.60, 0.78 - difficulty_rank * 0.014)
		attack_cooldown = maxf(0.42, 0.62 - difficulty_rank * 0.018)
	health = max_health


func _ready() -> void:
	collision_shape = CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = COLLISION_RADIUS
	capsule.height = COLLISION_HEIGHT
	collision_shape.shape = capsule
	add_child(collision_shape)
	queue_redraw()


func _process(delta: float) -> void:
	animation_time += delta
	flash_time = maxf(0.0, flash_time - delta)
	if state == "recover" or state == "hurt":
		state_time = maxf(0.0, state_time - delta)
		if state_time == 0.0 and not dead:
			state = "approach"
			attack_checked = false
			queue_redraw()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if dead or not active:
		return
	if player == null or player.dead:
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
		_apply_gravity(delta)
		move_and_slide()
		return

	var distance_x: float = player.global_position.x - global_position.x
	if absf(distance_x) > 1.0 and state == "approach":
		facing = int(signf(distance_x))

	match state:
		"approach":
			if absf(distance_x) > attack_range:
				velocity.x = float(facing) * move_speed
			else:
				velocity.x = 0.0
				state = "windup"
				attack_pattern = _next_attack_pattern()
				state_time = _attack_windup()
				attack_checked = false
				world.play_sound(_sound_name("windup"), global_position, -7.0, randf_range(0.95, 1.06))
		"windup":
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			state_time -= delta
			if state_time <= 0.0:
				state = "strike"
				state_time = _attack_duration()
				attack_checked = false
				world.play_sound(_sound_name("attack"), global_position, -4.0, randf_range(0.93, 1.08))
		"strike":
			velocity.x = float(facing) * _attack_lunge_speed()
			state_time -= delta
		"recover":
			velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
		"hurt":
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)

	_apply_gravity(delta)
	move_and_slide()

	if state == "strike" and not attack_checked:
		attack_checked = true
		_check_attack_hit()
	if state == "strike" and state_time <= 0.0:
		state = "recover"
		state_time = attack_cooldown
	queue_redraw()


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.y = 0.0


func _check_attack_hit() -> void:
	if player == null or player.dead:
		return
	if world.capsule_intersects_rect(
		player.global_position,
		player.COLLISION_RADIUS,
		player.COLLISION_HEIGHT,
		_get_attack_hitbox()
	):
		var previous_health: int = player.health
		player.take_damage(attack_damage, global_position.x)
		if player.health < previous_health:
			world.spawn_impact(global_position + Vector2(facing * 44.0, -5.0),
				Color(0.94, 0.62, 0.34) if kind == Kind.SKELETON else Color(0.55, 0.72, 0.36), 18)
			if attack_pattern == "slam":
				world.spawn_shockwave(global_position + Vector2(facing * 40.0, 32.0),
					Color(0.68, 0.39, 0.20), 12.0, 190.0, 0.45, 4.0)
			world.shake_camera(7.0 if kind == Kind.ZOMBIE else 4.0)
			world.apply_hit_stop(0.035 if kind == Kind.ZOMBIE else 0.022)


func _get_attack_hitbox() -> Rect2:
	var size := Vector2(76.0, 34.0)
	var offset := Vector2(52.0, -6.0)
	match attack_pattern:
		"cleave":
			size = Vector2(104.0, 56.0)
			offset = Vector2(48.0, 2.0)
		"slam":
			size = Vector2(94.0, 70.0)
			offset = Vector2(44.0, 12.0)
		"lunge":
			size = Vector2(88.0, 44.0)
			offset = Vector2(56.0, -2.0)
	var center := global_position + Vector2(offset.x * facing, offset.y)
	return Rect2(center - size * 0.5, size)


func take_damage(amount: int, attacker_x: float = 0.0) -> void:
	if dead or amount <= 0:
		return
	health = maxi(0, health - amount)
	flash_time = 0.14
	state = "hurt"
	state_time = 0.22
	var knockback_direction := signf(global_position.x - attacker_x)
	if is_zero_approx(knockback_direction):
		knockback_direction = float(-facing)
	velocity.x = knockback_direction * (145.0 if kind == Kind.SKELETON else 105.0)
	world.spawn_damage_text(global_position, amount, Color(1.0, 0.78, 0.42))
	world.spawn_impact(global_position + Vector2(0.0, -12.0),
		Color(0.96, 0.77, 0.48) if kind == Kind.SKELETON else Color(0.46, 0.78, 0.34), 14)
	world.apply_hit_stop(0.025 if kind == Kind.SKELETON else 0.035)
	world.play_sound(_sound_name("hit"), global_position, -4.0, randf_range(0.91, 1.1))
	world.shake_camera(3.4 if kind == Kind.ZOMBIE else 2.4)
	if health == 0:
		dead = true
		active = false
		state = "death"
		death_time = animation_time
		velocity = Vector2.ZERO
		collision_shape.set_deferred("disabled", true)
		world.play_sound(_sound_name("death"), global_position, -3.0, randf_range(0.94, 1.07))
		world.flash_screen(0.12 if kind == Kind.SKELETON else 0.16)
		world.spawn_shockwave(global_position, Color(0.85, 0.75, 0.47) if kind == Kind.SKELETON
			else Color(0.45, 0.68, 0.32), 10.0, 140.0, 0.42, 3.0)
		died.emit()
	queue_redraw()


func reset() -> void:
	health = max_health
	dead = false
	active = true
	state = "approach"
	state_time = 0.0
	death_time = 0.0
	velocity = Vector2.ZERO
	attack_index = 0
	attack_checked = false
	collision_shape.set_deferred("disabled", false)
	queue_redraw()


func _next_attack_pattern() -> String:
	var selected := ""
	if kind == Kind.SKELETON:
		selected = "thrust" if attack_index % 2 == 0 else "cleave"
	else:
		selected = "slam" if attack_index % 2 == 0 else "lunge"
	attack_index += 1
	return selected


func _attack_windup() -> float:
	var pattern_scale := 1.12 if attack_pattern == "slam" or attack_pattern == "cleave" else 0.88
	return windup_duration * pattern_scale


func _attack_duration() -> float:
	match attack_pattern:
		"cleave":
			return 0.30
		"slam":
			return 0.34
		"lunge":
			return 0.26
		_:
			return 0.18


func _attack_lunge_speed() -> float:
	match attack_pattern:
		"thrust":
			return 170.0
		"cleave":
			return 66.0
		"slam":
			return 48.0
		_:
			return 142.0


func _sound_name(action: String) -> String:
	var type_name := "skeleton" if kind == Kind.SKELETON else "zombie"
	return type_name + "_" + action


func _facing_x(value: float) -> float:
	return value * float(facing)


func _draw() -> void:
	var walk := sin(animation_time * (8.0 if kind == Kind.SKELETON else 5.0))
	var stride := walk * 5.0 if state == "approach" and absf(velocity.x) > 5.0 else 0.0
	var body_color := Color(0.91, 0.78, 0.53) if kind == Kind.SKELETON else Color(0.39, 0.48, 0.31)
	var shadow_color := Color(0.08, 0.08, 0.09, 0.48)
	if flash_time > 0.0:
		body_color = Color(1.0, 0.9, 0.76)

	_draw_shadow_ellipse(Vector2(0.0, 37.0), Vector2(25.0, 5.0), shadow_color)
	var idle_bob := sin(animation_time * 2.2) * 1.2 if state == "approach" and stride == 0.0 else 0.0
	if dead:
		var fall_progress := clampf((animation_time - death_time) / 0.42, 0.0, 1.0)
		draw_set_transform(Vector2(10.0 * facing * fall_progress, 25.0 * fall_progress),
			-0.9 * facing * fall_progress, Vector2.ONE)
	else:
		draw_set_transform(Vector2(0.0, idle_bob), 0.0, Vector2.ONE)
	if kind == Kind.SKELETON:
		_draw_skeleton(body_color, stride)
	else:
		_draw_zombie(body_color, stride)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if state == "windup":
		var progress := 1.0 - clampf(state_time / windup_duration, 0.0, 1.0)
		var warning_color := Color(0.95, 0.27, 0.12, 0.30 + progress * 0.58)
		if attack_pattern == "thrust" or attack_pattern == "lunge":
			draw_line(Vector2(_facing_x(12.0), 30.0), Vector2(_facing_x(102.0), 30.0),
				warning_color, 5.0)
		else:
			draw_arc(Vector2(_facing_x(42.0), 5.0), 42.0, 0.0, TAU, 20,
				warning_color, 4.0)
	elif state == "strike":
		var hitbox := _get_attack_hitbox()
		var local_rect := Rect2(hitbox.position - global_position, hitbox.size)
		draw_rect(local_rect, Color(0.92, 0.28, 0.13, 0.12), false, 3.0)
		draw_line(Vector2(_facing_x(8.0), 34.0), Vector2(_facing_x(80.0), 34.0),
			Color(0.95, 0.72, 0.39, 0.74), 3.0)


func _draw_skeleton(body_color: Color, stride: float) -> void:
	var bone_shadow := Color(0.29, 0.25, 0.20)
	var weapon_hand := Vector2(_facing_x(17.0), -10.0)
	if state == "windup":
		weapon_hand = Vector2(_facing_x(16.0), -34.0)
	elif state == "strike" and attack_pattern == "thrust":
		weapon_hand = Vector2(_facing_x(42.0), -11.0)
	elif state == "strike":
		weapon_hand = Vector2(_facing_x(35.0), 1.0)
	draw_rect(Rect2(-10.0, -28.0, 20.0, 6.0), bone_shadow)
	draw_rect(Rect2(-8.0, -30.0, 16.0, 6.0), body_color)
	draw_rect(Rect2(-13.0, -45.0, 26.0, 18.0), bone_shadow)
	draw_rect(Rect2(-11.0, -45.0, 22.0, 16.0), body_color)
	draw_rect(Rect2(-7.0, -40.0, 4.0, 4.0), Color(0.71, 0.17, 0.11))
	draw_rect(Rect2(3.0, -40.0, 4.0, 4.0), Color(0.71, 0.17, 0.11))
	draw_line(Vector2(-6.0, -35.0), Vector2(6.0, -35.0), bone_shadow, 2.0)
	draw_line(Vector2(-9.0, -46.0), Vector2(-4.0, -49.0), bone_shadow, 2.0)
	draw_line(Vector2(9.0, -46.0), Vector2(4.0, -49.0), bone_shadow, 2.0)
	for rib in range(3):
		var y := -23.0 + rib * 7.0
		draw_line(Vector2(-9.0, y), Vector2(9.0, y), body_color, 4.0)
	draw_line(Vector2(_facing_x(-10.0), -27.0), Vector2(_facing_x(-17.0), -8.0), body_color, 4.0)
	draw_line(Vector2(_facing_x(10.0), -27.0), weapon_hand, body_color, 4.0)
	draw_line(Vector2(_facing_x(-17.0), -8.0), Vector2(_facing_x(-20.0), 4.0), body_color, 3.0)
	draw_line(weapon_hand, weapon_hand + Vector2(_facing_x(3.0), 12.0), body_color, 3.0)
	draw_line(Vector2(-6.0, -4.0), Vector2(-8.0 + stride, 17.0), body_color, 5.0)
	draw_line(Vector2(6.0, -4.0), Vector2(8.0 - stride, 17.0), body_color, 5.0)
	draw_line(Vector2(-8.0 + stride, 17.0), Vector2(-12.0 + stride, 34.0), body_color, 4.0)
	draw_line(Vector2(8.0 - stride, 17.0), Vector2(12.0 - stride, 34.0), body_color, 4.0)
	draw_line(Vector2(_facing_x(-17.0), 4.0), Vector2(_facing_x(-20.0), 7.0), bone_shadow, 3.0)
	draw_line(Vector2(_facing_x(20.0), 2.0), Vector2(_facing_x(23.0), 4.0), bone_shadow, 3.0)
	var weapon_grip := weapon_hand + Vector2(_facing_x(8.0), 3.0)
	var weapon_tip := weapon_grip + Vector2(_facing_x(3.0), -34.0)
	if attack_pattern == "thrust" and state == "strike":
		weapon_tip = weapon_grip + Vector2(_facing_x(38.0), -4.0)
	draw_line(weapon_grip, weapon_tip, Color(0.63, 0.66, 0.60), 4.0)
	draw_line(weapon_grip + Vector2(_facing_x(-2.0), 1.0),
		weapon_grip + Vector2(_facing_x(5.0), -1.0), bone_shadow, 3.0)


func _draw_zombie(body_color: Color, stride: float) -> void:
	var cloth := Color(0.21, 0.27, 0.23)
	var reaching_hand := Vector2(_facing_x(24.0), -11.0)
	if state == "windup":
		reaching_hand = Vector2(_facing_x(21.0), -35.0)
	elif state == "strike" and attack_pattern == "slam":
		reaching_hand = Vector2(_facing_x(39.0), 5.0)
	elif state == "strike":
		reaching_hand = Vector2(_facing_x(44.0), -7.0)
	draw_rect(Rect2(-17.0, -28.0, 34.0, 33.0), cloth)
	draw_rect(Rect2(-15.0, -29.0, 30.0, 28.0), body_color)
	draw_rect(Rect2(-12.0, -48.0, 25.0, 20.0), body_color.darkened(0.12))
	draw_rect(Rect2(-12.0, -48.0, 25.0, 5.0), cloth)
	draw_rect(Rect2(-7.0, -39.0, 4.0, 4.0), Color(0.94, 0.41, 0.12))
	draw_rect(Rect2(4.0, -39.0, 4.0, 4.0), Color(0.94, 0.41, 0.12))
	draw_rect(Rect2(-6.0, -31.0, 12.0, 3.0), Color(0.16, 0.12, 0.10))
	draw_line(Vector2(_facing_x(-12.0), -24.0), Vector2(_facing_x(-23.0), -14.0), body_color, 10.0)
	draw_line(Vector2(_facing_x(12.0), -24.0), reaching_hand, body_color, 10.0)
	draw_line(Vector2(_facing_x(-23.0), -14.0), Vector2(_facing_x(-25.0), 2.0), body_color, 7.0)
	draw_line(reaching_hand, reaching_hand + Vector2(_facing_x(6.0), 12.0), body_color, 7.0)
	draw_line(Vector2(-7.0, 2.0), Vector2(-10.0 + stride, 18.0), cloth, 9.0)
	draw_line(Vector2(8.0, 2.0), Vector2(11.0 - stride, 18.0), cloth, 9.0)
	draw_line(Vector2(-10.0 + stride, 18.0), Vector2(-13.0 + stride, 34.0), body_color, 7.0)
	draw_line(Vector2(11.0 - stride, 18.0), Vector2(14.0 - stride, 34.0), body_color, 7.0)
	draw_line(Vector2(_facing_x(22.0), -6.0), Vector2(_facing_x(34.0), -6.0), Color(0.42, 0.31, 0.24), 5.0)
	draw_line(Vector2(-11.0, -18.0), Vector2(-4.0, -12.0), Color(0.51, 0.23, 0.18), 3.0)
	draw_line(Vector2(7.0, -23.0), Vector2(13.0, -17.0), Color(0.51, 0.23, 0.18), 3.0)
	draw_line(Vector2(_facing_x(30.0), 14.0), Vector2(_facing_x(24.0), 27.0), cloth, 6.0)


func _draw_shadow_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	draw_set_transform(center, 0.0, radius / Vector2.ONE)
	draw_circle(Vector2.ZERO, 1.0, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
