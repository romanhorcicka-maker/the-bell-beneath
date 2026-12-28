extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal died
signal warning(text: String)
signal phase_changed(phase: int)

const MAX_HEALTH := 260
const GRAVITY := 1550.0
const COLLISION_RADIUS := 19.0
const COLLISION_HEIGHT := 90.0
const ENGAGE_DISTANCE := 64.0
const ATTACK_PATTERNS := ["overhead", "sweep", "thrust"]

var health := MAX_HEALTH
var active := false
var dead := false
var world
var player
var state := "sleep"
var state_time := 0.0
var facing := -1
var attack_pattern := "overhead"
var next_attack_index := 0
var spawn_position := Vector2(1090.0, 563.0)
var flash_time := 0.0
var collision_shape: CollisionShape2D
var sprite: Sprite2D
var sprite_clip := ""
var sprite_frame_time := 0.0
var sprite_frame_index := 0
var posture := 0.0
var stagger_timer := 0.0
var posture_reset_timer := 0.0
var windup_duration := 0.82
var boss_phase := 1
var combo_attack_pending := false
var enrage_timer := 0.0
var blood_moon := false
var last_swing_sound := ""
var impact_pose_timer := 0.0
var attack_commit_time := 0.0
var attack_movement_direction := 0.0
var strike_elapsed := 0.0
var strike_hit_checked := false
const MAX_POSTURE := 100.0


func _ready() -> void:
	collision_shape = CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = COLLISION_RADIUS
	capsule.height = COLLISION_HEIGHT
	collision_shape.shape = capsule
	add_child(collision_shape)
	sprite = Sprite2D.new()
	sprite.name = "PixelArt"
	sprite.texture = load("res://art/bell_warden_sheet.png")
	sprite.hframes = 4
	sprite.vframes = 10
	sprite.scale = Vector2(1.8, 1.8)
	sprite.position.y = -9.0
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	queue_redraw()


func _process(delta: float) -> void:
	_update_sprite_animation(delta)


func _physics_process(delta: float) -> void:
	flash_time = maxf(0.0, flash_time - delta)
	impact_pose_timer = maxf(0.0, impact_pose_timer - delta)
	attack_commit_time = maxf(0.0, attack_commit_time - delta)
	enrage_timer = maxf(0.0, enrage_timer - delta)
	posture_reset_timer = maxf(0.0, posture_reset_timer - delta)
	if posture_reset_timer <= 0.0:
		posture = move_toward(posture, 0.0, (24.0 if health <= 130 else 18.0) * delta)
	if not active or dead:
		return
	if player.dead:
		velocity.x = 0.0
		return

	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.y = 0.0

	var distance_x: float = player.global_position.x - global_position.x
	if state == "approach" and not is_zero_approx(distance_x):
		facing = int(signf(distance_x))
	match state:
		"intro":
			velocity.x = 0.0
			state_time -= delta
			if state_time <= 0.0:
				state = "approach"
		"stagger":
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			stagger_timer -= delta
			if stagger_timer <= 0.0:
				posture = 0.0
				state = "approach"
		"approach":
			if absf(distance_x) > ENGAGE_DISTANCE:
				var approach_speed := 74.0
				if health <= 65:
					approach_speed = 124.0
				elif health <= 130:
					approach_speed = 108.0
				velocity.x = float(facing) * approach_speed
			else:
				velocity.x = 0.0
				_begin_windup()
		"windup":
			match attack_pattern:
				"sweep":
					velocity.x = float(facing) * -52.0
				"thrust":
					velocity.x = float(facing) * -44.0
				_:
					velocity.x = float(facing) * -22.0
			state_time -= delta
			if state_time <= 0.0:
				_swing()
		"strike":
			match attack_pattern:
				"sweep":
					velocity.x = float(facing) * 260.0
				"thrust":
					velocity.x = float(facing) * 310.0
				_:
					velocity.x = float(facing) * 145.0
			state_time -= delta
			strike_elapsed += delta
			if state_time <= 0.0:
				if boss_phase >= 2 and health <= 65 and randf() < 0.22:
					attack_pattern = "thrust"
					windup_duration = 0.32
					state = "windup"
					state_time = windup_duration
					warning.emit("The Warden commits to a closing thrust.")
				elif boss_phase >= 2 and attack_pattern != "thrust" and randf() < 0.30:
					attack_pattern = "thrust"
					windup_duration = 0.38
					state = "windup"
					state_time = windup_duration
					warning.emit("The Warden turns the strike into a final thrust.")
				else:
					state = "recover"
					if boss_phase == 3:
						state_time = 0.42
					elif health <= 130:
						state_time = 0.58
					else:
						state_time = 0.92
		"recover":
			velocity.x = float(facing) * -35.0
			state_time -= delta
			if state_time <= 0.0:
				state = "approach"
		_:
			velocity.x = 0.0

	move_and_slide()
	if state == "strike" and strike_elapsed >= 0.035 and not strike_hit_checked:
		strike_hit_checked = true
		_check_attack_hit()
	queue_redraw()


