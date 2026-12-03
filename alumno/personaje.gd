# ====================================================================
#  PERSONAJE (Cesar) · El que juegas: cómo se mueve y cómo lo sigue la cámara.
#  - Movimiento con teclado NORMALIZADO: en diagonal no va más rápido.
#  - Salto con gravedad: todo se multiplica por delta (dt), así no depende de
#    los cuadros por segundo.
#  - Cámara en perspectiva que lo sigue, suavizada con k = 1 − e^(−v·dt).
#    Su pose sale de la matriz de vista de la Misión 12 (camara.gd).
#  - El modelo gira con rotar_y de la Misión 11 (matrices3d.gd).
#  - Animación por cuadros clave (AnimationPlayer hecho por código): idle,
#    caminar y salto.
#
#  Qué cambiar en la defensa:
#    - Velocidad: VEL.   Salto más corto sin tocar la gravedad: baja VEL_SALTO.
#    - Cámara más rápida al seguirte: SUAVIZADO_CAM (sigue usando dt, así que
#      no cambia con los FPS).
#    - Caminar → correr según la velocidad: en _elegir_animacion(), speed_scale
#      ya crece con la rapidez; para correr, sube VEL y el tope de "rapidez".
# ====================================================================
extends CharacterBody3D

const Mundo := preload("res://alumno/mundo.gd")
const Matrices := preload("res://alumno/matrices3d.gd")
const Camara := preload("res://alumno/camara.gd")

signal cayo_al_mar

const VEL := 7.0
const ACEL := 38.0
const FRENO := 30.0
const GRAVEDAD := 26.0
const VEL_SALTO := 10.0
const NIVEL_MAR := -1.3      # si el personaje baja de esta altura, se "ahoga"
const DIST_CAM := 7.5
const ALTO_CAM := 3.4
const SUAVIZADO_CAM := 6.0   # qué tan rápido alcanza la cámara su lugar (1/s)

var activo := true
var inicio := Vector3.ZERO
var yaw_cam := 0.0
var yaw_modelo := 0.0        # hacia dónde mira el modelo (radianes, eje y)
var giro: Node3D             # nodo que gira con la matriz rotar_y
var modelo: Node3D           # el cuerpo; lo mueve la animación
var camara: Camera3D
var anim: AnimationPlayer
var _stun := 0.0
var _coyote := 0.0
var _alto_cam := ALTO_CAM
const SENS_MOUSE := 0.005


func _init() -> void:
	_accion("izq", [KEY_A, KEY_LEFT])
	_accion("der", [KEY_D, KEY_RIGHT])
	_accion("arr", [KEY_W, KEY_UP])
	_accion("aba", [KEY_S, KEY_DOWN])
	_accion("saltar", [KEY_SPACE])
	_accion("cam_izq", [KEY_Q])
	_accion("cam_der", [KEY_E])


static func _accion(nombre: String, teclas: Array) -> void:
	if InputMap.has_action(nombre):
		return
	InputMap.add_action(nombre)
	for k in teclas:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(nombre, ev)


func _ready() -> void:
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.5
	_construir_colision()
	_construir_modelo()
	_construir_animaciones()
	camara = Camera3D.new()
	camara.name = "Camara"
	camara.top_level = true      # no hereda la rotacion del personaje
	camara.fov = 68.0
	camara.far = 400.0
	add_child(camara)
	camara.make_current()
	_mover_camara(0.0, true)


# Mouse: con el clic derecho presionado se gira la cámara (y sube o baja)
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ev.pressed else Input.MOUSE_MODE_VISIBLE
	elif ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw_cam -= ev.relative.x * SENS_MOUSE
		_alto_cam = clampf(_alto_cam + ev.relative.y * 0.02, 0.8, 9.0)


