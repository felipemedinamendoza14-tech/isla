# ====================================================================
#  PERSONAJE (Cesar) · El que juegas: cómo se mueve y cómo lo sigue la cámara.
#  - Movimiento con teclado NORMALIZADO: en diagonal no va más rápido.
#  - Salto con gravedad: todo se multiplica por delta (dt), así no depende de
#    los cuadros por segundo.
#  - Cámara en perspectiva que lo sigue, suavizada con k = 1 − e^(−v·dt).
#    Su pose sale de la matriz de vista de la Misión 12 (camara.gd).
#  - El modelo gira con rotar_y de la Misión 11 (matrices3d.gd).
#  - Animación por cuadros clave: idle, caminar y salto.
#
#  Nodos (en main.tscn):
#    Personaje (este script)
#    ├─ Colision          cápsula del cuerpo
#    ├─ Giro              lo gira la matriz rotar_y
#    │  ├─ Modelo         el cuerpo hecho con primitivas; lo mueve la animación
#    │  │  ├─ Torso, Mochila, Cabeza, OjoI, OjoD, GorroAla, Gorro
#    │  │  └─ PiernaI, PiernaD, BrazoI, BrazoD   pivotes en cadera y hombro
#    │  └─ Animador       AnimationPlayer con idle, caminar y salto
#    └─ Camara            top_level: no hereda el giro del personaje
#  Las piezas, sus colores y los cuadros clave se editan en el editor
#  (los cuadros clave en el panel Animación, seleccionando Animador).
# ====================================================================
extends CharacterBody3D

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
var inicio := Vector3.ZERO   # dónde reaparece: donde está puesto en la escena
var yaw_cam := 0.0
var yaw_modelo := 0.0        # hacia dónde mira el modelo (radianes, eje y)

@onready var giro: Node3D = $Giro               # gira con la matriz rotar_y
@onready var modelo: Node3D = $Giro/Modelo      # el cuerpo; lo mueve la animación
@onready var camara: Camera3D = $Camara
@onready var anim: AnimationPlayer = $Giro/Animador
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
	inicio = global_position
	anim.play("idle")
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
#  Animación: según cómo se mueve elige idle, caminar o salto. Al caminar,
#  la animación va más rápido o más lento según la velocidad.
# ---------------------------------------------------------------------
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
