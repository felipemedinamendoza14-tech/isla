# ====================================================================
#  MUNDO (Santiago) · Misión 13 (Alfarería), tal cual.
#  El terreno se arma con esta misma idea: vértices, normales e índices.
# ====================================================================

# Mallas de triángulos y superficies. Una malla es un Dictionary con tres arreglos:
#   "vertices": PackedVector3Array  los puntos
#   "normales": PackedVector3Array  una normal por vértice
#   "indices":  PackedInt32Array    tres índices por triángulo (son números de vértice)
#
# En Godot la cara FRONTAL de un triángulo es la que ve sus vértices en orden HORARIO,
# al revés que en Hearn y Foley, que usan el antihorario. Con esa regla las caras que
# miran hacia afuera de un sólido son las que Godot dibuja.


# La normal de la cara frontal del triángulo a, b, c: (c − a) × (b − a), de largo 1.
static func normal_cara(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	return (c - a).cross(b - a).normalized()


# Eliminación de caras ocultas: la cara se ve si el ojo está del lado de su normal.
static func cara_visible(a: Vector3, b: Vector3, c: Vector3, ojo: Vector3) -> bool:
	return normal_cara(a, b, c).dot(ojo - a) > 0.0


# Un paralelepípedo centrado en el origen. Cada cara lleva sus cuatro vértices propios
# (24 en total) para que cada uno tenga la normal de su cara.
static func malla_caja(tamano: Vector3) -> Dictionary:
	var h := tamano / 2.0
	# normal, u, v con u × v = normal
	var caras := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var indices := PackedInt32Array()
	for cara in caras:
		var n: Vector3 = cara[0]
		var u: Vector3 = cara[1] * h
		var w: Vector3 = cara[2] * h
		var centro := n * h
		var base := vertices.size()
		# Las cuatro esquinas, en sentido antihorario visto desde afuera...
		for esquina in [centro - u - w, centro + u - w, centro + u + w, centro - u + w]:
			vertices.append(esquina)
			normales.append(n)
		# ...y los dos triángulos en orden horario, para que la cara frontal mire hacia afuera.
		indices.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	return {"vertices": vertices, "normales": normales, "indices": indices}


# Esfera por bandas de latitud. La costura (θ = 0 y θ = 2π) se duplica: cada fila tiene
# segmentos + 1 vértices, así que hay (bandas + 1) · (segmentos + 1). En los polos va un
# solo triángulo por segmento.
static func esfera(radio: float, bandas: int, segmentos: int) -> Dictionary:
	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in bandas + 1:
		var phi := PI * i / bandas
		for j in segmentos + 1:
			var theta := TAU * j / segmentos
			var n := Vector3(sin(phi) * sin(theta), cos(phi), sin(phi) * cos(theta))
			vertices.append(n * radio)
			normales.append(n)
	for i in bandas:
		for j in segmentos:
			var a := i * (segmentos + 1) + j
			var b := a + 1
			var c := a + segmentos + 1
			var d := c + 1
			if i != 0:
				indices.append_array([a, b, c])
			if i != bandas - 1:
				indices.append_array([b, d, c])
	return {"vertices": vertices, "normales": normales, "indices": indices}


# Superficie de revolución alrededor del eje y. `perfil` son puntos (r, y) de abajo hacia
# arriba, con r > 0. Cada fila tiene segmentos + 1 vértices (costura duplicada).
static func revolucion(perfil: PackedVector2Array, segmentos: int) -> Dictionary:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for q in perfil:
		for j in segmentos + 1:
			var theta := TAU * j / segmentos
			vertices.append(Vector3(q.x * sin(theta), q.y, q.x * cos(theta)))
	for i in perfil.size() - 1:
		for j in segmentos:
			var a := i * (segmentos + 1) + j
			var b := a + 1
			var c := a + segmentos + 1
			var d := c + 1
			indices.append_array([a, c, b, b, c, d])
	return {"vertices": vertices, "normales": normales_suaves(vertices, indices), "indices": indices}


# La normal de cada vértice: el promedio de las normales de las caras que lo tocan.
static func normales_suaves(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var suma := PackedVector3Array()
	suma.resize(vertices.size())
	for t in range(0, indices.size(), 3):
		var n := (vertices[indices[t + 2]] - vertices[indices[t]]).cross(vertices[indices[t + 1]] - vertices[indices[t]])
		for k in 3:
			suma[indices[t + k]] += n
	for i in suma.size():
		suma[i] = suma[i].normalized()
	return suma


# Lo que Godot dibuja: un ArrayMesh con una superficie de triángulos.
static func a_arraymesh(malla: Dictionary) -> ArrayMesh:
	var arreglos := []
	arreglos.resize(Mesh.ARRAY_MAX)
	arreglos[Mesh.ARRAY_VERTEX] = malla["vertices"]
	arreglos[Mesh.ARRAY_NORMAL] = malla["normales"]
	arreglos[Mesh.ARRAY_INDEX] = malla["indices"]
	var arraymesh := ArrayMesh.new()
	arraymesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arreglos)
	return arraymesh
