extends Control
class_name SmashFighterCard

## Tarjeta de jugador estilo Super Smash Bros. Ultimate (escalable de 2 a 6 jugadores en 3v3)
## - Retrato pixel art del robot con fondo de color del bando (Cian / Magenta)
## - Porcentaje gigante con contorno grueso, gradiente térmico (0% -> 300%) y sacudida + pop al recibir daño
## - Pulso luminoso dorado/bando cuando es Portador de la Tarjeta Maestra
## - Micro-barras limpias de Escudo y Dash / Estado IA + contador de KOs

@export var fighter_name: String = "FUGITIVO-01"
@export var faction_tag: String = "FUGITIVOS"
@export var team_color: Color = Color(0.18, 0.94, 1.0, 1.0)
@export var player_color: Color = Color(1.0, 0.24, 0.32, 1.0)
@export var portrait_tint: Color = Color.WHITE
@export var show_dash_bar: bool = true
@export var show_ai_status: bool = false

@onready var card_root: Control = $CardRoot
@onready var slash_bg: Polygon2D = $CardRoot/SlashBg
@onready var accent_bar: Polygon2D = $CardRoot/AccentBar
@onready var carrier_glow: Panel = $CardRoot/CarrierGlow
@onready var portrait: TextureRect = $CardRoot/PortraitMask/Portrait
@onready var name_label: Label = $CardRoot/NameLabel
@onready var faction_label: Label = $CardRoot/FactionLabel
@onready var pct_digits: Label = $CardRoot/PctBox/PctDigits
@onready var pct_symbol: Label = $CardRoot/PctBox/PctSymbol
@onready var shield_fill: ColorRect = $CardRoot/BottomStrips/ShieldTrack/ShieldFill
@onready var dash_track: ColorRect = $CardRoot/BottomStrips/DashTrack
@onready var dash_fill: ColorRect = $CardRoot/BottomStrips/DashTrack/DashFill
@onready var meta_label: Label = $CardRoot/MetaLabel

var _current_pct: float = 0.0
var _shake_timer: float = 0.0
var _shake_mag: float = 0.0
var _is_carrier: bool = false
var _pulse_time: float = 0.0
var _pop_tween: Tween = null
var _combo_panel: PanelContainer = null
var _combo_label: Label = null
var _combo_style: StyleBoxFlat = null
var _combo_tween: Tween = null
var _parry_badge_timer: float = 0.0
var _weapon_panel: PanelContainer = null
var _weapon_icon: TextureRect = null
var _weapon_label: Label = null
var _weapon_style: StyleBoxFlat = null


func _ready() -> void:
	name_label.text = fighter_name
	name_label.modulate = player_color.lerp(Color.WHITE, 0.35)
	faction_label.text = faction_tag
	faction_label.modulate = player_color
	accent_bar.color = player_color
	slash_bg.color = Color(player_color.r * 0.14 + 0.04, player_color.g * 0.14 + 0.05, player_color.b * 0.18 + 0.07, 0.92)
	portrait.modulate = portrait_tint
	shield_fill.color = player_color
	dash_track.visible = show_dash_bar
	carrier_glow.visible = false
	_ensure_combo_badge()
	_ensure_weapon_badge()
	set_instability(0.0, false)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _parry_badge_timer > 0.0:
		_parry_badge_timer = maxf(0.0, _parry_badge_timer - delta)
		if _parry_badge_timer <= 0.0 and is_instance_valid(_combo_panel):
			_hide_combo_badge()

	if _shake_timer > 0.0:
		_shake_timer -= delta
		var decay := clampf(_shake_timer / 0.25, 0.0, 1.0)
		card_root.position = Vector2(
			randf_range(-_shake_mag, _shake_mag) * decay,
			randf_range(-_shake_mag, _shake_mag) * decay
		)
	else:
		card_root.position = Vector2.ZERO

	if _is_carrier:
		carrier_glow.visible = true
		var a := 0.55 + 0.45 * sin(_pulse_time * 8.0)
		carrier_glow.modulate = Color(player_color.r, player_color.g, player_color.b, a)
	else:
		carrier_glow.visible = false


func set_compact_scale(s: float) -> void:
	custom_minimum_size = Vector2(265.0 * s, 110.0 * s)
	if card_root:
		card_root.scale = Vector2(s, s)


