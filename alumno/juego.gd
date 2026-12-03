# ====================================================================
#  JUEGO (Felipe) · Las reglas: qué se recoge, qué estorba y cómo se gana.
#  - Gemas: Area3D que se recogen al tocarlas (suman puntos).
#  - Obstáculos: bolas de pinchos en curvas Bézier y B-spline (obstaculos.gd,
#    con mis Misiones 8 y 9). Chocar quita una vida.
#  - Estados del juego: JUGANDO, GANO y PERDIO.
#  - Todo lo que cambia con el tiempo se multiplica por delta (dt).
#  - El HUD que dibuja estos datos está en hud.gd.
#
#  Reglas: juntar las 12 gemas antes de que se acabe el tiempo. Los pinchos
#  quitan una vida; caerse al mar cuesta 5 segundos.
#
#  ------------------------------------------------------------------
#  QUÉ CAMBIAR EN LA DEFENSA (todo está en las constantes de abajo)
#  ------------------------------------------------------------------
#  - Pasar una bola de Bézier a B-spline (o al revés): en OBSTACULOS cambia
#    "tipo": "bezier" por "bspline". La B-spline no toca sus puntos de control,
#    por eso su recorrido sale más suave y "redondeado".
#  - Cambiar el recorrido de una bola: mueve sus "puntos" de control.
#  - Más rápida o más lenta: su "velocidad" (unidades por segundo).
#  - Que dé vueltas en vez de ir y venir: "ida_y_vuelta": false.
#  - Agregar una bola: copia una entrada de OBSTACULOS y cambia sus puntos.
#  - Número de gemas o dónde están: agrega o quita posiciones en POSICIONES_GEMAS.
#  - Tiempo y vidas: TIEMPO_TOTAL y VIDAS_INICIALES.
#  - Qué tan cerca tienes que estar para chocar: RADIO_BOLA y RADIO_PERSONAJE.
# ====================================================================
extends Node3D

const Mundo := preload("res://alumno/mundo.gd")
const Obstaculos := preload("res://alumno/obstaculos.gd")

enum Estado { JUGANDO, GANO, PERDIO }

const TIEMPO_TOTAL := 120.0       # segundos para juntar todo
const VIDAS_INICIALES := 3
const PENALIZACION_MAR := 5.0     # segundos que se pierden al caer al agua
const RADIO_BOLA := 0.9
const RADIO_PERSONAJE := 0.6

# Dónde está cada gema (x, z): las posiciones del boceto.
const POSICIONES_GEMAS := [
	Vector2(-8.6, 5.6), Vector2(-11.4, -10.3), Vector2(-5.8, 19.7), Vector2(-0.6, 12.2),
	Vector2(3.2, 3.9), Vector2(-12.6, 13.4), Vector2(4.1, -4.4), Vector2(5.5, -13.9),
	Vector2(-2.6, -10.7), Vector2(12.3, 14.1), Vector2(11.2, -0.2), Vector2(-17.6, -1.0),
]

# Los obstáculos. Los puntos de control están en (x, z) del piso.
const OBSTACULOS := [
	{"tipo": "bezier", "velocidad": 5.0, "ida_y_vuelta": true,
		"puntos": [Vector2(-19, -4), Vector2(-6, -22), Vector2(8, 16), Vector2(19, 2)]},
	{"tipo": "bezier", "velocidad": 5.5, "ida_y_vuelta": true,
		"puntos": [Vector2(8, -19), Vector2(24, -4), Vector2(14, 12), Vector2(0, 19)]},
	{"tipo": "bspline", "velocidad": 6.0, "ida_y_vuelta": false,
		"puntos": [Vector2(12, 0), Vector2(9, 9), Vector2(0, 13), Vector2(-9, 9),
			Vector2(-13, 0), Vector2(-9, -9), Vector2(0, -12), Vector2(9, -9)]},
]

var mundo
var personaje

var estado: int = Estado.JUGANDO
var tiempo := TIEMPO_TOTAL       # lo que queda en el reloj
var puntos := 0
var total_gemas := 0
var vidas := VIDAS_INICIALES
var motivo := ""                 # por qué terminó (se muestra en la pantalla final)
var aviso := ""
var aviso_t := 0.0
var t_juego := 0.0               # segundos desde que empezó (mueve las bolas)
var t_fin := 0.0                 # segundos desde que terminó
var invulnerable := 0.0          # tiempo sin poder recibir otro golpe
var gemas: Array = []            # las Area3D que siguen en el mapa
var obstaculos: Array = []       # {nodo, camino, largo, velocidad, ida_y_vuelta}

