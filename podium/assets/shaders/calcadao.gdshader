shader_type spatial;
// Calçada de pedra portuguesa: cubinhos claros e escuros assentados à mão, com ondas largas ao longo do passeio.
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	float onda = 0.42 * sin(p.x * 1.05) + p.y;
	float faixa = fract(onda / 1.9);
	float fw = px / 1.9 + 0.004;
	float escura = smoothstep(0.5 - fw, 0.5 + fw, faixa) * (1.0 - smoothstep(1.0 - fw, 1.0, faixa)) + (1.0 - smoothstep(0.0, fw, faixa)) * 0.5;
	// pedrinha de 5 cm com junta
	vec2 q = p / 0.055 + 0.18 * vec2(sin(p.y * 31.0), sin(p.x * 27.0));
	vec2 c = floor(q);
	vec2 f = abs(fract(q) - 0.5);
	float det = 1.0 - smoothstep(0.012, 0.05, px);
	float tom = mix(1.0, 0.82 + 0.36 * h(c), det);
	float junta = smoothstep(0.40, 0.49, max(f.x, f.y)) * det;
	vec3 clara = vec3(0.56, 0.53, 0.47);
	vec3 preta = vec3(0.075, 0.078, 0.085);
	vec3 a = mix(clara, preta, escura) * tom;
	a = mix(a, vec3(0.20, 0.18, 0.15), junta * 0.7);
	a *= 0.90 + 0.16 * h(floor(p * 0.6));
	ALBEDO = a;
	ROUGHNESS = mix(0.72, 0.95, junta);
	SPECULAR = 0.3;
}
