extends Control
class_name MechapunkMenuFX

## Marco y Atmósfera Gráfica Estilo Cómic-Cyberpunk — MECHAPUNK INSURRECTION
## Replica el lenguaje visual de la portada y el logotipo:
## - Contraste eléctrico Cian (#00F0FF) izquierda vs Magenta Neón (#FF1668) derecha
## - Líneas de velocidad diagonales sutiles + contornos tinta negra + franjas hazard amarillo/negro
## - Modo "cover_mode" deja 100% libre el centro para exhibir la portada principal sin tapar a los robots

@export var cover_mode: bool = false
@export var show_hazard_rails: bool = true

var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 160.0 or h < 120.0:
		return

	var pulse: float = 0.5 + 0.5 * sin(_t * 2.1)
	var c_cyan := Color(0.0, 0.94, 1.0, 1.0)
	var c_mag := Color(1.0, 0.09, 0.41, 1.0)
	var c_yel := Color(1.0, 0.74, 0.0, 1.0)
	var c_ink := Color(0.025, 0.018, 0.06, 0.96)

	if not cover_mode:
		# Resplandor lateral estilo portada: Cian Eléctrico a la izquierda, Magenta Neón a la derecha
		var la: float = 0.16 + 0.04 * pulse
		var ra: float = 0.16 + 0.04 * (1.0 - pulse)
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w * 0.36, 0), Vector2(w * 0.24, h), Vector2(0, h)]),
			PackedColorArray([
				Color(0.0, 0.88, 1.0, la),
				Color(0.0, 0.88, 1.0, 0.0),
				Color(0.0, 0.88, 1.0, 0.0),
				Color(0.0, 0.44, 1.0, la * 0.85),
			])
		)
		draw_polygon(
			PackedVector2Array([Vector2(w * 0.64, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.76, h)]),
			PackedColorArray([
				Color(1.0, 0.09, 0.41, 0.0),
				Color(1.0, 0.09, 0.41, ra),
				Color(0.78, 0.0, 0.36, ra * 0.85),
				Color(1.0, 0.09, 0.41, 0.0),
			])
		)

		# Trazos diagonales punk sutiles en los bordes exteriores (sin ensuciar el centro)
		for i in range(4):
			var fi: float = float(i)
			var y_l: float = h * (0.18 + fi * 0.20)
			var drift: float = fmod(_t * (22.0 + fi * 8.0), 36.0)
			draw_line(Vector2(-10.0 + drift, y_l), Vector2(72.0 + drift, y_l - 24.0), Color(0.0, 0.94, 1.0, 0.11), 2.0)
			draw_line(Vector2(w + 10.0 - drift, y_l), Vector2(w - 72.0 - drift, y_l + 24.0), Color(1.0, 0.09, 0.41, 0.11), 2.0)
	else:
		# En portada principal: solo un viñeteado limpio arriba y abajo para enmarcar el logo y los botones sin tapar a los robots
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.30), Vector2(0, h * 0.30)]),
			PackedColorArray([
				Color(0.025, 0.016, 0.065, 0.82),
				Color(0.025, 0.016, 0.065, 0.82),
				Color(0.025, 0.016, 0.065, 0.0),
				Color(0.025, 0.016, 0.065, 0.0),
			])
		)
		draw_polygon(
			PackedVector2Array([Vector2(0, h * 0.66), Vector2(w, h * 0.66), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([
				Color(0.02, 0.015, 0.055, 0.0),
				Color(0.02, 0.015, 0.055, 0.0),
				Color(0.02, 0.015, 0.055, 0.92),
				Color(0.02, 0.015, 0.055, 0.92),
			])
		)

	# Rieles superiores e inferiores estilo cómic tinta negra + línea láser Cian -> Magenta + franjas hazard
	if show_hazard_rails:
		# Borde superior tinta negra + láser cian/magenta
		draw_rect(Rect2(0.0, 0.0, w, 6.0), c_ink)
		draw_rect(Rect2(0.0, 4.0, w * 0.5, 2.5), Color(c_cyan.r, c_cyan.g, c_cyan.b, 0.85))
		draw_rect(Rect2(w * 0.5, 4.0, w * 0.5, 2.5), Color(c_mag.r, c_mag.g, c_mag.b, 0.85))

		# Franja industrial de advertencia amarillo/negro en la parte inferior
		var rail_h: float = 8.0
		var rail_y: float = h - rail_h
		draw_rect(Rect2(0.0, rail_y - 2.0, w, rail_h + 2.0), c_ink)
		var step: float = 28.0
		var scroll_x: float = fmod(_t * 14.0, step)
		var x_pos: float = -step + scroll_x
		while x_pos < w + step:
			draw_polygon(
				PackedVector2Array([
					Vector2(x_pos, h),
					Vector2(x_pos + 13.0, h),
					Vector2(x_pos + 21.0, rail_y),
					Vector2(x_pos + 8.0, rail_y),
				]),
				PackedColorArray([c_yel, c_yel, c_yel, c_yel])
			)
			x_pos += step

		draw_rect(Rect2(0.0, rail_y - 2.5, w * 0.5, 2.5), Color(c_cyan.r, c_cyan.g, c_cyan.b, 0.90))
		draw_rect(Rect2(w * 0.5, rail_y - 2.5, w * 0.5, 2.5), Color(c_mag.r, c_mag.g, c_mag.b, 0.90))

	# Escuadras gruesas estilo cómic-tinta en las 4 esquinas
	var m: float = 10.0
	var arm: float = 34.0
	var c_l := Color(c_cyan.r, c_cyan.g, c_cyan.b, 0.72 + 0.18 * pulse)
	var c_r := Color(c_mag.r, c_mag.g, c_mag.b, 0.72 + 0.18 * (1.0 - pulse))
	draw_polyline(PackedVector2Array([Vector2(m, m + arm), Vector2(m, m), Vector2(m + arm, m)]), c_l, 3.0)
	draw_polyline(PackedVector2Array([Vector2(m, h - m - arm - 8.0), Vector2(m, h - m - 8.0), Vector2(m + arm, h - m - 8.0)]), c_l, 3.0)
	draw_polyline(PackedVector2Array([Vector2(w - m - arm, m), Vector2(w - m, m), Vector2(w - m, m + arm)]), c_r, 3.0)
	draw_polyline(PackedVector2Array([Vector2(w - m - arm, h - m - 8.0), Vector2(w - m, h - m - 8.0), Vector2(w - m, h - m - arm - 8.0)]), c_r, 3.0)
