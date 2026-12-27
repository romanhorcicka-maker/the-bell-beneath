extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fourth_scene: PackedScene = load("res://scenes/fourth_level.tscn")
	assert(fourth_scene != null, "The Ashen Citadel entrance should load.")
	var entrance = fourth_scene.instantiate()
	root.add_child(entrance)
	current_scene = entrance
	await process_frame

	assert(entrance.total_enemy_count == 5, "Trial four should begin with five undead.")
	assert(entrance.enemies.size() == 4, "Trial four should use a manageable first wave.")
	for enemy in entrance.enemies:
		enemy.active = false
		enemy.take_damage(enemy.max_health)
	assert(not entrance.victory, "The last wave should not be skipped.")
	await create_timer(1.4).timeout
	assert(entrance.enemies.size() == 1, "The final enemy should arrive in the next wave.")
	entrance.enemies[0].take_damage(entrance.enemies[0].max_health)
	assert(entrance.victory, "The last enemy should unlock the exit.")
	assert(not entrance.player.victorious, "Clearing a trial must not freeze player movement.")
	entrance.player.global_position = Vector2(1190.0, 570.0)
	entrance.try_interact(entrance.player)
	await process_frame
	await process_frame
	assert(current_scene.scene_file_path == "res://scenes/ashen_trial_05.tscn",
		"Trial four's gate should lead to trial five.")

	for trial_number in range(5, 15):
		var scene_path := "res://scenes/ashen_trial_%02d.tscn" % trial_number
		var packed_scene: PackedScene = load(scene_path)
		assert(packed_scene != null, "Every follow-up trial scene should load: " + scene_path)
		var trial = packed_scene.instantiate()
		root.add_child(trial)
		await process_frame

		assert(trial.level_number == trial_number, "Each scene should select its own trial number.")
		assert(trial.skeleton_count == trial_number - 1,
			"Each trial should add one skeleton over the previous trial.")
		assert(trial.zombie_count == trial_number - 2,
			"Each trial should add one zombie over the previous trial.")
		assert(trial.total_enemy_count == (trial_number * 2) - 3,
			"The roster size should grow by two enemies per trial.")
		assert(trial.enemies.size() == mini(4, trial.total_enemy_count),
			"Undead should spawn in waves of at most four.")
		assert(trial.level_system.enemy_health_fills.size() == trial.enemies.size(),
			"Every active enemy should have an individual health bar.")
		assert(trial.enemies[0].max_health == 150 + (trial_number - 4) * 11,
			"Enemy health should scale up with the campaign.")
		assert(trial.enemies[1].attack_damage == 31 + (trial_number - 4) * 2,
			"Zombie attacks should become more dangerous as the campaign advances.")
		if trial_number == 14:
			assert(trial._next_level_path().is_empty(),
				"The final trial should end cleanly without a missing-scene transition.")
		else:
			assert(trial._next_level_path() == "res://scenes/ashen_trial_%02d.tscn" % (trial_number + 1),
				"Every trial should lead to the next one.")

		trial.queue_free()
		await process_frame

	print("Ashen Citadel progression smoke test passed.")
	quit()
