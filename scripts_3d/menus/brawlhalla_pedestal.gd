extends Control
class_name BrawlhallaPedestal

## Pedestal Táctico Animado Estilo Brawlhalla — MECHAPUNK INSURRECTION
## - Columna blindada 3D-estilizada con emisor holográfico rotatorio Azul (Fugitivos) o Rojo (Seguridad)
## - Sprite completo del luchador EN VIVO 100% sin tintar y animación característica al confirmar
## - Placa inferior blindada con medidores segmentados de atributos (VEL / BLI / POD)

var slot_idx: int = 0
var tag_text: String = "P1"
var device_type: String = "empty"
var device_label: String = ""
var character_id: String = ""
var is_picked: bool = false
var is_random_hover: bool = false
var face_left: bool = false
var player_color: Color = Color(0.18, 0.58, 1.0, 1.0)
var team_color: Color = Color(0.18, 0.58, 1.0, 1.0)
var char_data: Dictionary = {}

static var _pedestal_tex_cache: Texture2D = null
static var _preview_frames_cache: Dictionary = {}
static var _lock_anims_loaded: Dictionary = {}

var _sprite_frames: SpriteFrames = null
var _loaded_frames_cid: String = ""
var _pedestal_tex: Texture2D = null
var _plate_sb: StyleBoxFlat = null
var _head_badge_sb: StyleBoxFlat = null
var _last_compact_applied: int = -1
var _last_ui_sig: String = ""
var _anim_name: String = "idle"
var _anim_frame: int = 0
var _anim_accum: float = 0.0
var _anim_hold_timer: float = 0.0
var _lock_phase: String = ""
var _lock_fx_timer: float = 0.0
var _summon_flash: float = 0.0
var _time: float = 0.0
var _ambient_spark_cd: float = 0.0
var _sparks: Array[Dictionary] = []

var _nameplate: PanelContainer = null
var _accent_left: ColorRect = null
var _top_glow_bar: ColorRect = null
var _slot_dev_lbl: Label = null
var _faction_lbl: Label = null
var _fighter_name_lbl: Label = null
var _ready_chip: Label = null
var _subtitle_lbl: Label = null
var _stat_vel_fill: ColorRect = null
var _stat_bli_fill: ColorRect = null
var _stat_pod_fill: ColorRect = null
var _stats_box: HBoxContainer = null
var _empty_hint_lbl: Label = null
var _vb_plate: VBoxContainer = null
var _stat_tracks: Array[Control] = []
var _stat_labels: Array[Label] = []

var _compact_mode: bool = false
var effective_team: String = ""
var is_waiting_rebind: bool = false

var _head_badge: PanelContainer = null
var _head_badge_lbl: Label = null


static func _add_dir_frames(sf: SpriteFrames, anim_name: StringName, dir_path: String, max_idx: int, fps: float, loop_anim: bool, min_idx: int = 0) -> bool:
	if not sf.has_animation(anim_name):
		sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop_anim)
	var added: int = 0
	for i in range(min_idx, max_idx + 1):
		var fpath: String = "%s/frame_%03d.png" % [dir_path, i]
		if ResourceLoader.exists(fpath):
			var tex := load(fpath) as Texture2D
			if tex != null:
				sf.add_frame(anim_name, tex)
				added += 1
	return added > 0


static func get_preview_frames(char_id: String) -> SpriteFrames:
	if char_id.is_empty():
		return null
	if _preview_frames_cache.has(char_id):
		return _preview_frames_cache[char_id] as SpriteFrames
	var sf := SpriteFrames.new()
	var base_dir: String = "res://assets/characters/%s" % char_id
	var ok: bool = _add_dir_frames(sf, &"idle", base_dir + "/idle", 8, 9.0, true, 0)
	if not ok:
		var cfg: Dictionary = GameConfig.get_character(char_id)
		var res_path: String = String(cfg.get("sprite_frames", ""))
		if not res_path.is_empty():
			sf = load(res_path) as SpriteFrames
	_preview_frames_cache[char_id] = sf
	return sf


static func ensure_lock_in_frames(char_id: String) -> SpriteFrames:
	var sf: SpriteFrames = get_preview_frames(char_id)
	if sf == null or bool(_lock_anims_loaded.get(char_id, false)):
		return sf
	var base_dir: String = "res://assets/characters/%s" % char_id
	if char_id == "fugitivo_03":
		_add_dir_frames(sf, &"front_flip", base_dir + "/front_flip", 6, 16.0, false, 0)
		_add_dir_frames(sf, &"land", base_dir + "/jump", 8, 12.0, false, 6)
	elif char_id == "fugitivo_01" or char_id == "centinela_03":
		_add_dir_frames(sf, &"attack_kick", base_dir + "/flying_kick", 6, 14.0, false, 0)
	else:
		_add_dir_frames(sf, &"attack_heavy", base_dir + "/cross_punch", 6, 13.0, false, 0)
	_lock_anims_loaded[char_id] = true
	return sf


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _pedestal_tex_cache == null:
		_pedestal_tex_cache = load("res://assets/ui/pixel/pedestal_base.png") as Texture2D
	_pedestal_tex = _pedestal_tex_cache
	_build_ui()
	resized.connect(_apply_responsive_plate_layout)
	call_deferred("_apply_responsive_plate_layout")


func set_compact_mode(compact: bool) -> void:
	_compact_mode = compact
	if is_inside_tree():
		_apply_responsive_plate_layout()
		_refresh_plate_ui()


