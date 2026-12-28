// Ângulo sólido em espaço de mundo, comum ao corpo e ao uniforme.
// Os oito centros de cada atleta chegam de FightView3D._blockers.
uniform vec4 blockers[16];
uniform bool contact_light = false;
uniform bool hands_only = false;
varying float visibility;

float contact_visibility(vec3 pos, vec3 n) {
	if (!contact_light) return 1.;
	float shade = 0.;
	// No equilibrado e no celular amostrar só cabeça, peito e luvas.
	for (int j = 0; j < (hands_only ? 8 : 16); j++) {
		int k = j % 4;
		int i = hands_only ? (j / 4) * 8 + (k < 2 ? k : (k == 2 ? 3 : 6)) : j;
		vec3 delta = blockers[i].xyz - pos;
		float inv_dist = inversesqrt(max(dot(delta,delta),.0001));
		float extent = min(1., blockers[i].w * inv_dist);
		// A luva acima da bochecha intercepta mais luz da treliça
		// que a mesma luva debaixo dela. O termo frontal evita que
		// o interior do tórax faça sombra no próprio peito.
		float facing = smoothstep(-.17, .79, dot(n,delta) * inv_dist);
		float overhead = clamp(delta.y * inv_dist,-1.,1.);
		shade += (.98 + .32*overhead) * facing * extent * extent * smoothstep(.13, .64, extent);
	}
	float floor_shadow = (1. - smoothstep(.0,.47,pos.y)) * (.58 - .42 * n.y);
	return .435 + .565 * exp2(-1.95 * (shade + floor_shadow));
}
