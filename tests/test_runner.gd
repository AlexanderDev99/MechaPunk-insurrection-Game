extends Node

## Suite de tests headless sin frameworks externos (MechaPunk Insurrection)
## Ejecutar: godot --headless --path . res://tests/test_runner.tscn

var passed: int = 0
var failed: int = 0
var skipped: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] " + label)
	else:
		failed += 1
		printerr("  [FAIL] " + label)


func _check_eq(actual: Variant, expected: Variant, label: String) -> void:
	var ok: bool = false
	var ta: int = typeof(actual)
	var te: int = typeof(expected)
	if (ta == TYPE_FLOAT or te == TYPE_FLOAT) and (ta == TYPE_FLOAT or ta == TYPE_INT) and (te == TYPE_FLOAT or te == TYPE_INT):
		ok = is_equal_approx(float(actual), float(expected))
	else:
		ok = (actual == expected)
	if ok:
		passed += 1
		print("  [PASS] " + label)
	else:
		failed += 1
		printerr("  [FAIL] %s (actual=%s, expected=%s)" % [label, str(actual), str(expected)])


func _skip(label: String) -> void:
	skipped += 1
	print("  [SKIP] " + label)


func _reset_game_config(mode: String = "vs_ai", slot_count: int = 2) -> void:
	GameConfig._init_default_slots()
	GameConfig._reset_live_sources()
	GameConfig.cancel_pending_rebind()
	GameConfig._released_pads.clear()
	GameConfig.game_mode = mode
	GameConfig.in_match = false
	GameConfig.match_slot_count = slot_count


