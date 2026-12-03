# ====================================================================
#  PERSONAJE (Cesar) · Misión 11 (Robot), tal cual.
#  El personaje la usa para girar su modelo con rotar_y.
# ====================================================================

# M11 · Matrices homogéneas 4×4 para el espacio. Un punto (x, y, z) se escribe como la
# columna (x, y, z, 1). Es la Misión 7 con una dimensión más. Solo a_transform3d, al
# final, usa una clase de Godot (Transform3D).
#
# Godot usa un sistema de mano derecha: x a la derecha, y hacia arriba y z hacia quien
# mira la pantalla (la cámara mira hacia −z). Un ángulo positivo gira en sentido
# antihorario visto desde la punta del eje.

# Lo que predije a mano, antes de correr, para cada giro de 90° (π/2):
#   rotar_y(π/2) lleva (1, 0, 0) a ...,  rotar_x(π/2) lleva (0, 1, 0) a ...
#   y rotar_z(π/2) lleva (1, 0, 0) a ...
const PREDICCIONES := [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(0, 1, 0)]


# Una matriz 4×4: dieciséis números, fila por fila.
#   | v[0]  v[1]  v[2]  v[3]  |
#   | v[4]  v[5]  v[6]  v[7]  |
#   | v[8]  v[9]  v[10] v[11] |
#   | v[12] v[13] v[14] v[15] |
class Matriz4:
	var v: Array = [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0]

	func _init(valores: Array = []) -> void:
		if valores.size() == 16:
			v = valores.duplicate()


static func identidad() -> Matriz4:
	return Matriz4.new()


static func trasladar(d: Vector3) -> Matriz4:
	return Matriz4.new([1.0, 0.0, 0.0, d.x, 0.0, 1.0, 0.0, d.y, 0.0, 0.0, 1.0, d.z, 0.0, 0.0, 0.0, 1.0])


static func escalar(s: Vector3) -> Matriz4:
	return Matriz4.new([s.x, 0.0, 0.0, 0.0, 0.0, s.y, 0.0, 0.0, 0.0, 0.0, s.z, 0.0, 0.0, 0.0, 0.0, 1.0])


static func rotar_x(angulo: float) -> Matriz4:
	var c := cos(angulo)
	var s := sin(angulo)
	return Matriz4.new([1.0, 0.0, 0.0, 0.0, 0.0, c, -s, 0.0, 0.0, s, c, 0.0, 0.0, 0.0, 0.0, 1.0])


static func rotar_y(angulo: float) -> Matriz4:
	var c := cos(angulo)
	var s := sin(angulo)
	return Matriz4.new([c, 0.0, s, 0.0, 0.0, 1.0, 0.0, 0.0, -s, 0.0, c, 0.0, 0.0, 0.0, 0.0, 1.0])


static func rotar_z(angulo: float) -> Matriz4:
	var c := cos(angulo)
	var s := sin(angulo)
	return Matriz4.new([c, -s, 0.0, 0.0, s, c, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0])


# Sesgado: x' = x + k·y (la misma regla de la Misión 6; y y z no cambian).
static func sesgar(k: float) -> Matriz4:
	return Matriz4.new([1.0, k, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0])


# A·B: al aplicarla a un punto se aplica primero B y después A.
static func multiplicar(a: Matriz4, b: Matriz4) -> Matriz4:
	var r := []
	for fila in 4:
		for columna in 4:
			var suma := 0.0
			for i in 4:
				suma += a.v[fila * 4 + i] * b.v[i * 4 + columna]
			r.append(suma)
	return Matriz4.new(r)


# M·(x, y, z, 1) con la última fila 0 0 0 1: no hace falta dividir.
static func aplicar(m: Matriz4, p: Vector3) -> Vector3:
	return Vector3(
		m.v[0] * p.x + m.v[1] * p.y + m.v[2] * p.z + m.v[3],
		m.v[4] * p.x + m.v[5] * p.y + m.v[6] * p.z + m.v[7],
		m.v[8] * p.x + m.v[9] * p.y + m.v[10] * p.z + m.v[11])


# La primera de la lista se aplica primero: componer([A, B, C]) = C·B·A.
static func componer(lista: Array) -> Matriz4:
	var resultado := identidad()
	for m in lista:
		resultado = multiplicar(m, resultado)
	return resultado


# Girar alrededor de la recta vertical que pasa por c: llevar c al origen, girar en y
# y devolver c.
static func rotar_alrededor_y(c: Vector3, angulo: float) -> Matriz4:
	return componer([trasladar(-c), rotar_y(angulo), trasladar(c)])


# Lo que hace el inspector con «Rotation» (x, y, z), en radianes: Godot usa el orden
# YXZ, que aplica primero z, después x y al final y.
static func desde_euler(r: Vector3) -> Matriz4:
	return componer([rotar_z(r.z), rotar_x(r.x), rotar_y(r.y)])


# Godot guarda la 4×4 en cuatro columnas: basis.x, basis.y, basis.z y origin. La fila
# 0 0 0 1 queda implícita.
static func a_transform3d(m: Matriz4) -> Transform3D:
	return Transform3D(
		Basis(Vector3(m.v[0], m.v[4], m.v[8]), Vector3(m.v[1], m.v[5], m.v[9]), Vector3(m.v[2], m.v[6], m.v[10])),
		Vector3(m.v[3], m.v[7], m.v[11]))