func _build_ui() -> void:
	# 1. Insignia flotante sobre la cabeza
	_head_badge = PanelContainer.new()
	_head_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head_badge.z_index = 4
	_head_badge_sb = StyleBoxFlat.new()
	_head_badge_sb.content_margin_left = 9
	_head_badge_sb.content_margin_right = 9
	_head_badge_sb.content_margin_top = 2
	_head_badge_sb.content_margin_bottom = 2
	_head_badge_sb.border_width_left = 2
	_head_badge_sb.border_width_right = 2
	_head_badge_sb.border_width_top = 2
	_head_badge_sb.border_width_bottom = 2
	_head_badge_sb.shadow_color = Color(0.02, 0.015, 0.05, 0.95)
	_head_badge_sb.shadow_size = 1
	_head_badge_sb.shadow_offset = Vector2(2, 2)
	_head_badge.add_theme_stylebox_override("panel", _head_badge_sb)
	add_child(_head_badge)

	_head_badge_lbl = Label.new()
	_head_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head_badge_lbl.add_theme_font_size_override("font_size", 11)
	_head_badge_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	_head_badge_lbl.add_theme_constant_override("outline_size", 4)
	_head_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head_badge.add_child(_head_badge_lbl)

	# 2. Placa inferior blindada estilo Brawlhalla / Arcade MechaPunk
	_nameplate = PanelContainer.new()
	_nameplate.clip_contents = true
	_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate.anchor_left = 0.0
	_nameplate.anchor_right = 1.0
	_nameplate.anchor_top = 1.0
	_nameplate.anchor_bottom = 1.0
	_nameplate.offset_left = 4.0
	_nameplate.offset_right = -4.0
	_nameplate.offset_top = -96.0
	_nameplate.offset_bottom = -2.0
	_nameplate.z_index = 5
	_plate_sb = StyleBoxFlat.new()
	_plate_sb.content_margin_left = 0
	_plate_sb.content_margin_right = 0
	_plate_sb.content_margin_top = 0
	_plate_sb.content_margin_bottom = 0
	_plate_sb.border_width_left = 3
	_plate_sb.border_width_right = 3
	_plate_sb.border_width_top = 3
	_plate_sb.border_width_bottom = 3
	_plate_sb.shadow_color = Color(0.02, 0.015, 0.05, 0.95)
	_plate_sb.shadow_size = 1
	_plate_sb.shadow_offset = Vector2(3, 3)
	_nameplate.add_theme_stylebox_override("panel", _plate_sb)
	add_child(_nameplate)

	var inner := Control.new()
	inner.clip_contents = true
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate.add_child(inner)

	_top_glow_bar = ColorRect.new()
	_top_glow_bar.anchor_left = 0.0
	_top_glow_bar.anchor_right = 1.0
	_top_glow_bar.anchor_top = 0.0
	_top_glow_bar.anchor_bottom = 0.0
	_top_glow_bar.offset_bottom = 4.0
	_top_glow_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_top_glow_bar)

	_accent_left = ColorRect.new()
	_accent_left.anchor_left = 0.0
	_accent_left.anchor_right = 0.0
	_accent_left.anchor_top = 0.0
	_accent_left.anchor_bottom = 1.0
	_accent_left.offset_top = 4.0
	_accent_left.offset_right = 6.0
	_accent_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_accent_left)

	# Remaches pixel-art en las esquinas de la placa
	for c_pos in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0)]:
		var rivet := ColorRect.new()
		rivet.anchor_left = c_pos.x
		rivet.anchor_right = c_pos.x
		rivet.anchor_top = c_pos.y
		rivet.anchor_bottom = c_pos.y
		rivet.offset_left = 2.0 if c_pos.x < 0.5 else -6.0
		rivet.offset_right = 6.0 if c_pos.x < 0.5 else -2.0
		rivet.offset_top = 2.0 if c_pos.y < 0.5 else -6.0
		rivet.offset_bottom = 6.0 if c_pos.y < 0.5 else -2.0
		rivet.color = Color(0.58, 0.68, 0.82, 0.72)
		rivet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(rivet)

	var vb := VBoxContainer.new()
	vb.anchor_left = 0.0
	vb.anchor_right = 1.0
	vb.anchor_top = 0.0
	vb.anchor_bottom = 1.0
	vb.offset_left = 12.0
	vb.offset_top = 7.0
	vb.offset_right = -9.0
	vb.offset_bottom = -5.0
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(vb)
	_vb_plate = vb

	# Fila 1: Dispositivo + Facción
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 4)
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(row1)

	_slot_dev_lbl = Label.new()
	_slot_dev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slot_dev_lbl.clip_text = true
	_slot_dev_lbl.add_theme_font_size_override("font_size", 9)
	_slot_dev_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_child(_slot_dev_lbl)

	_faction_lbl = Label.new()
	_faction_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	_faction_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_faction_lbl.add_theme_font_size_override("font_size", 9)
	_faction_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_child(_faction_lbl)

	# Fila 2: Nombre del Luchador + Estado LISTO
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 4)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(row2)

	_fighter_name_lbl = Label.new()
	_fighter_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fighter_name_lbl.clip_text = true
	_fighter_name_lbl.add_theme_font_size_override("font_size", 15)
	_fighter_name_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	_fighter_name_lbl.add_theme_constant_override("outline_size", 3)
	_fighter_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.add_child(_fighter_name_lbl)

	_ready_chip = Label.new()
	_ready_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	_ready_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ready_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ready_chip.add_theme_font_size_override("font_size", 10)
	_ready_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.add_child(_ready_chip)

	# Fila 3: Subtítulo
	_subtitle_lbl = Label.new()
	_subtitle_lbl.clip_text = true
	_subtitle_lbl.add_theme_font_size_override("font_size", 9)
	_subtitle_lbl.modulate = Color(0.76, 0.85, 0.94, 0.94)
	_subtitle_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_subtitle_lbl)

	# Fila 4: Barras segmentadas de estadísticas (VEL / BLI / POD)
	_stats_box = HBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 6)
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_stats_box)

	_stat_vel_fill = _add_stat_meter(_stats_box, "VEL", Color(0.24, 0.90, 1.0, 1.0))
	_stat_bli_fill = _add_stat_meter(_stats_box, "BLI", Color(1.0, 0.82, 0.24, 1.0))
	_stat_pod_fill = _add_stat_meter(_stats_box, "POD", Color(1.0, 0.32, 0.40, 1.0))

	_empty_hint_lbl = Label.new()
	_empty_hint_lbl.visible = false
	_empty_hint_lbl.text = "CONECTA UN MANDO PARA UNIRSE"
	_empty_hint_lbl.clip_text = true
	_empty_hint_lbl.add_theme_font_size_override("font_size", 9)
	_empty_hint_lbl.modulate = Color(0.66, 0.76, 0.88, 0.88)
	_empty_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_empty_hint_lbl)


