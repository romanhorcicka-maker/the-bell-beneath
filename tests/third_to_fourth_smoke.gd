extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed_scene: PackedScene = load("res://scenes/third_level.tscn")
	assert(packed_scene != null, "The third-level scene should load.")
	var level = packed_scene.instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame

	assert(not level.victory, "The exit gate should stay closed while the Warden lives.")
	level.player.global_position = Vector2(1190.0, 570.0)
	level.try_interact(level.player)
	assert(current_scene == level, "The player should not pass the gate before defeating the Warden.")

	level.warden.health = 100
	level.warden.global_position = Vector2(700.0, 563.0)
	level.player.take_damage(level.player.MAX_HEALTH, 0.0)
	assert(not level.victory and level.warden.health == level.warden.MAX_HEALTH
		and level.warden.global_position == Vector2(900.0, 563.0),
		"Death during the fight should restore the Choir Warden and keep the exit closed.")
	level.player.global_position = Vector2(1190.0, 570.0)
	level.warden.take_damage(level.warden.MAX_HEALTH)
	assert(level.victory, "Defeating the Choir Warden should open the gate.")
	level.player.invulnerability_timer = 0.0
	level.player.take_damage(level.player.MAX_HEALTH, 0.0)
	assert(level.victory and level.warden.dead,
		"Death after victory should leave the Choir Warden defeated and the exit open.")
	level.player.global_position = Vector2(1190.0, 570.0)
	level.try_interact(level.player)
	await process_frame
	await process_frame
	assert(current_scene.scene_file_path == "res://scenes/fourth_level.tscn",
		"Using the opened gate should load the Ashen Citadel.")
	print("Third-to-fourth level transition smoke test passed.")
	quit()