func configure_from_slot(slot_data: Dictionary, cfg: Dictionary) -> void:
	var dt := String(slot_data["device_type"])
	var slot_idx := int(slot_data["slot"])
	var tag := "CPU" if dt == "ai" else String(slot_data["tag"])
	fighter_name = "%s · %s" % [tag, String(cfg["name"])]
	var dev_short: String = "IA"
	if dt == "keyboard":
		dev_short = "TECLADO"
	elif dt == "joypad":
		dev_short = "MANDO %d" % (int(slot_data["joypad_id"]) + 1)
	elif dt == "any":
		dev_short = "TECLADO + MANDO"
	var eff_team: String = GameConfig.get_slot_effective_team(slot_data)
	var team_lbl: String = "REBELDES" if eff_team == "fugitives" else "GUARDIAS"
	faction_tag = "%s · %s" % [team_lbl, dev_short]
	team_color = GameConfig.get_faction_color(eff_team)
	player_color = GameConfig.get_slot_color(slot_idx)
	show_dash_bar = (dt != "ai")
	portrait_tint = cfg["tint"]

	var tex := load(String(cfg["portrait"])) as Texture2D
	if tex and portrait:
		portrait.texture = tex

	if name_label:
		name_label.text = fighter_name
		name_label.modulate = player_color.lerp(Color.WHITE, 0.35)
		faction_label.text = faction_tag
		faction_label.modulate = player_color
		accent_bar.color = player_color
		slash_bg.color = Color(player_color.r * 0.14 + 0.04, player_color.g * 0.14 + 0.05, player_color.b * 0.18 + 0.07, 0.92)
		portrait.modulate = portrait_tint
		shield_fill.color = player_color
		dash_track.visible = show_dash_bar
		if dt == "ai":
			set_meta_text("IA ACTIVA", Color(0.8, 0.86, 0.94))
		else:
			set_dash_cooldown(0.0, 1.5)


func configure_from_dict(cfg: Dictionary, allow_dash_bar: bool) -> void:
	fighter_name = String(cfg["name"])
	faction_tag = String(cfg["faction_label"])
	team_color = cfg["team_color"]
	player_color = team_color
	show_dash_bar = allow_dash_bar
	portrait_tint = cfg["tint"]

	var tex := load(String(cfg["portrait"])) as Texture2D
	if tex and portrait:
		portrait.texture = tex

	if name_label:
		name_label.text = fighter_name
		name_label.modulate = player_color.lerp(Color.WHITE, 0.35)
		faction_label.text = faction_tag
		faction_label.modulate = player_color
		accent_bar.color = player_color
		slash_bg.color = Color(player_color.r * 0.14 + 0.04, player_color.g * 0.14 + 0.05, player_color.b * 0.18 + 0.07, 0.92)
		portrait.modulate = portrait_tint
		shield_fill.color = player_color
		dash_track.visible = show_dash_bar


func set_instability(val: float, animate_hit: bool = true) -> void:
	var increased := val > _current_pct + 0.1
	var delta_dmg := maxf(0.0, val - _current_pct)
	_current_pct = val

	var rounded := int(round(val))
	pct_digits.text = "%d" % rounded
	var col := _get_smash_color(val)
	pct_digits.modulate = col
	pct_symbol.modulate = col

	if animate_hit and increased:
		_shake_timer = clampf(0.16 + delta_dmg * 0.008, 0.16, 0.34)
		_shake_mag = clampf(4.0 + delta_dmg * 0.38, 4.5, 13.0)
		if _pop_tween and _pop_tween.is_valid():
			_pop_tween.kill()
		pct_digits.pivot_offset = pct_digits.size * 0.5
		pct_digits.scale = Vector2(1.32, 1.32)
		_pop_tween = create_tween()
		_pop_tween.tween_property(pct_digits, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_shield(current: float, max_val: float) -> void:
	var ratio := clampf(current / maxf(max_val, 1.0), 0.0, 1.0)
	shield_fill.anchor_right = ratio
	shield_fill.color = player_color.lerp(Color(1.0, 0.22, 0.25, 1.0), 1.0 - ratio)


func set_dash_cooldown(remaining: float, total: float) -> void:
	if not show_dash_bar:
		return
	var ratio := 1.0 - clampf(remaining / maxf(total, 0.01), 0.0, 1.0)
	dash_fill.anchor_right = ratio
	if remaining <= 0.01:
		dash_fill.color = player_color
		meta_label.text = "DASH LISTO"
		meta_label.modulate = player_color.lerp(Color.WHITE, 0.25)
	else:
		dash_fill.color = Color(0.55, 0.65, 0.72, 0.85)
		meta_label.text = "DASH %.1fs" % remaining
		meta_label.modulate = Color(0.75, 0.82, 0.88, 1.0)


func set_meta_text(text: String, tint: Color = Color(1.0, 0.85, 0.35, 1.0)) -> void:
	meta_label.text = text
	meta_label.modulate = tint


func set_carrier(is_carrier: bool) -> void:
	_is_carrier = is_carrier


func _ensure_combo_badge() -> void:
	if _combo_panel != null or not card_root:
		return
	var panel := PanelContainer.new()
	panel.name = "ComboBadge"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 25
	panel.position = Vector2(10.0, -30.0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.94)
	sb.border_width_left = 3
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = player_color
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(2, 2)
	panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.text = "2 HITS!"
	panel.add_child(lbl)

	card_root.add_child(panel)
	_combo_panel = panel
	_combo_label = lbl
	_combo_style = sb


func set_combo(count: int, move_label: String = "") -> void:
	_ensure_combo_badge()
	if not is_instance_valid(_combo_panel):
		return
	if count < 2:
		if _parry_badge_timer <= 0.0:
			_hide_combo_badge()
		return

	_parry_badge_timer = 0.0
	var suffix := ""
	if count >= 7:
		suffix = " — ¡IMPARABLE!"
	elif count >= 5:
		suffix = " — ¡BRUTAL!"
	elif not move_label.is_empty():
		suffix = " · %s" % move_label

	_combo_label.text = "%d HITS!%s" % [count, suffix]
	var accent := Color(1.0, 0.86, 0.24, 1.0) if count >= 4 else player_color
	_combo_style.border_color = accent
	_combo_label.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.45))

	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_panel.visible = true
	_combo_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_combo_panel.reset_size()
	_combo_panel.pivot_offset = _combo_panel.size * 0.5
	var pop_scale := clampf(1.18 + float(mini(count, 6)) * 0.04, 1.22, 1.42)
	_combo_panel.scale = Vector2(pop_scale, pop_scale)
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func flash_parry_badge() -> void:
	_ensure_combo_badge()
	if not is_instance_valid(_combo_panel):
		return
	_parry_badge_timer = 0.95
	_combo_label.text = "★ PARRY PERFECTO!"
	_combo_style.border_color = Color(0.32, 0.98, 1.0, 1.0)
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.48, 1.0))

	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_panel.visible = true
	_combo_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_combo_panel.reset_size()
	_combo_panel.pivot_offset = _combo_panel.size * 0.5
	_combo_panel.scale = Vector2(1.36, 1.36)
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hide_combo_badge() -> void:
	if not is_instance_valid(_combo_panel) or not _combo_panel.visible:
		return
	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo_panel, "modulate:a", 0.0, 0.18)
	_combo_tween.tween_callback(func() -> void:
		if is_instance_valid(_combo_panel):
			_combo_panel.visible = false
			_combo_panel.modulate.a = 1.0
	)


