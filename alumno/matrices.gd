# ====================================================================
#  JUEGO (Felipe) · Mi Misión 7, tal cual: matrices 3×3 para el plano.
#  El HUD la usa para colocar sus paneles con una matriz de traslación.
# ====================================================================

# Matrices homogéneas 3×3 para el plano. Un punto (x, y) se escribe como la
# columna (x, y, 1): ese 1 es lo que permite trasladar con una multiplicación.
# Solo a_transform2d, al final, usa una clase de Godot (Transform2D).

# Una matriz 3×3: nueve números, fila por fila.
#   | v[0] v[1] v[2] |
#   | v[3] v[4] v[5] |
#   | v[6] v[7] v[8] |
# En las matrices de este archivo la última fila siempre es 0 0 1.
class Matriz3:
	var v: Array = [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]

	func _init(valores: Array = []) -> void:
		if valores.size() == 9:
			v = valores.duplicate()

# La matriz que no cambia nada.
static func identidad() -> Matriz3:
	return Matriz3.new()

# Traslación: la columna de la derecha lleva el desplazamiento.
static func trasladar(d: Vector2) -> Matriz3:
	return Matriz3.new([1.0, 0.0, d.x, 0.0, 1.0, d.y, 0.0, 0.0, 1.0])

# Escalamiento respecto al origen: la diagonal lleva los factores.
static func escalar(s: Vector2) -> Matriz3:
	return Matriz3.new([s.x, 0.0, 0.0, 0.0, s.y, 0.0, 0.0, 0.0, 1.0])

# Rotación respecto al origen. Con la y hacia abajo, un ángulo positivo gira en
# el sentido del reloj.
static func rotar(angulo: float) -> Matriz3:
	var c := cos(angulo)
	var s := sin(angulo)
	return Matriz3.new([c, -s, 0.0, s, c, 0.0, 0.0, 0.0, 1.0])

# Sesgado horizontal: x' = x + k·y.
static func sesgar(k: float) -> Matriz3:
	return Matriz3.new([1.0, k, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0])

# Producto A·B: al aplicarlo a un punto se aplica primero B y después A.
static func multiplicar(a: Matriz3, b: Matriz3) -> Matriz3:
	var resultado := []
	for fila in 3:
		for columna in 3:
			var suma := 0.0
			for i in 3:
				suma += a.v[fila * 3 + i] * b.v[i * 3 + columna]
			resultado.append(suma)
	return Matriz3.new(resultado)

# M·(x, y, 1). La última fila es 0 0 1, así que el resultado sigue valiendo 1.
static func aplicar(m: Matriz3, p: Vector2) -> Vector2:
	return Vector2(m.v[0] * p.x + m.v[1] * p.y + m.v[2], m.v[3] * p.x + m.v[4] * p.y + m.v[5])

# La primera matriz de la lista se aplica primero: componer([A, B, C]) = C·B·A.
static func componer(lista: Array) -> Matriz3:
	var resultado := identidad()
	for m in lista:
		resultado = multiplicar(m, resultado)
	return resultado

# Rotar alrededor de un punto c: llevar c al origen, rotar y devolver c.
static func rotar_alrededor(c: Vector2, angulo: float) -> Matriz3:
	return componer([trasladar(-c), rotar(angulo), trasladar(c)])

# Godot guarda la misma 3×3 en tres columnas: x, y y origin. La fila 0 0 1 queda
# implícita.
static func a_transform2d(m: Matriz3) -> Transform2D:
	return Transform2D(Vector2(m.v[0], m.v[3]), Vector2(m.v[1], m.v[4]), Vector2(m.v[2], m.v[5]))
