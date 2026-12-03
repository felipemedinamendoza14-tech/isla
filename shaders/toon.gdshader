// =====================================================================
//  MUNDO (Santiago) · Shader toon, escrito por nosotros.
//  La luz se parte en "bandas" de color plano en lugar de un degradado.
//  Color final = color de vertice (COLOR) x tinte x textura.
//  Qué cambiar en la defensa:
//    - "bandas": de 2 a 8 escalones de luz (p. ej. pasar de 2 a 4).
//    - "brillo_borde": el brillo del contorno (rim).
//    - "repeticion": cuantas veces se repite la textura.
// =====================================================================
shader_type spatial;
render_mode cull_back;

uniform vec4 tinte : source_color = vec4(1.0);
uniform int bandas : hint_range(2, 8) = 4;
uniform float brillo_borde : hint_range(0.0, 1.0) = 0.25;
// Textura (si no se asigna, vale blanco y no cambia nada)
uniform sampler2D textura : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float repeticion = 1.0;

void fragment() {
	vec3 tex = texture(textura, UV * repeticion).rgb;
	ALBEDO = COLOR.rgb * tinte.rgb * tex;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Borde: mientras mas de lado se ve la superficie (normal casi perpendicular
	// a la vista), mas brilla.
	float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * borde * brillo_borde;
}

void light() {
	// Producto punto normal · luz = cuanta luz recibe la cara (0 a 1)
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float n = float(bandas);
	// floor() convierte el degradado en n escalones
	float escalon = clamp(floor(nl * n) / (n - 1.0), 0.0, 1.0);
	// ATTENUATION trae las sombras de la luz
	DIFFUSE_LIGHT += escalon * ATTENUATION * LIGHT_COLOR / PI;
}