func _add_stat_meter(parent: HBoxContainer, code: String, bar_col: Color) -> ColorRect:
	var cell := HBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 3)
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cell)

	var lbl := Label.new()
	lbl.text = code
	lbl.set_meta("full_code", code)
	lbl.set_meta("short_code", code.substr(0, 1))
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.modulate = Color(0.82, 0.90, 0.98, 0.95)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(lbl)
	_stat_labels.append(lbl)

	var track := Control.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.custom_minimum_size = Vector2(22, 10)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(track)
	_stat_tracks.append(track)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.045, 0.09, 0.98)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(bg)

	var fill := ColorRect.new()
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_bottom = 1.0
	fill.anchor_right = 0.7
	fill.offset_left = 1.0
	fill.offset_top = 1.0
	fill.offset_bottom = -1.0
	fill.color = bar_col
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)

	# Divisiones pixel-art en 10 bloques discretos
	for seg_i in range(1, 10):
		var tick := ColorRect.new()
		var frac: float = float(seg_i) * 0.10
		tick.anchor_left = frac
		tick.anchor_right = frac
		tick.anchor_top = 0.0
		tick.anchor_bottom = 1.0
		tick.offset_right = 2.0
		tick.color = Color(0.02, 0.025, 0.06, 0.96)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(tick)

	return fill


func update_state(
	p_slot_idx: int,
	p_tag: String,
	p_device_type: String,
	p_device_label: String,
	p_char_id: String,
	p_is_picked: bool,
	p_is_random_hover: bool,
	p_face_left: bool,
	p_player_color: Color,
	p_effective_team: String = "",
	p_is_waiting_rebind: bool = false
) -> void:
	var ui_sig: String = "%d|%s|%s|%s|%s|%d|%d|%d|%s|%s|%d" % [
		p_slot_idx, p_tag, p_device_type, p_device_label, p_char_id,
		1 if p_is_picked else 0, 1 if p_is_random_hover else 0, 1 if p_face_left else 0,
		p_player_color.to_html(true), p_effective_team, 1 if p_is_waiting_rebind else 0
	]
	if ui_sig == _last_ui_sig and (p_device_type == "empty" or (p_is_random_hover and not p_is_picked) or (_loaded_frames_cid == p_char_id and _sprite_frames != null)):
		return
	_last_ui_sig = ui_sig

	var prev_cid: String = character_id
	var prev_random: bool = is_random_hover
	var prev_picked: bool = is_picked

	slot_idx = p_slot_idx
	tag_text = p_tag
	device_type = p_device_type
	device_label = p_device_label
	character_id = p_char_id
	is_picked = p_is_picked
	is_random_hover = p_is_random_hover
	face_left = p_face_left
	player_color = p_player_color
	effective_team = p_effective_team
	is_waiting_rebind = p_is_waiting_rebind

	var is_empty: bool = (device_type == "empty")

	if is_empty:
		char_data = {}
		team_color = Color(0.42, 0.50, 0.62, 1.0)
		_sprite_frames = null
		_loaded_frames_cid = ""
		_lock_phase = ""
	elif is_random_hover and not is_picked:
		char_data = {}
		team_color = Color(1.0, 0.84, 0.24, 1.0)
		if not prev_random:
			_summon_flash = 0.30
			_lock_phase = ""
	else:
		char_data = GameConfig.get_character(character_id)
		var raw_fac: String = String(char_data.get("faction", "fugitives"))
		if effective_team == "":
			team_color = player_color
		elif raw_fac == "special" and (effective_team == "fugitives" or effective_team == "security"):
			team_color = GameConfig.get_faction_color(effective_team)
		else:
			team_color = GameConfig.get_faction_color(effective_team)
		if _loaded_frames_cid != character_id:
			_loaded_frames_cid = character_id
			_sprite_frames = get_preview_frames(character_id)
			_anim_name = "idle"
			_anim_frame = 0
			_anim_accum = 0.0
			_anim_hold_timer = 0.0
			if _lock_phase == "":
				_summon_flash = 0.34
		if prev_cid != character_id and not is_picked:
			_lock_phase = ""
		if prev_picked and not is_picked:
			_lock_phase = ""
			_anim_name = "idle"
			_anim_frame = 0
			_anim_accum = 0.0
			_anim_hold_timer = 0.0

	_refresh_plate_ui()
	queue_redraw()


func play_lock_in_animation() -> void:
	if device_type == "empty":
		return
	_sprite_frames = ensure_lock_in_frames(character_id)
	if _sprite_frames == null:
		return
	_lock_fx_timer = 0.88
	_summon_flash = 0.42
	_anim_frame = 0
	_anim_accum = 0.0
	_anim_hold_timer = 0.0

	if character_id == "fugitivo_03":
		_lock_phase = "flip"
		_anim_name = "front_flip" if _sprite_frames.has_animation("front_flip") else "attack_kick"
		AudioManager.play_sfx("double_jump", -4.0, 0.05)
	elif character_id == "fugitivo_01" or character_id == "centinela_03":
		_lock_phase = "kick"
		_anim_name = "attack_kick" if _sprite_frames.has_animation("attack_kick") else "attack_heavy"
		AudioManager.play_sfx("dash", -5.5, 0.06)
		AudioManager.play_sfx("punch_swing", -3.0, 0.05)
	else:
		_lock_phase = "heavy"
		_anim_name = "attack_heavy" if _sprite_frames.has_animation("attack_heavy") else "attack_kick"
		AudioManager.play_sfx("punch_swing", -2.5, 0.05)

	_spawn_burst_sparks(20)
	queue_redraw()


