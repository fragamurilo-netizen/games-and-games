shader_type spatial;
render_mode unshaded, fog_disabled;
#include "cor_saida.gdshaderinc"
// Passarela. Um único passe para borracha, emendas, reflexo difuso das
// faixas laterais e poça de luz acompanhando o centro de cada passada.
uniform vec3 corner : source_color, color_conversion_disabled;
uniform vec4 chase : source_color, color_conversion_disabled = vec4(0.);
uniform bool follow_spot = false;
uniform vec2 spill_light;
varying vec2 track;
void vertex() {
	track = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	float x = track.x - chase.x;
	float z = abs(track.y);
	float panel = abs(fract(track.x*.38)-.5);
	float aa = max(.005,fwidth(panel));
	float seam = 1.-smoothstep(.002,.003+aa,panel);
	// Textura do piso só aparece de perto. A faixa usa coordenadas
	// da arena para permanecer ancorada quando a câmera faz a travessia.
	float grain = sin(track.x*83.+z*29.)*cos(z*82.-track.x*37.);
	float rubber = .98+.053*grain*(1.-smoothstep(.012,.052,fwidth(track.x)));
	float reach = clamp((z-2.)/3.2,0.,1.);
	float streak = reach*reach*(.62+.25*sin(2.*track.x)+.13*sin(11.*track.x));
	float bar = 1.-smoothstep(.044,.068+fwidth(z),abs(z-4.52));
	float line = smoothstep(.22,.34,fract(track.x*.6-chase.y*.9))*bar;
	float falloff = 1./(1.+.059*x*x+.037*z*z);
	float shoe = smoothstep(.35,2.8,length(vec2(x*.72,z)));
	vec3 key = vec3(.25,.30,.39)*falloff*(.92+chase.z*.08)+vec3(.10,.134,.168);
	vec3 spill = corner*(streak*.60+.075+.28*line);
	vec3 floor_color = (key+spill)*rubber*(.69+shoe*.31)*(1.-.5*seam);
	if (follow_spot) {
		// O refletor atinge o corredor em ângulo oblíquo. A penumbra
		// se alonga no eixo da pista e a luz dos jatos vem das laterais.
		vec2 cone = vec2((x+1.72)*.155,(track.y+.52)*.26);
		float spot = 1.-smoothstep(.29,1.28,dot(cone,cone));
		vec2 jet = vec2((track.x-spill_light.x)*.38,(z-4.42)*.51);
		float bounce = spill_light.y/(1.+dot(jet,jet));
		floor_color += (vec3(.135,.139,.16)*spot + vec3(.49,.55,.64)*bounce) *
			rubber*(1.-.56*seam);
	}
	float stripe = abs(z-3.57);
	float mark = fract(track.x*.38 + stripe*.31);
	float feather = max(.005, aa*.92);
	float arrow = (1.-smoothstep(.034,.034+feather,abs(mark-.35))) +
		.55*(1.-smoothstep(.026,.026+feather,abs(mark-.218)));
	arrow *= (1.-smoothstep(.49,.51+fwidth(z),stripe))*(1.-smoothstep(.1,.24,aa));
	vec3 metal = mix(vec3(.89,.91,.99),vec3(1.,.73,.27),chase.w);
	vec3 ink = mix(corner,metal,.36+.55*falloff);
	ALBEDO = mix(floor_color,ink,arrow)+line*vec3(.36,.39,.44);
	COR_SAIDA
}
