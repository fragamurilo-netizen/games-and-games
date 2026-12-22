shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
// Coroa que cada gota levanta quando bate na água e na areia.
#include "res://assets/shaders/mar.gdshaderinc"
uniform float quantas = 1.0;
uniform float decl_areia = 0.085;
uniform float mar_aberto = 0.0;
uniform vec3 luz = vec3(0.7);
varying float vida; varying float a; varying vec2 q;
vec3 h3(float i) { return fract(sin(vec3(i * 12.9898, i * 78.233, i * 37.719)) * 43758.5453); }
void vertex() {
	float id = VERTEX.z; vec3 h = h3(id + 3.0);
	float T = 0.26; float tt = t_mar / T + h.x * 9.0; float n = floor(tt); vida = fract(tt);
	vec3 r = h3(id * 1.7 + n * 13.1);
	vec3 cam = CAMERA_POSITION_WORLD;
	float R = 15.0; float raio = R * sqrt(r.x); float an = r.y * 6.2832;
	vec2 p = floor(cam.xz) + vec2(cos(an), sin(an)) * raio;
	float zs = costa(p.x).x;
	float y = swell_fundo(p) * 0.6 + mare;
	float s = p.y - zs;
	if (s > 0.0 && mar_aberto < 0.5) y = max(3.2 * (1.0 - exp(-s * decl_areia / 3.2)), mare) + 0.01;
	a = step(r.z, quantas);
	for (int k = 0; k < n_ondas; k++) if (p.y > ondas[k].x - 9.0 && p.y < ondas[k].x + 12.0 && ondas[k].x < zs) a = 0.0;
	float d = distance(cam, vec3(p.x, y, p.y));
	float tam = mix(0.012, 0.034, vida) * (0.6 + h.y) + d * 0.0006;
	a *= smoothstep(R, R * 0.6, d) * smoothstep(0.4, 1.2, d);
	vec3 dx_ = normalize(cross(vec3(0.0, 1.0, 0.0), cam - vec3(p.x, y, p.y)));
	vec3 P = vec3(p.x, y, p.y) + dx_ * VERTEX.x * tam + vec3(0.0, (VERTEX.y * 0.5 + 0.5) * tam * 1.7, 0.0);
	if (a <= 0.0) P = cam - vec3(0.0, 9999.0, 0.0);
	q = VERTEX.xy; VERTEX = (VIEW_MATRIX * vec4(P, 1.0)).xyz; NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	// coroa: dois filetes abrindo e a gota que pula no meio
	float h = q.y * 0.5 + 0.5; float ab = 0.25 + 0.7 * vida;
	float fio = smoothstep(0.16, 0.0, abs(abs(q.x) - ab * (0.35 + h * 0.65))) * smoothstep(1.0 - vida * 0.5, 0.0, h);
	float gota = smoothstep(0.16, 0.05, length(vec2(q.x * 0.7, h - 0.25 - 2.2 * vida * (1.0 - vida))));
	ALBEDO = luz; ALPHA = clamp(fio * 0.7 + gota, 0.0, 1.0) * (1.0 - vida) * a * 0.75;
}
