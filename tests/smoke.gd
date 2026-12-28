extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed_scene: PackedScene = load("res://scenes/first_bell.tscn")
	assert(packed_scene != null, "The first-bell scene should load.")
	var game = packed_scene.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.player != null, "The player should spawn.")
	assert(game.sentinel != null, "The Bell-Warden should spawn.")
	assert(game.backdrop_texture != null, "The pixel-art nave backdrop should load.")
	assert(game.cinematic_active, "The game should open with an intro cinematic.")
	assert(not game.hud_layer.visible, "The HUD should wait until the cinematic ends.")
	assert(not game.player.visible, "The player should not appear inside the intro artwork.")
	assert(not game.sentinel.visible, "The Warden should not appear inside the intro artwork.")
	game.cinematic_active = false
	game.hud_layer.visible = true
	game.player.visible = true
	game.sentinel.visible = true
	assert(game.player.sprite.texture != null, "The Wanderer sprite sheet should load.")
	assert(game.sentinel.sprite.texture != null, "The Bell-Warden sprite sheet should load.")
	assert(game.player.sprite.hframes == 6, "The Wanderer sheet should expose all six attack frames.")
	assert(game.player.sprite.vframes == 6, "The Wanderer sheet should include the victory animation.")
	assert(game.sentinel.sprite.vframes == 10, "The Warden sheet should expose its varied attack sequences.")
	assert(is_zero_approx(game.rotation), "The room should not tilt its characters or collision geometry.")
	var hero_image: Image = game.player.sprite.texture.get_image()
	var warden_image: Image = game.sentinel.sprite.texture.get_image()
	for row in range(5):
		for column in range(1, 6):
			for y in range(48):
				assert(
					is_zero_approx(hero_image.get_pixel(column * 32, row * 48 + y).a),
					"Wanderer sprite frames should not bleed pixels into the next cell."
				)
	for row in range(10):
		for column in range(1, 4):
			for y in range(64):
				assert(
					is_zero_approx(warden_image.get_pixel(column * 80, row * 64 + y).a),
					"Warden sprite frames should not bleed pixels into the next cell."
				)
	assert(game.ambience_player.stream is AudioStreamWAV, "The nave ambience should load.")
	assert(
		(game.ambience_player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"The nave ambience should loop."
	)
	assert(game.sound_effects.size() == 13, "All base and Warden-mechanic sound effects should load.")
	assert(not game.checkpoint_activated, "The bell should start dormant.")
	var style_key := InputEventKey.new()
	style_key.physical_keycode = KEY_2
	style_key.pressed = true
	game.player._unhandled_input(style_key)
	assert(game.player.combat_style_name == "DUELIST", "The Duelist style should be selectable in play.")
	assert(game.player.attack_damage == 26, "The Duelist should trade damage for speed.")
	assert(game.player.attack_duration < game.player.ATTACK_DURATION, "The Duelist should recover faster.")
	assert(game.player.dodge_stamina_cost < 27.0, "The Duelist should have cheaper dodges.")
	assert(game.player.move_speed > game.player.MOVE_SPEED, "The Duelist should move faster.")
	assert(game.player.attack_hitbox_size.x < game.player.ATTACK_HITBOX_SIZE.x, "The Duelist should have a tighter, faster blade.")
	style_key.physical_keycode = KEY_3
	game.player._unhandled_input(style_key)
	assert(game.player.combat_style_name == "BULWARK", "The Bulwark style should be selectable in play.")
	assert(game.player.attack_damage > 34, "The Bulwark should hit harder.")
	assert(game.player.attack_duration > game.player.ATTACK_DURATION, "The Bulwark should commit to slower strikes.")
	assert(game.player.guarded_damage_ratio < 0.25, "The Bulwark should be better at absorbing guarded hits.")
	assert(game.player.attack_hitbox_size.x > game.player.ATTACK_HITBOX_SIZE.x, "The Bulwark should have a wider and heavier blade.")
	assert(game.player.riposte_damage_bonus > 12, "The Bulwark should gain more from a perfect guard.")
	assert(game.player.bulwark_guard_reduction == 8, "Bulwark should reduce even successful normal guard damage.")
	style_key.physical_keycode = KEY_1
	game.player._unhandled_input(style_key)
	assert(game.player.combat_style_name == "VANGUARD", "The balanced style should remain available.")
	assert(game.player.vanguard_guard_stamina_refund == 8.0, "Vanguard perfect guards should refund stamina.")
	assert(game.style_label.text.begins_with("VANGUARD"), "The HUD should reflect the selected style.")
	game.player.stamina = 5.0
	assert(game.player._consume_stamina(20.0), "Spending stamina can briefly overdraw the bar.")
	assert(game.player.stamina == -15.0, "An overdraw should leave stamina negative.")
	assert(game.player.stamina_depleted, "Negative stamina should start depletion recovery.")
	game.player._start_attack()
	assert(game.player.attack_timer == 0.0, "A depleted player should not start another attack.")
	game.player._update_stamina(1.0)
	assert(game.player.stamina_depleted, "Stamina should remain locked below half recovery.")
	game.player._update_stamina(2.0)
	assert(not game.player.stamina_depleted, "Stamina should unlock at or above half.")
	game.player._start_attack()
	assert(game.player.attack_timer > 0.0, "The player should attack again after full depletion recovery.")
	game.player.attack_timer = 0.0
	assert(not game.combat_debug_overlay.visible, "Combat hitbox guides should be hidden by default.")
	var debug_key := InputEventKey.new()
	debug_key.physical_keycode = KEY_F3
	debug_key.pressed = true
	game._unhandled_input(debug_key)
	assert(game.combat_debug_overlay.visible, "F3 should reveal combat hitbox guides.")
	game._unhandled_input(debug_key)
	assert(not game.combat_debug_overlay.visible, "F3 should hide combat hitbox guides again.")

	game.player.global_position = Vector2(990.0, 570.0)
	assert(
		not game.capsule_intersects_rect(
			game.sentinel.global_position,
			game.sentinel.COLLISION_RADIUS,
			game.sentinel.COLLISION_HEIGHT,
			game.player.get_attack_hitbox(1)
		),
		"A strike should not hit the Warden from outside sword reach."
	)
	assert(
		not game.capsule_intersects_rect(
			game.sentinel.global_position,
			game.sentinel.COLLISION_RADIUS,
			game.sentinel.COLLISION_HEIGHT,
			game.player.get_attack_hitbox(-1)
		),
		"A strike should not hit an enemy behind the player."
	)
	game.player.global_position = Vector2(1025.0, 570.0)
	assert(
		game.capsule_intersects_rect(
			game.sentinel.global_position,
			game.sentinel.COLLISION_RADIUS,
			game.sentinel.COLLISION_HEIGHT,
			game.player.get_attack_hitbox(1)
		),
		"A strike should connect when the blade reaches the Warden's collision capsule."
	)
	game.sentinel.attack_pattern = "overhead"
	var overhead_hitbox: Rect2 = game.sentinel.get_attack_hitbox()
	game.sentinel.attack_pattern = "sweep"
	var sweep_hitbox: Rect2 = game.sentinel.get_attack_hitbox()
	game.sentinel.attack_pattern = "thrust"
	game.sentinel.facing = 1
	var thrust_hitbox: Rect2 = game.sentinel.get_attack_hitbox()
	assert(sweep_hitbox.size.x > overhead_hitbox.size.x, "The sweeping attack should cover a wider lane.")
	assert(thrust_hitbox.size.y < sweep_hitbox.size.y, "The thrust should have a narrower vertical hitbox.")
	game.sentinel.attack_pattern = "overhead"
	game.sentinel.next_attack_index = 0
	assert(game.sentinel._next_attack_pattern() == "overhead", "The Warden's first attack should be readable.")
	assert(game.sentinel._next_attack_pattern() == "sweep", "The Warden should cycle to its sweeping attack.")
	assert(game.sentinel._next_attack_pattern() == "thrust", "The Warden should also threaten distant players.")
	game.sentinel.next_attack_index = 0
	assert(game.sentinel.MAX_HEALTH == 260, "The Warden should have a heavier health pool.")
	assert(game.sentinel.get_attack_hitbox().size.x >= 50.0, "The Warden's restored overhead reach should remain readable.")
	assert(game.sentinel.boss_phase == 1, "The Warden should begin in its first phase.")
	assert(game.sentinel_phase_label.text == "PHASE I  /  THE WARDEN",
		"The boss HUD should identify the active opening phase.")
	game.sentinel.active = true
	game.sentinel.take_damage(130)
	assert(game.sentinel.boss_phase == 2, "Crossing half health should enter the Warden's enrage phase.")
	assert(game.sentinel.health == 130, "The phase threshold should reflect the exact half-health cut.")
	game.sentinel.take_damage(65)
	assert(game.sentinel.boss_phase == 3, "Crossing the quarter-health threshold should enter the final phase.")
	assert(game.sentinel.health == 65, "The final phase threshold should trigger at 25 percent health.")
	game.sentinel.health = game.sentinel.MAX_HEALTH
	game.sentinel.boss_phase = 1
	game.sentinel.posture = 0.0
	game.sentinel.active = false

	game.player.guarding = true
	game.player._start_attack()
	assert(game.player.attack_timer == 0.0, "The player should not attack while guarding.")
	game.player.guarding = false
	game.player.attack_timer = game.player.ATTACK_DURATION
	game.player.sprite_clip = ""
	game.player._update_sprite_animation(0.016)
	assert(game.player.sprite.frame == 12, "Attacking should select the attack animation.")
	game.player._start_attack()
	assert(game.player.queued_attack, "A timed follow-up should queue without breaking the current attack.")
	game.player.queued_attack = false
	game.player.combo_chain = 0
	game.player._execute_attack()
	assert(game.player.combo_chain == 1, "The first attack should begin a readable combo chain.")
	game.player.air_attack = true
	var air_hitbox: Rect2 = game.player.get_attack_hitbox(1)
	assert(air_hitbox.size.y >= 44.0, "Air attacks should use a deliberate downward-capable hitbox.")
	game.player.air_attack = false
	game.player._update_sprite_animation(0.09)
	assert(game.player.sprite.frame == 13, "The attack animation should advance through its frames.")
	for frame_step in range(4):
		game.player._update_sprite_animation(0.07)
	assert(game.player.sprite.frame == 17, "The attack animation should reach its follow-through pose.")
	game.player._update_sprite_animation(0.07)
	assert(game.player.sprite.frame == 17, "The follow-through pose should hold instead of looping over the hit.")
	var guard_press := InputEventKey.new()
	guard_press.physical_keycode = KEY_Q
	guard_press.pressed = true
	game.player._unhandled_input(guard_press)
	assert(not game.player.guarding, "The player should not guard during an attack.")
	style_key.physical_keycode = KEY_2
	game.player._unhandled_input(style_key)
	assert(game.player.combat_style_name == "VANGUARD", "Combat styles should not change mid-attack.")
	game.player.attack_timer = 0.0
	game.player.guarding = true
	game.player.sprite_clip = ""
	game.player._update_sprite_animation(0.016)
	assert(game.player.sprite.frame == 22, "Guarding should select the guard pose.")
	game.player.guarding = false
	game.player.dodge_timer = 0.2
	game.player.sprite_clip = ""
	game.player._update_sprite_animation(0.016)
	assert(game.player.sprite.frame == 20, "Dodging should select the dodge pose.")
	game.player.dodge_timer = 0.0

	game.sentinel.state = "windup"
	game.sentinel.sprite_clip = ""
	game.sentinel._update_sprite_animation(0.016)
	assert(game.sentinel.sprite.frame == 8, "The Warden should animate its wind-up.")
	game.sentinel._update_sprite_animation(0.25)
	assert(game.sentinel.sprite.frame >= 9 and game.sentinel.sprite.frame <= 11,
		"The Warden wind-up should advance through its committed frames.")
	for windup_step in range(8):
		game.sentinel._update_sprite_animation(0.12)
	assert(game.sentinel.sprite.frame == 11,
		"The Warden should hold its final telegraph pose before striking.")
	game.sentinel.attack_pattern = "sweep"
	game.sentinel.sprite_clip = ""
	game.sentinel._update_sprite_animation(0.016)
	assert(game.sentinel.sprite.frame == 16, "The Warden should telegraph its sweep with a separate pose.")
	game.sentinel.attack_pattern = "thrust"
	game.sentinel.sprite_clip = ""
	game.sentinel._update_sprite_animation(0.016)
	assert(game.sentinel.sprite.frame == 24, "The Warden should telegraph its thrust with a separate pose.")
	game.sentinel.state = "strike"
	game.sentinel.attack_pattern = "sweep"
	game.sentinel.facing = 1
	game.sentinel.sprite_clip = ""
	game.sentinel._update_sprite_animation(0.016)
	assert(game.sentinel.sprite.frame == 20, "The Warden should animate its sweeping strike.")
	assert(game.sentinel.sprite.position.x > 0.0, "The sweep should visibly commit the Warden forward.")
	assert(game.sentinel.sprite.rotation != 0.0, "The sweep should visibly lean the Warden's body.")
	game.sentinel.attack_pattern = "thrust"
	game.sentinel.sprite_clip = ""
	game.sentinel._update_sprite_animation(0.016)
	assert(game.sentinel.sprite.frame == 28, "The Warden should animate its long thrust.")
	assert(game.sentinel.sprite.position.x > 0.0, "The thrust should visibly commit the Warden forward.")

	game.player.global_position = Vector2(580.0, 570.0)
	game.try_interact(game.player)
	assert(game.checkpoint_activated, "Interacting with the bell should activate the checkpoint.")
	assert(game.sentinel.active, "Ringing the bell should awaken the Warden.")
	assert(game.sentinel.state == "intro", "Boss activation should begin with a deliberate intro.")
	assert(game.shockwaves.size() >= 1, "Bell activation should produce a reveal shockwave.")
	assert(game.sound_players[0].stream == game.sound_effects["distant_bell"], "Ringing should play its sound.")

	game.player_attack(game.player, 1, 34)
	assert(game.sentinel.health == game.sentinel.MAX_HEALTH, "Strikes should not connect across the room.")
	game.sentinel.attack_pattern = "sweep"
	game.sentinel._swing()
	assert(game.sentinel.last_swing_sound == "warden_sweep", "Sweep should select its own mechanic sound.")
	assert(game.sound_players[0].stream == game.sound_effects["warden_sweep"], "The sweep should use its own wide blade sound.")
	assert(game.sound_players[0].pitch_scale < 0.9, "The sweep sound should carry a heavy low pitch.")
	game.sentinel.attack_pattern = "thrust"
	game.sentinel._swing()
	assert(game.sentinel.last_swing_sound == "warden_thrust", "Thrust should select its own mechanic sound.")
	assert(game.sound_players[0].stream == game.sound_effects["warden_thrust"], "The thrust should use its own needle-line sound.")
	assert(game.sound_players[0].pitch_scale > 1.1, "The thrust sound should be sharper than the sweep.")
	game.sentinel.attack_pattern = "overhead"
	game.player.global_position = Vector2(1025.0, 570.0)
	game.player.guarding = false
	game.player.invulnerability_timer = 0.0
	game.sentinel._swing()
	assert(game.sentinel.last_swing_sound == "warden_overhead", "Overhead should use a heavy descending sound.")
	assert(game.ground_cracks.size() >= 1, "Overhead impact should leave visible cracked ground.")
	game.player.restore()
	game.player.invulnerability_timer = 0.0
	game.player.guarding = true
	game.player.facing = 1
	game.player.guard_window_timer = 0.0
	var health_before_guard: int = game.player.health
	game.sentinel.state = "strike"
	game.player.take_damage(44, game.sentinel.global_position.x)
	assert(game.sentinel.state == "strike", "The Warden should enter a distinct strike animation.")
	assert(game.player.health < health_before_guard, "A successful guard should reduce, not erase, damage.")
	assert(game.player.hurt_timer == 0.0, "A successful guard should keep the guard pose instead of flashing hurt.")
	game.sentinel._update_sprite_animation(0.016)
	assert(game.sentinel.sprite.frame == 12, "The Warden strike should begin on its own animation frames.")
	var health_before_sweep: int = game.player.health
	game.sentinel.attack_pattern = "sweep"
	game.player.invulnerability_timer = 0.0
	game.player.guarding = false
	game.player.take_damage(36, game.sentinel.global_position.x)
	assert(game.player.health < health_before_sweep, "The broad sweep should hit a grounded player in its lane.")
	game.player.restore()
	game.player.invulnerability_timer = 0.0
	var health_before_thrust: int = game.player.health
	game.sentinel.attack_pattern = "thrust"
	game.player.take_damage(40, game.sentinel.global_position.x)
	assert(game.player.health < health_before_thrust, "The narrow thrust should hit a player standing in its line.")
	game.sentinel.attack_pattern = "overhead"
	game.player.restore()
	game.player.guarding = false
	game.player.invulnerability_timer = 0.0
	game.player.guarding = true
	game.player.facing = 1
	game.player.guard_window_timer = 0.1
	game.player.stamina = 100.0
	var perfect_health: int = game.player.health
	game.sentinel.health = game.sentinel.MAX_HEALTH
	game.sentinel.dead = false
	game.sentinel.active = true
	game.player.take_damage(38, game.player.global_position.x + 100.0, game.sentinel)
	assert(game.player.health == perfect_health, "A perfect guard should negate the blow.")
	assert(game.sentinel.posture == 0.0, "Breaking posture with a perfect guard should stagger the Warden.")
	assert(game.sentinel.state == "stagger", "A perfect guard should trigger Warden stagger.")
	game.player.guarding = false
	game.sentinel.state = "approach"
	game.player.restore()
	game.player.invulnerability_timer = 0.0
	game.player.global_position = Vector2(1025.0, 570.0)
	game.sentinel.facing = -1
	game.sentinel.attack_pattern = "sweep"
	game.sentinel._check_attack_hit()
	assert(game.player.health < game.player.MAX_HEALTH,
		"The Warden sweep should hit after the lunge reaches the grounded player.")
	for hit in range(10):
		game.player_attack(game.player, 1, 34)
	assert(game.victory, "Defeating the Warden should complete the first encounter.")
	assert(game.second_level_unlocked, "Victory should unlock the exit to the second level.")
	assert(ResourceLoader.exists("res://scenes/second_level.tscn"),
		"The second level scene should exist for the unlocked transition.")
	var second_scene: PackedScene = load("res://scenes/second_level.tscn")
	var second_level = second_scene.instantiate()
	root.add_child(second_level)
	await process_frame
	assert(second_level.wardens.size() == 2, "The second level should contain two Warden enemies.")
	assert(second_level.wardens[0].MAX_HEALTH == 260, "The left Warden should use the standard Warden stats.")
	assert(second_level.wardens[1].MAX_HEALTH == 260, "The right Warden should use the standard Warden stats.")
	assert(second_level.wardens[0].global_position.y >= 550.0 and second_level.wardens[0].global_position.y <= 590.0,
		"The left Warden should spawn on the second-level floor.")
	assert(second_level.wardens[1].global_position.y >= 550.0 and second_level.wardens[1].global_position.y <= 590.0,
		"The right Warden should spawn on the second-level floor.")
	var left_warden = second_level.wardens[0]
	var right_warden = second_level.wardens[1]
	left_warden.posture = 99.0
	left_warden.take_damage(1)
	assert(left_warden.state == "stagger", "Breaking posture should stagger a Warden in the double trial.")
	assert(second_level.level_system.message_label.text == "The Warden staggers.",
		"The double trial should display the posture-break message.")
	left_warden.state = "approach"
	right_warden.state = "approach"
	second_level.player.guarding = true
	second_level.player.guard_window_timer = 0.1
	second_level.player.invulnerability_timer = 0.0
	second_level.player.facing = 1
	right_warden.facing = -1
	right_warden.attack_pattern = "overhead"
	second_level.player.global_position = right_warden.global_position + Vector2(-39.0, 0.0)
	right_warden._check_attack_hit()
	assert(right_warden.state == "stagger", "A perfect guard should stagger the attacking Warden.")
	assert(left_warden.state == "approach", "A perfect guard should not stagger the other Warden.")
	assert(second_level.level_system.message_label.text == "The Warden staggers.",
		"The perfect guard should complete its posture-break feedback.")
	left_warden.take_damage(left_warden.MAX_HEALTH)
	right_warden.global_position = Vector2(400.0, 563.0)
	right_warden.strike_elapsed = 0.1
	right_warden.strike_hit_checked = true
	second_level.player.guarding = false
	second_level.player.invulnerability_timer = 0.0
	second_level.player.attack_timer = 0.4
	second_level.player.queued_attack = true
	second_level.player.health = 1
	second_level.player.global_position = right_warden.global_position + Vector2(-39.0, 0.0)
	right_warden._check_attack_hit()
	assert(left_warden.global_position == Vector2(760.0, 563.0),
		"The defeated left Warden should return to its own spawn after player death.")
	assert(right_warden.global_position == Vector2(1110.0, 563.0),
		"The right Warden should return to its own spawn after player death.")
	for warden in second_level.wardens:
		assert(not warden.dead and warden.active and warden.health == warden.MAX_HEALTH,
			"Both Wardens should be alive and fully healed after player death.")
		assert(warden.state == "intro" and not warden.strike_hit_checked and warden.strike_elapsed == 0.0,
			"Respawning Wardens should not retain an old attack.")
	assert(second_level.player.attack_timer == 0.0 and not second_level.player.queued_attack,
		"Player respawn should cancel an interrupted attack.")
	await process_frame
	for warden in second_level.wardens:
		assert(not warden.collision_shape.disabled, "Respawned Wardens should be vulnerable again.")
		warden.take_damage(warden.MAX_HEALTH)
	assert(second_level.victory, "Both Wardens should still be defeatable after a respawn.")
	second_level.player.invulnerability_timer = 0.0
	second_level.player.take_damage(second_level.player.MAX_HEALTH, 0.0)
	assert(second_level.victory and left_warden.dead and right_warden.dead,
		"Death after victory should not revive the Wardens or close the exit.")
	assert(not game.player.victorious, "The player should remain mobile after the boss falls.")
	game.sentinel._update_sprite_animation(0.016)
	assert(game.sentinel.sprite.frame == 36, "The Warden should use a separate fallen death pose.")
	await process_frame
	assert(game.sentinel.collision_shape.disabled, "The Warden corpse should no longer have a collision hitbox.")
	game.player.invulnerability_timer = 0.0
	game.player.take_damage(game.player.MAX_HEALTH, 0.0)
	await create_timer(1.8).timeout
	assert(game.victory and game.sentinel.dead and game.second_level_unlocked,
		"Death after the first victory should not revive the Warden or lock the exit.")
	print("Smoke test passed: animation states, bell checkpoint, attack range, and first-boss victory.")
	game.ambience_player.stop()
	for sound_player in game.sound_players:
		sound_player.stop()
	game.queue_free()
	await process_frame
	quit(0)
