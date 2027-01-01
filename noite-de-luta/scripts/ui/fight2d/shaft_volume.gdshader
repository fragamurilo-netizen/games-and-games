shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A face de saída limita a área de trabalho. A luz se acumula no ar
// entre a câmera e o primeiro sólido, inclusive com a câmera no facho.
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 tint : source_color, color_conversion_disabled = vec4(1.);
uniform vec2 radii = vec2(.22, 2.6);
uniform float power = .10;
uniform float clock = 0.;
varying flat vec3 lamp;
varying flat vec3 axis;
varying flat float span;
varying flat float phase;

void vertex() {
	vec3 down = -MODELVIEW_MATRIX[1].xyz;
	span = length(down);
	axis = down / span;
	lamp = MODELVIEW_MATRIX[3].xyz - down * .5;
	phase = dot(MODEL_MATRIX[3].xyz, vec3(.67,.24,-.36));
}

// Saída do tronco de cone no sentido do observador. As raízes são
// calculadas a partir da face posterior para manter precisão perto da lente.
float distance_in_air(vec3 r, vec3 v, float y, float dy, float k) {
	float cap = dy > 0. ? (span - y) / max(.00001, dy) : y / max(.00001,-dy);
	float radius = radii.x + y * k;
	float a = dot(v,v) - k*k*dy*dy;
	float b = dot(r,v) - radius*k*dy;
	float c = min(0., dot(r,r) - radius*radius);
	float det = b*b - a*c;
	if (det > 0.) {
		float root = sqrt(det);
		if (b > .00001) cap = min(cap, -c/(b+root));
		else if (a > .00001) cap = min(cap, (root-b)/a);
	}
	return max(0.,cap);
}

// Três pontos de Gauss ao longo do percurso visível. A penumbra abre
// com a lente e o facho se desfaz antes de tocar o piso.
float scatter(float s, vec3 r, vec3 v, float y, float dy) {
	float t = clamp((y + s * dy) / span, 0., 1.);
	float width = mix(radii.x, radii.y, t);
	vec3 radial = r + s*v;
	float q = dot(radial,radial)/(width*width);
	float fall = max(0., 1.-q);
	float density = fall*fall * (.48 + .52*fall*fall);
	float air = 1. + .095*sin(phase + t*16. - clock*.61 + dot(radial,vec3(.7,.6,.42)));
	return air * density * (1.-smoothstep(.57,1.,t)) / (.34 + 1.45*t + 3.1*t*t);
}

void fragment() {
	vec3 offset = VERTEX - lamp;
	float y = clamp(dot(offset,axis),0.,span);
	float dy = dot(VIEW,axis);
	vec3 r = offset - axis*y;
	vec3 v = VIEW - axis*dy;
	float stop = min(length(VERTEX), distance_in_air(r,v,y,dy,(radii.y-radii.x)/span));
	float z = textureLod(depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2. - 1.;
	#endif
	float opaque_z = 1. / max(.0001,z * INV_PROJECTION_MATRIX[2].w + INV_PROJECTION_MATRIX[3].w);
	float start = max(0.,length(VERTEX)-opaque_z/max(.001,VIEW.z));
	float path = max(0.,stop-start);
	float mid = .5 * (start+stop);
	float step_s = .38729833 * path;
	float integral = 5.*scatter(mid-step_s,r,v,y,dy) + 8.*scatter(mid,r,v,y,dy) + 5.*scatter(mid+step_s,r,v,y,dy);
	float forward = max(0.,dy);
	float amount = power * integral * path / (18. * radii.y) * (.87 + .65*forward*forward);
	// Dispersão limitada mesmo ao olhar para a fonte pelo eixo do cone.
	ALBEDO = tint.rgb;
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	ALBEDO = ALBEDO * ALBEDO * .72;
	#endif
	ALPHA = .54 * amount / (.54 + amount);
}