var _guias: Node3D
var _sonidos := {}


func _init() -> void:
	_accion("reiniciar", [KEY_R, KEY_ENTER])
	_accion("guias", [KEY_F1])


static func _accion(nombre: String, teclas: Array) -> void:
	if InputMap.has_action(nombre):
		return
	InputMap.add_action(nombre)
	for k in teclas:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(nombre, ev)


func jugando() -> bool:
	return estado == Estado.JUGANDO


func gano() -> bool:
	return estado == Estado.GANO


func _ready() -> void:
	_crear_sonidos()
	_crear_gemas()
	_crear_obstaculos()
	personaje.cayo_al_mar.connect(_on_cayo_al_mar)


# =====================================================================
#  GEMAS: Area3D. Cuando el cuerpo del personaje entra en su esfera, Godot
#  manda la señal body_entered y se recoge.
# =====================================================================
func _crear_gemas() -> void:
	total_gemas = POSICIONES_GEMAS.size()
	for i in total_gemas:
		_crear_gema(i, POSICIONES_GEMAS[i])


func _crear_gema(i: int, p: Vector2) -> void:
	# Color con el modelo HSV: el tono (H) recorre el arcoíris de una gema a otra
	var color := Color.from_hsv(float(i) / total_gemas, 0.85, 1.0)
	var area := Area3D.new()
	area.name = "Gema%d" % i
	area.position = Vector3(p.x, mundo.altura(p.x, p.y) + 1.1, p.y)
	var cs := CollisionShape3D.new()
	var forma := SphereShape3D.new()
	forma.radius = 0.95
	cs.shape = forma
	area.add_child(cs)

	var visual := Node3D.new()
	visual.name = "Visual"
	area.add_child(visual)
	var malla := SphereMesh.new()      # 4 segmentos y 2 anillos = un octaedro (rombo 3D)
	malla.radius = 0.4
	malla.height = 1.0
	malla.radial_segments = 4
	malla.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.45
	mat.metallic = 0.2
	mat.roughness = 0.25
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	visual.add_child(mi)

	# Rayo de luz para ver la gema desde lejos
	var rayo := CylinderMesh.new()
	rayo.top_radius = 0.05
	rayo.bottom_radius = 0.05
	rayo.height = 7.0
	rayo.radial_segments = 6
	var mat_r := StandardMaterial3D.new()
	mat_r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_r.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_r.albedo_color = Color(color.r, color.g, color.b, 0.3)
	var mr := MeshInstance3D.new()
	mr.mesh = rayo
	mr.material_override = mat_r
	mr.position = Vector3(0, 3.5, 0)
	mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(mr)

	area.body_entered.connect(_on_gema_tocada.bind(area))
	add_child(area)
	gemas.append(area)


func _on_gema_tocada(cuerpo: Node3D, area: Area3D) -> void:
	if cuerpo != personaje or not jugando() or not gemas.has(area):
		return
	gemas.erase(area)
	puntos += 1
	_sonar("gema")
	_avisar("¡Gema %d de %d!" % [puntos, total_gemas])
	area.set_deferred("monitoring", false)
	# Se encoge y desaparece
	var visual: Node3D = area.get_node("Visual")
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector3.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(area.queue_free)
	if puntos >= total_gemas:
		_terminar(Estado.GANO, "¡Juntaste todas las gemas!")


# =====================================================================
#  OBSTÁCULOS: cada uno guarda su ruta ya muestreada (una polilínea) y su
#  largo, para avanzar sobre ella por distancia.
# =====================================================================
func _crear_obstaculos() -> void:
	_guias = Node3D.new()
	_guias.name = "GuiasCurvas"      # puntos de control y polígono (tecla F1)
	_guias.visible = false
	add_child(_guias)
	for i in OBSTACULOS.size():
		var d: Dictionary = OBSTACULOS[i]
		var camino := Obstaculos.ruta(d["puntos"], d["tipo"])
		var nodo := _crear_bola_pinchos()
		nodo.name = "Obstaculo%d" % i
		add_child(nodo)
		obstaculos.append({"nodo": nodo, "camino": camino, "largo": Obstaculos.Bezier.largo(camino),
			"velocidad": d["velocidad"], "ida_y_vuelta": d["ida_y_vuelta"]})
		_marcar_camino(camino)
		_dibujar_guias(d["puntos"], d["tipo"] == "bspline")
	_mover_obstaculos()


