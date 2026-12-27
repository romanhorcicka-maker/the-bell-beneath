extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var controls = root.get_node("MobileControls")
	controls._enable_controls()
	if not _verify(controls.button_radius >= 40.0, "Mobile buttons should be large enough to tap."):
		return
	if not _verify(controls.button_centers["left"].y == controls.button_centers["right"].y
		and controls.button_centers["jump"].x == controls.button_centers["dodge"].x,
		"The left-side mobile controls should form a directional pad."):
		return
	if not _verify(controls.button_centers["style"].x == controls.button_centers["attack"].x
		and controls.button_centers["guard"].y == controls.button_centers["interact"].y,
		"The right-side mobile actions should form a face-button diamond."):
		return
	var dpad_center: Vector2 = (controls.button_centers["left"] + controls.button_centers["right"]) * 0.5
	var face_center: Vector2 = (controls.button_centers["guard"] + controls.button_centers["interact"]) * 0.5
	if not _verify(controls._button_at(dpad_center).is_empty()
		and controls._button_at(face_center).is_empty(),
		"The centers of both controller clusters should not trigger an action."):
		return
	var forgiving_touch_point: Vector2 = controls.button_centers["left"] \
		+ Vector2(-controls.button_radius * 0.95, 0.0)
	if not _verify(controls._button_at(forgiving_touch_point) == "left",
		"Mobile button touch targets should extend beyond their visible circles."):
		return
	var packed_scene: PackedScene = load("res://scenes/first_bell.tscn")
	var game = packed_scene.instantiate()
	root.add_child(game)
	await process_frame
	var mobile_attack_hitbox: Rect2 = game.player.get_attack_hitbox(1)
	if not _verify(mobile_attack_hitbox.size.x > game.player.ATTACK_HITBOX_SIZE.x,
		"Mobile melee attacks should have a more forgiving hitbox."):
		return
	_touch(controls, 6, "jump", true)
	if not _verify(not game.cinematic_active, "Jump should skip the opening cinematic on touchscreens."):
		return
	_touch(controls, 6, "jump", false)
	game.player.visible = true
	await physics_frame

	var start_x: float = game.player.global_position.x
	_touch(controls, 0, "left", true)
	await physics_frame
	if not _verify(game.player.global_position.x < start_x, "Holding the left arrow should move left."):
		return
	_touch(controls, 1, "attack", true)
	if not _verify(game.player.attack_timer > 0.0, "The attack button should start a strike."):
		return
	if not _verify(controls.is_button_pressed("left"), "Movement should remain held during an attack touch."):
		return
	_touch(controls, 1, "attack", false)
	_touch(controls, 0, "left", false)
	game.player.attack_timer = 0.0

	_touch(controls, 2, "guard", true)
	if not _verify(game.player.guarding, "Holding guard should raise the player's guard."):
		return
	_touch(controls, 2, "guard", false)
	if not _verify(not game.player.guarding, "Releasing guard should lower it."):
		return

	_touch(controls, 7, "dodge", true)
	if not _verify(game.player.dodge_timer > 0.0, "The down arrow should dodge."):
		return
	_touch(controls, 7, "dodge", false)
	game.player.dodge_timer = 0.0

	_touch(controls, 3, "jump", true)
	if not _verify(game.player.velocity.y < 0.0, "The up arrow should jump."):
		return
	_touch(controls, 3, "jump", false)
	game.player.velocity = Vector2.ZERO
	game.player.global_position = Vector2(580.0, 570.0)
	_touch(controls, 4, "interact", true)
	if not _verify(game.checkpoint_activated, "The use button should interact with the bell."):
		return
	_touch(controls, 4, "interact", false)

	_touch(controls, 5, "style", true)
	if not _verify(game.player.combat_style_name == "DUELIST", "Style should cycle to Duelist first."):
		return
	_touch(controls, 5, "style", false)
	_touch(controls, 5, "style", true)
	if not _verify(game.player.combat_style_name == "BULWARK", "Style should cycle to Bulwark next."):
		return
	_touch(controls, 5, "style", false)

	controls._release_all()
	game.ambience_player.stop()
	for sound_player in game.sound_players:
		sound_player.stop()
	game.queue_free()
	await process_frame
	print("Mobile controls smoke test passed: touch movement and core actions.")
	quit(0)


func _touch(controls, index: int, button_name: String, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = controls.button_centers[button_name]
	event.pressed = pressed
	controls._input(event)


func _verify(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
