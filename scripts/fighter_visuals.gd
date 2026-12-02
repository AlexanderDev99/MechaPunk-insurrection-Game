extends Node2D
class_name FighterVisuals

## Dibuja efectos tácticos limpios sin necesidad de sprites extra:
## - Aura luminosa del Portador de la Tarjeta Maestra (color del bando)
## - Escudo / Bloqueo de energía que se encoge con la durabilidad restante
## - Anillo de aturdimiento (1.2s cuando se rompe el escudo o por PEM)
## - Anillo de carga del Ataque Cargado

@export var team_color: Color = Color(0.18, 0.94, 1.0, 1.0)

var has_keycard: bool = false
var is_blocking: bool = false
var shield_ratio: float = 1.0
var is_stunned: bool = false
var charge_ratio: float = 0.0

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	if has_keycard or is_blocking or is_stunned or charge_ratio > 0.01:
		queue_redraw()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	var center := Vector2(0.0, -28.0)

	# 1. Aura luminosa del Portador de la Tarjeta (GDD Sección 3)
	if has_keycard:
		var pulse := 0.5 + 0.5 * sin(_time * 7.5)
		var outer_r := 34.0 + pulse * 5.0
		var fill_col := Color(team_color.r, team_color.g, team_color.b, 0.14 + pulse * 0.08)
		var ring_col := Color(team_color.r, team_color.g, team_color.b, 0.72 + pulse * 0.25)
		draw_circle(center, outer_r, fill_col)
		draw_arc(center, outer_r, 0.0, TAU, 32, ring_col, 2.2)
		draw_arc(center, outer_r - 6.0, _time * 2.5, _time * 2.5 + PI * 1.2, 24, Color(1.0, 0.92, 0.45, 0.65), 1.6)

	# 2. Anillo de carga de Ataque Pesado
	if charge_ratio > 0.01:
		var r := lerpf(42.0, 20.0, charge_ratio)
		var col := Color(team_color.r, team_color.g, team_color.b, 0.35 + 0.55 * charge_ratio)
		draw_arc(center, r, 0.0, TAU, 28, col, 2.5)
		if charge_ratio >= 0.95:
			draw_arc(center, 25.0 + sin(_time * 24.0) * 2.0, 0.0, TAU, 24, Color(1.0, 0.95, 0.55, 0.9), 2.0)

	# 3. Escudo / Bloqueo de energía (GDD Sección 4)
	if is_blocking and shield_ratio > 0.0:
		var shield_r := lerpf(18.0, 36.0, clampf(shield_ratio, 0.0, 1.0))
		var shield_col := team_color.lerp(Color(1.0, 0.22, 0.25, 1.0), 1.0 - shield_ratio)
		draw_circle(center, shield_r, Color(shield_col.r, shield_col.g, shield_col.b, 0.26))
		draw_arc(center, shield_r, 0.0, TAU, 32, Color(shield_col.r, shield_col.g, shield_col.b, 0.92), 2.8)
		# Destello superior especular
		draw_arc(center, shield_r - 3.0, -PI * 0.8, -PI * 0.25, 12, Color(1.0, 1.0, 1.0, 0.65), 2.0)

	# 4. Aturdido (Rotura de escudo 1.2s / PEM)
	if is_stunned:
		var halo_center := Vector2(0.0, -60.0)
		draw_arc(halo_center, 15.0, 0.0, TAU, 24, Color(1.0, 0.78, 0.15, 0.45), 1.5)
		for i in range(3):
			var a := _time * 6.5 + i * (TAU / 3.0)
			var star_pos := halo_center + Vector2(cos(a) * 16.0, sin(a) * 5.5)
			draw_circle(star_pos, 3.0, Color(1.0, 0.88, 0.22, 0.95))
			draw_circle(star_pos, 1.4, Color(1.0, 1.0, 1.0, 1.0))