func _update_sprite_animation(delta: float) -> void:
	var clip := "idle"
	var first_frame := 0
	var frame_count := 4
	var frames_per_second := 2.0
	if dead:
		clip = "death"
		first_frame = 36
		frame_count = 4
		frames_per_second = 2.5
	elif state == "windup":
		clip = "windup"
		match attack_pattern:
			"sweep":
				first_frame = 16
				frames_per_second = 6.0
			"thrust":
				first_frame = 24
				frames_per_second = 7.0
			_:
				first_frame = 8
				frames_per_second = 4.5
	elif state == "strike":
		clip = "strike"
		match attack_pattern:
			"sweep":
				first_frame = 20
				frames_per_second = 18.0
			"thrust":
				first_frame = 28
				frames_per_second = 20.0
			_:
				first_frame = 12
				frames_per_second = 13.0
		frame_count = 4
	elif state == "recover":
		clip = "recover"
		first_frame = 32
		frame_count = 4
		frames_per_second = 3.5
	elif state == "stagger":
		clip = "recover"
		first_frame = 32
		frame_count = 4
		frames_per_second = 3.0
	elif active and absf(velocity.x) > 10.0:
		clip = "walk"
		first_frame = 4
		frames_per_second = 7.0

	if clip != sprite_clip:
		sprite_clip = clip
		sprite_frame_time = 0.0
		sprite_frame_index = 0
	else:
		sprite_frame_time += delta
		if sprite_frame_time >= 1.0 / frames_per_second:
			sprite_frame_time = 0.0
			if clip == "windup" or clip == "strike" or clip == "death":
				sprite_frame_index = mini(sprite_frame_index + 1, frame_count - 1)
			else:
				sprite_frame_index = (sprite_frame_index + 1) % frame_count
	sprite.frame = first_frame + sprite_frame_index
	sprite.flip_h = facing < 0
	sprite.position.y = -9.0
	sprite.position.x = 0.0
	sprite.rotation = 0.0
	if state == "windup":
		match attack_pattern:
			"sweep":
				sprite.position.x = float(facing) * -7.0
				sprite.position.y = -9.0
				sprite.rotation = float(facing) * -0.07
			"thrust":
				sprite.position.x = float(facing) * -10.0
				sprite.position.y = -9.0
				sprite.rotation = float(facing) * -0.04
			_:
				sprite.position.x = float(facing) * -4.0
				sprite.position.y = -9.0
				sprite.rotation = float(facing) * -0.11
	elif state == "strike":
		match attack_pattern:
			"sweep":
				sprite.position.x = float(facing) * 12.0
				sprite.position.y = -9.0
				sprite.rotation = float(facing) * 0.13
			"thrust":
				sprite.position.x = float(facing) * 18.0
				sprite.position.y = -9.0
				sprite.rotation = float(facing) * 0.05
			_:
				sprite.position.x = float(facing) * 6.0
				sprite.position.y = -9.0
				sprite.rotation = float(facing) * 0.16
	elif state == "recover":
		sprite.position.x = float(facing) * -12.0
		sprite.position.y = -2.0
		sprite.rotation = float(facing) * -0.06
	if flash_time > 0.0:
		sprite.modulate = Color(1.0, 0.78, 0.66)
	elif health <= 130:
		sprite.modulate = Color(1.0, 0.82, 0.72)
	else:
		sprite.modulate = Color.WHITE


func activate() -> void:
	active = true
	dead = false
	strike_elapsed = 0.0
	strike_hit_checked = false
	boss_phase = 1
	combo_attack_pending = false
	enrage_timer = 0.0
	strike_elapsed = 0.0
	strike_hit_checked = false
	sprite_clip = ""
	next_attack_index = 0
	attack_pattern = "overhead"
	collision_shape.set_deferred("disabled", false)
	state = "intro"
	state_time = 1.45
	queue_redraw()


