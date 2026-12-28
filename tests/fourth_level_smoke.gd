extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed_scene: PackedScene = load("res://scenes/fourth_level.tscn")
	assert(packed_scene != null, "The fourth-level scene should load.")
	var level = packed_scene.instantiate()
	root.add_child(level)
	await process_frame

	assert(level.player != null, "The player should spawn in the fourth level.")
	assert(level.total_enemy_count == 5, "The fourth-level roster should contain five undead.")
	assert(level.enemies.size() == 4, "The first wave should be capped at four active enemies.")
	assert(level.level_system.enemy_health_fills.size() == 4,
		"Each active undead enemy should have a separate HUD health bar.")
	assert(level.level_system.sound_effects.has("skeleton_attack"),
		"Skeleton attack audio should be available.")
	assert(level.level_system.sound_effects.has("zombie_attack"),
		"Zombie attack audio should be available.")
	assert(level.level_system.sound_effects["skeleton_attack"] != null,
		"The skeleton attack WAV should be imported.")
	assert(level.level_system.sound_effects["zombie_attack"] != null,
		"The zombie attack WAV should be imported.")
	assert(level.level_system.sound_effects.size() == 21,
		"All original skeleton and zombie combat cues should be loaded.")

	assert(level.skeleton_count == 3, "The encounter should include three skeletons.")
	assert(level.zombie_count == 2, "The encounter should include two zombies.")
	assert(level.enemies[0].max_health == 150, "Skeletons should be tougher than in the old prototype.")
	assert(level.enemies[1].max_health == 210, "Zombies should be the heavier, more durable enemy.")

	var skeleton = level.enemies[0]
	for enemy in level.enemies:
		enemy.active = false
	level.player.global_position = Vector2(400.0, 570.0)
	skeleton.global_position = Vector2(470.0, 570.0)
	skeleton.active = true
	skeleton.state = "approach"
	await create_timer(1.4).timeout
	assert(level.player.health < level.player.MAX_HEALTH,
		"A nearby skeleton should wind up and damage the player with its attack.")
	skeleton.active = false
	level.player.health = level.player.MAX_HEALTH

	level.player.invulnerability_timer = 0.0
	level.player.guarding = true
	level.player.guard_window_timer = 0.1
	level.player.facing = 1
	skeleton.facing = -1
	skeleton.global_position = level.player.global_position + Vector2(52.0, 0.0)
	skeleton._check_attack_hit()
	assert(level.player.health == level.player.MAX_HEALTH,
		"A perfect guard against an undead enemy should still negate damage.")
	level.player.guarding = false
	level.player.invulnerability_timer = 0.0

	assert(skeleton.max_health == 150, "Skeleton health should be configured independently.")
	skeleton.take_damage(30)
	level.level_system.update_hud(level.player, level.enemies)
	assert(skeleton.health == 120, "A skeleton should take damage.")
	assert(is_equal_approx(level.level_system.enemy_health_fills[0].size.x, 312.0),
		"The skeleton's own health bar should reflect its remaining health.")
	assert(level.level_system.enemy_health_fills[1].size.x == 390.0,
		"Damaging one enemy should not change another enemy's health bar.")

	skeleton.take_damage(1000)
	assert(skeleton.dead, "An enemy should enter its death state at zero health.")
	assert(not level.victory, "The encounter should continue while enemies remain.")

	level.player.take_damage(level.player.MAX_HEALTH, skeleton.global_position.x)
	assert(level.player.health == level.player.MAX_HEALTH, "The player should respawn at full health.")
	assert(level.enemies.size() == 4, "Respawning should restart the current trial's opening wave.")
	for enemy in level.enemies:
		assert(not enemy.dead and enemy.health == enemy.max_health,
			"Respawning should restore every active enemy to full health.")

	for enemy in level.enemies:
		enemy.take_damage(enemy.max_health)
	assert(not level.victory, "Clearing one wave should not complete the entire trial.")
	await create_timer(1.4).timeout
	assert(level.enemies.size() == 1, "The next wave should spawn after a short breathing space.")
	level.enemies[0].take_damage(level.enemies[0].max_health)
	assert(level.victory, "Defeating the last enemy should unlock the exit instead of freezing the game.")
	assert(not level.player.victorious, "The player should remain mobile after clearing the trial.")
	level.queue_free()
	await process_frame
	print("Fourth-level smoke test passed.")
	quit()
