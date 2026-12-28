extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal stamina_changed(current: float, maximum: float)
signal died
signal combat_style_changed(style_name: String)

enum CombatStyle { VANGUARD, DUELIST, BULWARK }

const MAX_HEALTH := 100
const MAX_STAMINA := 100.0
const MOVE_SPEED := 245.0
const ACCELERATION := 1500.0
const GRAVITY := 1550.0
const JUMP_SPEED := -590.0
const COLLISION_RADIUS := 13.0
const COLLISION_HEIGHT := 76.0
const ATTACK_HITBOX_SIZE := Vector2(40.0, 34.0)
const ATTACK_HITBOX_OFFSET := Vector2(32.0, -9.0)
const MOBILE_ATTACK_HITBOX_BONUS := Vector2(12.0, 6.0)
const MOBILE_ATTACK_REACH_BONUS := 5.0
const ATTACK_DURATION := 0.52
const ATTACK_IMPACT_TIME := 0.26
const STAMINA_DEPLETION_RECOVERY := 50.0

var health := MAX_HEALTH
var stamina := MAX_STAMINA
var stamina_depleted := false
var facing := 1
var guarding := false
var dead := false
var victorious := false
var world

var combat_style := CombatStyle.VANGUARD
var combat_style_name := "VANGUARD"
var attack_damage := 34
var attack_stamina_cost := 20.0
var attack_duration := ATTACK_DURATION
var attack_impact_time := ATTACK_IMPACT_TIME
var attack_animation_fps := 16.0
var dodge_stamina_cost := 27.0
var dodge_speed := 570.0
var dodge_invulnerability := 0.25
var guard_stamina_cost := 16.0
var guarded_damage_ratio := 0.25
var move_speed := MOVE_SPEED
var stamina_regen := 27.0
var attack_hitbox_size := ATTACK_HITBOX_SIZE
var attack_hitbox_offset := ATTACK_HITBOX_OFFSET
var riposte_damage_bonus := 0
var combo_step := 0
var combo_timer := 0.0
var combo_chain := 0
var combo_chain_window := 0.0
var queued_attack := false
var air_attack := false
var bulwark_guard_reduction := 0
var vanguard_guard_stamina_refund := 0.0

var attack_timer := 0.0
var dodge_timer := 0.0
var invulnerability_timer := 0.0
var hurt_timer := 0.0
var footstep_timer := 0.0
var attack_connected := false
var guard_window_timer := 0.0
var parry_hitbox_active := false
var dodge_duration := 0.24
var perfect_guard_window := 0.16
var sprite: Sprite2D
var sprite_clip := ""
var sprite_frame_time := 0.0
var sprite_frame_index := 0


