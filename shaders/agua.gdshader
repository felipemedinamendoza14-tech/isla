// =====================================================================
//  MUNDO (Santiago) · Shader de agua, escrito por nosotros.
//  vertex():   olas = suma de senos que se mueven con TIME.
//              La normal sale de la DERIVADA de la ola (pendiente en x y en z).
//  fragment(): el color va de la costa (claro) a lo hondo (oscuro) segun la
//              distancia al centro de la isla.
//  Qué cambiar: "amplitud" (altura de las olas) y los dos colores.
// =====================================================================
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 color_costa : source_color = vec4(0.18, 0.75, 0.80, 0.70);
uniform vec4 color_hondo : source_color = vec4(0.04, 0.22, 0.55, 0.92);
uniform float amplitud : hint_range(0.0, 0.5) = 0.14;

varying float ola;
varying vec3 pos_mundo;

void vertex() {
	float a = amplitud;
	float x = VERTEX.x;
	float z = VERTEX.z;
	float w = a * sin(x * 0.45 + TIME * 1.4)
			+ a * 0.8 * cos(z * 0.35 + TIME * 1.1)
			+ a * sin((x + z) * 0.2 + TIME * 0.7);
	float dwdx = a * 0.45 * cos(x * 0.45 + TIME * 1.4)
			+ a * 0.2 * cos((x + z) * 0.2 + TIME * 0.7);
	float dwdz = -a * 0.8 * 0.35 * sin(z * 0.35 + TIME * 1.1)
			+ a * 0.2 * cos((x + z) * 0.2 + TIME * 0.7);
	VERTEX.y += w;
	NORMAL = normalize(vec3(-dwdx, 1.0, -dwdz));
	ola = w;
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = clamp(length(pos_mundo.xz) / 70.0, 0.0, 1.0);
	vec4 c = mix(color_costa, color_hondo, smoothstep(0.25, 0.8, d));
	ALBEDO = c.rgb + vec3(ola * 0.5);
	ALPHA = c.a;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.9;
}
