shader_type canvas_item;
// Tratamento de cor do atleta no cartaz (4.21.0): cinema, preto e branco, duas tintas, retícula de
// impressão ou a cor do canto por cima da pele.
uniform int grade = 0;
uniform vec4 ink : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 accent : source_color = vec4(0.95, 0.8, 0.4, 1.0);
uniform float cells = 120.0;
uniform float aspect = 1.0;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec3 c = t.rgb;
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	float k = smoothstep(0.03, 0.82, y);
	if (grade == 0) {
		c = mix(vec3(y), c, 0.86);
		c = mix(c * c * (3.0 - 2.0 * c), c, 0.45) * 1.06;
		c += ink.rgb * 0.10 * (1.0 - k);
	} else if (grade == 1) {
		c = vec3(pow(k, 1.35) * 0.98);
	} else if (grade == 2) {
		vec3 dark = ink.rgb * 0.16;
		vec3 light = mix(accent.rgb, vec3(1.0), 0.28);
		c = k < 0.5 ? mix(dark, ink.rgb, k * 2.0) : mix(ink.rgb, light, k * 2.0 - 1.0);
	} else if (grade == 3) {
		vec2 p = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819)) * (vec2(UV.x * aspect, UV.y) * cells);
		float d = length(fract(p) - 0.5);
		float dotted = smoothstep(0.06, -0.06, d - 0.72 * sqrt(max(0.0, 1.0 - pow(k, 0.62))));
		vec3 light = mix(accent.rgb, vec3(1.0), 0.18);
		c = mix(mix(ink.rgb * 0.75, light, smoothstep(0.04, 0.50, k)), ink.rgb * 0.13, dotted * 0.88);
	} else {
		vec3 wash = ink.rgb * (0.30 + 1.75 * k);
		c = mix(vec3(k), wash, 0.58) + vec3(1.0) * pow(k, 4.0) * 0.34;
	}
	// O pé do recorte some no cartaz em vez de acabar numa linha.
	COLOR = vec4(c, t.a * (1.0 - smoothstep(0.90, 1.0, UV.y)));
}