# Coloca cada bola en el punto de su ruta que le toca en t_juego.
func _mover_obstaculos() -> void:
	for ob in obstaculos:
		var d := Obstaculos.distancia(ob["velocidad"], t_juego, ob["largo"], ob["ida_y_vuelta"])
		ob["nodo"].global_position = Obstaculos.posicion(ob["camino"], d, mundo.altura)


# Puntitos naranjas sobre la ruta, para que el jugador vea por dónde pasa la bola.
func _marcar_camino(camino: PackedVector2Array) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.1)
	var esf := SphereMesh.new()
	esf.radius = 0.14
	esf.height = 0.28
	esf.radial_segments = 6
	esf.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = esf
	var paso := 3     # un puntito cada 3 muestras
	mm.instance_count = camino.size() / paso
	for k in mm.instance_count:
		var p: Vector2 = camino[k * paso]
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(p.x, maxf(mundo.altura(p.x, p.y), 0.3) + 0.2, p.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# F1: puntos de control (esferas azules) y su polígono de control (líneas).
# En la B-spline cerrada el polígono también se cierra.
func _dibujar_guias(puntos: Array, cerrado: bool) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 0.7, 1.0)
	var esf := SphereMesh.new()
	esf.radius = 0.35
	esf.height = 0.7
	var en_3d := []
	for p in puntos:
		var q := Vector3(p.x, maxf(mundo.altura(p.x, p.y), 0.3) + 1.4, p.y)
		en_3d.append(q)
		var m := MeshInstance3D.new()
		m.mesh = esf
		m.material_override = mat
		m.position = q
		_guias.add_child(m)
	var lineas := ImmediateMesh.new()
	lineas.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var n := en_3d.size() if cerrado else en_3d.size() - 1
	for k in n:
		lineas.surface_add_vertex(en_3d[k])
		lineas.surface_add_vertex(en_3d[(k + 1) % en_3d.size()])
	lineas.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = lineas
	_guias.add_child(mi)


# La bola: una esfera roja con 14 conos (pinchos) apuntando hacia afuera.
func _crear_bola_pinchos() -> Node3D:
	var raiz := Node3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.7
	esf.height = 1.4
	esf.radial_segments = 12
	esf.rings = 6
	var cuerpo := MeshInstance3D.new()
	cuerpo.mesh = esf
	cuerpo.material_override = Mundo.material_toon(Color(0.85, 0.12, 0.10), 3)
	cuerpo.name = "Cuerpo"
	raiz.add_child(cuerpo)
	var cono := CylinderMesh.new()
	cono.top_radius = 0.0
	cono.bottom_radius = 0.22
	cono.height = 0.6
	cono.radial_segments = 6
	cono.rings = 1
	var mat_p := Mundo.material_toon(Color(0.25, 0.20, 0.22), 3)
	var dirs: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				dirs.append(Vector3(sx, sy, sz).normalized())
	for d in dirs:
		var p := MeshInstance3D.new()
		p.mesh = cono
		p.material_override = mat_p
		p.transform = Transform3D(Mundo.base_hacia(d), d * 0.95)
		raiz.add_child(p)
	return raiz


# =====================================================================
#  BUCLE DEL JUEGO: a paso fijo; todo se multiplica por delta
# =====================================================================
func _physics_process(delta: float) -> void:
	if aviso_t > 0.0:
		aviso_t -= delta
	if invulnerable > 0.0:
		invulnerable -= delta

	# Si ya terminó, solo cuenta el tiempo de la pantalla final
	if estado != Estado.JUGANDO:
		t_fin += delta
		return

	t_juego += delta
	tiempo -= delta
	if tiempo <= 0.0:
		tiempo = 0.0
		_terminar(Estado.PERDIO, "Se acabó el tiempo")
		return

	_mover_obstaculos()

	# Colisión por distancia: pinchos contra el centro del personaje
	var centro: Vector3 = personaje.global_position + Vector3(0, 0.9, 0)
	for ob in obstaculos:
		var bola: Vector3 = ob["nodo"].global_position
		if invulnerable <= 0.0 and Obstaculos.choca(bola, centro, RADIO_BOLA, RADIO_PERSONAJE):
			_golpe(bola)
			break


