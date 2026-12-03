# ====================================================================
#  MUNDO (Santiago) · Árbol fractal en 3D.
#  Es la regla del árbol de la Misión 10 (Bosque), ahora en el espacio:
#     "Un árbol de nivel n es un tronco con dos árboles de nivel n − 1 en la punta."
#  Cada rama hija mide RAZON de la anterior y se abre ANGULO hacia un lado.
#  En 3D, cada nivel gira 90° el plano en el que se abren las dos ramas, para
#  que el árbol no quede plano como en la misión.
#
#  Cuántas ramas tiene: con n niveles son 2^(n+1) − 1 ramas y 2^n puntas.
#     n = 4  →  31 ramas y 16 puntas (hojas)
#     n = 5  →  63 ramas y 32 puntas: al subir un nivel, cada punta se vuelve
#               un tronco con dos ramas nuevas, por eso se duplican.
#
#  Qué cambiar en la defensa: NIVELES, RAZON y ANGULO.
# ====================================================================

const NIVELES := 4          # niveles de la recursión (el tronco es el nivel más alto)
const RAZON := 0.72         # cada rama mide 0.72 de la anterior
const ANGULO := 0.5         # radianes que se abre cada rama hacia su lado
const LARGO := 2.0          # largo del tronco
const GROSOR := 0.28        # radio del tronco
const TAMANO_HOJA := 6.0    # la esfera de hojas, antes de la escala acumulada


# Todo el árbol en UNA sola malla con dos superficies: 0 = madera y 1 = hojas.
# `escala` hace cada árbol un poco distinto.
static func malla_arbol(escala: float, mat_tronco: Material, mat_hojas: Material) -> ArrayMesh:
	# Las piezas: un cilindro de alto 1 y una esfera de radio 0.5. Cada rama es una
	# copia del cilindro con su propia transformación.
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = 0.7
	cilindro.bottom_radius = 1.0
	cilindro.height = 1.0
	cilindro.radial_segments = 6
	cilindro.rings = 1
	cilindro.cap_bottom = false
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	esfera.radial_segments = 7
	esfera.rings = 4

	var madera := SurfaceTool.new()
	madera.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hojas := SurfaceTool.new()
	hojas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inicio := Transform3D(Basis.from_scale(Vector3.ONE * escala), Vector3.ZERO)
	_rama(madera, hojas, cilindro, esfera, inicio, NIVELES)

	var malla := madera.commit()
	hojas.commit(malla)
	malla.surface_set_material(0, mat_tronco)
	malla.surface_set_material(1, mat_hojas)
	return malla


# Una rama y, si no es la última, sus dos hijas (RECURSIÓN).
# `t` es el sistema de coordenadas de la rama: su base está en t.origin y la
# rama crece hacia el +y de ese sistema.
static func _rama(madera: SurfaceTool, hojas: SurfaceTool, cilindro: Mesh, esfera: Mesh,
		t: Transform3D, nivel: int) -> void:
	# El tronco: el cilindro escalado a (GROSOR, LARGO, GROSOR) y subido a media altura.
	var tronco := t * Transform3D(Basis.from_scale(Vector3(GROSOR, LARGO, GROSOR)), Vector3(0, LARGO * 0.5, 0))
	madera.append_from(cilindro, 0, tronco)
	# El sistema de la punta: el mismo, trasladado LARGO hacia arriba.
	var punta := t * Transform3D(Basis(), Vector3(0, LARGO, 0))

	# Caso base: en el nivel 0 ya no hay ramas, van las hojas.
	if nivel == 0:
		hojas.append_from(esfera, 0, punta * Transform3D(Basis.from_scale(Vector3.ONE * TAMANO_HOJA), Vector3.ZERO))
		return

	# Dos hijas: una hacia cada lado. Primero se abre ANGULO (giro en z), después se
	# gira 90° el plano de apertura (giro en y) y al final se achica a RAZON.
	for lado in [-1.0, 1.0]:
		var giro := Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, lado * ANGULO)
		var hija := punta * Transform3D(giro.scaled(Vector3.ONE * RAZON), Vector3.ZERO)
		_rama(madera, hojas, cilindro, esfera, hija, nivel - 1)


# Cuántas ramas tiene un árbol de n niveles (para comprobar a mano).
static func numero_de_ramas(n: int) -> int:
	return int(pow(2, n + 1)) - 1
