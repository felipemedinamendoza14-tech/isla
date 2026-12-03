# ====================================================================
#  JUEGO (Felipe) · Obstáculos: bolas de pinchos que recorren curvas.
#  Las curvas se calculan en 2D, en el plano (x, z) del piso, con mis funciones
#  de la Misión 8 (bezier.gd) y la Misión 9 (bspline.gd). La altura la pone el
#  terreno. Es la misma idea que drones.gd de mi Rally (Jefe 2).
# ====================================================================

const Bezier := preload("res://alumno/bezier.gd")
const Bspline := preload("res://alumno/bspline.gd")

const MUESTRAS_BEZIER := 100   # tramos de la polilínea de una Bézier
const MUESTRAS_TRAMO := 16     # muestras por cada tramo de la B-spline
const ALTO_BOLA := 1.1         # la bola va un poco arriba del piso


# La ruta de un obstáculo como polilínea en (x, z).
#   "bezier":  De Casteljau con todos los puntos. Pasa por el primero y el último;
#              los de en medio solo jalan la curva.
#   "bspline": B-spline cúbica CERRADA. No pasa por ningún punto de control, solo se
#              acerca a ellos, y da la vuelta completa (el final se une con el inicio).
static func ruta(puntos: Array, tipo: String) -> PackedVector2Array:
	if tipo == "bspline":
		return Bspline.bspline_cerrada(puntos, MUESTRAS_TRAMO)
	return Bezier.muestrear(puntos, MUESTRAS_BEZIER)


# Cuánto ha avanzado sobre la ruta (en unidades del mundo) después de `tiempo` segundos.
# Ida y vuelta: llega al final y regresa, como distancia_dron del Rally.
# Si no, al llegar al final vuelve a empezar (sirve para las rutas cerradas).
static func distancia(velocidad: float, tiempo: float, largo: float, ida_y_vuelta: bool) -> float:
	if largo <= 0.0:
		return 0.0
	if not ida_y_vuelta:
		return fposmod(velocidad * tiempo, largo)
	var vuelta := fposmod(velocidad * tiempo, 2.0 * largo)
	return vuelta if vuelta <= largo else 2.0 * largo - vuelta


# El punto en 3D: la (x, z) que da la curva y la altura del terreno en ese lugar.
# Se avanza por DISTANCIA (punto_a_distancia de la Misión 8) y no por t, para que
# la bola vaya a velocidad pareja aunque los puntos de control estén disparejos.
static func posicion(camino: PackedVector2Array, d: float, altura: Callable) -> Vector3:
	var p := Bezier.punto_a_distancia(camino, d)
	return Vector3(p.x, maxf(altura.call(p.x, p.y), 0.3) + ALTO_BOLA, p.y)


# Choque por distancia: si el centro de la bola y el del personaje están más cerca
# que la suma de sus radios, se tocan.
static func choca(bola: Vector3, personaje: Vector3, radio_bola: float, radio_personaje: float) -> bool:
	return bola.distance_to(personaje) < radio_bola + radio_personaje
