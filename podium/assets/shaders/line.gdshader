shader_type spatial;
render_mode cull_disabled;
#include "salao.gdshaderinc"
#include "surface_filter.gdshaderinc"
// Linhas pintadas no chão: empurradas um tico para a câmera para não brigar com o piso.
// UV.x = distância ao eixo da faixa, UV.y = meia largura (Stage.lines): a borda da tinta sai um pouco irregular,
// com a espessura da demão pegando luz, e a tinta falha em manchas onde mais se pisa.
uniform vec3 col : source_color = vec3(1.0);
uniform float wear = 0.12;
uniform bool field_overlay = false;     // no futebol a malha cede lugar à marcação analítica
global uniform float temporal_paint;
varying vec3 wp;
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v.xyz *= 0.9985;
	POSITION = PROJECTION_MATRIX * v;
	// UV2 dá a direção transversal da faixa. Quando a câmera temporal
	// oscila menos de um pixel, preserve a cobertura da tinta estreita.
	// Desloca só a borda projetada, sem mexer na altura nem no eixo.
	if (temporal_paint > 0.0 && !field_overlay && POSITION.w > 0.1 && dot(UV2, UV2) > 0.5) {
		vec4 across = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(UV2.x, 0.0, UV2.y, 0.0));
		vec4 along = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(-UV2.y, 0.0, UV2.x, 0.0));
		vec2 ndc = POSITION.xy / POSITION.w;
		vec2 axis = (along.xy - ndc * along.w) * VIEWPORT_SIZE;
		vec2 normal = vec2(-axis.y, axis.x) / max(0.00001, length(axis));
		vec2 offset = (across.xy - ndc * across.w) * VIEWPORT_SIZE;
		float width_px = abs(dot(normal, offset)) * UV.y / POSITION.w;
		float extra = clamp(1.20 - width_px, 0.0, min(0.65, width_px));
		POSITION.xy += normal * sign(dot(normal, offset) * UV.x) * extra * POSITION.w / VIEWPORT_SIZE;
	}
}
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	float near = clamp(1.3 - px * 120.0, 0.0, 1.0);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 nn = up;
	float gasto = wear * (0.5 + (h(floor(p * 60.0)) - 0.5) * resolved_detail(px, 60.0));
	if (field_overlay && px >= 0.045) { discard; }
	if (UV.y > 0.0) {
		float d = UV.y - abs(UV.x);                      // metros até a borda
		// Em MSAA o centro do pixel pode cair fora da malha com algumas
		// amostras ainda cobertas. Descartá-lo corta a linha em tracejados.
		vec3 g = dFdx(d) * dFdx(VERTEX) + dFdy(d) * dFdy(VERTEX);
		if (near > 0.0) {
			float rough = (n(p * 110.0) - 0.5) * 0.6 * resolved_detail(px, 110.0);
			rough += (n(p * 330.0) - 0.5) * 0.4 * resolved_detail(px, 330.0);
			float edge = d + rough * 0.007;
			if (edge < -0.5 * px) { discard; }
			float bd = (1.0 - smoothstep(0.0, 0.004, edge)) * near;
			nn = normalize(up - g / max(length(g), 0.000001) * bd * 0.7);
		}
		// tinta falhada em manchas, e marcas do rolo
		float roller = 0.75 + 0.5 * (n(p * 140.0) - 0.5) * resolved_detail(px, 140.0);
		gasto += wear * 1.4 * smoothstep(0.55, 0.85, n(p * 2.3) * 0.6 + n(p * 9.0) * 0.4) * roller * clamp(1.4 - px * 30.0, 0.0, 1.0);
	}
	ALBEDO = col * (1.0 - gasto) * salao(wp);
	NORMAL = nn;
	ROUGHNESS = 0.78 + 0.5 * gasto;
	SPECULAR = 0.3;
}