func _ready() -> void:
	MobileControls.button_pressed.connect(_on_mobile_button_pressed)
	MobileControls.button_released.connect(_on_mobile_button_released)
	var collision := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = COLLISION_RADIUS
	capsule.height = COLLISION_HEIGHT
	collision.shape = capsule
	add_child(collision)
	sprite = Sprite2D.new()
	sprite.name = "PixelArt"
	sprite.texture = load("res://art/wanderer_sheet.png")
	sprite.hframes = 6
	sprite.vframes = 6
	sprite.scale = Vector2(1.5, 1.5)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if dead or victorious or (world != null and "cinematic_active" in world and world.cinematic_active):
		return

	var attack_was_active := attack_timer > 0.0
	attack_timer = maxf(0.0, attack_timer - delta)
	if attack_was_active and attack_timer <= 0.0 and queued_attack:
		queued_attack = false
		_execute_attack()
	dodge_timer = maxf(0.0, dodge_timer - delta)
	invulnerability_timer = maxf(0.0, invulnerability_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	guard_window_timer = maxf(0.0, guard_window_timer - delta)
	combo_timer = maxf(0.0, combo_timer - delta)
	if combo_timer <= 0.0:
		combo_step = 0
	combo_chain_window = maxf(0.0, combo_chain_window - delta)
	if combo_chain_window <= 0.0:
		combo_chain = 0

	var direction := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) \
			or MobileControls.is_button_pressed("left"):
		direction -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) \
			or MobileControls.is_button_pressed("right"):
		direction += 1.0
	if direction != 0.0 and attack_timer <= 0.0 and dodge_timer <= 0.0:
		facing = int(signf(direction))
	sprite.flip_h = facing < 0

	if dodge_timer > 0.0:
		velocity.x = float(facing) * dodge_speed
	elif attack_timer > 0.0:
		velocity.x = move_toward(velocity.x, direction * (30.0 if combat_style == CombatStyle.BULWARK else 65.0), ACCELERATION * delta)
	elif guarding:
		velocity.x = move_toward(velocity.x, direction * 90.0, ACCELERATION * delta)
	else:
		velocity.x = move_toward(velocity.x, direction * move_speed, ACCELERATION * delta)

	if not is_on_floor():
		velocity.y += GRAVITY * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	move_and_slide()

	if is_on_floor() and absf(velocity.x) > 35.0 and dodge_timer <= 0.0:
		footstep_timer -= delta
		if footstep_timer <= 0.0:
			world.play_sound("stone_step", global_position, -13.0, randf_range(0.9, 1.08))
			footstep_timer = 0.38
	else:
		footstep_timer = minf(footstep_timer, 0.12)

	if attack_timer > 0.0 and attack_timer <= attack_impact_time and not attack_connected:
		attack_connected = true
		var damage := attack_damage
		if combat_style == CombatStyle.DUELIST:
			damage += combo_step * 5
		elif combat_style == CombatStyle.BULWARK and combo_chain >= 1:
			damage += 8
		elif combat_style == CombatStyle.VANGUARD and combo_chain == 0:
			stamina = minf(MAX_STAMINA, stamina + 6.0)
			stamina_changed.emit(stamina, MAX_STAMINA)
		world.player_attack(self, facing, damage)

	if dodge_timer <= 0.0 and attack_timer <= 0.0 and not guarding:
		_update_stamina(delta)

	if global_position.y > 760.0:
		take_damage(MAX_HEALTH, global_position.x)

	_update_sprite_animation(delta)
	queue_redraw()


func _process(delta: float) -> void:
	if dead or victorious:
		_update_sprite_animation(delta)


func _update_sprite_animation(delta: float) -> void:
	var clip := "idle"
	var first_frame := 0
	var frame_count := 6
	var frames_per_second := 2.5
	if victorious:
		clip = "victory"
		first_frame = 30
		frame_count = 6
		frames_per_second = 6.0
	elif dead:
		clip = "death"
		first_frame = 26
		frame_count = 4
		frames_per_second = 3.0
	elif hurt_timer > 0.0:
		clip = "hurt"
		first_frame = 24
		frame_count = 2
		frames_per_second = 12.0
	elif attack_timer > 0.0:
		clip = "attack"
		first_frame = 12
		frame_count = 6
		frames_per_second = attack_animation_fps
	elif dodge_timer > 0.0:
		clip = "dodge"
		first_frame = 20
		frame_count = 2
		frames_per_second = 12.0
	elif guarding:
		clip = "guard"
		first_frame = 22
		frame_count = 2
		frames_per_second = 3.0
	elif not is_on_floor():
		if velocity.y < 0.0:
			clip = "jump"
			first_frame = 18
		else:
			clip = "fall"
			first_frame = 19
		frame_count = 1
	elif absf(velocity.x) > 20.0:
		clip = "walk"
		first_frame = 6
		frames_per_second = 8.0

	if clip != sprite_clip:
		sprite_clip = clip
		sprite_frame_time = 0.0
		sprite_frame_index = 0
	else:
		sprite_frame_time += delta
		if sprite_frame_time >= 1.0 / frames_per_second:
			sprite_frame_time = 0.0
			if clip == "death" or clip == "attack" or clip == "victory":
				sprite_frame_index = mini(sprite_frame_index + 1, frame_count - 1)
			else:
				sprite_frame_index = (sprite_frame_index + 1) % frame_count
	sprite.frame = first_frame + sprite_frame_index
	sprite.scale = Vector2(1.5, 1.2) if clip == "dodge" else Vector2(1.5, 1.5)
	sprite.position.y = 9.0 if clip == "dodge" else 0.0
	sprite.modulate = Color(0.78, 0.91, 0.9) if clip == "guard" else Color.WHITE
	queue_redraw()


