shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
// Gotas caindo em volta da câmera: risco do obturador (2 mm de largura, velocidade terminal de 8 m/s).
uniform vec3 caixa = vec3(26.0, 18.0, 26.0);
uniform vec3 vento;
uniform float quando = 0.0;
uniform float quantas = 1.0;
uniform vec3 luz = vec3(0.6);
uniform float grossura = 0.0021;
uniform float forca = 0.5;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
varying float a; varying vec2 q;
vec3 h3(float i) { return fract(sin(vec3(i * 12.9898, i * 78.233, i * 37.719)) * 43758.5453); }
void vertex() {
	vec3 h = h3(VERTEX.z + 1.0);
	float v = 7.0 + 2.6 * h.y;
	vec3 vel = vec3(vento.x, -v, vento.z);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = h * caixa + vel * quando;
	p = cam + mod(p - cam, caixa) - caixa * 0.5;
	vec3 eixo = vel * 0.024;
	float d = distance(p, cam);
	vec3 lado = normalize(cross(eixo, p - cam));
	float g = max(grossura, d * 0.00075);
	a = clamp(grossura / g, 0.0, 1.0) * forca * smoothstep(0.35, 1.4, d) * smoothstep(caixa.x * 0.5, caixa.x * 0.30, d) * step(h.z, quantas);
	q = VERTEX.xy;
	if (a <= 0.001) p = cam - vec3(0.0, 9999.0, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(p + lado * VERTEX.x * g + eixo * VERTEX.y * 0.5, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	ALBEDO = luz;
	ALPHA = a * (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
}
