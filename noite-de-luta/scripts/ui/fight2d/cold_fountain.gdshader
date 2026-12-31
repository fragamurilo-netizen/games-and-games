shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "cor_saida.gdshaderinc"
// Trajetórias balísticas em U. Nas duas câmeras a ignição segue a entrada,
// nunca TIME global. O corte de câmera e a pausa não reiniciam a coluna.
uniform float seconds;
varying float hot;
float rand(float s) {return fract(sin(s)*4326.37);}
void vertex(){
	float n = float(INSTANCE_ID)+1.;
	float id = mod(n,2.)*2.-1.;
	float age = seconds - .26 - rand(n*15.9)*1.06;
	float t = max(0.,age - UV.y * (.013+.019*rand(n*12.87)));
	float vx = (rand(n*3.893)-.5)*3.2;
	float vy = 12.4+rand(n*9.374)*19.;
	float vz = (rand(n*3.54)-.36)*4.6;
	vec3 path = vec3(t*vx,max(0.,t*(vy-22.3*t)),id*(4.34+t*vz));
	VERTEX = path + vec3(0.,0.,(UV.x-.5)*.083);
	hot = step(0.,age) * (1.-smoothstep(.34,1.07,age)) * (.42+.58*UV.y);
}
void fragment(){
	ALBEDO = mix(vec3(1.,.28,.042),vec3(1.,.94,.68),hot);
	ALPHA = min(1.,hot*1.54);
	COR_SAIDA
}
