shader_type spatial;
// Pastilha do fundo da piscina com cáustica animada e faixa mais escura na linha d'água.
render_mode cull_disabled;
#include "reality_ondas.gdshaderinc"
global uniform float cv_night;
uniform vec3 a : source_color = vec3(0.08, 0.33, 0.43);
uniform vec3 b : source_color = vec3(0.31, 0.64, 0.70);
uniform vec3 luz : source_color = vec3(0.10, 0.70, 1.0);
uniform vec4 bacia = vec4(0.0, 0.0, 4.0, 2.0);     // centro x, z e meias medidas: onde ficam os refletores submersos
uniform vec2 centro;
uniform vec2 metade;
uniform vec3 cor_festa : source_color = vec3(0.16,0.69,1.0);
uniform float festa = 0.0;
varying vec3 w;
varying vec3 nn;
varying float rede;       // luz do sol dobrada pelas ondas: 1 = média

float h12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nn = NORMAL;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	vec2 uv = abs(nn.y) > 0.5 ? w.xz : (abs(nn.x) > 0.5 ? w.zy : w.xy);
	vec2 c = uv / 0.10;
	vec2 f = abs(fract(c) - 0.5);
	float fw = max(fwidth(c.x), fwidth(c.y));
	float junta = smoothstep(0.44, 0.47, max(f.x, f.y)) * (1.0 - smoothstep(0.25, 0.9, fw));
	float r = mix(h12(floor(c)), 0.5, smoothstep(0.4, 1.2, fw));
	vec3 col = mix(a, b, r * 0.75 + 0.12);
	col = mix(col, vec3(0.75, 0.86, 0.86), junta * 0.6);
	if (abs(nn.y) < 0.5 && w.y > -0.22) {
		col = mix(col, vec3(0.05, 0.30, 0.46), 0.75);
	}
	ALBEDO = col;
	ROUGHNESS = 0.35;
	vec2 local = abs(w.xz-centro);
	vec2 wall = metade-local;
	float seam = min(wall.x,wall.y);
	float height = max(0.0,w.y+1.45);
	float occlusion = smoothstep(0.0,0.40,seam+height);
	ALBEDO *= mix(0.50,1.0,occlusion);
	// Reprojeta cada fragmento do tanque até a água, incluindo paredes
	// e degraus. O sol refratado se desloca ao longo da tarde.
	vec3 dir = -refract(-sol_direto.xyz,vec3(0.0,1.0,0.0),0.75019);
	float depth = max(0.0,-0.12-w.y);
	vec2 point = w.xz + dir.xz*depth/max(0.12,dir.y);
	point += ondas(point)*depth*0.39;
	float cs = foco(point)*smoothstep(0.0,0.20,depth);
	float detail = 1.0-smoothstep(0.065,0.16,max(length(dFdx(point)),length(dFdy(point))));
	cs = mix(0.31,cs,detail);
	ALBEDO *= mix(0.83,1.0,1.0-sol_direto.w) + 0.43*cs*sol_direto.w;
	// Seis refletores com a mesma posição das luminárias de inox no nicho.
	float x = min(local.x,abs(local.x-metade.x*0.66));
	vec2 cell = vec2(x,w.y+0.57);
	float radius = 1.0 - smoothstep(0.08,2.25,length(cell));
	float beam = radius*radius * exp(-2.0*wall.y);
	float wash = exp(-0.38*wall.y)*exp(-0.8*x*x);
	vec3 waterline = mix(luz,cor_festa,0.55*festa);
	EMISSION = vec3(0.0);
	EMISSION += cv_night * waterline * (col*(0.28+cs*0.23) + (0.08+0.21*cs)*wash + beam*0.74);
	LUZ_DA_CASA
}
