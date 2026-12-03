# ====================================================================
#  MUNDO (Santiago) · La isla: lo que se ve y cómo se ilumina.
#  - Terreno con malla propia (Misión 13, mallas.gd): vértices, normales e
#    índices armados a mano y convertidos a ArrayMesh. No es una primitiva.
#  - Árboles fractales con regla recursiva (fractales.gd, regla de la Misión 10).
#  - Materiales propios: color, brillo (borde) y una textura hecha por código.
#  - Luz direccional con sombras, cielo y niebla.
#  - Shaders propios: shaders/toon.gdshader y shaders/agua.gdshader.
#
#  Qué cambiar en la defensa:
#    - Luz principal: en _construir_luz_y_cielo(), "sol.rotation_degrees"
#      (dirección) y "sol.light_color" (color). La sombra se mueve con la luz.
#    - Bandas del toon: material_toon(color, bandas).
#    - Niveles del fractal: NIVELES en fractales.gd.
#    - Forma de la isla: la función altura().
# ====================================================================
extends Node3D

const Mallas := preload("res://alumno/mallas.gd")
const Fractales := preload("res://alumno/fractales.gd")

const RADIO_ISLA := 44.0
const TAM := 110.0        # lado del terreno en unidades del mundo
const CELDAS := 100       # celdas por lado: (CELDAS + 1)² vértices

# Dónde va cada árbol (x, z): las posiciones del boceto.
const ARBOLES := [
	Vector2(19.9, -14.4), Vector2(14.7, 0.3), Vector2(-12.2, 8.3), Vector2(13.3, -9.7),
	Vector2(-0.8, -16.6), Vector2(-1.0, 19.0), Vector2(-14.9, 18.2), Vector2(-12.7, -3.5),
	Vector2(-21.8, 5.5), Vector2(5.0, 13.8), Vector2(7.9, -11.8), Vector2(16.6, -18.2),
	Vector2(-7.8, -14.0), Vector2(-6.0, 11.8), Vector2(-16.5, -7.5), Vector2(17.6, 7.3),
	Vector2(-6.4, 16.9), Vector2(-12.0, 1.8), Vector2(20.1, -9.2), Vector2(11.4, 4.5),
	Vector2(-22.2, 10.6), Vector2(-9.0, 22.9), Vector2(9.6, -16.8), Vector2(-15.2, 12.8),
	Vector2(9.8, 11.8), Vector2(-17.1, 3.5),
]


func _ready() -> void:
	_construir_terreno()
	_construir_agua()
	_construir_arboles()
	_construir_luz_y_cielo()


# ---------------------------------------------------------------------
#  Utilidades que también usan Personaje y Juego
# ---------------------------------------------------------------------
# Material con el shader toon: un tinte y cuántas bandas de luz.
static func material_toon(color: Color, bandas: int = 4) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/toon.gdshader")
	m.set_shader_parameter("tinte", color)
	m.set_shader_parameter("bandas", bandas)
	return m


# Una base (tres ejes) cuyo eje y apunta hacia `y`: sirve para orientar los pinchos.
static func base_hacia(y: Vector3) -> Basis:
	y = y.normalized()
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func punto_inicio() -> Vector3:
	return Vector3(0.0, altura(0.0, 0.0) + 1.5, 0.0)


# ---------------------------------------------------------------------
#  La forma de la isla: una función h = altura(x, z)
#  isla = pendiente que baja del centro al mar + colinas (senos) + un monte (gaussiana)
# ---------------------------------------------------------------------
func altura(x: float, z: float) -> float:
	var ang := atan2(z, x)
	var d := Vector2(x, z).length() / RADIO_ISLA
	d *= 1.0 + 0.14 * sin(3.0 * ang + 0.7) + 0.08 * sin(5.0 * ang + 2.0)   # costa irregular
	var base := lerpf(3.0, -3.5, smoothstep(0.2, 1.0, d))
	var colinas := sin(x * 0.13 + 1.0) * cos(z * 0.11) * 1.5 \
		+ sin(x * 0.29 + z * 0.23) * 0.45 \
		+ cos(z * 0.37 - x * 0.17) * 0.3
	colinas *= 1.0 - smoothstep(0.45, 0.95, d)
	var monte := 4.5 * exp(-((x + 14.0) * (x + 14.0) + (z - 12.0) * (z - 12.0)) / 70.0)
	return base + colinas + monte


# El color de cada vértice según su altura: arena, pasto, pasto oscuro y roca.
func _color_terreno(x: float, z: float, h: float) -> Color:
	var arena := Color(0.88, 0.80, 0.55)
	var pasto := Color(0.34, 0.66, 0.27)
	var pasto_osc := Color(0.20, 0.48, 0.22)
	var roca := Color(0.58, 0.55, 0.52)
	var c := arena.lerp(pasto, smoothstep(0.3, 1.1, h))
	c = c.lerp(pasto_osc, smoothstep(2.8, 5.0, h) * 0.6)
	c = c.lerp(roca, smoothstep(6.2, 7.4, h))
	if h < -0.2:
		c = c.darkened(clampf(-h * 0.12, 0.0, 0.45))
	var ruido := 0.93 + 0.07 * sin(x * 2.1) * sin(z * 1.7)
	# El color de vértice en Godot es lineal: por eso se convierte desde sRGB.
	return Color(c.r * ruido, c.g * ruido, c.b * ruido).srgb_to_linear()


