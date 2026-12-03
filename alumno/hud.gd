# ====================================================================
#  JUEGO (Felipe) · HUD en 2D (Unidad 1).
#  Todo se dibuja a mano con primitivas en _draw():
#    draw_rect, draw_circle, draw_arc, draw_line, draw_colored_polygon,
#    draw_polyline y draw_string.
#  Modelos de color:
#    RGB -> Color(r, g, b)           cada canal de 0 a 1
#    HSV -> Color.from_hsv(h, s, v)  h = tono (0 rojo, 0.33 verde, 0.66 azul),
#                                    s = saturación, v = brillo
#  Los paneles se colocan con una matriz de traslación de mi Misión 7
#  (matrices.gd): todo lo que se dibuja después de draw_set_transform_matrix
#  pasa por esa matriz.
#
#  ------------------------------------------------------------------
#  QUÉ CAMBIAR EN LA DEFENSA
#  ------------------------------------------------------------------
#  - Color del tiempo de verde a rojo: en _panel_principal(), la barra usa
#    Color.from_hsv(0.33 * frac, ...): con todo el tiempo H = 0.33 (verde) y
#    baja hasta 0 (rojo). Para que el número del reloj haga lo mismo, usa esa
#    misma fórmula en col_txt.
#  - Mover el HUD a otra esquina con una matriz: en _matriz_panel() cambia la
#    traslación, p. ej. Vector2(s.x - 370, 0) para la esquina derecha, o
#    Vector2(0, s.y - 164) para abajo.
#  - Cambiar un color: Color(r, g, b) o Color.from_hsv(h, s, v).
#  - Cambiar una figura: los puntos de draw_colored_polygon (rombo, corazón).
# ====================================================================
extends Control

const Matrices := preload("res://alumno/matrices.gd")

const R_MAPA := 88.0       # radio del minimapa en pixeles
const ALCANCE := 42.0      # unidades del mundo que caben en ese radio

var juego
var _costa := PackedVector2Array()   # silueta de la isla (coordenadas del mundo)
var _fuente: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuente = ThemeDB.fallback_font
	# Silueta de la isla para el minimapa: en cada ángulo se camina desde afuera
	# hacia el centro hasta tocar tierra (altura >= 0)
	for k in 72:
		var a := TAU * k / 72.0
		var r := 40.0
		while r > 0.0 and juego.mundo.altura(cos(a) * r, sin(a) * r) < 0.0:
			r -= 0.5
		_costa.append(Vector2(cos(a), sin(a)) * r)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if juego == null:
		return
	var s := get_viewport_rect().size
	# El panel de gemas y tiempo pasa por la matriz; lo demás se dibuja normal
	draw_set_transform_matrix(Matrices.a_transform2d(_matriz_panel(s)))
	_panel_principal()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_vidas(s)
	_minimapa(s)
	_ayuda(s)
	_aviso(s)
	if not juego.jugando():
		_pantalla_final(s)


# ---------------------------------------------------------------------
#  Ayudas de dibujo
# ---------------------------------------------------------------------
func _texto(pos: Vector2, txt: String, tam: int, color: Color,
		alin: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, ancho: float = -1.0) -> void:
	draw_string_outline(_fuente, pos, txt, alin, ancho, tam, maxi(tam / 6, 3), Color(0, 0, 0, color.a * 0.8))
	draw_string(_fuente, pos, txt, alin, ancho, tam, color)


# Rectángulo con las esquinas cortadas (un octágono) hecho con un polígono
func _panel(r: Rect2, corte: float, relleno: Color, borde: Color) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var pts := PackedVector2Array([
		Vector2(x0 + corte, y0), Vector2(x1 - corte, y0), Vector2(x1, y0 + corte),
		Vector2(x1, y1 - corte), Vector2(x1 - corte, y1), Vector2(x0 + corte, y1),
		Vector2(x0, y1 - corte), Vector2(x0, y0 + corte)])
	draw_colored_polygon(pts, relleno)
	var cerrado := pts.duplicate()
	cerrado.append(pts[0])
	draw_polyline(cerrado, borde, 2.5, true)


