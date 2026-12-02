extends Node3D
class_name FoundryLights3D

## Anima dinámicamente la iluminación volumétrica 3D respetando la intensidad calibrada
## de cada escenario (sin saturar neones ni encandilar la niebla volumétrica).
## Soporta transición suave a estado de ALERTA ROJA (últimos 10 segundos y Tiempo Extra).

@onready var key_rim: DirectionalLight3D = get_node_or_null("KeyRimLight") as DirectionalLight3D
@onready var furnace_l: OmniLight3D = $FurnaceGlowLeft
@onready var furnace_c: OmniLight3D = $FurnaceGlowCenter
@onready var furnace_r: OmniLight3D = $FurnaceGlowRight
@onready var horno_l: OmniLight3D = get_node_or_null("HornoLightLeft") as OmniLight3D
@onready var horno_r: OmniLight3D = get_node_or_null("HornoLightRight") as OmniLight3D
@onready var cyan_spot: SpotLight3D = $CyanVolumetricSpot
@onready var security_spot: SpotLight3D = $SecurityVolumetricSpot

var alert_intensity: float = 0.0

var _t: float = 0.0
var _base_key_color: Color = Color(0.68, 0.84, 1.0, 1.0)
var _base_key_energy: float = 0.8
var _base_fl_color: Color = Color(1.0, 0.42, 0.08, 1.0)
var _base_fl_energy: float = 3.5
var _base_fc_color: Color = Color(1.0, 0.5, 0.12, 1.0)
var _base_fc_energy: float = 4.2
var _base_fr_color: Color = Color(1.0, 0.42, 0.08, 1.0)
var _base_fr_energy: float = 3.5
var _base_hl_color: Color = Color(1.0, 0.48, 0.1, 1.0)
var _base_hl_energy: float = 5.0
var _base_hr_color: Color = Color(1.0, 0.45, 0.08, 1.0)
var _base_hr_energy: float = 5.0
var _base_cyan_color: Color = Color(0.2, 0.92, 1.0, 1.0)
var _base_cyan_energy: float = 4.5
var _base_sec_color: Color = Color(1.0, 0.2, 0.48, 1.0)
var _base_sec_energy: float = 4.5


func _ready() -> void:
	if key_rim:
		_base_key_color = key_rim.light_color
		_base_key_energy = key_rim.light_energy
	_base_fl_color = furnace_l.light_color
	_base_fl_energy = furnace_l.light_energy
	_base_fc_color = furnace_c.light_color
	_base_fc_energy = furnace_c.light_energy
	_base_fr_color = furnace_r.light_color
	_base_fr_energy = furnace_r.light_energy
	if horno_l:
		_base_hl_color = horno_l.light_color
		_base_hl_energy = horno_l.light_energy
	if horno_r:
		_base_hr_color = horno_r.light_color
		_base_hr_energy = horno_r.light_energy
	_base_cyan_color = cyan_spot.light_color
	_base_cyan_energy = cyan_spot.light_energy
	_base_sec_color = security_spot.light_color
	_base_sec_energy = security_spot.light_energy


func set_alert_intensity(value: float) -> void:
	alert_intensity = clampf(value, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta
	var a: float = alert_intensity
	var siren_a: float = 0.5 + 0.5 * sin(_t * 6.5)
	var siren_b: float = 0.5 + 0.5 * sin(_t * 6.5 + PI)

	var fl_norm: float = _base_fl_energy * (1.0 + sin(_t * 3.8) * 0.08)
	var fc_norm: float = _base_fc_energy * (1.0 + sin(_t * 3.2 + 1.0) * 0.08)
	var fr_norm: float = _base_fr_energy * (1.0 + sin(_t * 4.3 + 2.2) * 0.08)

	furnace_l.light_energy = lerpf(fl_norm, _base_fl_energy * (0.95 + siren_a * 0.28), a)
	furnace_c.light_energy = lerpf(fc_norm, _base_fc_energy * (0.95 + siren_b * 0.28), a)
	furnace_r.light_energy = lerpf(fr_norm, _base_fr_energy * (0.95 + siren_a * 0.28), a)

	var alert_glow := Color(1.0, 0.26, 0.16, 1.0)
	furnace_l.light_color = _base_fl_color.lerp(alert_glow, a * 0.62)
	furnace_c.light_color = _base_fc_color.lerp(Color(1.0, 0.30, 0.18, 1.0), a * 0.58)
	furnace_r.light_color = _base_fr_color.lerp(alert_glow, a * 0.62)

	if horno_l:
		horno_l.light_color = _base_hl_color.lerp(Color(1.0, 0.24, 0.15, 1.0), a * 0.58)
		horno_l.light_energy = lerpf(_base_hl_energy, _base_hl_energy * (0.95 + siren_a * 0.22), a)
	if horno_r:
		horno_r.light_color = _base_hr_color.lerp(Color(1.0, 0.24, 0.15, 1.0), a * 0.58)
		horno_r.light_energy = lerpf(_base_hr_energy, _base_hr_energy * (0.95 + siren_b * 0.22), a)

	if key_rim:
		key_rim.light_color = _base_key_color.lerp(Color(1.0, 0.60, 0.54, 1.0), a * 0.62)
		key_rim.light_energy = lerpf(_base_key_energy, _base_key_energy * (1.0 + 0.07 * siren_a), a)

	var flicker: float = 0.88 if sin(_t * 16.0) > 0.97 else 1.0
	var cyan_norm: float = _base_cyan_energy * (1.0 + sin(_t * 1.5) * 0.06) * flicker
	var sec_norm: float = _base_sec_energy * (0.85 + 0.25 * pow(0.5 + 0.5 * sin(_t * 2.8), 2.0))

	cyan_spot.light_color = _base_cyan_color.lerp(Color(1.0, 0.26, 0.28, 1.0), a * 0.68)
	cyan_spot.light_energy = lerpf(cyan_norm, _base_cyan_energy * (0.75 + 0.55 * siren_a), a)

	security_spot.light_color = _base_sec_color.lerp(Color(1.0, 0.22, 0.28, 1.0), a * 0.68)
	security_spot.light_energy = lerpf(sec_norm, _base_sec_energy * (0.75 + 0.55 * siren_b), a)
