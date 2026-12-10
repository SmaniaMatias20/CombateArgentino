shader_type canvas_item;
// Traje alternativo: gira el tono de los colores saturados (la ropa) y deja casi igual la piel y los grises.
uniform float giro : hint_range(0.0, 1.0) = 0.5;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
	vec4 col = COLOR;          // ya trae la textura (y el modulate del parpadeo al recibir golpes)
	vec3 hsv = rgb2hsv(col.rgb);
	float h = hsv.x;
	// rojos, naranjas y marrones (piel, pelo, cuero) no se tocan; el resto de la ropa cambia de color
	float tono_piel = step(h, 0.13) + step(0.95, h);
	// rojos muy saturados y oscuros (un poncho, una remera) sí cambian: la piel es más clara y menos saturada
	float rojo_tela = (step(h, 0.03) + step(0.95, h)) * smoothstep(0.6, 0.75, hsv.y) * (1.0 - smoothstep(0.7, 0.85, hsv.z));
	tono_piel = clamp(tono_piel, 0.0, 1.0) * (1.0 - clamp(rojo_tela, 0.0, 1.0));
	float cuanto = (1.0 - clamp(tono_piel, 0.0, 1.0)) * smoothstep(0.15, 0.35, hsv.y);
	hsv.x = fract(hsv.x + giro * cuanto);
	COLOR = vec4(hsv2rgb(hsv), col.a);
}
