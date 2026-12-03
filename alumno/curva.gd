# ====================================================================
#  JUEGO (Felipe) · Datos de un obstáculo (va en cada nodo ObstaculoN).
#  Los puntos de control son los nodos Guias/Puntos/P0, P1, ...: si se mueven
#  en el editor, la curva cambia. La curva se calcula en juego.gd.
# ====================================================================
extends Node3D

## "bezier": De Casteljau con todos los puntos. "bspline": B-spline cerrada.
@export_enum("bezier", "bspline") var tipo: String = "bezier"
## Unidades del mundo por segundo sobre la curva.
@export var velocidad := 5.0
## true: llega al final y regresa. false: al llegar al final vuelve a empezar.
@export var ida_y_vuelta := true


# Los puntos de control en (x, z) del piso, en el orden de los nodos.
func puntos_control() -> Array:
	var puntos := []
	for p in get_node("Guias/Puntos").get_children():
		var n := p as Node3D
		puntos.append(Vector2(n.global_position.x, n.global_position.z))
	return puntos