func take_damage(amount: int) -> void:
	if not active or dead:
		return
	health = maxi(0, health - amount)
	world.spawn_damage_text(global_position, amount, Color(1.0, 0.78, 0.42))
	flash_time = 0.12
	posture = minf(MAX_POSTURE, posture + amount * 1.35)
	posture_reset_timer = 1.8
	health_changed.emit(health, MAX_HEALTH)
	if boss_phase == 1 and health <= 130:
		boss_phase = 2
		phase_changed.emit(2)
	elif boss_phase == 2 and health <= 65:
		boss_phase = 3
		phase_changed.emit(3)
	world.spawn_impact(global_position + Vector2(-20.0 * facing, -12.0), Color(0.96, 0.73, 0.36), 12)
	world.shake_camera(3.5)
	world.apply_hit_stop(0.045)
	if posture >= MAX_POSTURE:
		break_posture(0)
	world.play_sound("armor_impact", global_position, -4.0, randf_range(0.92, 1.08))
	if health == 0:
		dead = true
		active = false
		velocity = Vector2.ZERO
		set_physics_process(false)
		collision_shape.set_deferred("disabled", true)
		world.flash_screen(0.38)
		world.spawn_shockwave(global_position, Color(0.82, 0.58, 0.34), 24.0, 220.0, 1.0, 5.0)
		died.emit()
	queue_redraw()


func reset() -> void:
	position = spawn_position
	velocity = Vector2.ZERO
	health = MAX_HEALTH
	dead = false
	active = true
	state = "intro"
	state_time = 1.45
	next_attack_index = 0
	attack_pattern = "overhead"
	posture = 0.0
	posture_reset_timer = 0.0
	stagger_timer = 0.0
	flash_time = 0.0
	impact_pose_timer = 0.0
	attack_commit_time = 0.0
	attack_movement_direction = 0.0
	strike_elapsed = 0.0
	strike_hit_checked = false
	boss_phase = 1
	combo_attack_pending = false
	enrage_timer = 0.0
	collision_shape.set_deferred("disabled", false)
	sprite_clip = ""
	set_physics_process(true)
	health_changed.emit(health, MAX_HEALTH)
	queue_redraw()


func _swing() -> void:
	if attack_pattern == "sweep":
		last_swing_sound = "warden_sweep"
		world.play_sound("warden_sweep", global_position, -3.0, randf_range(0.82, 0.88))
		world.spawn_shockwave(global_position + Vector2(facing * 56.0, 28.0),
			Color(0.95, 0.52, 0.18), 18.0, 230.0, 0.48, 3.0)
		world.spawn_sweep_dust(global_position + Vector2(facing * 36.0, 42.0), facing)
	elif attack_pattern == "thrust":
		last_swing_sound = "warden_thrust"
		world.play_sound("warden_thrust", global_position, -3.0, randf_range(1.18, 1.26))
		world.spawn_shockwave(global_position + Vector2(facing * 82.0, -8.0),
			Color(0.34, 0.68, 0.88), 12.0, 310.0, 0.28, 2.0)
	else:
		last_swing_sound = "warden_overhead"
		world.play_sound("warden_overhead", global_position, -2.0, randf_range(0.88, 0.96))
		world.play_sound("warden_slam", global_position, -8.0, randf_range(0.94, 1.06))
		world.spawn_shockwave(global_position + Vector2(facing * 42.0, 32.0),
			Color(0.88, 0.48, 0.24), 10.0, 150.0, 0.38, 3.0)
		world.spawn_overhead_impact(global_position + Vector2(facing * 39.0, 42.0), facing)
	state = "strike"
	strike_elapsed = 0.0
	strike_hit_checked = false
	attack_commit_time = 0.24
	attack_movement_direction = float(facing)
	if boss_phase == 3:
		state_time = 0.10
	elif health <= 130:
		state_time = 0.14
	else:
		state_time = 0.24


func get_attack_hitbox() -> Rect2:
	var hitbox_size: Vector2
	var hitbox_offset: Vector2
	match attack_pattern:
		"sweep":
			hitbox_size = Vector2(72.0, 28.0)
			hitbox_offset = Vector2(47.0, 18.0)
		"thrust":
			hitbox_size = Vector2(60.0, 24.0)
			hitbox_offset = Vector2(55.0, -2.0)
		_:
			hitbox_size = Vector2(50.0, 50.0)
			hitbox_offset = Vector2(39.0, 12.0)
	var center := global_position + Vector2(hitbox_offset.x * facing, hitbox_offset.y)
	return Rect2(center - hitbox_size * 0.5, hitbox_size)


func _check_attack_hit() -> void:
	if player == null or player.dead:
		return
	if world.capsule_intersects_rect(
		player.global_position,
		player.COLLISION_RADIUS,
		player.COLLISION_HEIGHT,
		get_attack_hitbox()
	):
		var damage := 44
		if attack_pattern == "sweep":
			damage = 36
		elif attack_pattern == "thrust":
			damage = 40
		player.take_damage(damage, global_position.x, self)


