shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "cor_saida.gdshaderinc"

// Duas válvulas, um único lote. Cada volume conserva a hora de emissão
// e continua se expandindo quando a pressão na boca do jato já caiu.
uniform vec3 rim : source_color, color_conversion_disabled;
uniform float packets;
uniform vec2 valve; // relógio da caminhada, duração do pulso
varying vec3 scatter;
varying vec3 eddy;
varying float density;

float cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float turbulence(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(cell(i),cell(i+vec2(1.,0.)),f.x),
		mix(cell(i+vec2(0.,1.)),cell(i+vec2(1.)),f.x), f.y);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float side = mod(id,2.)*2.-1.;
	float emit = floor(id*.5)/packets;
	vec3 seed = fract((id+1.)*vec3(.61803,.75487,.38241));
	float age = valve.x - .18 - emit*valve.y;
	float t = max(age,0.);
	float pressure = 1.-.20*smoothstep(.78,1.,emit);
	// Arrasto e mistura com o ar. O vento no corredor carrega o vapor
	// para dentro da pista, com a parte mais fria rente à saída.
	float height = 9.6 * (1.-exp(-2.7*t)) * (.88 + .2*seed.x) * pressure;
	float width = 1.-exp(-1.45*t);
	float diameter = .65 + 4.48*width;
	float life = smoothstep(0.,.045,age) * (1.-smoothstep(.44,2.23,t));
	float alive = step(.0001,life);
	vec3 path = vec3(t*(.75+seed.z) + (seed.y-.5)*width, height,
		side*(4.42+.78*width*(seed.z-.35)+.93*width*width+.26*sin(9.*t+4.*emit)));
	vec3 center = (MODELVIEW_MATRIX * vec4(path,1.)).xyz;
	// As instâncias inativas ficam com área zero, sem custo de fragmento.
	vec2 size = vec2(diameter, 1.9 + 2.7*width) * alive;
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy*size,0.),1.);
	eddy = vec3(seed.xy*13.+vec2(.25*t,.66*t),seed.z+1.2*t);
	density = life * (.92-.47*width) * (26./packets) * (1.-.56*smoothstep(7.2,10.,height));
	scatter = mix(vec3(.78,.84,.93),rim,.16+.24*width) * (.96 + .23*seed.z);
}

void fragment() {
	vec2 p = UV*2.-1.;
	float r2 = dot(p,p);
	float billow = turbulence(p*1.8+eddy.xy);
	float detail = turbulence(p*4.6+eddy.yx-vec2(eddy.z,billow));
	float mass = .68*billow + .32*detail;
	float edge = 1.-smoothstep(.04,.86,r2+.38*(.5-mass));
	float light = .83+.40*mass-.10*p.y + .08*r2;
	ALBEDO = scatter*light;
	ALPHA = density*edge*min(1.,.16+1.20*mass);
	COR_SAIDA
}