# Corazón: dos círculos arriba y un triángulo abajo
func _corazon(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.5, -r * 0.25), r * 0.55, color)
	draw_circle(c + Vector2(r * 0.5, -r * 0.25), r * 0.55, color)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 1.03, -r * 0.08), c + Vector2(r * 1.03, -r * 0.08), c + Vector2(0, r * 1.05)]), color)


# ---------------------------------------------------------------------
#  Panel de gemas y tiempo
# ---------------------------------------------------------------------
# Dónde va el panel: una matriz de traslación (Misión 7). Con (0, 0) queda
# arriba a la izquierda, donde se dibuja normalmente.
func _matriz_panel(_s: Vector2) -> Matrices.Matriz3:
	return Matrices.trasladar(Vector2(0, 0))


func _panel_principal() -> void:
	var borde := Color.from_hsv(0.55, 0.6, 0.95)                 # HSV
	_panel(Rect2(20, 20, 330, 124), 14.0, Color(0.05, 0.08, 0.14, 0.72), borde)

	# Icono de gema (rombo) con tono que gira con el tiempo
	var c := Vector2(56, 54)
	var tono: float = fmod(juego.t_juego * 0.15, 1.0)
	var gema := Color.from_hsv(tono, 0.7, 1.0)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -20), c + Vector2(15, 0), c + Vector2(0, 20), c + Vector2(-15, 0)]), gema)
	draw_line(c + Vector2(-15, 0), c + Vector2(15, 0), Color(1, 1, 1, 0.6), 2.0)
	_texto(Vector2(86, 67), "%d / %d" % [juego.puntos, juego.total_gemas], 38, Color(1, 1, 1))

	# Reloj: circulo + dos manecillas
	var rc := Vector2(56, 112)
	draw_arc(rc, 12, 0, TAU, 24, Color(1, 1, 1), 2.5, true)
	var ang: float = juego.t_juego * 3.0
	draw_line(rc, rc + Vector2(0, -8), Color(1, 1, 1), 2.0)
	draw_line(rc, rc + Vector2(cos(ang), sin(ang)) * 6.0, Color(1, 1, 1), 2.0)

	var seg: int = int(ceil(juego.tiempo))
	var frac: float = clampf(juego.tiempo / juego.TIEMPO_TOTAL, 0.0, 1.0)
	var apuro: bool = juego.tiempo < 15.0 and juego.jugando()
	var col_txt := Color(1, 1, 1)
	if apuro and fmod(juego.t_juego, 0.6) < 0.3:
		col_txt = Color(1, 0.3, 0.25)
	_texto(Vector2(80, 121), "%02d:%02d" % [seg / 60, seg % 60], 28, col_txt)

	# Barra de tiempo: el color pasa de verde a rojo (H de 0.33 a 0.0)
	var barra := Rect2(170, 102, 160, 16)
	draw_rect(barra, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(barra.position, Vector2(barra.size.x * frac, barra.size.y)), Color.from_hsv(0.33 * frac, 0.85, 0.95))
	draw_rect(barra, Color(1, 1, 1, 0.8), false, 2.0)


func _vidas(s: Vector2) -> void:
	var ancho: float = 40.0 + juego.VIDAS_INICIALES * 46.0
	_panel(Rect2(s.x - ancho - 20, 20, ancho, 62), 12.0, Color(0.05, 0.08, 0.14, 0.72), Color.from_hsv(0.98, 0.6, 0.95))
	for i in juego.VIDAS_INICIALES:
		var c := Vector2(s.x - 20 - 38 - i * 46, 48)
		var viva: bool = i < juego.vidas
		_corazon(c, 15.0, Color.from_hsv(0.98, 0.8, 0.95) if viva else Color(0.3, 0.3, 0.35, 0.6))


