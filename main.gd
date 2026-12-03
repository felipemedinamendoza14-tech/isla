# ====================================================================
#  MAIN · Junta las partes de los tres roles.
#    Mundo     (Santiago) -> alumno/mundo.gd, mallas.gd, fractales.gd y shaders/
#    Personaje (Cesar)    -> alumno/personaje.gd, matrices3d.gd y camara.gd
#    Juego     (Felipe)   -> alumno/juego.gd, obstaculos.gd, bezier.gd, bspline.gd,
#                            hud.gd y matrices.gd
# ====================================================================
extends Node3D

const Mundo := preload("res://alumno/mundo.gd")
const Personaje := preload("res://alumno/personaje.gd")
const Juego := preload("res://alumno/juego.gd")
const Hud := preload("res://alumno/hud.gd")


func _ready() -> void:
	# 1) La isla
	var mundo = Mundo.new()
	mundo.name = "Mundo"
	add_child(mundo)

	# 2) El personaje, en el centro de la isla
	var pj = Personaje.new()
	pj.name = "Personaje"
	pj.inicio = mundo.punto_inicio()
	pj.position = pj.inicio
	add_child(pj)

	# 3) Las reglas: gemas, obstáculos y estados
	var juego = Juego.new()
	juego.name = "Juego"
	juego.mundo = mundo
	juego.personaje = pj
	add_child(juego)

	# 4) El HUD va en una capa 2D encima del 3D
	var capa := CanvasLayer.new()
	capa.name = "CapaHUD"
	var hud = Hud.new()
	hud.juego = juego
	capa.add_child(hud)
	add_child(capa)
