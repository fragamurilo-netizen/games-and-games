// O molde traz o comprimento real da bainha em UV.y. Frente e verso
// levantam com fases diferentes sem arrastar o bordado acima do cós.
uniform vec4 panel_shape : source_color, color_conversion_disabled = vec4(0.); // escala, comprimento, atraso da cinta, alça
uniform vec4 cloth_a : source_color, color_conversion_disabled = vec4(0.); // encurtamento, viés da barra, bolsa, ondulação
uniform vec4 cloth_b : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 axis_a : source_color, color_conversion_disabled = vec4(0.); // eixo da coxa e abertura da fenda
uniform vec4 axis_b : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 top_pull : source_color, color_conversion_disabled = vec4(0.); // eixo do tronco e tração da alça oposta
uniform vec4 crown_move : source_color, color_conversion_disabled = vec4(0.); // deslocamento livre no topo, centro do crânio em repouso

vec3 drape(vec3 p, vec3 n, vec2 tex, vec3 bind_pos, float kind) {
	if (panel_shape.x <= .0) return p;
	if (kind<.19) {
		// Prender têmporas e costeletas. Só o volume acima do crânio
		// recebe a deflexão, independentemente da direção da câmera.
		float height = (bind_pos.y-crown_move.w)/panel_shape.x;
		return p+crown_move.xyz*smoothstep(.31,.72,height);
	}
	if (tex.y<1.5) {
		if (abs(kind-.5)>.017) return p;
		vec3 r = bind_pos/panel_shape.x;
		float tension = r.z>0. ? panel_shape.w : top_pull.w;
		float stretch = smoothstep(1.35,1.73,r.y)*(1.-smoothstep(2.32,2.62,r.y));
		float belt = smoothstep(.06,.34,r.y)*(1.-smoothstep(.42,.56,r.y));
		float pull = stretch*tension*.47 + belt*panel_shape.z*.439;
		return p+panel_shape.x*(top_pull.xyz*pull+n*(.34*abs(pull)));
	}
	float t = clamp(.682+(tex.y-3.)/panel_shape.y,0.,1.);
	if (t<.035) return p;
	float angle = tex.x/.447 + .965;
	float front = cos(angle);
	float side = sin(angle);
	float outside = smoothstep(-.86,.27,side);
	float free = smoothstep(.093,1.,t);
	float middle = sin(t*3.14159265);
	vec4 fold = bind_pos.z>0. ? cloth_a : cloth_b;
	vec4 axis = bind_pos.z>0. ? axis_a : axis_b;
	float wave = sin(angle*4.+t*7.75+fold.y*13.+panel_shape.z*9.);
	float air = fold.z*middle*(.63+.34*outside);
	float tension = abs(fold.y)*.21+abs(fold.w)*.54;
	float flutter = tension*wave*free;
	// Folga positiva da coxa. O tecido pode colar, mas nunca
	// empurra o vértice da malha para dentro do quadríceps.
	float relief = max(-.009,air+flutter+free*(.055*abs(axis.w)+.32*max(0.,front*axis.w)));
	float lift = (fold.x + front*fold.y + .26*side*axis.w)*free;
	lift += (fold.w*wave*.66+panel_shape.z*.34)*middle;
	vec3 delta = n*relief-axis.xyz*lift;
	delta *= (.44+.56*outside)*panel_shape.x;
	delta.y = max(delta.y,min(0.,.009-p.y));
	return p+delta;
}