func _spawn_burst_sparks(count: int) -> void:
	var w: float = maxf(size.x, 220.0)
	var h: float = maxf(size.y, 320.0)
	var cx: float = w * 0.5
	var top_y: float = h - 176.0
	var rx: float = clampf(w * 0.34, 68.0, 102.0)

	for i in range(count):
		var ang: float = randf() * TAU
		var r_frac: float = randf_range(0.35, 1.05)
		var sx: float = cx + cos(ang) * rx * r_frac
		var sy: float = top_y + sin(ang) * rx * 0.24 * r_frac
		_sparks.append({
			"pos": Vector2(sx, sy),
			"vel": Vector2(cos(ang) * randf_range(18.0, 62.0), -randf_range(75.0, 210.0)),
			"size": randf_range(3.5, 7.0),
			"life": 0.0,
			"max_life": randf_range(0.38, 0.78),
			"col": Color(1.0, 0.96, 0.72, 1.0) if (i % 3 == 0) else player_color,
		})


func _is_compact_plate() -> bool:
	return _compact_mode or (size.x > 10.0 and size.x < 235.0)


func _apply_responsive_plate_layout() -> void:
	if not is_instance_valid(_vb_plate):
		return
	var compact: bool = _is_compact_plate()
	var compact_i: int = 1 if compact else 0
	if compact_i == _last_compact_applied:
		return
	_last_compact_applied = compact_i
	_vb_plate.offset_left = 10.0 if compact else 12.0
	_vb_plate.offset_right = -6.0 if compact else -9.0
	_vb_plate.offset_top = 6.0 if compact else 7.0
	_vb_plate.offset_bottom = -4.0 if compact else -5.0
	_vb_plate.add_theme_constant_override("separation", 2 if compact else 3)

	_slot_dev_lbl.add_theme_font_size_override("font_size", 8 if compact else 9)
	_faction_lbl.add_theme_font_size_override("font_size", 8 if compact else 9)
	_fighter_name_lbl.add_theme_font_size_override("font_size", 11 if compact else 15)
	_ready_chip.add_theme_font_size_override("font_size", 8 if compact else 10)
	_subtitle_lbl.add_theme_font_size_override("font_size", 8 if compact else 9)
	_stats_box.add_theme_constant_override("separation", 4 if compact else 6)

	for lbl in _stat_labels:
		if is_instance_valid(lbl):
			lbl.add_theme_font_size_override("font_size", 7 if compact else 8)
			lbl.text = String(lbl.get_meta("short_code")) if compact else String(lbl.get_meta("full_code"))
	for tr in _stat_tracks:
		if is_instance_valid(tr):
			tr.custom_minimum_size = Vector2(18, 9) if compact else Vector2(36, 10)


