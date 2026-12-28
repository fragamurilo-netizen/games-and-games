shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

// Uma única passagem entre os sólidos e o alambrado transparente.
// Quanto mais fechada a objetiva, menor a profundidade de campo.
// O HUD é desenhado em outra superfície, depois de toda a ótica.
uniform sampler2D stage : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 focus_point = vec3(0., 4., 0.);
uniform float aperture = 1.;
varying flat float focus;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
	focus = max(1.,-(VIEW_MATRIX * vec4(focus_point,1.)).z);
}

float distance_at(vec2 p, vec2 inv_z) {
	float d = textureLod(depth,p,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2. - 1.;
	#endif
	return 1. / max(.0005, d * inv_z.x + inv_z.y);
}

// A diferença entre os dois lados mede a concavidade e cancela o
// gradiente da lona ou de um braço inclinado. O limite em U rejeita
// descontinuidades grandes, inclusive a silhueta contra a plateia.
float horizon(vec2 p, vec2 step_uv, vec2 inv_z, float z, float r) {
	vec2 rise = z - vec2(distance_at(p + step_uv,inv_z),distance_at(p - step_uv,inv_z));
	vec2 slope = rise * inversesqrt(rise*rise + r*r);
	vec2 valid = 1. - smoothstep(vec2(r*1.7),vec2(r*4.6),abs(rise));
	return max(dot(slope,valid) - .095,0.);
}

void fragment() {
	vec2 inv_z = vec2(INV_PROJECTION_MATRIX[2].w, INV_PROJECTION_MATRIX[3].w);
	float z = distance_at(SCREEN_UV,inv_z);
	float film = PROJECTION_MATRIX[1][1];
	float tele = smoothstep(3.,9.,film);
	float blur = smoothstep(5.4,26.,z-focus) * (1. - clamp(focus/z,.0,1.));
	vec3 center = textureLod(stage,SCREEN_UV,0.).rgb;
	vec3 scene = center;
	if (blur > .025) {
		vec2 circle = (blur * aperture * mix(.003,.010,tele)) * vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.);
		// Oito pontos no diafragma, com o plano em foco protegido pelo
		// próprio mapa de profundidade. Conservar as luzes pequenas da torcida.
		vec2 axis = vec2(.951057,.309017);
		mat2 turn = mat2(vec2(.707107,.707107),vec2(-.707107,.707107));
		float total = 1.;
		for (int i=0;i<8;i++) {
			vec2 q = SCREEN_UV + circle * axis * ((i%2 == 0) ? .51 : .94);
			float valid = smoothstep(3.8,9.,distance_at(q,inv_z)-focus);
			vec3 c = textureLod(stage,q,0.).rgb;
			float wt = valid * (1. + 2.4 * smoothstep(.38,.89,max(max(c.r,c.g),c.b)));
			scene += c * wt;
			total += wt;
			axis = turn * axis;
		}
		scene /= total;
	} else {
		float r = max(.085, 3.3 * z / (film*VIEWPORT_SIZE.y));
		vec2 uv_r = .5 * film * r / z * vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.);
		float shade = horizon(SCREEN_UV,vec2(uv_r.x,0.),inv_z,z,r)
			+ horizon(SCREEN_UV,vec2(0.,uv_r.y),inv_z,z,r)
			+ horizon(SCREEN_UV,uv_r*vec2(1.37,1.37),inv_z,z,1.94*r)
			+ horizon(SCREEN_UV,uv_r*vec2(-1.37,1.37),inv_z,z,1.94*r);
		scene *= 1. - vec3(.056,.063,.068) * min(4.,shade);
	}
	ALBEDO = scene;
	ALPHA = 1.;
}
