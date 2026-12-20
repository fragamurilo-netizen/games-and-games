shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform float stroke = 1.14;
#include "cloth_motion.gdshaderinc"

// O traço é medido na tela, independente do zoom, da estatura e da
// escala dos ossos. Fica atrás da pele para não riscar articulações.
void vertex() {
	VERTEX = drape(VERTEX,NORMAL,UV,CUSTOM0.xyz,COLOR.a);
	vec4 view = MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n = MODELVIEW_NORMAL_MATRIX*NORMAL;
	vec4 clip = PROJECTION_MATRIX*view;
	// Os anéis da orelha já têm traço interior e não precisam
	// do reforço do contorno na face voltada para a câmera.
	float helix = 1.-smoothstep(.014,.043,abs(COLOR.a-.827));
	// O início do úmero já se mistura ao trapézio. Aí o traço
	// externo atravessaria a junção ao erguer o braço.
	float shoulder = smoothstep(.53,.54,UV.y)*(1.-smoothstep(.549,.576,UV.y));
	float width = stroke*clamp(VIEWPORT_SIZE.y/714.,.69,1.68)*(1.-.813*helix)*(1.-.86*shoulder);
	vec2 offset = n.xy*inversesqrt(max(.129,dot(n.xy,n.xy)));
	clip.xy += offset*(2.*width/VIEWPORT_SIZE)*clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = vec3(.041,.038,.059) + .083*COLOR.rgb;
}
