shader_type spatial;
render_mode unshaded, fog_disabled;
// Passarela. Um único passe para borracha, emendas, reflexo difuso das
// faixas laterais e poça de luz acompanhando o centro de cada passada.
uniform vec3 corner : source_color;
uniform vec4 chase;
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
	float rubber = .90+.07*cos(z*78.+sin(track.x*12.))+.03*sin(track.x*87.);
	float reach = clamp((z-2.)/3.2,0.,1.);
	float streak = reach*reach*(.62+.25*sin(2.*track.x)+.13*sin(11.*track.x));
	float bar = 1.-smoothstep(.044,.068+fwidth(z),abs(z-4.52));
	float line = smoothstep(.22,.34,fract(track.x*.6-chase.y*.9))*bar;
	float falloff = 1./(1.+.063*x*x+.065*z*z);
	float shoe = smoothstep(.35,2.8,length(vec2(x*.72,z)));
	vec3 spill = corner*(streak*.65+.095+.32*line);
	vec3 key = vec3(.24,.265,.31)*falloff*(.77+chase.z*.23)+vec3(.046,.06,.088);
	ALBEDO = (key+spill)*rubber*(.31+shoe*.69)*(1.-.63*seam)+line*vec3(.36,.39,.44);
}