func _make_key_event(physical_keycode: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode
	ev.pressed = pressed
	ev.echo = echo
	return ev


func _make_joy_button_event(button_index: JoyButton, device: int = 0, pressed: bool = true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button_index
	ev.device = device
	ev.pressed = pressed
	return ev


func _make_mouse_button_event(button_index: MouseButton, pressed: bool = true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index
	ev.pressed = pressed
	return ev


func _run_all() -> void:
	print("=================================================================")
	print("[TestRunner] Iniciando suite de tests headless")
	print("=================================================================")

	_test_combat_tuning_dicts()
	_test_combat_tuning_movement_keys()
	_test_combat_tuning_defense_keys()
	_test_combat_tuning_attacks_keys()
	_test_combat_tuning_weapons_keys()
	_test_combat_tuning_baseline_values()

	_test_is_human_device()
	_test_get_slot_device_label()
	_test_get_event_action_keyboard()
	_test_get_event_action_joypad()
	_test_get_event_action_isolation()
	_test_get_event_action_irrelevant_and_mouse()

	_test_reset_live_sources()
	_test_route_live_input_vs_ai_joypad()
	_test_route_live_input_vs_ai_keyboard_fallback()
	_test_route_live_input_vs_ai_released_noop()
	_test_route_live_input_local_in_match_noop()
	_test_claim_slot_for_source_joypad()
	_test_claim_slot_for_source_keyboard()
	_test_enter_vs_ai_mode()
	_test_enter_local_mode()
	_test_save_manager_onboarding_default()
	_test_last_used_device_family()
	_test_onboarding_accepts_event()
	_test_ai_reaction_time()
	_test_ai_whiff_punish()
	_test_ai_difficulty_extras()
	_test_ai_parry_lead()
	_test_ai_dodge_threat_range()
	_test_ai_rush_charge()

	print("=================================================================")
	if failed == 0:
		print("TESTS OK: %d passed (%d skipped)" % [passed, skipped])
		get_tree().quit(0)
	else:
		printerr("TESTS FAILED: %d failed / %d passed (%d skipped)" % [failed, passed, skipped])
		get_tree().quit(1)


# =============================================================================
# A. CombatTuning
# =============================================================================

func _test_combat_tuning_dicts() -> void:
	print("[Suite A1] CombatTuning diccionarios base")
	_check(CombatTuning.MOVEMENT is Dictionary and not CombatTuning.MOVEMENT.is_empty(), "MOVEMENT es Dictionary no vacío")
	_check(CombatTuning.DEFENSE is Dictionary and not CombatTuning.DEFENSE.is_empty(), "DEFENSE es Dictionary no vacío")
	_check(CombatTuning.ATTACKS is Dictionary and not CombatTuning.ATTACKS.is_empty(), "ATTACKS es Dictionary no vacío")
	_check(CombatTuning.WEAPONS is Dictionary and not CombatTuning.WEAPONS.is_empty(), "WEAPONS es Dictionary no vacío")


func _test_combat_tuning_movement_keys() -> void:
	print("[Suite A2] CombatTuning.MOVEMENT claves y tipos numéricos")
	var req_keys: Array[String] = [
		"move_speed", "carrier_speed_multiplier", "ground_accel", "ground_friction",
		"air_accel", "air_drag", "jump_velocity", "double_jump_velocity",
		"gravity", "fast_fall_gravity", "max_fall_speed", "max_fast_fall_speed",
		"max_jumps", "coyote_time", "jump_buffer_time",
		"dash_speed", "dash_duration", "dash_cooldown",
	]
	for k in req_keys:
		var has_k: bool = CombatTuning.MOVEMENT.has(k)
		var v: Variant = CombatTuning.MOVEMENT.get(k)
		var is_num: bool = has_k and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT)
		_check(is_num, "MOVEMENT.%s existe y es int/float" % k)


func _test_combat_tuning_defense_keys() -> void:
	print("[Suite A3] CombatTuning.DEFENSE claves")
	var req_keys: Array[String] = [
		"max_charge_time", "max_shield", "shield_drain_rate", "shield_regen_rate",
		"shield_regen_delay", "shield_break_stun", "parry_window", "parry_cooldown",
		"parry_shield_heal", "parry_attacker_recoil", "parry_freeze_duration", "shield_block_mult_normal",
		"shield_block_mult_heavy", "shield_block_pushback", "combo_reset_time",
		"combo_chain_window", "combo_decay_step", "combo_decay_min",
		"max_instability", "hitstun_min", "hitstun_max", "hitstun_scale",
	]
	for k in req_keys:
		_check(CombatTuning.DEFENSE.has(k), "DEFENSE contiene clave %s" % k)


func _test_combat_tuning_attacks_keys() -> void:
	print("[Suite A4] CombatTuning.ATTACKS claves y failsafe")
	var req_keys: Array[String] = [
		"jab", "kick", "heavy", "uppercut", "low_sweep", "air_spike",
		"dash_strike", "combo_2", "combo_finisher", "plasma_burst",
		"plasma_orb", "hammer_quick", "hammer_charge_slam", "grenade_plant",
	]
	for k in req_keys:
		var entry: Variant = CombatTuning.ATTACKS.get(k)
		var ok: bool = (entry is Dictionary) and (entry as Dictionary).has("failsafe")
		_check(ok, "ATTACKS.%s es Dictionary con failsafe" % k)


func _test_combat_tuning_weapons_keys() -> void:
	print("[Suite A5] CombatTuning.WEAPONS claves")
	var req_keys: Array[String] = ["plasma_burst", "plasma_orb", "grenade", "spawner"]
	for k in req_keys:
		var entry: Variant = CombatTuning.WEAPONS.get(k)
		var ok: bool = (entry is Dictionary) and not (entry as Dictionary).is_empty()
		_check(ok, "WEAPONS.%s es Dictionary no vacío" % k)


func _test_combat_tuning_baseline_values() -> void:
	print("[Suite A6] CombatTuning valores baseline congelados")
	_check_eq(CombatTuning.MOVEMENT["move_speed"], 5.8, "MOVEMENT.move_speed == 5.8")
	_check_eq(CombatTuning.MOVEMENT["jump_velocity"], 10.3, "MOVEMENT.jump_velocity == 10.3")
	_check_eq(CombatTuning.MOVEMENT["max_jumps"], 2, "MOVEMENT.max_jumps == 2")
	_check_eq(CombatTuning.DEFENSE["max_shield"], 100.0, "DEFENSE.max_shield == 100.0")
	_check_eq(CombatTuning.DEFENSE["parry_window"], 0.16, "DEFENSE.parry_window == 0.16")
	_check_eq(CombatTuning.DEFENSE["parry_freeze_duration"], 1.0, "DEFENSE.parry_freeze_duration == 1.0")
	_check_eq(CombatTuning.ATTACKS["jab"]["damage"], 6.5, "ATTACKS.jab.damage == 6.5")
	_check_eq(CombatTuning.ATTACKS["kick"]["damage"], 12.0, "ATTACKS.kick.damage == 12.0")
	_check_eq(CombatTuning.ATTACKS["combo_finisher"]["damage"], 14.5, "ATTACKS.combo_finisher.damage == 14.5")
	_check_eq(CombatTuning.WEAPONS["plasma_burst"]["speed"], 22.0, "WEAPONS.plasma_burst.speed == 22.0")
	_check_eq(CombatTuning.WEAPONS["grenade"]["fuse_duration"], 2.4, "WEAPONS.grenade.fuse_duration == 2.4")
	_check_eq(CombatTuning.WEAPONS["spawner"]["max_active_crates"], 2, "WEAPONS.spawner.max_active_crates == 2")


# =============================================================================
# B. GameConfig — helpers puros
# =============================================================================

func _test_is_human_device() -> void:
	print("[Suite B7] GameConfig.is_human_device")
	_check_eq(GameConfig.is_human_device("keyboard"), true, "is_human_device('keyboard') == true")
	_check_eq(GameConfig.is_human_device("joypad"), true, "is_human_device('joypad') == true")
	_check_eq(GameConfig.is_human_device("any"), true, "is_human_device('any') == true")
	_check_eq(GameConfig.is_human_device("ai"), false, "is_human_device('ai') == false")
	_check_eq(GameConfig.is_human_device("empty"), false, "is_human_device('empty') == false")
	_check_eq(GameConfig.is_human_device(""), false, "is_human_device('') == false")


func _test_get_slot_device_label() -> void:
	print("[Suite B8] GameConfig.get_slot_device_label")
	_check_eq(GameConfig.get_slot_device_label({"device_type": "any", "joypad_id": -1}), "TECLADO + MANDO", "label any")
	_check_eq(GameConfig.get_slot_device_label({"device_type": "keyboard", "joypad_id": -1}), "TECLADO", "label keyboard")
	_check_eq(GameConfig.get_slot_device_label({"device_type": "ai", "joypad_id": -1}), "CPU (IA)", "label ai")


func _test_get_event_action_keyboard() -> void:
	print("[Suite B9] GameConfig.get_event_action (teclado + any)")
	var mappings: Array = [
		[KEY_W, "jump"],
		[KEY_SPACE, "jump"],
		[KEY_J, "attack_basic"],
		[KEY_Z, "attack_basic"],
		[KEY_I, "attack_kick"],
		[KEY_E, "attack_kick"],
		[KEY_K, "attack_heavy"],
		[KEY_X, "attack_heavy"],
		[KEY_SHIFT, "dash"],
		[KEY_L, "dash"],
		[KEY_S, "move_down"],
		[KEY_TAB, "ping"],
	]
	for pair in mappings:
		var kc: Key = pair[0]
		var expected: String = pair[1]
		var ev := _make_key_event(kc, true, false)
		_check_eq(GameConfig.get_event_action(ev, "keyboard", -1), expected, "keyboard key %d -> %s" % [kc, expected])
		_check_eq(GameConfig.get_event_action(ev, "any", -1), expected, "any key %d -> %s" % [kc, expected])


func _test_get_event_action_joypad() -> void:
	print("[Suite B10] GameConfig.get_event_action (mando + any)")
	var mappings: Array = [
		[JOY_BUTTON_A, "jump"],
		[JOY_BUTTON_X, "attack_basic"],
		[JOY_BUTTON_Y, "attack_kick"],
		[JOY_BUTTON_B, "attack_heavy"],
		[JOY_BUTTON_RIGHT_SHOULDER, "dash"],
		[JOY_BUTTON_DPAD_DOWN, "move_down"],
		[JOY_BUTTON_LEFT_STICK, "ping"],
	]
	for pair in mappings:
		var btn: JoyButton = pair[0]
		var expected: String = pair[1]
		var ev := _make_joy_button_event(btn, 0, true)
		_check_eq(GameConfig.get_event_action(ev, "joypad", 0), expected, "joypad(0) btn %d -> %s" % [btn, expected])
		_check_eq(GameConfig.get_event_action(ev, "any", -1), expected, "any btn %d -> %s" % [btn, expected])


func _test_get_event_action_isolation() -> void:
	print("[Suite B11] GameConfig.get_event_action aislamiento de dispositivos")
	var ev_key_j := _make_key_event(KEY_J, true, false)
	var ev_pad0_a := _make_joy_button_event(JOY_BUTTON_A, 0, true)
	var ev_pad3_a := _make_joy_button_event(JOY_BUTTON_A, 3, true)
	_check_eq(GameConfig.get_event_action(ev_key_j, "joypad", 0), "", "tecla KEY_J con device_type 'joypad' -> ''")
	_check_eq(GameConfig.get_event_action(ev_pad0_a, "keyboard", -1), "", "botón A dev 0 con device_type 'keyboard' -> ''")
	_check_eq(GameConfig.get_event_action(ev_pad3_a, "joypad", 0), "", "botón A dev 3 con joypad_id 0 -> ''")
	_check_eq(GameConfig.get_event_action(ev_pad3_a, "any", -1), "jump", "botón A dev 3 con device_type 'any' -> 'jump'")


func _test_get_event_action_irrelevant_and_mouse() -> void:
	print("[Suite B12] GameConfig.get_event_action eventos irrelevantes y mouse")
	var ev_key_rel := _make_key_event(KEY_W, false, false)
	var ev_key_echo := _make_key_event(KEY_W, true, true)
	var ev_joy_rel := _make_joy_button_event(JOY_BUTTON_A, 0, false)
	_check_eq(GameConfig.get_event_action(ev_key_rel, "keyboard", -1), "", "tecla liberada -> ''")
	_check_eq(GameConfig.get_event_action(ev_key_echo, "keyboard", -1), "", "tecla echo -> ''")
	_check_eq(GameConfig.get_event_action(ev_joy_rel, "joypad", 0), "", "botón mando liberado -> ''")

	var ev_lmb := _make_mouse_button_event(MOUSE_BUTTON_LEFT, true)
	var ev_rmb := _make_mouse_button_event(MOUSE_BUTTON_RIGHT, true)
	_check_eq(GameConfig.get_event_action(ev_lmb, "keyboard", -1), "attack_basic", "LMB con keyboard -> attack_basic")
	_check_eq(GameConfig.get_event_action(ev_lmb, "any", -1), "attack_basic", "LMB con any -> attack_basic")
	_check_eq(GameConfig.get_event_action(ev_rmb, "keyboard", -1), "attack_heavy", "RMB con keyboard -> attack_heavy")
	_check_eq(GameConfig.get_event_action(ev_rmb, "any", -1), "attack_heavy", "RMB con any -> attack_heavy")
	_check_eq(GameConfig.get_event_action(ev_lmb, "joypad", 0), "", "LMB con joypad -> ''")
	_check_eq(GameConfig.get_event_action(ev_rmb, "joypad", 0), "", "RMB con joypad -> ''")


# =============================================================================
# C. GameConfig — routing de input
# =============================================================================

func _test_reset_live_sources() -> void:
	print("[Suite C13] GameConfig._reset_live_sources")
	_reset_game_config("vs_ai", 2)
	GameConfig._live_sources["keyboard"] = true
	GameConfig._reset_live_sources()
	_check(GameConfig._live_sources.is_empty(), "_reset_live_sources() deja _live_sources vacío")


func _test_route_live_input_vs_ai_joypad() -> void:
	print("[Suite C14] _route_live_input vs_ai con botón de mando device 0")
	_reset_game_config("vs_ai", 2)
	GameConfig.slots[0]["device_type"] = "keyboard"
	GameConfig.slots[0]["joypad_id"] = -1
	var ev := _make_joy_button_event(JOY_BUTTON_A, 0, true)
	GameConfig._route_live_input(ev)
	_check_eq(String(GameConfig.slots[0]["device_type"]), "joypad", "slots[0].device_type == 'joypad'")
	_check_eq(int(GameConfig.slots[0]["joypad_id"]), 0, "slots[0].joypad_id == 0")


func _test_route_live_input_vs_ai_keyboard_fallback() -> void:
	print("[Suite C15] _route_live_input vs_ai tecla KEY_W recupera teclado aunque haya mandos listados")
	_reset_game_config("vs_ai", 2)
	GameConfig.slots[0]["device_type"] = "joypad"
	GameConfig.slots[0]["joypad_id"] = 0
	var ev := _make_key_event(KEY_W, true, false)
	GameConfig._route_live_input(ev)
	_check_eq(String(GameConfig.slots[0]["device_type"]), "keyboard", "slots[0].device_type == 'keyboard'")
	_check_eq(int(GameConfig.slots[0]["joypad_id"]), -1, "slots[0].joypad_id == -1")


func _test_route_live_input_vs_ai_released_noop() -> void:
	print("[Suite C16] _route_live_input vs_ai evento de mando liberado (noop)")
	_reset_game_config("vs_ai", 2)
	GameConfig.slots[0]["device_type"] = "keyboard"
	GameConfig.slots[0]["joypad_id"] = -1
	var ev := _make_joy_button_event(JOY_BUTTON_A, 0, false)
	GameConfig._route_live_input(ev)
	_check_eq(String(GameConfig.slots[0]["device_type"]), "keyboard", "slots[0].device_type sin cambios")
	_check_eq(int(GameConfig.slots[0]["joypad_id"]), -1, "slots[0].joypad_id sin cambios")


func _test_route_live_input_local_in_match_noop() -> void:
	print("[Suite C17] _route_live_input local con in_match=true (noop)")
	_reset_game_config("local", 4)
	GameConfig.in_match = true
	var before: Array[Dictionary] = []
	for i in range(4):
		before.append({
			"device_type": String(GameConfig.slots[i]["device_type"]),
			"joypad_id": int(GameConfig.slots[i]["joypad_id"]),
		})
	var ev := _make_joy_button_event(JOY_BUTTON_A, 0, true)
	GameConfig._route_live_input(ev)
	for i in range(4):
		_check_eq(String(GameConfig.slots[i]["device_type"]), before[i]["device_type"], "slot %d device_type intacto en in_match" % i)
		_check_eq(int(GameConfig.slots[i]["joypad_id"]), before[i]["joypad_id"], "slot %d joypad_id intacto en in_match" % i)


func _test_claim_slot_for_source_joypad() -> void:
	print("[Suite C18] _claim_slot_for_source('pad:5', 5) en local vacío")
	_reset_game_config("local", 2)
	for s in GameConfig.slots:
		s["device_type"] = "empty"
		s["joypad_id"] = -1
	GameConfig._claim_slot_for_source("pad:5", 5)
	_check_eq(String(GameConfig.slots[0]["device_type"]), "joypad", "slots[0].device_type == 'joypad'")
	_check_eq(int(GameConfig.slots[0]["joypad_id"]), 5, "slots[0].joypad_id == 5")


func _test_claim_slot_for_source_keyboard() -> void:
	print("[Suite C19] _claim_slot_for_source('keyboard', -1) en local vacío")
	if Input.get_connected_joypads().size() >= 2:
		_skip("C19 omitido: hay 2 o más mandos físicos conectados")
		return
	_reset_game_config("local", 2)
	for s in GameConfig.slots:
		s["device_type"] = "empty"
		s["joypad_id"] = -1
	GameConfig._claim_slot_for_source("keyboard", -1)
	_check_eq(String(GameConfig.slots[0]["device_type"]), "keyboard", "slots[0].device_type == 'keyboard'")


func _test_enter_vs_ai_mode() -> void:
	print("[Suite C20] GameConfig.enter_vs_ai_mode()")
	_reset_game_config("local", 4)
	GameConfig.enter_vs_ai_mode()
	_check_eq(GameConfig.game_mode, "vs_ai", "game_mode == 'vs_ai'")
	_check_eq(GameConfig.in_match, false, "in_match == false")
	var dt0: String = String(GameConfig.slots[0]["device_type"])
	_check(dt0 == "keyboard" or dt0 == "joypad", "slots[0] es humano ('keyboard' o 'joypad'), actual=%s" % dt0)
	for i in range(1, 4):
		_check_eq(String(GameConfig.slots[i]["device_type"]), "ai", "slots[%d] == 'ai'" % i)
	_check_eq(GameConfig.count_active_humans(), 1, "count_active_humans() == 1")


func _test_enter_local_mode() -> void:
	print("[Suite C21] GameConfig.enter_local_mode()")
	_reset_game_config("vs_ai", 2)
	GameConfig.enter_local_mode()
	_check_eq(GameConfig.game_mode, "local", "game_mode == 'local'")
	_check_eq(GameConfig.in_match, false, "in_match == false")


# =============================================================================
# D. SaveManager — flag persistente de onboarding
# =============================================================================

func _test_save_manager_onboarding_default() -> void:
	print("[Suite D22] SaveManager onboarding_completed default")
	SaveManager._init_defaults()
	_check(SaveManager.settings.has("onboarding_completed"), "SaveManager.settings tiene clave onboarding_completed")
	var val: Variant = SaveManager.settings.get("onboarding_completed")
	_check(typeof(val) == TYPE_BOOL and val == false, "SaveManager.settings['onboarding_completed'] == false (bool)")


# =============================================================================
# E. Último dispositivo usado & OnboardingTips.accepts_event
# =============================================================================

func _test_last_used_device_family() -> void:
	print("[Suite E23] GameConfig._track_last_used_family")
	var ev_k := _make_key_event(KEY_J, true, false)
	GameConfig._track_last_used_family(ev_k)
	_check_eq(GameConfig.get_primary_controller_family(), "keyboard", "tras tecla -> family == 'keyboard'")

	var ev_pad := _make_joy_button_event(JOY_BUTTON_A, 0, true)
	GameConfig._track_last_used_family(ev_pad)
	_check_eq(GameConfig.get_primary_controller_family(), GameConfig.get_joypad_family(0), "tras mando 0 -> family == get_joypad_family(0)")
	_check_eq(GameConfig._last_used_pad_id, 0, "_last_used_pad_id == 0")

	if not (0 in Input.get_connected_joypads()):
		_check_eq(GameConfig._pick_preferred_vs_ai_pad(), -1, "mando 0 no conectado -> _pick_preferred_vs_ai_pad() == -1")

	GameConfig._track_last_used_family(ev_k)
	_check_eq(GameConfig.get_primary_controller_family(), "keyboard", "tras nueva tecla -> vuelve a 'keyboard'")


func _test_onboarding_accepts_event() -> void:
	print("[Suite E24] OnboardingTips.accepts_event")
	var tip := OnboardingTips.new()
	_check_eq(tip.accepts_event("move", _make_key_event(KEY_A, true, false), "keyboard", -1), true, "move acepta KEY_A")
	_check_eq(tip.accepts_event("move", _make_key_event(KEY_J, true, false), "keyboard", -1), false, "move rechaza KEY_J")
	_check_eq(tip.accepts_event("attack", _make_key_event(KEY_J, true, false), "keyboard", -1), true, "attack acepta KEY_J")
	_check_eq(tip.accepts_event("attack", _make_key_event(KEY_K, true, false), "keyboard", -1), true, "attack acepta KEY_K")
	_check_eq(tip.accepts_event("attack", _make_key_event(KEY_A, true, false), "keyboard", -1), false, "attack rechaza KEY_A")
	_check_eq(tip.accepts_event("defense", _make_key_event(KEY_SHIFT, true, false), "keyboard", -1), true, "defense acepta KEY_SHIFT")
	_check_eq(tip.accepts_event("defense", _make_key_event(KEY_C, true, false), "keyboard", -1), true, "defense acepta KEY_C")
	_check_eq(tip.accepts_event("defense", _make_key_event(KEY_J, true, false), "keyboard", -1), false, "defense rechaza KEY_J")
	_check_eq(tip.accepts_event("card", _make_key_event(KEY_D, true, false), "keyboard", -1), true, "card acepta KEY_D")
	_check_eq(tip.accepts_event("weapon", _make_key_event(KEY_A, true, false), "keyboard", -1), true, "weapon acepta KEY_A")
	_check_eq(tip.accepts_event("attack", _make_joy_button_event(JOY_BUTTON_X, 0, true), "joypad", 0), true, "attack acepta joy X dev 0")
	_check_eq(tip.accepts_event("attack", _make_joy_button_event(JOY_BUTTON_X, 0, true), "joypad", 1), false, "attack rechaza joy X dev 0 cuando slot es dev 1")
	_check_eq(tip.accepts_event("move", _make_key_event(KEY_A, true, true), "keyboard", -1), false, "evento key echo=true -> false")
	tip.free()


# =============================================================================
# F. FighterAIController & GameConfig — tiempo de reacción, whiff punish y dificultades
# =============================================================================

func _test_ai_reaction_time() -> void:
	print("[Suite F25] FighterAIController.can_react")
	_check_eq(FighterAIController.can_react(0.10, 0.28), false, "can_react(0.10, 0.28) == false")
	_check_eq(FighterAIController.can_react(0.28, 0.28), true, "can_react(0.28, 0.28) == true")
	_check_eq(FighterAIController.can_react(0.29, 0.28), true, "can_react(0.29, 0.28) == true")
	_check_eq(FighterAIController.can_react(0.15, 0.16), false, "can_react(0.15, 0.16) == false")
	_check_eq(FighterAIController.can_react(0.16, 0.08), true, "can_react(0.16, 0.08) == true")


func _test_ai_whiff_punish() -> void:
	print("[Suite F26] FighterAIController whiff punish helpers")
	_check_eq(FighterAIController.is_whiff_punishable(0.10, 2.0), true, "is_whiff_punishable(0.10, 2.0) == true")
	_check_eq(FighterAIController.is_whiff_punishable(0.50, 3.2), true, "is_whiff_punishable(0.50, 3.2) == true (borde)")
	_check_eq(FighterAIController.is_whiff_punishable(0.35, 2.7), true, "is_whiff_punishable(0.35, 2.7) == true (valores ampliados)")
	_check_eq(FighterAIController.is_whiff_punishable(0.51, 2.0), false, "is_whiff_punishable(0.51, 2.0) == false")
	_check_eq(FighterAIController.is_whiff_punishable(0.10, 3.3), false, "is_whiff_punishable(0.10, 3.3) == false")
	_check_eq(FighterAIController.punish_attack_for_distance(2.2), 9, "punish_attack_for_distance(2.2) == 9")
	_check_eq(FighterAIController.punish_attack_for_distance(1.35), 1, "punish_attack_for_distance(1.35) == 1")
	_check_eq(FighterAIController.punish_attack_for_distance(0.8), 1, "punish_attack_for_distance(0.8) == 1")


func _test_ai_difficulty_extras() -> void:
	print("[Suite F27] GameConfig.AI_DIFFICULTIES claves nuevas")
	var req_keys: Array[String] = ["reaction_time", "parry_chance", "punish_chance", "block_time"]
	for diff_key in GameConfig.AI_DIFFICULTY_ORDER:
		var entry: Dictionary = GameConfig.AI_DIFFICULTIES[diff_key]
		for k in req_keys:
			var has_k: bool = entry.has(k)
			var v: Variant = entry.get(k)
			var is_num: bool = has_k and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT)
			_check(is_num, "AI_DIFFICULTIES[%s].%s existe y es numérica" % [diff_key, k])

	_check_eq(GameConfig.AI_DIFFICULTIES["facil"]["parry_chance"], 0.0, "facil.parry_chance == 0.0")
	_check_eq(GameConfig.AI_DIFFICULTIES["facil"]["punish_chance"], 0.0, "facil.punish_chance == 0.0")
	_check_eq(GameConfig.AI_DIFFICULTIES["facil"]["reaction_time"], 0.45, "facil.reaction_time == 0.45")
	_check_eq(GameConfig.AI_DIFFICULTIES["invencible"]["reaction_time"], 0.08, "invencible.reaction_time == 0.08")
	_check_eq(GameConfig.AI_DIFFICULTIES["invencible"]["block_time"], 0.40, "invencible.block_time == 0.40")

	for i in range(GameConfig.AI_DIFFICULTY_ORDER.size() - 1):
		var cur_k: String = GameConfig.AI_DIFFICULTY_ORDER[i]
		var nxt_k: String = GameConfig.AI_DIFFICULTY_ORDER[i + 1]
		var cur_d: Dictionary = GameConfig.AI_DIFFICULTIES[cur_k]
		var nxt_d: Dictionary = GameConfig.AI_DIFFICULTIES[nxt_k]
		_check(float(nxt_d["reaction_time"]) < float(cur_d["reaction_time"]), "reaction_time decrece de %s a %s" % [cur_k, nxt_k])
		_check(float(nxt_d["parry_chance"]) >= float(cur_d["parry_chance"]), "parry_chance no decrece de %s a %s" % [cur_k, nxt_k])
		_check(float(nxt_d["punish_chance"]) >= float(cur_d["punish_chance"]), "punish_chance no decrece de %s a %s" % [cur_k, nxt_k])

	_check_eq(GameConfig.AI_DIFFICULTIES["normal"]["punish_chance"], 0.80, "normal.punish_chance == 0.80")
	_check_eq(GameConfig.AI_DIFFICULTIES["dificil"]["punish_chance"], 1.0, "dificil.punish_chance == 1.0")
	_check_eq(GameConfig.AI_DIFFICULTIES["invencible"]["punish_chance"], 1.0, "invencible.punish_chance == 1.0")
	_check_eq(GameConfig.AI_DIFFICULTIES["normal"]["parry_chance"], 0.35, "normal.parry_chance == 0.35")
	_check_eq(GameConfig.AI_DIFFICULTIES["dificil"]["parry_chance"], 0.60, "dificil.parry_chance == 0.60")
	_check_eq(GameConfig.AI_DIFFICULTIES["invencible"]["parry_chance"], 0.85, "invencible.parry_chance == 0.85")


func _test_ai_parry_lead() -> void:
	print("[Suite F28] FighterAIController.is_parry_lead")
	_check_eq(FighterAIController.is_parry_lead(true, 0.60, 0.75), false, "is_parry_lead(0.60, 0.75) == false")
	_check_eq(FighterAIController.is_parry_lead(true, 0.63, 0.75), true, "is_parry_lead(0.63, 0.75) == true (borde)")
	_check_eq(FighterAIController.is_parry_lead(true, 0.70, 0.75), true, "is_parry_lead(0.70, 0.75) == true")
	_check_eq(FighterAIController.is_parry_lead(false, 0.70, 0.75), false, "is_parry_lead(false, 0.70, 0.75) == false")
	_check_eq(FighterAIController.is_parry_lead(true, 0.70, 0.0), false, "is_parry_lead(expected_release 0.0) == false")
	_check_eq(FighterAIController.is_parry_lead(true, 0.28, 0.40), true, "is_parry_lead(0.28, 0.40) == true (meta IA)")
	_check_eq(FighterAIController.is_parry_lead(true, 0.27, 0.40), false, "is_parry_lead(0.27, 0.40) == false")
	_check_eq(FighterAIController.is_parry_lead(true, 0.30, 0.50, 0.10), false, "is_parry_lead lead personalizado 0.10 / 0.30 == false")
	_check_eq(FighterAIController.is_parry_lead(true, 0.40, 0.50, 0.10), true, "is_parry_lead lead personalizado 0.10 / 0.40 == true")


func _test_ai_dodge_threat_range() -> void:
	print("[Suite F29] FighterAIController.should_dodge (rango de amenaza)")
	_check_eq(FighterAIController.THREAT_RANGE, 3.0, "THREAT_RANGE == 3.0")
	_check_eq(FighterAIController.should_dodge(true, true, 6.0, false, true, true, 0.0, 0.9), false, "lejos (6.0) no esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 3.01, false, true, true, 0.0, 0.9), false, "3.01 fuera de rango no esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 3.0, false, true, true, 0.0, 0.9), true, "3.0 (borde) esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 2.0, true, true, true, 0.0, 0.9), false, "esperando parry no esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 2.0, false, false, true, 0.0, 0.9), false, "sin reaccion lista no esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 2.0, false, true, false, 0.0, 0.9), false, "dash en cooldown no esquiva")
	_check_eq(FighterAIController.should_dodge(true, false, 2.0, false, true, true, 0.0, 0.9), false, "enemigo no ataca no esquiva")
	_check_eq(FighterAIController.should_dodge(false, true, 2.0, false, true, true, 0.0, 0.9), false, "sin vision no esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 2.0, false, true, true, 0.95, 0.9), false, "tirada fallida no esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 2.0, false, true, true, 0.5, 0.9), true, "tirada exitosa esquiva")
	_check_eq(FighterAIController.should_dodge(true, true, 2.0, false, true, true, 0.0, 0.0), false, "chance 0 nunca esquiva")


func _test_ai_rush_charge() -> void:
	print("[Suite F30] FighterAIController.should_rush_charge (castigo de cargas lejanas)")
	_check_eq(FighterAIController.CHARGE_RUSH_RANGE, 5.5, "CHARGE_RUSH_RANGE == 5.5")
	_check_eq(FighterAIController.should_rush_charge(true, true, 5.5), true, "5.5 (borde) cierra a castigar")
	_check_eq(FighterAIController.should_rush_charge(true, true, 5.6), false, "5.6 no persigue carga")
	_check_eq(FighterAIController.should_rush_charge(true, true, 1.0), true, "1.0 cierra a castigar")
	_check_eq(FighterAIController.should_rush_charge(true, false, 1.0), false, "sin carga no cierra")
	_check_eq(FighterAIController.should_rush_charge(false, true, 1.0), false, "sin vision no cierra")
	_check_eq(FighterAIController.should_rush_charge(true, true, 5.0, 4.0), false, "rango personalizado 4.0 / 5.0 == false")
	_check_eq(FighterAIController.should_rush_charge(true, true, 4.0, 4.0), true, "rango personalizado 4.0 / 4.0 == true")