func _begin_windup() -> void:
	attack_pattern = _next_attack_pattern()
	state = "windup"
	attack_commit_time = 0.0
	if boss_phase == 3:
		windup_duration = 0.30 if attack_pattern == "thrust" else 0.42
	elif health <= 130:
		windup_duration = 0.46 if attack_pattern == "thrust" else 0.58
	else:
		windup_duration = 0.82
	state_time = windup_duration
	match attack_pattern:
		"sweep":
			warning.emit("The Warden coils for a low, sweeping blow.")
			world.play_sound("warden_sweep", global_position, -13.0, 0.58)
		"thrust":
			warning.emit("The Warden sights a long, punishing thrust.")
			world.play_sound("warden_thrust", global_position, -13.0, 1.05)
		_:
			warning.emit("The Warden raises the bellblade for an overhead crush.")
			world.play_sound("warden_windup", global_position, -10.0, 0.76)


func _next_attack_pattern() -> String:
	var selected_pattern: String = ATTACK_PATTERNS[next_attack_index]
	next_attack_index = (next_attack_index + 1) % ATTACK_PATTERNS.size()
	if boss_phase >= 2:
		if selected_pattern == "sweep" and randf() < 0.35:
			selected_pattern = "thrust"
		elif selected_pattern == "thrust" and randf() < 0.25:
			selected_pattern = "overhead"
	return selected_pattern


func break_posture(extra_damage: int) -> void:
	if dead or state == "stagger":
		return
	posture = 0.0
	posture_reset_timer = 2.0
	stagger_timer = 1.05
	if boss_phase == 3:
		stagger_timer = 0.72
	state = "stagger"
	state_time = stagger_timer
	velocity = Vector2.ZERO
	impact_pose_timer = 0.7
	world.show_message("The Warden staggers.", 1.0)
	world.spawn_impact(global_position + Vector2(0.0, -42.0), Color(0.9, 0.47, 0.22), 24)
	world.shake_camera(10.0)
	if extra_damage > 0:
		health = maxi(0, health - extra_damage)
		health_changed.emit(health, MAX_HEALTH)
		if health == 0:
			dead = true
			active = false
			collision_shape.set_deferred("disabled", true)
			died.emit()


func _draw() -> void:
	if active and not dead:
		var aura_alpha := 0.08
		if boss_phase == 2:
			aura_alpha = 0.16
		elif boss_phase == 3:
			aura_alpha = 0.24
		draw_circle(Vector2.ZERO, 82.0, Color(0.62, 0.14, 0.10, aura_alpha))
		draw_arc(Vector2.ZERO, 58.0, 0.0, TAU, 24, Color(0.82, 0.33, 0.18, aura_alpha), 2.0)
		if boss_phase == 3:
			draw_arc(Vector2.ZERO, 96.0 + sin(Time.get_ticks_msec() * 0.012) * 4.0,
				0.0, TAU, 32, Color(0.95, 0.24, 0.12, 0.22), 3.0)
	if state == "windup":
		var hitbox := get_attack_hitbox()
		var danger_x := hitbox.position.x - global_position.x
		var warning_progress := 1.0 - clampf(state_time / windup_duration, 0.0, 1.0)
		var warning_alpha := 0.16 + warning_progress * 0.34
		var warning_color := Color(0.72, 0.14, 0.12, warning_alpha)
		if attack_pattern == "sweep":
			warning_color = Color(0.95, 0.46, 0.14, warning_alpha)
		elif attack_pattern == "thrust":
			warning_color = Color(0.24, 0.62, 0.78, warning_alpha)
		draw_rect(Rect2(danger_x, 40.0, hitbox.size.x, 6.0), warning_color)
		draw_line(
			Vector2(danger_x, 46.0),
			Vector2(danger_x + hitbox.size.x, 46.0),
			Color(warning_color.r, warning_color.g, warning_color.b, warning_alpha + 0.25),
			2.0
		)
		var pulse_alpha := 0.35 + warning_progress * 0.55
		if attack_pattern == "overhead":
			var arc_start := 0.08 * PI if facing > 0 else 1.08 * PI
			var arc_end := 0.92 * PI if facing > 0 else 1.92 * PI
			draw_arc(Vector2(26.0 * facing, -18.0), 52.0,
				arc_start, arc_end,
				20, Color(0.95, 0.28, 0.16, pulse_alpha), 3.0)
		elif attack_pattern == "sweep":
			draw_line(Vector2(-6.0 * facing, 34.0),
				Vector2(82.0 * facing, 34.0),
				Color(1.0, 0.42, 0.12, pulse_alpha), 4.0)
		elif attack_pattern == "thrust":
			draw_line(Vector2(20.0 * facing, -8.0),
				Vector2(112.0 * facing, -8.0),
				Color(0.38, 0.78, 0.92, pulse_alpha), 4.0)
