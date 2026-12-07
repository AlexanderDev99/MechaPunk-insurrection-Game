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


func _ready() -> void:
	name_label.text = fighter_name
	faction_label.text = faction_tag
	faction_label.modulate = team_color
	accent_bar.color = team_color
	slash_bg.color = Color(team_color.r * 0.14 + 0.04, team_color.g * 0.14 + 0.05, team_color.b * 0.18 + 0.07, 0.92)
	portrait.modulate = portrait_tint
	shield_fill.color = team_color
	dash_track.visible = show_dash_bar
	carrier_glow.visible = false
	set_instability(0.0, false)


func _process(delta: float) -> void:
	_pulse_time += delta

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
		carrier_glow.modulate = Color(team_color.r, team_color.g, team_color.b, a)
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
	faction_tag = "%s · %s" % [String(cfg["faction_label"]), dev_short]
	team_color = GameConfig.get_faction_color(String(cfg["faction"]))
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
		faction_label.modulate = team_color
		accent_bar.color = team_color
		slash_bg.color = Color(team_color.r * 0.14 + 0.04, team_color.g * 0.14 + 0.05, team_color.b * 0.18 + 0.07, 0.92)
		portrait.modulate = portrait_tint
		shield_fill.color = team_color
		dash_track.visible = show_dash_bar
		if dt == "ai":
			set_meta_text("IA ACTIVA [B]", Color(0.8, 0.86, 0.94))
		else:
			set_dash_cooldown(0.0, 1.5)


func configure_from_dict(cfg: Dictionary, allow_dash_bar: bool) -> void:
	fighter_name = String(cfg["name"])
	faction_tag = String(cfg["faction_label"])
	team_color = cfg["team_color"]
	show_dash_bar = allow_dash_bar
	portrait_tint = cfg["tint"]

	var tex := load(String(cfg["portrait"])) as Texture2D
	if tex and portrait:
		portrait.texture = tex

	if name_label:
		name_label.text = fighter_name
		faction_label.text = faction_tag
		faction_label.modulate = team_color
		accent_bar.color = team_color
		slash_bg.color = Color(team_color.r * 0.14 + 0.04, team_color.g * 0.14 + 0.05, team_color.b * 0.18 + 0.07, 0.92)
		portrait.modulate = portrait_tint
		shield_fill.color = team_color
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
	shield_fill.color = team_color.lerp(Color(1.0, 0.22, 0.25, 1.0), 1.0 - ratio)


func set_dash_cooldown(remaining: float, total: float) -> void:
	if not show_dash_bar:
		return
	var ratio := 1.0 - clampf(remaining / maxf(total, 0.01), 0.0, 1.0)
	dash_fill.anchor_right = ratio
	if remaining <= 0.01:
		dash_fill.color = team_color
		meta_label.text = "DASH LISTO"
		meta_label.modulate = team_color.lerp(Color.WHITE, 0.25)
	else:
		dash_fill.color = Color(0.55, 0.65, 0.72, 0.85)
		meta_label.text = "DASH %.1fs" % remaining
		meta_label.modulate = Color(0.75, 0.82, 0.88, 1.0)


func set_meta_text(text: String, tint: Color = Color(1.0, 0.85, 0.35, 1.0)) -> void:
	meta_label.text = text
	meta_label.modulate = tint


func set_carrier(is_carrier: bool) -> void:
	_is_carrier = is_carrier


func _get_smash_color(val: float) -> Color:
	# Gradiente clásico de Super Smash Bros. Ultimate: Blanco -> Amarillo -> Naranja -> Carmesí oscuro
	if val < 45.0:
		return Color(0.98, 0.99, 1.0, 1.0).lerp(Color(1.0, 0.95, 0.55, 1.0), val / 45.0)
	elif val < 100.0:
		return Color(1.0, 0.95, 0.55, 1.0).lerp(Color(1.0, 0.68, 0.14, 1.0), (val - 45.0) / 55.0)
	elif val < 170.0:
		return Color(1.0, 0.68, 0.14, 1.0).lerp(Color(1.0, 0.25, 0.12, 1.0), (val - 100.0) / 70.0)
	return Color(1.0, 0.25, 0.12, 1.0).lerp(Color(0.82, 0.05, 0.18, 1.0), clampf((val - 170.0) / 130.0, 0.0, 1.0))