func _draw() -> void:
	if attack_timer > 0.0:
		var progress := 1.0 - clampf(attack_timer / attack_duration, 0.0, 1.0)
		if progress > 0.32 and progress < 0.82:
			var arc_center := Vector2(28.0 * facing, -12.0)
			var alpha := 0.7 * sin(progress * PI)
			draw_arc(arc_center, 46.0, 0.12 * PI if facing > 0 else 0.88 * PI,
				0.88 * PI if facing > 0 else 1.12 * PI,
				12, Color(0.88, 0.82, 0.58, alpha), 3.0)
	if guarding and guard_window_timer > 0.0:
		draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 24,
			Color(0.95, 0.78, 0.42, 0.85), 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if world != null and "cinematic_active" in world and world.cinematic_active:
		return
	if key_event.physical_keycode == KEY_Q:
		if not key_event.pressed:
			guarding = false
		elif not key_event.echo:
			_start_guard()
	if not key_event.pressed or key_event.echo or dead:
		return

	match key_event.physical_keycode:
		KEY_SPACE, KEY_W, KEY_UP:
			if is_on_floor():
				velocity.y = JUMP_SPEED
		KEY_SHIFT:
			_start_dodge()
		KEY_J:
			_start_attack()
		KEY_1:
			select_combat_style(CombatStyle.VANGUARD)
		KEY_2:
			select_combat_style(CombatStyle.DUELIST)
		KEY_3:
			select_combat_style(CombatStyle.BULWARK)
		KEY_E:
			if world != null and world.has_method("try_interact"):
				world.try_interact(self)


func _on_mobile_button_pressed(button_name: String, keycode: int) -> void:
	if dead or (world != null and "cinematic_active" in world and world.cinematic_active):
		return
	match button_name:
		"jump":
			if is_on_floor():
				velocity.y = JUMP_SPEED
		"dodge":
			_start_dodge()
		"attack":
			_start_attack()
		"guard":
			_start_guard()
		"style":
			match keycode:
				KEY_1:
					select_combat_style(CombatStyle.VANGUARD)
				KEY_2:
					select_combat_style(CombatStyle.DUELIST)
				KEY_3:
					select_combat_style(CombatStyle.BULWARK)
		"interact":
			if world != null and world.has_method("try_interact"):
				world.try_interact(self)


func _on_mobile_button_released(button_name: String, _keycode: int) -> void:
	if button_name == "guard":
		guarding = false


func _start_guard() -> void:
	if not dead and not stamina_depleted and attack_timer <= 0.0 \
			and dodge_timer <= 0.0 and hurt_timer <= 0.0:
		guarding = true
		guard_window_timer = perfect_guard_window


func _consume_stamina(cost: float) -> bool:
	if stamina_depleted:
		return false
	stamina -= cost
	stamina_changed.emit(stamina, MAX_STAMINA)
	if stamina <= 0.0:
		stamina_depleted = true
		guarding = false
		world.show_message("Stamina depleted - recover to 50.", 1.2)
	return true


func _update_stamina(delta: float) -> void:
	var previous_stamina := stamina
	if stamina_depleted:
		stamina = minf(MAX_STAMINA, stamina + stamina_regen * delta)
		if stamina >= STAMINA_DEPLETION_RECOVERY:
			stamina_depleted = false
	else:
		stamina = minf(MAX_STAMINA, stamina + stamina_regen * delta)
	if not is_equal_approx(previous_stamina, stamina):
		stamina_changed.emit(stamina, MAX_STAMINA)