func _process(delta: float) -> void:
	# Solo efectos: las gemas giran y flotan, las bolas ruedan
	for i in gemas.size():
		var visual: Node3D = gemas[i].get_node("Visual")
		visual.rotation.y += 2.0 * delta
		visual.position.y = sin(t_juego * 2.2 + i) * 0.15
	for ob in obstaculos:
		var nodo: Node3D = ob["nodo"]
		nodo.rotation.x += 1.6 * delta
		nodo.rotation.y += 1.1 * delta

	# Parpadea mientras es invulnerable
	personaje.modelo.visible = invulnerable <= 0.0 or fmod(t_juego, 0.2) < 0.1

	if Input.is_action_just_pressed("guias"):
		_guias.visible = not _guias.visible
	if Input.is_action_just_pressed("reiniciar"):
		get_tree().reload_current_scene()


# Te pegó una bola: menos una vida, un empujón y un rato invulnerable.
func _golpe(pos_obstaculo: Vector3) -> void:
	vidas -= 1
	invulnerable = 1.8
	var empuje: Vector3 = personaje.global_position - pos_obstaculo
	empuje.y = 0.0
	if empuje.length() < 0.01:
		empuje = Vector3.BACK
	personaje.empujar(empuje.normalized() * 11.0 + Vector3.UP * 6.0)
	_sonar("golpe")
	_avisar("¡Auch! Te quedan %d vidas" % maxi(vidas, 0))
	if vidas <= 0:
		_terminar(Estado.PERDIO, "Te quedaste sin vidas")


func _on_cayo_al_mar() -> void:
	tiempo = maxf(tiempo - PENALIZACION_MAR, 0.0)
	_sonar("mar")
	_avisar("¡Al agua! -%d s" % int(PENALIZACION_MAR))
	personaje.reaparecer()


# Cambio de estado: JUGANDO -> GANO o PERDIO. El personaje deja de moverse.
func _terminar(nuevo: int, razon: String) -> void:
	estado = nuevo
	motivo = razon
	t_fin = 0.0
	personaje.activo = false
	_sonar("ganar" if nuevo == Estado.GANO else "perder")


func _avisar(texto: String) -> void:
	aviso = texto
	aviso_t = 2.0


# =====================================================================
#  Sonidos hechos con código (no hace falta ningún archivo de audio):
#  una onda cuya frecuencia va de f0 a f1, con un volumen que sube y baja.
# =====================================================================
func _tono(f0: float, f1: float, dur: float, vol: float, cuadrada: bool = false) -> AudioStreamWAV:
	var tasa := 22050
	var n := int(tasa * dur)
	var datos := PackedByteArray()
	datos.resize(n * 2)
	var fase := 0.0
	for i in n:
		var k := float(i) / n
		fase += TAU * lerpf(f0, f1, k) / tasa
		var v := sin(fase)
		if cuadrada:
			v = signf(v) * 0.6
		var env := minf(1.0, k * 30.0) * (1.0 - k)
		datos.encode_s16(i * 2, int(clampf(v * env * vol, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = tasa
	w.stereo = false
	w.data = datos
	return w


func _crear_sonidos() -> void:
	var defs := {
		"gema": _tono(880.0, 1320.0, 0.18, 0.45),
		"golpe": _tono(180.0, 60.0, 0.28, 0.6, true),
		"mar": _tono(400.0, 140.0, 0.4, 0.4),
		"ganar": _tono(523.0, 1046.0, 0.6, 0.5),
		"perder": _tono(330.0, 110.0, 0.8, 0.5, true),
	}
	for nombre in defs:
		var reproductor := AudioStreamPlayer.new()
		reproductor.stream = defs[nombre]
		add_child(reproductor)
		_sonidos[nombre] = reproductor


func _sonar(nombre: String) -> void:
	_sonidos[nombre].play()