func clear_combat_badges() -> void:
	_parry_badge_timer = 0.0
	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
	if is_instance_valid(_combo_panel):
		_combo_panel.visible = false
		_combo_panel.modulate.a = 1.0
		_combo_panel.scale = Vector2.ONE
	if is_instance_valid(_weapon_panel):
		_weapon_panel.visible = false


func _ensure_weapon_badge() -> void:
	if _weapon_panel != null or not card_root:
		return
	var panel := PanelContainer.new()
	panel.name = "WeaponBadge"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 26
	panel.position = Vector2(180.0, -28.0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.94)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = player_color
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	panel.add_child(row)

	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(18, 18)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.text = "x10"
	row.add_child(lbl)

	card_root.add_child(panel)
	_weapon_panel = panel
	_weapon_icon = ic
	_weapon_label = lbl
	_weapon_style = sb


func set_weapon_state(weapon_id: String, ammo: int, _max_ammo: int, time_left: float, max_time: float) -> void:
	_ensure_weapon_badge()
	if not is_instance_valid(_weapon_panel):
		return
	if weapon_id == "" or ammo <= 0 or (max_time > 0.0 and time_left <= 0.0):
		_weapon_panel.visible = false
		return

	var cfg: Dictionary = GameConfig.get_weapon(weapon_id)
	var icon_path: String = String(cfg.get("icon", ""))
	if not icon_path.is_empty():
		var tex := load(icon_path) as Texture2D
		if tex:
			_weapon_icon.texture = tex
	if max_time > 0.0:
		_weapon_label.text = "×%d  %.1fs" % [ammo, maxf(time_left, 0.0)]
	else:
		_weapon_label.text = "×%d" % ammo
	_weapon_style.border_color = player_color
	_weapon_label.add_theme_color_override("font_color", player_color.lerp(Color.WHITE, 0.45))
	_weapon_panel.visible = true
	_weapon_panel.reset_size()


func _get_smash_color(val: float) -> Color:
	# Gradiente clásico de Super Smash Bros. Ultimate: Blanco -> Amarillo -> Naranja -> Carmesí oscuro
	if val < 45.0:
		return Color(0.98, 0.99, 1.0, 1.0).lerp(Color(1.0, 0.95, 0.55, 1.0), val / 45.0)
	elif val < 100.0:
		return Color(1.0, 0.95, 0.55, 1.0).lerp(Color(1.0, 0.68, 0.14, 1.0), (val - 45.0) / 55.0)
	elif val < 170.0:
		return Color(1.0, 0.68, 0.14, 1.0).lerp(Color(1.0, 0.25, 0.12, 1.0), (val - 100.0) / 70.0)
	return Color(1.0, 0.25, 0.12, 1.0).lerp(Color(0.82, 0.05, 0.18, 1.0), clampf((val - 170.0) / 130.0, 0.0, 1.0))