func _refresh_plate_ui() -> void:
	if _nameplate == null:
		return
	_apply_responsive_plate_layout()
	var compact: bool = _is_compact_plate()

	var is_empty: bool = (device_type == "empty")
	if _plate_sb != null:
		if is_empty:
			_plate_sb.bg_color = Color(0.032, 0.046, 0.078, 0.82)
			_plate_sb.border_color = Color(0.26, 0.34, 0.44, 0.72)
		elif is_picked:
			_plate_sb.bg_color = Color(0.04 + player_color.r * 0.10, 0.055 + player_color.g * 0.09, 0.095 + player_color.b * 0.11, 0.96)
			_plate_sb.border_color = player_color
		else:
			_plate_sb.bg_color = Color(0.04, 0.058, 0.098, 0.92)
			_plate_sb.border_color = Color(player_color.r, player_color.g, player_color.b, 0.62)

	_top_glow_bar.color = Color(0.32, 0.40, 0.52, 0.7) if is_empty else (player_color if is_picked else Color(player_color.r, player_color.g, player_color.b, 0.75))
	_accent_left.color = team_color

	if is_empty:
		if _head_badge_sb != null:
			_head_badge_sb.bg_color = Color(0.05, 0.07, 0.11, 0.84)
			_head_badge_sb.border_color = Color(0.42, 0.50, 0.62, 0.78)
		_head_badge_lbl.text = "%s · LIBRE" % tag_text
		_head_badge_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92, 0.9))
	elif is_picked:
		if _head_badge_sb != null:
			_head_badge_sb.bg_color = player_color
			_head_badge_sb.border_color = Color(0.04, 0.04, 0.08, 0.96)
		_head_badge_lbl.text = "%s · LISTO ✓" % ("IA" if device_type == "ai" else tag_text)
		_head_badge_lbl.add_theme_color_override("font_color", Color.WHITE)
	else:
		if _head_badge_sb != null:
			_head_badge_sb.bg_color = Color(0.045, 0.068, 0.115, 0.96)
			_head_badge_sb.border_color = player_color
		_head_badge_lbl.text = "▼ %s" % tag_text
		_head_badge_lbl.add_theme_color_override("font_color", player_color.lerp(Color.WHITE, 0.25))

	if is_empty:
		_slot_dev_lbl.text = "%s · SIN CONECTAR" % tag_text
		_slot_dev_lbl.modulate = Color(0.74, 0.80, 0.88, 0.9)
		_faction_lbl.text = "ESPERA"
		_faction_lbl.modulate = Color(0.55, 0.64, 0.76, 0.85)
		_fighter_name_lbl.text = "ESPACIO LIBRE"
		_fighter_name_lbl.modulate = Color(0.68, 0.76, 0.86, 0.9)
		_ready_chip.text = ""
		_subtitle_lbl.text = "Pulsa un botón o conecta mando"
		_stats_box.visible = false
		_empty_hint_lbl.visible = true
		return

	_empty_hint_lbl.visible = false
	if is_waiting_rebind and device_type == "keyboard":
		_head_badge_lbl.text = "%s · ESPERA MANDO" % tag_text
		_slot_dev_lbl.text = "%s · %s" % [tag_text, "ESP. MANDO" if compact else "ESPERANDO MANDO..."]
		_slot_dev_lbl.modulate = Color(1.0, 0.86, 0.28, 1.0)
	else:
		var dev_shown: String = device_label
		if compact:
			if dev_shown.begins_with("MANDO "):
				dev_shown = dev_shown.replace("MANDO ", "M")
			elif dev_shown == "TECLADO":
				dev_shown = "KB"
			elif dev_shown == "CPU IA":
				dev_shown = "IA"
		_slot_dev_lbl.text = "%s · %s" % [tag_text, dev_shown]
		_slot_dev_lbl.modulate = player_color.lerp(Color.WHITE, 0.22)

	if is_random_hover and not is_picked:
		_faction_lbl.text = "AZAR" if compact else "SORPRESA"
		_faction_lbl.modulate = Color(1.0, 0.86, 0.28, 1.0)
		_fighter_name_lbl.text = "ALEATORIO [?]"
		_fighter_name_lbl.modulate = Color(1.0, 0.94, 0.56, 1.0)
		_ready_chip.text = "?" if compact else "ELIGE AZAR"
		_ready_chip.modulate = Color(1.0, 0.86, 0.28, 1.0)
		_subtitle_lbl.text = "Luchador válido al azar"
		_stats_box.visible = false
		return

	_stats_box.visible = true
	var raw_fac: String = String(char_data.get("faction", "fugitives"))
	var fac_txt: String = String(char_data.get("faction_label", ""))
	var fac_col: Color = team_color.lerp(Color.WHITE, 0.18)
	if effective_team == "":
		if raw_fac == "special":
			fac_txt = "ESP.·?" if compact else "ESPECIAL · ?"
			fac_col = Color(1.0, 0.78, 0.22, 1.0)
		else:
			fac_txt = "BANDO:?" if compact else "BANDO: ?"
			fac_col = player_color.lerp(Color.WHITE, 0.28)
	elif raw_fac == "special":
		if effective_team == "fugitives" or effective_team == "security":
			var is_reb: bool = (effective_team == "fugitives")
			fac_txt = ("ESP·REB" if is_reb else "ESP·GUA") if compact else ("ESPECIAL · REBELDES" if is_reb else "ESPECIAL · GUARDIAS")
			fac_col = GameConfig.get_faction_color(effective_team).lerp(Color.WHITE, 0.20)
		else:
			fac_txt = "ESP." if compact else "ESPECIAL"
			fac_col = Color(1.0, 0.78, 0.22, 1.0)
	elif compact:
		if fac_txt == "REBELDES":
			fac_txt = "REB."
		elif fac_txt == "GUARDIAS":
			fac_txt = "GUA."
	_faction_lbl.text = fac_txt
	_faction_lbl.modulate = fac_col
	_fighter_name_lbl.text = String(char_data.get("name", ""))
	_fighter_name_lbl.modulate = Color.WHITE if is_picked else Color(0.90, 0.95, 1.0, 0.94)
	_ready_chip.text = ("✓" if is_picked else "...") if compact else ("✓ LISTO" if is_picked else "ELIGE...")
	_ready_chip.modulate = Color(0.28, 0.98, 0.58, 1.0) if is_picked else Color(1.0, 0.86, 0.30, 0.95)
	_subtitle_lbl.text = String(char_data.get("subtitle", ""))

	_stat_vel_fill.anchor_right = clampf(float(char_data.get("stat_speed", 70)) / 100.0, 0.1, 1.0)
	_stat_bli_fill.anchor_right = clampf(float(char_data.get("stat_weight", 70)) / 100.0, 0.1, 1.0)
	_stat_pod_fill.anchor_right = clampf(float(char_data.get("stat_power", 70)) / 100.0, 0.1, 1.0)


func _process(delta: float) -> void:
	_time += delta

	if _summon_flash > 0.0:
		_summon_flash = maxf(0.0, _summon_flash - delta * 1.9)
	if _lock_fx_timer > 0.0:
		_lock_fx_timer = maxf(0.0, _lock_fx_timer - delta)

	if is_picked and device_type != "empty":
		_ambient_spark_cd -= delta
		if _ambient_spark_cd <= 0.0:
			_ambient_spark_cd = randf_range(0.16, 0.32)
			var w: float = maxf(size.x, 200.0)
			var h: float = maxf(size.y, 300.0)
			var rx: float = clampf(w * 0.32, 64.0, 96.0)
			var ang: float = randf() * TAU
			_sparks.append({
				"pos": Vector2(w * 0.5 + cos(ang) * rx * randf_range(0.55, 1.02), h - 176.0 + sin(ang) * rx * 0.22),
				"vel": Vector2(randf_range(-8.0, 8.0), -randf_range(38.0, 84.0)),
				"size": randf_range(2.5, 4.2),
				"life": 0.0,
				"max_life": randf_range(0.55, 0.92),
				"col": player_color,
			})

	for i in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[i]
		sp["life"] = float(sp["life"]) + delta
		if float(sp["life"]) >= float(sp["max_life"]):
			_sparks.remove_at(i)
			continue
		var v: Vector2 = sp["vel"]
		v.x *= maxf(0.0, 1.0 - delta * 2.5)
		sp["vel"] = v
		sp["pos"] = (sp["pos"] as Vector2) + v * delta

	if _sprite_frames != null and _sprite_frames.has_animation(_anim_name):
		var frame_count: int = _sprite_frames.get_frame_count(_anim_name)
		if frame_count > 0:
			if _anim_hold_timer > 0.0:
				_anim_hold_timer = maxf(0.0, _anim_hold_timer - delta)
			else:
				var fps: float = _get_playback_fps()
				_anim_accum += delta * fps
				while _anim_accum >= 1.0:
					_anim_accum -= 1.0
					_advance_frame(frame_count)

	if _head_badge != null:
		var bw: float = _head_badge.get_combined_minimum_size().x
		var bh: float = _head_badge.get_combined_minimum_size().y
		var bob: float = sin(_time * 4.2 + float(slot_idx) * 1.4) * (2.5 if not is_picked else 1.2)
		var top_pad: float = maxf(2.0, (size.y - 176.0) - 208.0)
		_head_badge.position = Vector2((size.x - bw) * 0.5, top_pad + bob)
		_head_badge.size = Vector2(bw, bh)

	queue_redraw()


