shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;
#include "cor_saida.gdshaderinc"

// Uma única malha de halos para os celulares da barreira. O pulso depende
// da posição e do relógio da entrada, inclusive ao rever um quadro.
uniform vec2 star;
varying float intensity;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float lag = (star.x - base.x)*.14;
	float seed = fract(float(INSTANCE_ID)*.618034);
	float shutter = abs(fract(star.y*.56 + seed)-.5);
	intensity = (1.-smoothstep(.015,.102,shutter)) * (1.-smoothstep(.32,1.,abs(lag)));
	VERTEX = (MODELVIEW_MATRIX * vec4(0.,0.,0.,1.)).xyz + vec3(VERTEX.xy, .13);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX,1.);
}
void fragment() {
	vec2 uv = abs(2.*UV-1.);
	float glow = max(0.,1.-length(uv));
	float flare = smoothstep(.89,.988,1.-uv.y) * glow;
	ALBEDO = vec3(.67,.82,1.);
	ALPHA = intensity*(glow*glow*glow+.32*flare);
	COR_SAIDA
}
