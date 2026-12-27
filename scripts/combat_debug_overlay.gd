extends Node2D

var world


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if world == null or world.player == null or world.sentinel == null:
		return

	_draw_capsule(
		world.player.global_position,
		world.player.COLLISION_RADIUS,
		world.player.COLLISION_HEIGHT,
		Color(0.25, 0.82, 0.98, 0.95)
	)
	if not world.sentinel.dead:
		_draw_capsule(
			world.sentinel.global_position,
			world.sentinel.COLLISION_RADIUS,
			world.sentinel.COLLISION_HEIGHT,
			Color(0.98, 0.55, 0.25, 0.95)
		)
	if world.player.attack_timer > 0.0:
		draw_rect(world.player.get_attack_hitbox(world.player.facing), Color(0.36, 1.0, 0.48, 0.95), false, 2.0)
	if not world.sentinel.dead and world.sentinel.state == "strike":
		draw_rect(world.sentinel.get_attack_hitbox(), Color(1.0, 0.2, 0.18, 0.95), false, 2.0)


func _draw_capsule(center: Vector2, radius: float, height: float, color: Color) -> void:
	var half_segment := height * 0.5 - radius
	var top_center := center + Vector2(0.0, -half_segment)
	var bottom_center := center + Vector2(0.0, half_segment)
	draw_line(
		top_center + Vector2(-radius, 0.0),
		bottom_center + Vector2(-radius, 0.0),
		color,
		2.0
	)
	draw_line(
		top_center + Vector2(radius, 0.0),
		bottom_center + Vector2(radius, 0.0),
		color,
		2.0
	)
	draw_arc(top_center, radius, PI, TAU, 16, color, 2.0)
	draw_arc(bottom_center, radius, 0.0, PI, 16, color, 2.0)