func _get_playback_fps() -> float:
	if _lock_phase == "kick":
		return 12.5
	if _lock_phase == "heavy":
		return 11.5
	if _lock_phase == "flip":
		return 13.5
	if _lock_phase == "flip_land":
		return 11.0
	if _sprite_frames != null and _sprite_frames.has_animation(_anim_name):
		return maxf(6.0, float(_sprite_frames.get_animation_speed(_anim_name)))
	return 9.0


func _advance_frame(frame_count: int) -> void:
	if _lock_phase == "":
		_anim_frame = (_anim_frame + 1) % frame_count
		return

	if _anim_frame + 1 < frame_count:
		_anim_frame += 1
		if _lock_phase == "kick" and _anim_frame == 3:
			_anim_hold_timer = 0.14
			_spawn_burst_sparks(10)
		elif _lock_phase == "heavy" and _anim_frame == 4:
			_anim_hold_timer = 0.16
			_spawn_burst_sparks(12)
	else:
		if _lock_phase == "flip" and _sprite_frames != null and _sprite_frames.has_animation("land"):
			_lock_phase = "flip_land"
			_anim_name = "land"
			_anim_frame = 0
			_anim_accum = 0.0
			_spawn_burst_sparks(14)
		else:
			_lock_phase = ""
			_anim_name = "idle"
			_anim_frame = 0
			_anim_accum = 0.0


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 40.0 or h < 120.0:
		return

	var cx: float = w * 0.5
	var plate_top: float = h - 96.0
	var rx: float = clampf(w * 0.34, 68.0, 104.0)
	var ped_w: float = clampf(rx * 2.15, 160.0, minf(w - 14.0, 224.0))
	var ped_h: float = ped_w * (float(_pedestal_tex.get_height()) / float(_pedestal_tex.get_width())) if _pedestal_tex != null else (rx * 1.25)
	var pedestal_top_y: float = plate_top - clampf(ped_h * 0.57, 68.0, 88.0)
	var ry: float = clampf(rx * 0.24, 16.0, 25.0)
	var is_empty: bool = (device_type == "empty")
	var accent: Color = Color(0.36, 0.44, 0.56, 1.0) if is_empty else (Color(1.0, 0.84, 0.24, 1.0) if (is_random_hover and not is_picked) else player_color)
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.8 + float(slot_idx) * 1.1)

	# 1. Marco holográfico táctico + cono de proyección detrás del luchador
	var frame_h: float = minf(206.0, pedestal_top_y - 6.0)
	var frame_left: float = cx - ped_w * 0.47
	var frame_right: float = cx + ped_w * 0.47
	var frame_top: float = pedestal_top_y - frame_h
	if not is_empty:
		var back_cols := PackedColorArray([
			Color(accent.r * 0.14, accent.g * 0.14, accent.b * 0.18, 0.0),
			Color(accent.r * 0.14, accent.g * 0.14, accent.b * 0.18, 0.0),
			Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.28, 0.34 if is_picked else 0.18),
			Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.28, 0.34 if is_picked else 0.18),
		])
		draw_polygon(
			PackedVector2Array([Vector2(frame_left, frame_top), Vector2(frame_right, frame_top), Vector2(frame_right, pedestal_top_y), Vector2(frame_left, pedestal_top_y)]),
			back_cols
		)

		var beam_alpha: float = (0.20 if is_picked else 0.09) + _lock_fx_timer * 0.22 + _summon_flash * 0.14
		var beam_pts := PackedVector2Array([
			Vector2(cx - rx * 0.72, pedestal_top_y),
			Vector2(cx + rx * 0.72, pedestal_top_y),
			Vector2(cx + rx * 1.02, frame_top),
			Vector2(cx - rx * 1.02, frame_top),
		])
		var beam_cols := PackedColorArray([
			Color(accent.r, accent.g, accent.b, beam_alpha),
			Color(accent.r, accent.g, accent.b, beam_alpha),
			Color(accent.r, accent.g, accent.b, 0.0),
			Color(accent.r, accent.g, accent.b, 0.0),
		])
		draw_polygon(beam_pts, beam_cols)

		# Líneas de escaneo holográfico ascendentes
		var scan_step: float = 18.0
		var scan_shift: float = fmod(_time * 24.0, scan_step)
		var sy: float = pedestal_top_y - scan_shift
		while sy > frame_top + 12.0:
			var t_h: float = (pedestal_top_y - sy) / maxf(1.0, frame_h)
			var line_a: float = (1.0 - t_h) * (0.24 if is_picked else 0.11)
			draw_line(Vector2(frame_left + 10.0, sy), Vector2(frame_right - 10.0, sy), Color(accent.r, accent.g, accent.b, line_a), 1.0)
			sy -= scan_step

		# Rieles laterales verticales cuando el luchador está confirmado
		if is_picked:
			draw_line(Vector2(frame_left + 3.0, frame_top + 22.0), Vector2(frame_left + 3.0, pedestal_top_y - 10.0), Color(accent.r, accent.g, accent.b, 0.42 + 0.16 * pulse), 2.0)
			draw_line(Vector2(frame_right - 3.0, frame_top + 22.0), Vector2(frame_right - 3.0, pedestal_top_y - 10.0), Color(accent.r, accent.g, accent.b, 0.42 + 0.16 * pulse), 2.0)

	# Escuadras pixel-art del marco superior
	var brk_col := Color(accent.r, accent.g, accent.b, 0.28 if is_empty else (0.94 if is_picked else 0.56))
	var leg: float = 14.0
	draw_polyline(PackedVector2Array([Vector2(frame_left, frame_top + leg), Vector2(frame_left, frame_top), Vector2(frame_left + leg, frame_top)]), brk_col, 2.0)
	draw_polyline(PackedVector2Array([Vector2(frame_right - leg, frame_top), Vector2(frame_right, frame_top), Vector2(frame_right, frame_top + leg)]), brk_col, 2.0)

	# 2. Plataforma pixel-art armada del pedestal
	if _pedestal_tex != null:
		var ped_rect := Rect2(cx - ped_w * 0.5, pedestal_top_y - ped_h * 0.365, ped_w, ped_h)
		var ped_mod := Color(0.62, 0.68, 0.78, 0.72) if is_empty else Color.WHITE
		draw_texture_rect(_pedestal_tex, ped_rect, false, ped_mod)
		# Resplandor de energía lateral en rendijas sobre la base
		var trim_a: float = 0.12 if is_empty else (0.72 if is_picked else 0.36)
		draw_rect(Rect2(cx - 12.0, ped_rect.position.y + ped_h * 0.72, 24.0, 3.0), Color(accent.r, accent.g, accent.b, trim_a))
	else:
		_draw_filled_ellipse(Vector2(cx, pedestal_top_y + 9.0), rx * 1.04, ry * 1.08, Color(0.10, 0.14, 0.21, 1.0))
		_draw_filled_ellipse(Vector2(cx, pedestal_top_y + 4.5), rx * 1.04, ry * 1.04, Color(0.24, 0.32, 0.44, 1.0))

	# 3. Emisor holográfico coloreado dinámico sobre la plataforma
	var pad_rx: float = ped_w * 0.265
	var pad_ry: float = ped_h * 0.165
	var glow_a: float = 0.18 if is_empty else ((0.58 + 0.14 * pulse) if is_picked else (0.32 + 0.08 * pulse))
	glow_a = minf(0.95, glow_a + _lock_fx_timer * 0.45)
	_draw_filled_ellipse(Vector2(cx, pedestal_top_y), pad_rx * 1.05, pad_ry * 1.05, Color(accent.r, accent.g, accent.b, glow_a))
	_draw_filled_ellipse(Vector2(cx, pedestal_top_y), pad_rx * 0.62, pad_ry * 0.60, Color(1.0, 1.0, 1.0, glow_a * 0.42))
	_draw_ellipse_outline(Vector2(cx, pedestal_top_y), pad_rx * 1.12, pad_ry * 1.12, Color(accent.r, accent.g, accent.b, 0.96 if is_picked else 0.68), 3.0 if is_picked else 2.0)

	if not is_empty:
		for seg_k in range(4):
			var a0: float = _time * 1.25 + float(seg_k) * PI * 0.5
			_draw_ellipse_arc(Vector2(cx, pedestal_top_y), pad_rx * 0.86, pad_ry * 0.84, a0, a0 + 0.65, Color(1.0, 1.0, 1.0, 0.68 if is_picked else 0.34), 2.0)
			var a1: float = -_time * 0.85 + float(seg_k) * PI * 0.5
			_draw_ellipse_arc(Vector2(cx, pedestal_top_y), pad_rx * 1.24, pad_ry * 1.22, a1, a1 + 0.48, Color(accent.r, accent.g, accent.b, 0.72 if is_picked else 0.32), 2.0)

	if _lock_fx_timer > 0.0:
		var prog: float = 1.0 - clampf(_lock_fx_timer / 0.88, 0.0, 1.0)
		var ring1_s: float = lerpf(0.95, 1.75, prog)
		_draw_ellipse_outline(Vector2(cx, pedestal_top_y), pad_rx * ring1_s, pad_ry * ring1_s, Color(accent.r, accent.g, accent.b, (1.0 - prog) * 0.95), 4.0 * (1.0 - prog * 0.5))
		if prog < 0.72:
			var p2: float = prog / 0.72
			var ring2_s: float = lerpf(0.65, 1.45, p2)
			_draw_ellipse_outline(Vector2(cx, pedestal_top_y), pad_rx * ring2_s, pad_ry * ring2_s, Color(1.0, 0.98, 0.85, (1.0 - p2) * 0.85), 2.5)

	# 4. Sombra de contacto + Personaje animado sobre el pedestal
	if is_empty:
		var q_bob: float = sin(_time * 2.8 + float(slot_idx)) * 5.0
		_draw_filled_ellipse(Vector2(cx, pedestal_top_y), rx * 0.34, ry * 0.32, Color(0.02, 0.04, 0.07, 0.48))
		draw_arc(Vector2(cx, pedestal_top_y - 76.0 + q_bob), 34.0, 0.0, TAU, 24, Color(0.45, 0.58, 0.74, 0.38 + 0.14 * pulse), 2.5)
		draw_line(Vector2(cx - 14.0, pedestal_top_y - 76.0 + q_bob), Vector2(cx + 14.0, pedestal_top_y - 76.0 + q_bob), Color(0.55, 0.68, 0.84, 0.45), 3.0)
		draw_line(Vector2(cx, pedestal_top_y - 90.0 + q_bob), Vector2(cx, pedestal_top_y - 62.0 + q_bob), Color(0.55, 0.68, 0.84, 0.45), 3.0)
	elif is_random_hover and not is_picked:
		var bob_r: float = sin(_time * 4.5) * 7.0
		var center_r := Vector2(cx, pedestal_top_y - 84.0 + bob_r)
		_draw_filled_ellipse(Vector2(cx, pedestal_top_y), rx * 0.40, ry * 0.36, Color(0.02, 0.03, 0.05, 0.55))
		var rot_a: float = _time * 1.4
		var oct_pts := PackedVector2Array()
		for k in range(6):
			var a: float = rot_a + float(k) * TAU / 6.0
			oct_pts.append(center_r + Vector2(cos(a) * 46.0, sin(a) * 46.0))
		draw_colored_polygon(oct_pts, Color(0.12, 0.10, 0.04, 0.72))
		oct_pts.append(oct_pts[0])
		draw_polyline(oct_pts, Color(1.0, 0.86, 0.28, 0.92), 3.0)
		var font: Font = get_theme_default_font()
		if font:
			draw_string(font, center_r + Vector2(-18.0, 18.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 36.0, 44, Color(1.0, 0.94, 0.52, 1.0))
	elif _sprite_frames != null and _sprite_frames.has_animation(_anim_name):
		var f_count: int = _sprite_frames.get_frame_count(_anim_name)
		if f_count > 0:
			var safe_f: int = clampi(_anim_frame, 0, f_count - 1)
			var tex: Texture2D = _sprite_frames.get_frame_texture(_anim_name, safe_f)
			if tex != null:
				var offsets := _get_lock_motion_offsets(safe_f, f_count)
				var hop_y: float = offsets.x
				var lunge_x: float = offsets.y
				var sq_scale: Vector2 = _get_lock_squash(safe_f, f_count)

				var sh_s: float = clampf(1.0 + hop_y / 110.0, 0.55, 1.05)
				_draw_filled_ellipse(Vector2(cx + lunge_x * 0.45, pedestal_top_y + 1.0), rx * 0.44 * sh_s, ry * 0.36 * sh_s, Color(0.01, 0.02, 0.04, 0.62))

				var sp_size: float = clampf(minf(w * 0.80, pedestal_top_y + 10.0), 146.0, 204.0)
				var sprite_center_y: float = pedestal_top_y - sp_size * 0.325 + hop_y
				var dir_sign: float = -1.0 if face_left else 1.0
				var draw_pos := Vector2(cx + lunge_x * dir_sign, sprite_center_y)

				var sprite_tint := Color.WHITE if is_picked else Color(1.0, 1.0, 1.0, 0.82)
				if _anim_hold_timer > 0.0:
					sprite_tint = Color(1.24, 1.24, 1.24, 1.0)
				elif _summon_flash > 0.0:
					var sf: float = 1.0 + _summon_flash * 0.55
					sprite_tint = Color(sf, sf, sf, sprite_tint.a)

				draw_set_transform(draw_pos, 0.0, Vector2(dir_sign * sq_scale.x, sq_scale.y))
				draw_texture_rect(tex, Rect2(-sp_size * 0.5, -sp_size * 0.5, sp_size, sp_size), false, sprite_tint)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Chispas ascendentes
	for sp in _sparks:
		var life: float = float(sp["life"])
		var max_l: float = float(sp["max_life"])
		var a: float = clampf(1.0 - (life / max_l), 0.0, 1.0)
		var c: Color = sp["col"]
		var sz: float = float(sp["size"]) * (0.55 + 0.45 * a)
		var p: Vector2 = sp["pos"]
		draw_rect(Rect2(p.x - sz * 0.5, p.y - sz * 0.5, sz, sz), Color(c.r, c.g, c.b, a))


func _get_lock_motion_offsets(frame_idx: int, frame_count: int) -> Vector2:
	if _lock_phase == "":
		return Vector2.ZERO
	var t: float = float(frame_idx) / maxf(1.0, float(frame_count - 1))
	if _lock_phase == "kick":
		return Vector2(-sin(t * PI) * 26.0, sin(t * PI) * 14.0)
	if _lock_phase == "heavy":
		return Vector2(0.0, 14.0 * sin(clampf((t - 0.15) / 0.85, 0.0, 1.0) * PI))
	if _lock_phase == "flip":
		return Vector2(-sin(t * PI) * 44.0, 0.0)
	return Vector2.ZERO


func _get_lock_squash(frame_idx: int, _frame_count: int) -> Vector2:
	if _lock_phase == "flip_land":
		return Vector2(1.12, 0.88) if frame_idx == 0 else Vector2(1.04, 0.96)
	if _anim_hold_timer > 0.0:
		return Vector2(1.08, 1.06)
	if _summon_flash > 0.0:
		var pop: float = 1.0 + _summon_flash * 0.14
		return Vector2(pop, pop)
	return Vector2.ONE


func _draw_filled_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs: int = 32
	for i in range(segs):
		var a: float = float(i) * TAU / float(segs)
		pts.append(Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var segs: int = 32
	for i in range(segs + 1):
		var a: float = float(i) * TAU / float(segs)
		pts.append(Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry))
	draw_polyline(pts, col, width, false)


func _draw_ellipse_arc(center: Vector2, rx: float, ry: float, a_start: float, a_end: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var segs: int = 10
	for i in range(segs + 1):
		var a: float = lerpf(a_start, a_end, float(i) / float(segs))
		pts.append(Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry))
	draw_polyline(pts, col, width, false)
