# ====================================================================
#  JUEGO (Felipe) · Mi Misión 9 (Pista), tal cual la entregué.
#  Aquí no se cambia nada: el proyecto solo la usa.
# ====================================================================

# B-splines cúbicas uniformes. Cada tramo i usa cuatro puntos de control
# consecutivos, P[i] a P[i + 3], y cuatro funciones de base que suman 1.
# Godot no trae B-splines: aquí está toda la matemática.
# Los índices dan la vuelta con el módulo (%), así que la misma función sirve
# para una curva abierta y para una cerrada (periódica).

# Las cuatro funciones de base en t (de 0 a 1). Suman 1: cada punto de la curva
# es un promedio de cuatro puntos de control.
static func base(t: float) -> Array:
	var u := 1.0 - t
	return [
		u * u * u / 6.0,
		(3.0 * t * t * t - 6.0 * t * t + 4.0) / 6.0,
		(-3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0) / 6.0,
		t * t * t / 6.0,
	]

# El punto del tramo i en el parámetro t: el promedio de P[i] a P[i + 3] con los
# pesos de la base. La curva no pasa por los puntos de control.
static func bspline(P: Array, i: int, t: float) -> Vector2:
	var b := base(t)
	var punto := Vector2.ZERO
	for k in range(4):
		punto += P[(i + k) % P.size()] * b[k]
	return punto

# Cuántos tramos tiene la curva: uno por punto si es cerrada y tres menos si es abierta.
static func numero_de_tramos(P: Array, cerrada: bool = false) -> int:
	if cerrada:
		return P.size()
	return maxi(P.size() - 3, 0)

# Una polilínea con n muestras por tramo, más el punto final.
static func _polilinea(P: Array, tramos: int, n: int) -> PackedVector2Array:
	var polilinea := PackedVector2Array()
	if tramos < 1:
		return polilinea
	for i in range(tramos):
		for k in range(n):
			polilinea.append(bspline(P, i, float(k) / n))
	polilinea.append(bspline(P, tramos - 1, 1.0))
	return polilinea

# La curva abierta: empieza en (P0 + 4·P1 + P2) / 6, no en P0.
static func bspline_abierta(P: Array, n: int) -> PackedVector2Array:
	return _polilinea(P, numero_de_tramos(P, false), n)

# La curva cerrada: los índices dan la vuelta, así que el último punto es el primero.
static func bspline_cerrada(P: Array, n: int) -> PackedVector2Array:
	return _polilinea(P, numero_de_tramos(P, true), n)

# Hacia dónde avanza la curva en el tramo i, en t, de largo 1: la derivada de la base.
static func tangente_bspline(P: Array, i: int, t: float) -> Vector2:
	var d := [
		-(1.0 - t) * (1.0 - t) / 2.0,
		(3.0 * t * t - 4.0 * t) / 2.0,
		(-3.0 * t * t + 2.0 * t + 1.0) / 2.0,
		t * t / 2.0,
	]
	var v := Vector2.ZERO
	for k in range(4):
		v += P[(i + k) % P.size()] * d[k]
	return v.normalized()

# Los tramos que cambian al mover el punto `indice` por `desplazamiento`. Se mide:
# se mueve el punto en una copia y se compara cada tramo, en cinco valores de t.
static func tramos_afectados(P: Array, indice: int, desplazamiento: Vector2, cerrada: bool = false) -> Array:
	var movidos := P.duplicate()
	movidos[indice] = P[indice] + desplazamiento
	var afectados := []
	for i in range(numero_de_tramos(P, cerrada)):
		var cambia := false
		for paso in range(5):
			var t := paso / 4.0
			if bspline(P, i, t).distance_to(bspline(movidos, i, t)) > 0.000001:
				cambia = true
		if cambia:
			afectados.append(i)
	return afectados
