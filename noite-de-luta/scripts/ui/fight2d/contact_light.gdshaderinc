// Ângulo sólido em espaço de mundo, comum ao corpo e ao uniforme.
// Os oito centros de cada atleta chegam de FightView3D._blockers.
uniform vec4 blockers[16];
uniform bool contact_light = false;
uniform bool hands_only = false;
uniform vec4 wall_normals : source_color, color_conversion_disabled = vec4(0.);
uniform float wall_radius = 100.;
varying float visibility;

float contact_visibility(vec3 pos, vec3 n) {
	if (!contact_light) return 1.;
	float shade = 0.;
	// No equilibrado e no celular amostrar só cabeça, peito e luvas.
	for (int j = 0; j < (hands_only ? 8 : 16); j++) {
		int k = j % 4;
		int i = hands_only ? (j / 4) * 8 + (k < 2 ? k : (k == 2 ? 3 : 6)) : j;
		vec3 delta = blockers[i].xyz - pos;
		// Uma cápsula do cotovelo ao punho fecha o vão de luz que
		// aparecia ao prensar o pescoço ou cobrir o rosto. O centro
		// da luva já leva a distância extra dos nós dos dedos.
		int limb = i % 8;
		if (!hands_only && (limb == 2 || limb == 5)) {
			vec3 axis = blockers[i+1].xyz - blockers[i].xyz;
			float slide = -dot(delta,axis) / max(dot(axis,axis),.0001);
			delta += axis * clamp(slide,-.48,.55);
		}
		float inv_dist = inversesqrt(max(dot(delta,delta),.0001));
		float extent = min(1., blockers[i].w * inv_dist);
		// A luva acima da bochecha intercepta mais luz da treliça
		// que a mesma luva debaixo dela. O termo frontal evita que
		// o interior do tórax faça sombra no próprio peito.
		float facing = smoothstep(-.17, .79, dot(n,delta) * inv_dist);
		float overhead = clamp(delta.y * inv_dist,-1.,1.);
		shade += (.98 + .32*overhead) * facing * extent * extent * smoothstep(.13, .64, extent);
	}
	float floor_shadow = (1. - smoothstep(.0,.59,pos.y)) * (.64 - .46 * n.y);
	float a = dot(pos.xz,wall_normals.xy);
	float b = dot(pos.xz,wall_normals.zw);
	vec2 wall = a > b ? wall_normals.xy : wall_normals.zw;
	float gap = wall_radius - max(a,b);
	// A tela é vazada, o rodapé é sólido. Perder a luz de recorte
	// no ombro que encosta sem escurecer o peito voltado para o centro.
	float wall_shadow = (1. - smoothstep(.03,.76,gap)) * (.29 + .22*dot(n.xz,wall))
		* (1. + .89 * (1. - smoothstep(.26,.74,pos.y)));
	return .396 + .604 * exp2(-1.86 * (shade + floor_shadow + wall_shadow));
}
