extends Control
class_name ArenaMinimapPreview

## Dibuja un esquema limpio estilo Smash/Brawlhalla con la geometría real de plataformas de cada mapa.

@export var layout_id: String = "foundry"
@export var accent_color: Color = Color(0.18, 0.94, 1.0, 1.0)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.08, 0.76), true)
	draw_rect(Rect2(0, 0, w, h), Color(accent_color.r, accent_color.g, accent_color.b, 0.55), false, 1.5)

	var solid_col := Color(0.78, 0.84, 0.92, 0.95)
	var oneway_col := accent_color
	var top_col := Color(1.0, 0.84, 0.25, 0.95)

	match layout_id:
		"foundry":
			# Piso principal ancho + 3 pasarelas elevadas
			draw_rect(Rect2(w * 0.16, h * 0.72, w * 0.68, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.19, h * 0.48, w * 0.22, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.59, h * 0.48, w * 0.22, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.37, h * 0.26, w * 0.26, h * 0.06), top_col, true)

		"assembly":
			# Isla central + 2 alas flotantes + 2 medias + puente superior largo
			draw_rect(Rect2(w * 0.27, h * 0.70, w * 0.46, h * 0.16), solid_col, true)
			draw_rect(Rect2(w * 0.06, h * 0.46, w * 0.17, h * 0.13), solid_col, true)
			draw_rect(Rect2(w * 0.77, h * 0.46, w * 0.17, h * 0.13), solid_col, true)
			draw_rect(Rect2(w * 0.29, h * 0.48, w * 0.15, h * 0.05), oneway_col, true)
			draw_rect(Rect2(w * 0.56, h * 0.48, w * 0.15, h * 0.05), oneway_col, true)
			draw_rect(Rect2(w * 0.29, h * 0.26, w * 0.42, h * 0.06), top_col, true)

		"servers":
			# Torre cibernética: centro compacto + 2 islas elevadas + 2 puentes de energía + plataforma alta
			draw_rect(Rect2(w * 0.33, h * 0.74, w * 0.34, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.08, h * 0.60, w * 0.18, h * 0.12), solid_col, true)
			draw_rect(Rect2(w * 0.74, h * 0.60, w * 0.18, h * 0.12), solid_col, true)
			draw_rect(Rect2(w * 0.24, h * 0.44, w * 0.20, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.56, h * 0.44, w * 0.20, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.37, h * 0.22, w * 0.26, h * 0.06), top_col, true)

		"cryo":
			# Pisos partidos con foso central + puente criogénico medio + 2 pasarelas altas
			draw_rect(Rect2(w * 0.08, h * 0.72, w * 0.34, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.58, h * 0.72, w * 0.34, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.39, h * 0.54, w * 0.22, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.12, h * 0.30, w * 0.24, h * 0.06), top_col, true)
			draw_rect(Rect2(w * 0.64, h * 0.30, w * 0.24, h * 0.06), top_col, true)

		"cargo":
			# Piso largo + contenedor alto izq + cinta elevada der + grúa superior central
			draw_rect(Rect2(w * 0.12, h * 0.74, w * 0.76, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.14, h * 0.48, w * 0.24, h * 0.08), oneway_col, true)
			draw_rect(Rect2(w * 0.58, h * 0.53, w * 0.28, h * 0.07), oneway_col, true)
			draw_rect(Rect2(w * 0.36, h * 0.26, w * 0.26, h * 0.06), top_col, true)

		"rooftop":
			# Helipuerto amplio exterior + cartel neón izq + plataforma der + puente alto cielo abierto
			draw_rect(Rect2(w * 0.15, h * 0.74, w * 0.70, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.15, h * 0.45, w * 0.24, h * 0.07), Color(1.0, 0.26, 0.62, 0.95), true)
			draw_rect(Rect2(w * 0.62, h * 0.50, w * 0.22, h * 0.07), oneway_col, true)
			draw_rect(Rect2(w * 0.39, h * 0.24, w * 0.22, h * 0.06), top_col, true)

		"doom":
			# Puente obsidiana + altar central elevado + 2 balcones góticos altos
			draw_rect(Rect2(w * 0.14, h * 0.74, w * 0.72, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.35, h * 0.49, w * 0.30, h * 0.07), oneway_col, true)
			draw_rect(Rect2(w * 0.15, h * 0.27, w * 0.23, h * 0.06), top_col, true)
			draw_rect(Rect2(w * 0.62, h * 0.27, w * 0.23, h * 0.06), top_col, true)

		"halo":
			# Cubierta Forerunner central + 2 alas laterales + 2 puentes luz dura + corona superior
			draw_rect(Rect2(w * 0.25, h * 0.74, w * 0.50, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.05, h * 0.64, w * 0.15, h * 0.12), solid_col, true)
			draw_rect(Rect2(w * 0.80, h * 0.64, w * 0.15, h * 0.12), solid_col, true)
			draw_rect(Rect2(w * 0.23, h * 0.46, w * 0.20, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.57, h * 0.46, w * 0.20, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.38, h * 0.24, w * 0.24, h * 0.06), top_col, true)

		"zombies":
			# Autopista asfaltada + camión de cuarentena izq + pasarela der + pórtico superior centrado
			draw_rect(Rect2(w * 0.13, h * 0.74, w * 0.74, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.18, h * 0.46, w * 0.25, h * 0.09), oneway_col, true)
			draw_rect(Rect2(w * 0.59, h * 0.50, w * 0.23, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.38, h * 0.25, w * 0.24, h * 0.06), top_col, true)

		"space":
			# Casco orbital central + 2 alas solares en voladizo + 2 paneles solares superiores
			draw_rect(Rect2(w * 0.25, h * 0.74, w * 0.50, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.05, h * 0.52, w * 0.21, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.74, h * 0.52, w * 0.21, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.24, h * 0.28, w * 0.20, h * 0.06), top_col, true)
			draw_rect(Rect2(w * 0.56, h * 0.28, w * 0.20, h * 0.06), top_col, true)

		"train":
			# 3 vagones bala futuristas separados levitando sobre riel maglev brillante (sin pasarelas superiores)
			draw_rect(Rect2(w * 0.03, h * 0.82, w * 0.94, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.07, h * 0.56, w * 0.25, h * 0.17), solid_col, true)
			draw_rect(Rect2(w * 0.375, h * 0.56, w * 0.25, h * 0.17), solid_col, true)
			draw_rect(Rect2(w * 0.68, h * 0.56, w * 0.25, h * 0.17), solid_col, true)

		"ship":
			# Galeón balanceándose sobre el mar + popa elevada + proa inclinada + 2 vergas + cofa superior
			draw_rect(Rect2(w * 0.02, h * 0.86, w * 0.96, h * 0.12), Color(0.12, 0.46, 0.78, 0.72), true)
			draw_rect(Rect2(w * 0.14, h * 0.72, w * 0.72, h * 0.13), solid_col, true)
			draw_rect(Rect2(w * 0.12, h * 0.59, w * 0.17, h * 0.13), solid_col, true)
			draw_rect(Rect2(w * 0.74, h * 0.65, w * 0.14, h * 0.09), solid_col, true)
			draw_rect(Rect2(w * 0.20, h * 0.45, w * 0.22, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.58, h * 0.45, w * 0.22, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.38, h * 0.22, w * 0.24, h * 0.06), top_col, true)

		"castle":
			# Puente helado amplio + 2 elevadores verticales lejanos + 2 plataformas centrales que se cruzan cada 20s
			draw_rect(Rect2(w * 0.22, h * 0.75, w * 0.56, h * 0.13), solid_col, true)
			draw_rect(Rect2(w * 0.04, h * 0.54, w * 0.13, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.83, h * 0.36, w * 0.13, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.25, h * 0.50, w * 0.19, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.56, h * 0.26, w * 0.19, h * 0.06), top_col, true)

		"jungle":
			# 2 plataformas estáticas en el centro + 4 balsas girando como Rueda de la Fortuna alrededor
			draw_arc(Vector2(w * 0.5, h * 0.52), minf(w, h) * 0.34, 0.0, TAU, 28, Color(accent_color.r, accent_color.g, accent_color.b, 0.34), 1.5)
			draw_rect(Rect2(w * 0.29, h * 0.50, w * 0.18, h * 0.11), solid_col, true)
			draw_rect(Rect2(w * 0.53, h * 0.50, w * 0.18, h * 0.11), solid_col, true)
			draw_rect(Rect2(w * 0.41, h * 0.80, w * 0.18, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.06, h * 0.49, w * 0.17, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.77, h * 0.49, w * 0.17, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.41, h * 0.16, w * 0.18, h * 0.06), top_col, true)

		"quantum":
			# 7 prismas cuánticos espaciados transformables (3 planos geométricos)
			draw_rect(Rect2(w * 0.10, h * 0.74, w * 0.21, h * 0.10), solid_col, true)
			draw_rect(Rect2(w * 0.395, h * 0.74, w * 0.21, h * 0.10), solid_col, true)
			draw_rect(Rect2(w * 0.69, h * 0.74, w * 0.21, h * 0.10), solid_col, true)
			draw_rect(Rect2(w * 0.14, h * 0.48, w * 0.20, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.66, h * 0.48, w * 0.20, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.26, h * 0.24, w * 0.18, h * 0.06), top_col, true)
			draw_rect(Rect2(w * 0.56, h * 0.24, w * 0.18, h * 0.06), top_col, true)

		"temple":
			# 3 monolitos amplios + 2 pilares exteriores + 2 altares del sol
			draw_rect(Rect2(w * 0.17, h * 0.74, w * 0.20, h * 0.15), solid_col, true)
			draw_rect(Rect2(w * 0.40, h * 0.74, w * 0.20, h * 0.15), top_col, true)
			draw_rect(Rect2(w * 0.63, h * 0.74, w * 0.20, h * 0.15), solid_col, true)
			draw_rect(Rect2(w * 0.04, h * 0.56, w * 0.09, h * 0.30), oneway_col, true)
			draw_rect(Rect2(w * 0.87, h * 0.56, w * 0.09, h * 0.30), oneway_col, true)
			draw_rect(Rect2(w * 0.19, h * 0.42, w * 0.22, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.59, h * 0.42, w * 0.22, h * 0.06), oneway_col, true)

		"spaceship":
			# 2 cascos separados + compuertas de reactor + 3 alas turboláser sin sobreposición
			draw_rect(Rect2(w * 0.10, h * 0.74, w * 0.26, h * 0.13), solid_col, true)
			draw_rect(Rect2(w * 0.64, h * 0.74, w * 0.26, h * 0.13), solid_col, true)
			draw_rect(Rect2(w * 0.40, h * 0.74, w * 0.20, h * 0.07), top_col, true)
			draw_rect(Rect2(w * 0.08, h * 0.47, w * 0.19, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.41, h * 0.48, w * 0.18, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.73, h * 0.47, w * 0.19, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.39, h * 0.22, w * 0.22, h * 0.06), top_col, true)

		"tetris":
			# Gabinete arcade de 12 columnas + plano de arena coherente + pieza descendiendo lento con guía
			draw_rect(Rect2(w * 0.08, h * 0.80, w * 0.84, h * 0.11), solid_col, true)
			draw_rect(Rect2(w * 0.11, h * 0.68, w * 0.22, h * 0.12), Color(0.14, 0.92, 1.0, 0.95), true)
			draw_rect(Rect2(w * 0.11, h * 0.56, w * 0.14, h * 0.12), Color(1.0, 0.54, 0.14, 0.95), true)
			draw_rect(Rect2(w * 0.67, h * 0.68, w * 0.22, h * 0.12), Color(0.76, 0.28, 1.0, 0.95), true)
			draw_rect(Rect2(w * 0.75, h * 0.56, w * 0.14, h * 0.12), Color(0.22, 0.56, 1.0, 0.95), true)
			draw_rect(Rect2(w * 0.43, h * 0.68, w * 0.14, h * 0.12), Color(1.0, 0.86, 0.18, 0.32), true)
			draw_rect(Rect2(w * 0.43, h * 0.22, w * 0.14, h * 0.16), Color(1.0, 0.86, 0.18, 0.95), true)

		"christmas":
			# Cubierta ancha + rampa y bloque de hielo derecho (con árbol) + 2 plataformas con soportes + isla izq
			draw_rect(Rect2(w * 0.22, h * 0.68, w * 0.46, h * 0.14), solid_col, true)
			draw_rect(Rect2(w * 0.68, h * 0.66, w * 0.08, h * 0.06), solid_col, true)
			draw_rect(Rect2(w * 0.76, h * 0.63, w * 0.18, h * 0.28), Color(0.55, 0.88, 1.0, 0.92), true)
			draw_rect(Rect2(w * 0.83, h * 0.34, w * 0.06, h * 0.29), Color(0.14, 0.88, 0.46, 0.95), true)
			draw_rect(Rect2(w * 0.25, h * 0.44, w * 0.16, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.50, h * 0.44, w * 0.16, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.04, h * 0.48, w * 0.15, h * 0.09), oneway_col, true)

		"halloween":
			# Puente central con arco + losa sup-izq + losa sup-central + losa inf-der
			draw_rect(Rect2(w * 0.30, h * 0.56, w * 0.40, h * 0.16), solid_col, true)
			draw_rect(Rect2(w * 0.32, h * 0.72, w * 0.12, h * 0.24), solid_col, true)
			draw_rect(Rect2(w * 0.08, h * 0.32, w * 0.22, h * 0.06), oneway_col, true)
			draw_rect(Rect2(w * 0.39, h * 0.24, w * 0.22, h * 0.06), top_col, true)
			draw_rect(Rect2(w * 0.70, h * 0.74, w * 0.22, h * 0.06), oneway_col, true)
