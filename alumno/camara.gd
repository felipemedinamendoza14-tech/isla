# ====================================================================
#  PERSONAJE (Cesar) · Misión 12 (Vigilancia), tal cual.
#  La cámara que sigue al personaje se coloca con vista(): su pose es la
#  INVERSA de la matriz de vista.
# ====================================================================

# M12 · La cámara: de las coordenadas del mundo a los píxeles de la pantalla.
#   mundo --vista--> cámara --perspectiva--> recorte (x, y, z, w) --÷w--> NDC --> píxel
# Usa la clase Matriz4 de la Misión 11.
const M := preload("res://alumno/matrices3d.gd")


# La matriz de vista lleva el mundo a las coordenadas de la cámara: el ojo queda en el
# origen y la cámara mira hacia −z. Es la INVERSA de la pose de la cámara: sus filas son
# derecha, arriba y atrás.
static func vista(ojo: Vector3, objetivo: Vector3, arriba: Vector3) -> M.Matriz4:
	var adelante := (objetivo - ojo).normalized()
	var derecha := adelante.cross(arriba).normalized()
	var arriba_real := derecha.cross(adelante)
	var atras := -adelante
	return M.Matriz4.new([
		derecha.x, derecha.y, derecha.z, -derecha.dot(ojo),
		arriba_real.x, arriba_real.y, arriba_real.z, -arriba_real.dot(ojo),
		atras.x, atras.y, atras.z, -atras.dot(ojo),
		0.0, 0.0, 0.0, 1.0])


# Perspectiva con el campo de visión VERTICAL en grados, como Camera3D.fov. El aspecto
# (ancho / alto) escala la x.
static func perspectiva(fov_vertical: float, aspecto: float, cerca: float, lejos: float) -> M.Matriz4:
	var f := 1.0 / tan(deg_to_rad(fov_vertical) / 2.0)
	return M.Matriz4.new([
		f / aspecto, 0.0, 0.0, 0.0,
		0.0, f, 0.0, 0.0,
		0.0, 0.0, -(lejos + cerca) / (lejos - cerca), -2.0 * lejos * cerca / (lejos - cerca),
		0.0, 0.0, -1.0, 0.0])


# Ortográfica: `alto` es la altura visible en unidades del mundo, como Camera3D.size. No
# divide entre la profundidad: w queda en 1.
static func ortografica(alto: float, aspecto: float, cerca: float, lejos: float) -> M.Matriz4:
	return M.Matriz4.new([
		2.0 / (alto * aspecto), 0.0, 0.0, 0.0,
		0.0, 2.0 / alto, 0.0, 0.0,
		0.0, 0.0, -2.0 / (lejos - cerca), -(lejos + cerca) / (lejos - cerca),
		0.0, 0.0, 0.0, 1.0])


# M·(x, y, z, 1) completo, sin dividir: las coordenadas de recorte.
static func a_recorte(m: M.Matriz4, p: Vector3) -> Vector4:
	var r := []
	for fila in 4:
		r.append(m.v[fila * 4] * p.x + m.v[fila * 4 + 1] * p.y + m.v[fila * 4 + 2] * p.z + m.v[fila * 4 + 3])
	return Vector4(r[0], r[1], r[2], r[3])


# Dividir entre w (NDC, de −1 a 1) y pasar a píxeles: la y de la pantalla crece hacia abajo.
static func a_pantalla(recorte: Vector4, tamano: Vector2) -> Vector2:
	var x := recorte.x / recorte.w
	var y := recorte.y / recorte.w
	return Vector2((x * 0.5 + 0.5) * tamano.x, (1.0 - (y * 0.5 + 0.5)) * tamano.y)


static func proyectar(pv: M.Matriz4, p: Vector3, tamano: Vector2) -> Vector2:
	return a_pantalla(a_recorte(pv, p), tamano)


# Delante de la cámara (w > 0) y dentro del volumen de visión (NDC entre −1 y 1).
static func visible(pv: M.Matriz4, p: Vector3) -> bool:
	var c := a_recorte(pv, p)
	if c.w <= 0.0:
		return false
	return absf(c.x / c.w) <= 1.0 and absf(c.y / c.w) <= 1.0 and absf(c.z / c.w) <= 1.0
