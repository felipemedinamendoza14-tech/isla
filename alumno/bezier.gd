# ====================================================================
#  JUEGO (Felipe) · Mi Misión 8 (Ruta), tal cual la entregué.
#  Aquí no se cambia nada: el proyecto solo la usa.
# ====================================================================

# Curvas de Bézier con el algoritmo de De Casteljau. Sirve para cualquier número
# de puntos de control; la curva cúbica usa cuatro.
# Aquí no entra Curve2D: la matemática está escrita a mano. Curve2D solo se usa
# en ruta.gd, para comparar.

# Un nivel de De Casteljau: entre cada pareja de puntos vecinos, el punto que
# está a la fracción t del camino. Con n puntos salen n - 1.
static func _siguiente_nivel(nivel: Array, t: float) -> Array:
	var resultado := []
	for i in range(nivel.size() - 1):
		resultado.append(nivel[i] * (1.0 - t) + nivel[i + 1] * t)
	return resultado

# El punto de la curva en el parámetro t (de 0 a 1): se repite el nivel hasta
# que quede un solo punto.
static func bezier(puntos: Array, t: float) -> Vector2:
	if puntos.is_empty():
		return Vector2.ZERO
	var nivel := puntos.duplicate()
	for _paso in range(puntos.size() - 1):
		nivel = _siguiente_nivel(nivel, t)
	return nivel[0]

# La curva como una polilínea: n tramos, así que n + 1 puntos, con t = 0, 1/n, 2/n... 1.
static func muestrear(puntos: Array, n: int) -> PackedVector2Array:
	var polilinea := PackedVector2Array()
	for i in range(n + 1):
		polilinea.append(bezier(puntos, float(i) / n))
	return polilinea

# El largo de una polilínea: la suma de lo que mide cada tramo.
static func largo(polilinea: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, polilinea.size()):
		total += polilinea[i].distance_to(polilinea[i - 1])
	return total

# El punto que está a la distancia d del inicio, medida a lo largo de la polilínea.
# Si d se pasa del final, devuelve el último punto.
static func punto_a_distancia(polilinea: PackedVector2Array, d: float) -> Vector2:
	if polilinea.is_empty():
		return Vector2.ZERO
	if d <= 0.0:
		return polilinea[0]
	var recorrido := 0.0
	for i in range(1, polilinea.size()):
		var tramo := polilinea[i].distance_to(polilinea[i - 1])
		if tramo > 0.0 and recorrido + tramo >= d:
			var fraccion := (d - recorrido) / tramo
			return polilinea[i - 1] + (polilinea[i] - polilinea[i - 1]) * fraccion
		recorrido += tramo
	return polilinea[polilinea.size() - 1]

# La dirección en que avanza la curva en t, de largo 1. Es el último segmento de
# De Casteljau: cuando quedan dos puntos, la recta que los une es la tangente.
# Si la curva se detiene en ese punto devuelve (0, 0).
static func tangente(puntos: Array, t: float) -> Vector2:
	if puntos.size() < 2:
		return Vector2.ZERO
	var nivel := puntos.duplicate()
	for _paso in range(puntos.size() - 2):
		nivel = _siguiente_nivel(nivel, t)
	return (nivel[1] - nivel[0]).normalized()
