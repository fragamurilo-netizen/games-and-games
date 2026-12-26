shader_type spatial;
// Casca de árvore e estipe de palmeira. UV em volta do tronco (1 volta = 1 ladrilho) e ao longo dele
// (1 ladrilho = 1,5 m), dadas por MeshBatch.tube e TreeMesh. Musgo perto do chão e na face de cima.
// COLOR: g = luz (dentro da copa e no pé), a = quanto balança.
render_mode depth_draw_opaque;

global uniform float cv_wet;
global uniform vec4 cv_breeze;
global uniform float cv_wind;
global uniform sampler2D nat_casca_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_casca_relevo : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_palmeira_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_palmeira_relevo : repeat_enable, filter_linear_mipmap_anisotropic;

uniform vec4 tone : source_color = vec4(0.43, 0.31, 0.22, 1.0);
uniform int kind = 0; // 0 casca grossa, 1 estipe e casca lisa
uniform float moss = 0.5;

const vec3 AVG_ROUGH = vec3(0.170, 0.130, 0.100);
const vec3 AVG_SMOOTH = vec3(0.230, 0.200, 0.165);

varying vec3 local;
varying float up;
varying float plant;

float hash13(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// o mesmo balanço de ramo.gdshader, para a folha não soltar do galho
	float wk = clamp(cv_wind / 6.0, 0.25, 3.2);
	float t = TIME + cv_breeze.z * 0.1 - dot(wp.xz, cv_breeze.xy) * 0.18;
	float gust = 0.78 + 0.22 * sin(TIME * 0.7 - dot(wp.xz, cv_breeze.xy) * 0.09);
	vec3 lean = vec3(cv_breeze.x, 0.0, cv_breeze.y) * max(wk - 0.8, 0.0) * 0.12 * gust;
	vec3 off = (vec3(sin(t) * 0.06, 0.0, cos(t * 0.8) * 0.05) * wk + lean) * COLOR.a;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	local = VERTEX;
	up = (MODEL_NORMAL_MATRIX * NORMAL).y;
	plant = fract(dot(fract(MODEL_MATRIX[3].xz * vec2(0.1371, 0.2153)), vec2(17.19, 7.61)));
}

void fragment() {
	vec2 uv = UV + vec2(plant * 3.0, plant * 7.0);
	vec3 c;
	vec3 r;
	if (kind == 0) {
		c = texture(nat_casca_cor, uv).rgb / AVG_ROUGH;
		r = texture(nat_casca_relevo, uv).rgb;
	} else {
		c = texture(nat_palmeira_cor, uv).rgb / AVG_SMOOTH;
		r = texture(nat_palmeira_relevo, uv).rgb;
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	float det = ux.x * uy.y - ux.y * uy.x;
	vec3 T = (dx * uy.y - dy * ux.y) * sign(det);
	vec3 B = (dy * ux.x - dx * uy.x) * sign(det);
	vec2 tilt = r.rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (T / max(length(T), 1e-7) * tilt.x + B / max(length(B), 1e-7) * tilt.y) * 1.1);
	float patchy = vn(local * vec3(3.0, 1.2, 3.0));
	vec3 col = tone.rgb * c * (0.80 + 0.40 * patchy);
	// musgo e limo: no pé, na face de cima dos galhos e em manchas
	float m = smoothstep(0.45, 0.8, patchy * 0.6 + 0.45 * exp(-max(local.y, 0.0) * 0.9) + 0.35 * max(up, 0.0)) * moss;
	col = mix(col, vec3(0.115, 0.145, 0.050) * (0.45 + 0.75 * r.b), m * 0.75);
	ALBEDO = col * (1.0 - 0.38 * cv_wet);
	ROUGHNESS = mix(0.93, 0.55, cv_wet);
	SPECULAR = 0.25;
	AO = COLOR.g * (0.45 + 0.55 * smoothstep(0.0, 0.5, r.b));
	AO_LIGHT_AFFECT = 0.45;
}