# ---------------------------------------------------------------------
#  Fisica: se ejecuta a paso fijo, todo se multiplica por delta
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	# 1) Entrada: ejes -1..1 y vector normalizado (la diagonal no es mas rapida)
	var entrada := Vector2.ZERO
	if activo:
		entrada.x = Input.get_axis("izq", "der")
		entrada.y = Input.get_axis("arr", "aba")
		if entrada.length() > 0.0:
			entrada = entrada.normalized()
		yaw_cam += Input.get_axis("cam_izq", "cam_der") * 2.0 * delta

	# 2) La direccion se gira segun hacia donde mira la camara
	var dir := Vector3(entrada.x, 0.0, entrada.y).rotated(Vector3.UP, yaw_cam)

	# 3) Aceleracion horizontal (move_toward evita el arranque brusco)
	if _stun > 0.0:
		_stun -= delta
	else:
		var objetivo := dir * VEL
		var a := ACEL if dir.length() > 0.0 else FRENO
		velocity.x = move_toward(velocity.x, objetivo.x, a * delta)
		velocity.z = move_toward(velocity.z, objetivo.z, a * delta)

	# 4) Gravedad y salto (con "coyote time": 0.12 s para saltar tras dejar el borde)
	if is_on_floor():
		_coyote = 0.12
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		_coyote -= delta
		velocity.y -= GRAVEDAD * delta
	if activo and _coyote > 0.0 and Input.is_action_just_pressed("saltar"):
		velocity.y = VEL_SALTO
		_coyote = 0.0

	move_and_slide()

	# 5) Girar el modelo suavemente hacia donde camina. La rotación se arma con la
	#    matriz rotar_y de la Misión 11 y se pasa al nodo con a_transform3d.
	if dir.length() > 0.1 and _stun <= 0.0:
		var objetivo_yaw := atan2(dir.x, dir.z)
		yaw_modelo = lerp_angle(yaw_modelo, objetivo_yaw, 1.0 - exp(-14.0 * delta))
	giro.transform = Matrices.a_transform3d(Matrices.rotar_y(yaw_modelo))

	_elegir_animacion()
	_mover_camara(delta, false)

	if activo and global_position.y < NIVEL_MAR:
		cayo_al_mar.emit()


func empujar(v: Vector3) -> void:
	velocity = v
	_stun = 0.35
	_coyote = 0.0


func reaparecer() -> void:
	global_position = inicio
	velocity = Vector3.ZERO
	_stun = 0.0
	_mover_camara(0.0, true)


# ---------------------------------------------------------------------
#  Cámara en perspectiva que sigue al personaje
#  1) Dónde debería estar: detrás y arriba del foco, girada yaw_cam.
#  2) Se acerca a ese lugar con k = 1 − e^(−SUAVIZADO_CAM · dt): con más FPS el
#     dt es más chico y cada paso también, así que llega igual de rápido.
#  3) Su pose es la INVERSA de la matriz de vista (Misión 12): vista() lleva el
#     mundo a la cámara; affine_inverse() lleva la cámara al mundo.
# ---------------------------------------------------------------------
func _mover_camara(delta: float, de_golpe: bool) -> void:
	var foco := global_position + Vector3(0.0, 1.4, 0.0)
	var deseada := foco + Vector3(0.0, _alto_cam, DIST_CAM).rotated(Vector3.UP, yaw_cam)
	# Si una colina o un árbol tapa al personaje, la cámara se acerca (como un "spring arm")
	var q := PhysicsRayQueryParameters3D.create(foco, deseada, 1, [get_rid()])
	var choque := get_world_3d().direct_space_state.intersect_ray(q)
	if not choque.is_empty():
		deseada = choque["position"] + (foco - deseada).normalized() * 0.5
	var k := 1.0 if de_golpe else 1.0 - exp(-SUAVIZADO_CAM * delta)
	var ojo := camara.global_position.lerp(deseada, k)
	var vista := Camara.vista(ojo, foco, Vector3.UP)
	camara.global_transform = Matrices.a_transform3d(vista).affine_inverse()


# ---------------------------------------------------------------------
#  Modelo hecho con primitivas (cajas, esferas, cilindros)
# ---------------------------------------------------------------------
func _construir_colision() -> void:
	var cs := CollisionShape3D.new()
	var forma := CapsuleShape3D.new()
	forma.radius = 0.35
	forma.height = 1.7
	cs.shape = forma
	cs.position = Vector3(0, 0.85, 0)
	add_child(cs)


