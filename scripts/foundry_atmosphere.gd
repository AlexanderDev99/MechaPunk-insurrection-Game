extends Node2D
class_name FoundryAtmosphere

## Anima dinámicamente las luces de la megafábrica estilo REPLACED:
## - Parpadeo térmico cálido en las luces del pozo de metal fundido
## - Pulso de baliza de seguridad magenta/roja
## - Oscilación sutil en los focos superiores cian

@onready var furnace_light_l: PointLight2D = $FurnaceLightLeft
@onready var furnace_light_c: PointLight2D = $FurnaceLightCenter
@onready var furnace_light_r: PointLight2D = $FurnaceLightRight
@onready var cyan_spot: PointLight2D = $CyanSpotlight
@onready var security_beacon: PointLight2D = $SecurityBeaconLight

var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	# Parpadeo orgánico del metal fundido desde abajo
	furnace_light_l.energy = 1.35 + sin(_t * 4.3) * 0.18 + sin(_t * 11.7) * 0.08
	furnace_light_c.energy = 1.65 + sin(_t * 3.7 + 1.1) * 0.22 + sin(_t * 9.3) * 0.10
	furnace_light_r.energy = 1.35 + sin(_t * 4.8 + 2.4) * 0.18 + sin(_t * 12.1) * 0.08

	# Foco industrial cian con ligero parpadeo eléctrico ocasional
	var flicker := 0.85 if sin(_t * 19.0) > 0.96 else 1.0
	cyan_spot.energy = (1.15 + sin(_t * 1.4) * 0.08) * flicker

	# Baliza de seguridad magenta/roja pulsante
	security_beacon.energy = 0.45 + 0.85 * pow(0.5 + 0.5 * sin(_t * 3.2), 2.5)