func _start_dodge() -> void:
	if dead or stamina_depleted or dodge_timer > 0.0:
		return
	if not _consume_stamina(dodge_stamina_cost):
		return
	dodge_timer = dodge_duration
	invulnerability_timer = dodge_invulnerability
	attack_timer = 0.0
	guarding = false
	world.play_sound("dodge_whoosh", global_position, -7.0, randf_range(0.94, 1.06))


func _start_attack() -> void:
	if dead or stamina_depleted or guarding or hurt_timer > 0.0 or attack_timer > 0.0 or dodge_timer > 0.0:
		if attack_timer > 0.0 and not guarding:
			queued_attack = true
		return
	_execute_attack()


func _execute_attack() -> void:
	if not _consume_stamina(attack_stamina_cost):
		return
	attack_timer = attack_duration
	attack_connected = false
	air_attack = not is_on_floor()
	combo_chain = mini(combo_chain + 1, 2 if combat_style == CombatStyle.DUELIST else 1)
	combo_chain_window = 0.62
	combo_step = combo_chain
	combo_timer = 0.58
	world.play_sound("blade_swing", global_position, -6.0, randf_range(0.94, 1.06))


func select_combat_style(style: CombatStyle) -> bool:
	if dead or guarding or hurt_timer > 0.0 or attack_timer > 0.0 or dodge_timer > 0.0:
		return false
	if style < CombatStyle.VANGUARD or style > CombatStyle.BULWARK:
		push_error("Unknown combat style: " + str(style))
		return false
	if style == combat_style:
		return true

	combat_style = style
	match style:
		CombatStyle.VANGUARD:
			combat_style_name = "VANGUARD"
			attack_damage = 34
			attack_stamina_cost = 20.0
			attack_duration = ATTACK_DURATION
			attack_impact_time = ATTACK_IMPACT_TIME
			attack_animation_fps = 16.0
			dodge_stamina_cost = 27.0
			dodge_speed = 570.0
			dodge_invulnerability = 0.25
			guard_stamina_cost = 16.0
			guarded_damage_ratio = 0.25
			dodge_duration = 0.24
			perfect_guard_window = 0.18
			move_speed = MOVE_SPEED
			stamina_regen = 27.0
			attack_hitbox_size = ATTACK_HITBOX_SIZE
			attack_hitbox_offset = ATTACK_HITBOX_OFFSET
			riposte_damage_bonus = 0
			bulwark_guard_reduction = 0
			vanguard_guard_stamina_refund = 8.0
		CombatStyle.DUELIST:
			combat_style_name = "DUELIST"
			attack_damage = 26
			attack_stamina_cost = 16.0
			attack_duration = 0.38
			attack_impact_time = 0.17
			attack_animation_fps = 20.0
			dodge_stamina_cost = 20.0
			dodge_speed = 650.0
			dodge_invulnerability = 0.3
			guard_stamina_cost = 22.0
			guarded_damage_ratio = 0.45
			dodge_duration = 0.22
			perfect_guard_window = 0.12
			move_speed = 280.0
			stamina_regen = 34.0
			attack_hitbox_size = Vector2(34.0, 32.0)
			attack_hitbox_offset = Vector2(26.0, -9.0)
			riposte_damage_bonus = 12
			bulwark_guard_reduction = 0
			vanguard_guard_stamina_refund = 0.0
		CombatStyle.BULWARK:
			combat_style_name = "BULWARK"
			attack_damage = 50
			attack_stamina_cost = 32.0
			attack_duration = 0.72
			attack_impact_time = 0.42
			attack_animation_fps = 10.0
			dodge_stamina_cost = 32.0
			dodge_speed = 480.0
			dodge_invulnerability = 0.2
			guard_stamina_cost = 12.0
			guarded_damage_ratio = 0.15
			dodge_duration = 0.28
			perfect_guard_window = 0.20
			move_speed = 205.0
			stamina_regen = 21.0
			attack_hitbox_size = Vector2(58.0, 38.0)
			attack_hitbox_offset = Vector2(38.0, -9.0)
			riposte_damage_bonus = 18
			bulwark_guard_reduction = 8
			vanguard_guard_stamina_refund = 0.0
	combat_style_changed.emit(combat_style_name)
	return true


