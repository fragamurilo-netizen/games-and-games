shader_type spatial;
// Pedra solta: a mesma textura de rocha das encostas, projetada pelos três lados, com terra no pé,
// musgo na face de cima e líquen.
global uniform float cv_wet;
global uniform sampler2D nat_rocha_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_rocha_relevo : repeat_enable, filter_linear_mipmap_anisotropic;

uniform vec4 tone : source_color = vec4(0.55, 0.53, 0.50, 1.0);
uniform float moss = 0.5;

const vec3 AVG = vec3(0.260, 0.245, 0.220);

varying vec3 wpos;
varying vec3 wnrm;
varying float low;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	low = COLOR.g;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = wpos * 0.42;
	vec3 c = texture(nat_rocha_cor, p.zy).rgb * w.x + texture(nat_rocha_cor, p.xz).rgb * w.y + texture(nat_rocha_cor, p.xy).rgb * w.z;
	vec3 rx = texture(nat_rocha_relevo, p.zy).rgb;
	vec3 ry = texture(nat_rocha_relevo, p.xz).rgb;
	vec3 rz = texture(nat_rocha_relevo, p.xy).rgb;
	float h = rx.b * w.x + ry.b * w.y + rz.b * w.z;
	vec3 t = vec3(0.0, rx.g * 2.0 - 1.0, rx.r * 2.0 - 1.0) * w.x + vec3(ry.r * 2.0 - 1.0, 0.0, ry.g * 2.0 - 1.0) * w.y
		+ vec3(rz.r * 2.0 - 1.0, rz.g * 2.0 - 1.0, 0.0) * w.z;
	n = normalize(n + t * 0.65);
	vec3 col = tone.rgb * c / AVG;
	float green = smoothstep(0.35, 0.85, n.y + (0.5 - h) * 0.9) * moss;
	col = mix(col, vec3(0.105, 0.135, 0.045) * (0.6 + 0.8 * h), green * 0.65);
	// barro no pé
	col = mix(vec3(0.17, 0.115, 0.072) * (0.6 + 0.8 * h), col, smoothstep(0.0, 0.55, low + (h - 0.5) * 0.4));
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	ALBEDO = col * (1.0 - 0.35 * cv_wet);
	ROUGHNESS = mix(0.88, 0.42, cv_wet);
	SPECULAR = 0.35;
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.5, low)) * (0.55 + 0.45 * smoothstep(0.0, 0.5, h));
	AO_LIGHT_AFFECT = 0.4;
}
