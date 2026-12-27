shader_type spatial;
// Pedra solta: foto CC0 projetada pelos três lados, fendas escuras, musgo onde a chuva para e pé sujo de terra.
uniform sampler2D foto : filter_linear_mipmap_anisotropic, repeat_enable;     // A: claro e escuro da rocha; RG: normal
uniform vec3 clara : source_color = vec3(0.60, 0.57, 0.52);
uniform vec3 escura : source_color = vec3(0.24, 0.225, 0.21);
uniform vec3 musgo : source_color = vec3(0.23, 0.29, 0.12);
uniform float verde = 0.6;
uniform float molhada = 0.0;
varying vec3 wp;
varying vec3 wn;
varying float pe;
varying float tom;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe = VERTEX.y;
	tom = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5);
}
void fragment() {
	vec3 w = pow(abs(wn), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 q = wp * 0.55 + tom * 7.0;
	vec4 g = texture(foto, q.zy) * w.x + texture(foto, q.xz) * w.y + texture(foto, q.xy) * w.z;
	vec4 f = texture(foto, q.zy * 3.7) * w.x + texture(foto, q.xz * 3.7) * w.y + texture(foto, q.xy * 3.7) * w.z;
	float a = g.a * 0.65 + f.a * 0.35;
	vec3 c = mix(escura, clara, smoothstep(0.12, 0.88, a)) * mix(0.80, 1.16, tom);
	c *= mix(vec3(1.0), vec3(1.05, 0.98, 0.90), smoothstep(0.4, 0.6, g.r));
	float topo = smoothstep(0.55, 0.88, wn.y + (a - 0.5) * 0.7) * verde * smoothstep(0.30, 0.62, g.a + tom * 0.2);
	c = mix(c, musgo * (0.55 + 0.9 * f.a), topo);
	c *= mix(0.52, 1.0, smoothstep(-0.10, 0.28, pe));
	vec2 r = (g.rg - 0.5) * 1.3 + (f.rg - 0.5) * 0.9;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(r.x, 0.0, r.y) * w.y + vec3(0.0, r.y, r.x) * w.x + vec3(r.x, r.y, 0.0) * w.z, 0.0)).xyz * 0.9);
	ALBEDO = c * mix(1.0, 0.55, molhada);
	ROUGHNESS = mix(0.93, 0.28, molhada * (1.0 - topo));
	SPECULAR = mix(0.22, 0.5, molhada);
	AO = mix(0.6, 1.0, a);
	AO_LIGHT_AFFECT = 0.3;
}