func get_attack_hitbox(direction: int) -> Rect2:
	var center := global_position + Vector2(attack_hitbox_offset.x * direction, attack_hitbox_offset.y)
	var hitbox_size := attack_hitbox_size
	if air_attack:
		hitbox_size = Vector2(48.0, 44.0)
		center = global_position + Vector2(attack_hitbox_offset.x * direction, -24.0)
	if MobileControls.controls_enabled:
		center.x += direction * MOBILE_ATTACK_REACH_BONUS
		hitbox_size += MOBILE_ATTACK_HITBOX_BONUS
	return Rect2(center - hitbox_size * 0.5, hitbox_size)


func take_damage(amount: int, attacker_x: float, attacker: Node = null) -> void:
	if dead or invulnerability_timer > 0.0:
		return
	var damage := amount
	var guarded_hit := false
	if guarding and not stamina_depleted and facing == int(signf(attacker_x - global_position.x)):
		guarded_hit = true
		if guard_window_timer > 0.0:
			_consume_stamina(maxi(4.0, roundi(guard_stamina_cost * 0.35)))
			stamina = minf(MAX_STAMINA, stamina + vanguard_guard_stamina_refund)
			world.show_message("Perfect guard", 0.8)
			world.spawn_impact(global_position + Vector2(facing * 30.0, -12.0), Color(1.0, 0.83, 0.48), 18)
			world.spawn_shockwave(global_position + Vector2(facing * 18.0, 0.0),
				Color(1.0, 0.82, 0.46), 16.0, 200.0, 0.45, 3.0)
			world.shake_camera(7.0)
			invulnerability_timer = 0.2
			if attacker != null and attacker.has_method("break_posture"):
				attacker.break_posture(42 + riposte_damage_bonus)
			damage = 0
		else:
			_consume_stamina(guard_stamina_cost)
		stamina_changed.emit(stamina, MAX_STAMINA)
		if damage > 0:
			damage = maxi(1, roundi(float(amount) * guarded_damage_ratio))
			damage = maxi(1, damage - bulwark_guard_reduction)
		if damage > 0 and world != null:
			world.show_message("The blow glances off your guard.", 0.9)
	else:
		attack_timer = 0.0
		attack_connected = false
		guarding = false

	health = maxi(0, health - damage)
	if damage > 0:
		world.spawn_damage_text(global_position, damage, Color(0.88, 0.28, 0.22))
	health_changed.emit(health, MAX_HEALTH)
	invulnerability_timer = 0.55
	hurt_timer = 0.0 if guarded_hit else 0.18
	if health == 0:
		dead = true
		velocity = Vector2.ZERO
		set_physics_process(false)
		world.play_sound("death_fall", global_position, -8.0)
		died.emit()
	elif guarded_hit:
		world.play_sound("guard_clang", global_position, -3.0, randf_range(0.94, 1.06))
	else:
		world.play_sound("player_hurt", global_position, -5.0, randf_range(0.94, 1.06))


func restore() -> void:
	health = MAX_HEALTH
	stamina = MAX_STAMINA
	stamina_depleted = false
	health_changed.emit(health, MAX_HEALTH)
	stamina_changed.emit(stamina, MAX_STAMINA)


func respawn(spawn_position: Vector2) -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	health = MAX_HEALTH
	stamina = MAX_STAMINA
	dead = false
	stamina_depleted = false
	victorious = false
	guarding = false
	attack_timer = 0.0
	dodge_timer = 0.0
	guard_window_timer = 0.0
	combo_step = 0
	combo_timer = 0.0
	combo_chain = 0
	combo_chain_window = 0.0
	queued_attack = false
	attack_connected = false
	air_attack = false
	parry_hitbox_active = false
	invulnerability_timer = 1.0
	hurt_timer = 0.0
	sprite_clip = ""
	set_physics_process(true)
	health_changed.emit(health, MAX_HEALTH)
	stamina_changed.emit(stamina, MAX_STAMINA)
