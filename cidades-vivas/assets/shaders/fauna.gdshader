shader_type spatial;
render_mode diffuse_burley;

// R = tom, G = altura, B = pigmento. A projeção acompanha cada peça do bicho.
// No cavalo a posição antes da animação vem em UV e UV2.
uniform sampler2D coat : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float repeats;
uniform float relief;
uniform float rough;
uniform bool skinned;
varying vec3 local;
varying float strength;

void vertex() {
	local = skinned ? vec3(UV, UV2.x) : VERTEX;
	strength = skinned ? UV2.y : 1.0;
}

void fragment() {
	vec3 p = local * repeats;
	vec3 w = abs(cross(dFdx(p), dFdy(p)));
	w /= max(max(w.x, w.y), max(w.z, 1e-12));
	w = w * w;
	w /= max(w.x + w.y + w.z, 1e-6);
	vec3 tx = texture(coat, p.zy).rgb * w.x + texture(coat, p.zx).rgb * w.y + texture(coat, p.xy).rgb * w.z;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec3 col = base * (1.0 + strength * (tx.r - 0.47) * 1.3);
	col = mix(col, vec3(0.013, 0.008, 0.005), smoothstep(0.14, 0.78, tx.b) * strength);
	ALBEDO = OUTPUT_IS_SRGB ? pow(col, vec3(1.0 / 2.2)) : col;
	ROUGHNESS = rough + 0.08 * (0.5 - tx.r);
	SPECULAR = 0.28;
	RIM = 0.18;
	RIM_TINT = 0.6;
	// Relevo no espaço da superfície, inclusive onde a projeção troca de eixo.
	vec3 a = cross(dFdy(VERTEX), NORMAL);
	vec3 b = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), a);
	vec3 grad = dFdx(tx.g) * a + dFdy(tx.g) * b;
	if (abs(det) > 1e-12) {
		NORMAL = normalize(NORMAL - grad * (strength * relief / det));
	}
}