func _pieza(padre: Node3D, malla: Mesh, color: Color, pos: Vector3, nombre: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = malla
	mi.material_override = Mundo.material_toon(color, 3)
	mi.position = pos
	padre.add_child(mi)
	return mi


func _caja(tam: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = tam
	return b


func _esfera(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s


func _pivote(nombre: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = nombre
	p.position = pos
	modelo.add_child(p)
	return p


# El cuerpo: Giro (lo gira la matriz) -> Modelo (lo mueve la animación) -> piezas.
# Las piernas y los brazos cuelgan de un "pivote" en la cadera y el hombro, para
# que al rotar giren desde ahí y no desde su centro.
func _construir_modelo() -> void:
	giro = Node3D.new()
	giro.name = "Giro"
	add_child(giro)
	modelo = Node3D.new()
	modelo.name = "Modelo"
	giro.add_child(modelo)
	var camiseta := Color(0.15, 0.45, 0.85)
	var piel := Color(0.95, 0.75, 0.58)
	var pantalon := Color(0.22, 0.22, 0.32)
	var cafe := Color(0.40, 0.26, 0.14)
	var rojo := Color(0.85, 0.15, 0.12)

	_pieza(modelo, _caja(Vector3(0.62, 0.72, 0.36)), camiseta, Vector3(0, 1.0, 0), "Torso")
	_pieza(modelo, _caja(Vector3(0.42, 0.5, 0.2)), cafe, Vector3(0, 1.02, -0.27), "Mochila")
	_pieza(modelo, _esfera(0.27), piel, Vector3(0, 1.62, 0), "Cabeza")
	_pieza(modelo, _esfera(0.045), Color.BLACK, Vector3(-0.1, 1.66, 0.24), "OjoI")
	_pieza(modelo, _esfera(0.045), Color.BLACK, Vector3(0.1, 1.66, 0.24), "OjoD")
	var ala := CylinderMesh.new()
	ala.top_radius = 0.4
	ala.bottom_radius = 0.4
	ala.height = 0.04
	ala.radial_segments = 14
	_pieza(modelo, ala, rojo, Vector3(0, 1.82, 0), "GorroAla")
	var cono := CylinderMesh.new()
	cono.top_radius = 0.0
	cono.bottom_radius = 0.28
	cono.height = 0.34
	cono.radial_segments = 12
	_pieza(modelo, cono, rojo, Vector3(0, 1.99, 0), "Gorro")

	for lado in [-1, 1]:
		var sufijo := "I" if lado < 0 else "D"
		var pierna := _pivote("Pierna" + sufijo, Vector3(0.15 * lado, 0.65, 0))
		_pieza(pierna, _caja(Vector3(0.22, 0.62, 0.24)), pantalon, Vector3(0, -0.31, 0), "Muslo")
		_pieza(pierna, _caja(Vector3(0.25, 0.12, 0.34)), cafe, Vector3(0, -0.6, 0.04), "Zapato")
		var brazo := _pivote("Brazo" + sufijo, Vector3(0.40 * lado, 1.3, 0))
		_pieza(brazo, _caja(Vector3(0.16, 0.56, 0.18)), camiseta, Vector3(0, -0.26, 0), "Manga")
		_pieza(brazo, _esfera(0.09), piel, Vector3(0, -0.58, 0), "Mano")


# ---------------------------------------------------------------------
#  Animacion por keyframes: cada animacion es una lista de (tiempo, valor)
#  por propiedad. Todas las animaciones tocan las MISMAS propiedades para que
#  al cambiar de una a otra no queden miembros "congelados".
# ---------------------------------------------------------------------
func _pista(a: Animation, ruta: String, tiempos: Array, valores: Array, cubica: bool = false) -> void:
	var i := a.add_track(Animation.TYPE_VALUE)
	# Las rutas son relativas a este personaje (raiz de la animacion)
	var camino := ruta if ruta.begins_with("Modelo:") else "Modelo/" + ruta
	a.track_set_path(i, NodePath(camino))
	a.track_set_interpolation_type(i, Animation.INTERPOLATION_CUBIC if cubica else Animation.INTERPOLATION_LINEAR)
	for k in tiempos.size():
		a.track_insert_key(i, tiempos[k], valores[k])


func _construir_animaciones() -> void:
	anim = AnimationPlayer.new()
	anim.name = "Animador"
	giro.add_child(anim)       # las rutas "Modelo/..." son relativas a Giro
	var lib := AnimationLibrary.new()

	# --- CAMINAR (0.8 s, en ciclo): piernas y brazos opuestos + rebote del cuerpo
	var cam := Animation.new()
	cam.length = 0.8
	cam.loop_mode = Animation.LOOP_LINEAR
	var t := [0.0, 0.2, 0.4, 0.6, 0.8]
	_pista(cam, "PiernaI:rotation", t, [Vector3(0, 0, 0), Vector3(0.9, 0, 0), Vector3(0, 0, 0), Vector3(-0.9, 0, 0), Vector3(0, 0, 0)], true)
	_pista(cam, "PiernaD:rotation", t, [Vector3(0, 0, 0), Vector3(-0.9, 0, 0), Vector3(0, 0, 0), Vector3(0.9, 0, 0), Vector3(0, 0, 0)], true)
	_pista(cam, "BrazoI:rotation", t, [Vector3(0, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0), Vector3(0.7, 0, 0), Vector3(0, 0, 0)], true)
	_pista(cam, "BrazoD:rotation", t, [Vector3(0, 0, 0), Vector3(0.7, 0, 0), Vector3(0, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0)], true)
	_pista(cam, "Modelo:position", [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8],
		[Vector3(0, 0, 0), Vector3(0, 0.06, 0), Vector3(0, 0, 0), Vector3(0, 0.06, 0), Vector3(0, 0, 0),
		Vector3(0, 0.06, 0), Vector3(0, 0, 0), Vector3(0, 0.06, 0), Vector3(0, 0, 0)])
	_pista(cam, "Modelo:scale", [0.0, 0.8], [Vector3.ONE, Vector3.ONE])
	lib.add_animation("caminar", cam)

	# --- IDLE (2 s, en ciclo): respiracion y brazos que se balancean un poco
	var idle := Animation.new()
	idle.length = 2.0
	idle.loop_mode = Animation.LOOP_LINEAR
	var t2 := [0.0, 1.0, 2.0]
	_pista(idle, "PiernaI:rotation", [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	_pista(idle, "PiernaD:rotation", [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	_pista(idle, "BrazoI:rotation", t2, [Vector3(0, 0, 0.06), Vector3(0, 0, 0.14), Vector3(0, 0, 0.06)], true)
	_pista(idle, "BrazoD:rotation", t2, [Vector3(0, 0, -0.06), Vector3(0, 0, -0.14), Vector3(0, 0, -0.06)], true)
	_pista(idle, "Modelo:position", [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	_pista(idle, "Modelo:scale", t2, [Vector3.ONE, Vector3(1, 1.025, 1), Vector3.ONE], true)
	lib.add_animation("idle", idle)

	# --- SALTO (no se repite): brazos arriba, piernas recogidas, estiramiento
	var salto := Animation.new()
	salto.length = 1.0
	salto.loop_mode = Animation.LOOP_NONE
	_pista(salto, "PiernaI:rotation", [0.0, 0.25, 1.0], [Vector3.ZERO, Vector3(-0.5, 0, 0), Vector3(-0.5, 0, 0)])
	_pista(salto, "PiernaD:rotation", [0.0, 0.25, 1.0], [Vector3.ZERO, Vector3(0.6, 0, 0), Vector3(0.6, 0, 0)])
	_pista(salto, "BrazoI:rotation", [0.0, 0.25, 1.0], [Vector3.ZERO, Vector3(-2.6, 0, 0.2), Vector3(-2.6, 0, 0.2)])
	_pista(salto, "BrazoD:rotation", [0.0, 0.25, 1.0], [Vector3.ZERO, Vector3(-2.6, 0, -0.2), Vector3(-2.6, 0, -0.2)])
	_pista(salto, "Modelo:position", [0.0, 1.0], [Vector3.ZERO, Vector3.ZERO])
	_pista(salto, "Modelo:scale", [0.0, 0.12, 0.35, 1.0],
		[Vector3.ONE, Vector3(0.92, 1.1, 0.92), Vector3.ONE, Vector3.ONE])
	lib.add_animation("salto", salto)

	anim.add_animation_library("", lib)
	anim.play("idle")


func _elegir_animacion() -> void:
	var vh := Vector2(velocity.x, velocity.z).length()
	var nombre := "idle"
	var rapidez := 1.0
	if _coyote <= 0.0:
		nombre = "salto"
	elif vh > 0.5:
		nombre = "caminar"
		rapidez = clampf(vh / VEL, 0.6, 1.3)
	if anim.current_animation != nombre:
		anim.play(nombre, 0.15)
	anim.speed_scale = rapidez