# ---------------------------------------------------------------------
#  Minimapa (norte arriba)
# ---------------------------------------------------------------------
func _minimapa(s: Vector2) -> void:
	var cm := Vector2(s.x - R_MAPA - 26, s.y - R_MAPA - 26)
	var k := R_MAPA / ALCANCE
	draw_circle(cm, R_MAPA + 5, Color.from_hsv(0.55, 0.6, 0.95))
	draw_circle(cm, R_MAPA, Color(0.05, 0.22, 0.42, 0.8))
	var poli := PackedVector2Array()
	for p in _costa:
		poli.append(cm + p * k)
	draw_colored_polygon(poli, Color(0.42, 0.70, 0.35, 0.95))
	# Gemas (amarillo)
	for g in juego.gemas:
		var pos: Vector3 = g.global_position
		draw_circle(cm + Vector2(pos.x, pos.z) * k, 3.5, Color(1.0, 0.9, 0.2))
	# Obstaculos (rojo)
	for ob in juego.obstaculos:
		var pos: Vector3 = ob["nodo"].global_position
		draw_circle(cm + Vector2(pos.x, pos.z) * k, 5.0, Color(1.0, 0.2, 0.15))
	# Jugador: triangulo que apunta hacia donde mira
	var pj: Vector3 = juego.personaje.global_position
	var yaw: float = juego.personaje.yaw_modelo
	var f := Vector2(sin(yaw), cos(yaw))
	var perp := Vector2(-f.y, f.x)
	var pc := cm + Vector2(pj.x, pj.z) * k
	draw_colored_polygon(PackedVector2Array([pc + f * 9.0, pc + perp * 5.5 - f * 5.0, pc - perp * 5.5 - f * 5.0]), Color(1, 1, 1))
	draw_arc(cm, R_MAPA, 0, TAU, 64, Color(1, 1, 1, 0.9), 2.0, true)


# ---------------------------------------------------------------------
#  Ayuda, avisos y pantallas finales
# ---------------------------------------------------------------------
func _ayuda(s: Vector2) -> void:
	var a := 1.0 if juego.t_juego < 12.0 else 0.4
	_texto(Vector2(24, s.y - 56), "WASD / flechas: mover    Espacio: saltar    Clic derecho + mouse o Q / E: cámara", 20, Color(1, 1, 1, a))
	_texto(Vector2(24, s.y - 28), "R: reiniciar    F1: ver curvas de Bézier", 20, Color(1, 1, 1, a))


func _aviso(s: Vector2) -> void:
	if juego.aviso_t <= 0.0 or not juego.jugando():
		return
	var a := clampf(juego.aviso_t, 0.0, 1.0)
	_texto(Vector2(0, 200), juego.aviso, 34, Color(1, 0.95, 0.55, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)


func _pantalla_final(s: Vector2) -> void:
	var a := clampf(juego.t_fin * 2.0, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55 * a))
	var gano: bool = juego.gano()
	if gano:
		# Confeti: rectangulos que caen, el tono depende del indice
		for i in 70:
			var x := fmod(i * 97.3 + sin(juego.t_fin * 2.0 + i) * 30.0, s.x)
			var y := fmod(i * 53.1 + juego.t_fin * (90.0 + fmod(i * 37.0, 80.0)), s.y)
			draw_rect(Rect2(x, y, 9, 14), Color.from_hsv(fmod(i * 0.137, 1.0), 0.8, 1.0, a))
	var caja := Rect2(s.x * 0.5 - 330, s.y * 0.5 - 150, 660, 300)
	var tono := 0.13 if gano else 0.0
	_panel(caja, 26.0, Color(0.05, 0.08, 0.14, 0.9 * a), Color.from_hsv(tono, 0.8, 1.0, a))
	_texto(Vector2(0, caja.position.y + 100), "¡GANASTE!" if gano else "PERDISTE", 78,
		Color.from_hsv(tono, 0.85, 1.0, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_texto(Vector2(0, caja.position.y + 150), juego.motivo, 28, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_texto(Vector2(0, caja.position.y + 192), "Gemas: %d / %d" % [juego.puntos, juego.total_gemas], 28,
		Color(1, 0.9, 0.3, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if fmod(juego.t_fin, 1.2) < 0.8:
		_texto(Vector2(0, caja.position.y + 255), "Presiona R para jugar de nuevo", 26,
			Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