# ---------------------------------------------------------------------
#  Terreno: la malla se arma igual que en la Misión 13
#  1) una rejilla de (CELDAS + 1)² vértices, cada uno a su altura
#  2) dos triángulos por celda, en orden HORARIO visto desde arriba (la cara
#     frontal en Godot), así la normal (c − a) × (b − a) apunta hacia arriba
#  3) normales suaves: el promedio de las caras que tocan cada vértice
# ---------------------------------------------------------------------
func malla_terreno() -> Dictionary:
	var vertices := PackedVector3Array()
	var colores := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var n := CELDAS + 1
	for j in n:
		for i in n:
			var x := (float(i) / CELDAS - 0.5) * TAM
			var z := (float(j) / CELDAS - 0.5) * TAM
			var h := altura(x, z)
			vertices.append(Vector3(x, h, z))
			colores.append(_color_terreno(x, z, h))
			uvs.append(Vector2(float(i), float(j)) / CELDAS)
	for j in CELDAS:
		for i in CELDAS:
			var a := j * n + i      # esquina (i, j)
			var b := a + 1          # (i + 1, j)
			var c := a + n          # (i, j + 1)
			var d := c + 1          # (i + 1, j + 1)
			indices.append_array([a, b, c, b, d, c])
	return {
		"vertices": vertices,
		"normales": Mallas.normales_suaves(vertices, indices),
		"indices": indices,
		"colores": colores,
		"uvs": uvs,
	}


# Lo mismo que a_arraymesh de la Misión 13, más el color y la UV de cada vértice.
static func a_arraymesh_con_color(malla: Dictionary) -> ArrayMesh:
	var arreglos := []
	arreglos.resize(Mesh.ARRAY_MAX)
	arreglos[Mesh.ARRAY_VERTEX] = malla["vertices"]
	arreglos[Mesh.ARRAY_NORMAL] = malla["normales"]
	arreglos[Mesh.ARRAY_COLOR] = malla["colores"]
	arreglos[Mesh.ARRAY_TEX_UV] = malla["uvs"]
	arreglos[Mesh.ARRAY_INDEX] = malla["indices"]
	var arraymesh := ArrayMesh.new()
	arraymesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arreglos)
	return arraymesh


# Una textura hecha por código: granitos claros y oscuros para que el piso no se
# vea liso. Se repite muchas veces sobre el terreno (uniform "repeticion").
static func textura_grano() -> ImageTexture:
	var lado := 64
	var imagen := Image.create(lado, lado, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for y in lado:
		for x in lado:
			var v := rng.randf_range(0.82, 1.0)
			imagen.set_pixel(x, y, Color(v, v, v))
	imagen.generate_mipmaps()
	return ImageTexture.create_from_image(imagen)


func _construir_terreno() -> void:
	var malla := a_arraymesh_con_color(malla_terreno())
	var mat := material_toon(Color.WHITE, 4)
	mat.set_shader_parameter("textura", textura_grano())
	mat.set_shader_parameter("repeticion", 60.0)
	var mi := MeshInstance3D.new()
	mi.name = "Terreno"
	mi.mesh = malla
	mi.material_override = mat
	add_child(mi)
	# Colisión con la misma malla, para poder caminar encima
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "TerrenoColision"
	var cs := CollisionShape3D.new()
	cs.shape = malla.create_trimesh_shape()
	cuerpo.add_child(cs)
	add_child(cuerpo)


func _construir_agua() -> void:
	var plano := PlaneMesh.new()
	plano.size = Vector2(240, 240)
	plano.subdivide_width = 120
	plano.subdivide_depth = 120
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/agua.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "Agua"
	mi.mesh = plano
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------------
#  Árboles: uno en cada posición de ARBOLES, con su tronco como colisión
# ---------------------------------------------------------------------
func _construir_arboles() -> void:
	var mat_tronco := material_toon(Color(0.30, 0.18, 0.10), 3)
	var mat_hojas := material_toon(Color(0.25, 0.62, 0.22), 4)
	for i in ARBOLES.size():
		var p: Vector2 = ARBOLES[i]
		# Una escala distinta para cada árbol (entre 0.85 y 1.25), siempre la misma
		var escala := 0.85 + 0.4 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var base := Vector3(p.x, altura(p.x, p.y) - 0.1, p.y)
		var mi := MeshInstance3D.new()
		mi.name = "Arbol%d" % i
		mi.mesh = Fractales.malla_arbol(escala, mat_tronco, mat_hojas)
		mi.position = base
		mi.rotation.y = i * 1.3
		add_child(mi)
		var cuerpo := StaticBody3D.new()
		cuerpo.position = base + Vector3(0, 1.2, 0)
		var cs := CollisionShape3D.new()
		var forma := CylinderShape3D.new()
		forma.radius = 0.35 * escala
		forma.height = 2.4
		cs.shape = forma
		cuerpo.add_child(cs)
		add_child(cuerpo)


# ---------------------------------------------------------------------
#  Luz con sombras + cielo + niebla
# ---------------------------------------------------------------------
func _construir_luz_y_cielo() -> void:
	# Luz direccional (el sol): todos sus rayos son paralelos. La rotación decide
	# de dónde viene; con shadow_enabled cada objeto proyecta su sombra.
	var sol := DirectionalLight3D.new()
	sol.name = "Sol"
	sol.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sol.light_energy = 1.25
	sol.light_color = Color(1.0, 0.96, 0.88)
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 90.0
	sol.shadow_blur = 1.5
	add_child(sol)

	# Cielo procedural; también da la luz ambiental (la que llega a las sombras)
	var mat_cielo := ProceduralSkyMaterial.new()
	mat_cielo.sky_top_color = Color.from_hsv(0.58, 0.55, 0.85)
	mat_cielo.sky_horizon_color = Color(0.78, 0.89, 0.96)
	mat_cielo.ground_horizon_color = Color(0.78, 0.89, 0.96)
	mat_cielo.ground_bottom_color = Color(0.25, 0.4, 0.55)
	var cielo := Sky.new()
	cielo.sky_material = mat_cielo
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = cielo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.89, 0.96)
	env.fog_density = 0.005
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
