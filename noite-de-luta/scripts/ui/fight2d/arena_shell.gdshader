shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "cor_saida.gdshaderinc"
// A abertura do corredor afeta apenas a entrada, abaixo da verga.
uniform vec4 tint : source_color, color_conversion_disabled = vec4(1.);
uniform float gap = 0.;
uniform vec2 span = vec2(-1.4, 60.);
uniform vec2 gallery = vec2(0.);
uniform float veil = 1.;
varying vec3 at;
varying flat float window_light;
varying flat float open_shot;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	window_light = 0.;
	open_shot = smoothstep(62., 112., length(CAMERA_POSITION_WORLD));
	if (gallery.x > 0.) {
		// A planta dos camarotes precisa seguir o mesmo retângulo arredondado
		// das fileiras. Uma elipse simples encobria os painéis nas quinas.
		vec2 q = abs(at.xz / gallery);
		vec2 e = pow(q, vec2(3.2258));
		at.xz *= length(q) / max(.001, pow(e.x + e.y, .31));
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.);
		window_light = fract(sin(float(INSTANCE_ID) * 64.724) * 7842.54);
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	}
}

void fragment() {
	if (gap > 0. && at.x < -17. && abs(at.z) < gap && at.y > span.x && at.y < span.y) discard;
	vec3 c = COLOR.rgb * tint.rgb;
	float depth = smoothstep(31., 180., length(at.xz));
	// Ar da arena: a luz da jaula e dos telões se espalha e o fundo nunca fica preto.
	vec3 air = mix(vec3(.034,.033,.034), vec3(.042,.042,.046), depth) * mix(.55, 1., veil);
	float near = length(at.xz) / 62.;
	c = mix(c, vec3(dot(c, vec3(.25,.62,.13))), .35);
	c += c * vec3(1.,.97,.92) * veil * 1.1 / (1. + near * near * near);
	if (gallery.x > 0.) {
		float light = max(max(c.r,c.g),c.b);
		float face = .55 + .45 * abs(NORMAL.z);
		c *= face * .56;
		if (light > .075 && light < .40) {
			// Reflexo no vidro e janelas de serviço entre os camarotes.
			float shutter = .64 + .36 * smoothstep(.08, .15, abs(UV.y - .24));
			float warm = smoothstep(.72,.95,window_light);
			c += mix(vec3(.018,.022,.030), vec3(.18,.128,.074),warm) * shutter;
			c += vec3(.05,.047,.042) * warm * (1. - smoothstep(.06,.21,UV.y));
		}
	} else if (UV.y < -.5) {
		// Guarda-corpo com corrimão, vidro fumê e balizas na base das escadas.
		float y = -UV.y - 1.;
		float gate = abs(fract(UV.x) - .5);
		float glass = smoothstep(.52,.70,y);
		float rail = 1. - smoothstep(.011,.036,abs(y - .943));
		c += vec3(.012,.013,.016) * glass * (.6 + .4 * cos(UV.x * 12.566));
		c += vec3(.030,.031,.034) * rail;
		// As luminárias estão na borda da galeria. Cada seção deixa
		// livre o acesso à escada. A queda de luz acompanha o vidro.
		float section = fract(UV.x);
		float run = smoothstep(.061,.081,gate) * (1. - smoothstep(.475,.492,gate));
		float strip = 1. - smoothstep(.055,.089,abs(y-.735));
		float join = 1. - smoothstep(.425,.49,abs(fract(12.*section)-.5));
		float segment = smoothstep(.085,.13,gate) * (1.-smoothstep(.392,.444,gate));
		vec3 led = mix(vec3(.34,.38,.45),vec3(.17,.19,.23),segment);
		led *= .25+.75*veil;
		c += run * led * (strip * (.48+.41*join) + .115*glass);
		float beacon = 1. - smoothstep(.011,.026,abs(gate-.054));
		c += vec3(.66,.48,.26) * beacon * (1.-smoothstep(.02,.116,abs(y-.83)));
		c += vec3(.088,.080,.062) * (1. - smoothstep(.038,.072,gate))
			* (1. - smoothstep(.025,.08,abs(y - .53)));
	} else if (UV.y > .001) {
		// Degraus expostos e balizadores nos dois lados da escada.
		float lane = abs(fract(UV.x) - .5);
		float flank = 1. - smoothstep(.008,.020,abs(lane - .048));
		float step_top = 1. - smoothstep(.01,.16,abs(UV.y - 1.));
		c = mix(vec3(dot(c, vec3(.30,.59,.11))), c, .42) * (.40 + .24 * step_top);
		// Com a casa apagada, a escada some no escuro. Sobra o ponto quente da baliza em cada degrau.
		c += (1. - smoothstep(.038,.059,lane)) * vec3(.011,.012,.014) * (.55 + step_top);
		c += vec3(.115,.098,.064) * flank * step_top;
	} else {
		c *= .80;
	}
	ALBEDO = (c + air) * mix(vec3(1.), vec3(1.75, 1.42, 1.38), open_shot);
	COR_SAIDA
}
