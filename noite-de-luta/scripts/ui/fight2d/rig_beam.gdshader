shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Facho das cabeças móveis. Uma malha só para todas: cada instância traz a cor, a força e a abertura. A luz se soma no ar
// entre a câmera e o primeiro sólido, com a névoa andando por dentro e o recorte girando como a lâmina do projetor.
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D mist : repeat_enable, filter_linear;
uniform vec2 radii = vec2(.34, 3.4);
uniform float clock = 0.;
uniform float gobo = .5;
varying flat vec3 lamp;
varying flat vec3 axis;
varying flat vec3 side;
varying flat float span;
varying flat float wide;
varying flat vec4 ink;
varying vec3 place;

void vertex() {
	vec3 down = -MODELVIEW_MATRIX[1].xyz;
	span = length(down);
	axis = down / span;
	lamp = MODELVIEW_MATRIX[3].xyz - down * .5;
	wide = length(MODELVIEW_MATRIX[0].xyz);
	side = MODELVIEW_MATRIX[0].xyz / max(wide, 1e-5);
	ink = INSTANCE_CUSTOM;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	if (ink.a < .002) VERTEX = vec3(0.);
}

float distance_in_air(vec3 r, vec3 v, float y, float dy, float k, float top) {
	float cap = dy > 0. ? (span - y) / max(.00001, dy) : y / max(.00001,-dy);
	float radius = top + y * k;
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

float scatter(float s, vec3 r, vec3 v, float y, float dy, vec3 cross_side, vec3 eye, vec3 look) {
	float t = clamp((y + s * dy) / span, 0., 1.);
	float width = mix(radii.x, radii.y, t) * wide;
	vec3 radial = r + s*v;
	float q = dot(radial,radial)/(width*width);
	float fall = max(0., 1.-q);
	float density = fall*fall * (.48 + .52*fall*fall);
	// Lâmina de seis recortes: os raios giram dentro do facho e somem perto do centro.
	vec2 turn = vec2(dot(radial, side), dot(radial, cross_side));
	float blades = .5 + .5 * cos(6. * atan(turn.y, turn.x + 1e-5) + clock * .7);
	density *= mix(1., .30 + 1.15 * smoothstep(.15, .85, blades), gobo * smoothstep(.02, .30, q));
	// Névoa em duas escalas, subindo devagar.
	vec3 at = eye + look * s;
	float smoke = texture(mist, at.xy * .031 + vec2(clock * .012, -clock * .016)).r * texture(mist, at.zy * .043 + vec2(-clock * .009, -clock * .021)).r;
	return density * (.42 + 2.1 * smoke) * (1.-smoothstep(.62,1.,t)) / (.34 + 1.45*t + 3.1*t*t);
}

void fragment() {
	vec3 offset = VERTEX - lamp;
	float y = clamp(dot(offset,axis),0.,span);
	float dy = dot(VIEW,axis);
	vec3 r = offset - axis*y;
	vec3 v = VIEW - axis*dy;
	float stop = min(length(VERTEX), distance_in_air(r,v,y,dy,(radii.y-radii.x)*wide/span, radii.x*wide));
	float z = textureLod(depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2. - 1.;
	#endif
	float opaque_z = 1. / max(.0001,z * INV_PROJECTION_MATRIX[2].w + INV_PROJECTION_MATRIX[3].w);
	float start = max(0.,length(VERTEX)-opaque_z/max(.001,VIEW.z));
	float path = max(0.,stop-start);
	float mid = .5 * (start+stop);
	float step_s = .38729833 * path;
	vec3 cross_side = cross(axis, side);
	vec3 look = normalize(CAMERA_POSITION_WORLD - place);
	float integral = 5.*scatter(mid-step_s,r,v,y,dy,cross_side,place,look) + 8.*scatter(mid,r,v,y,dy,cross_side,place,look) + 5.*scatter(mid+step_s,r,v,y,dy,cross_side,place,look);
	float forward = max(0.,dy);
	float amount = ink.a * integral * path / (18. * radii.y * wide) * (.87 + .9*forward*forward);
	ALBEDO = ink.rgb;
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	ALBEDO = ALBEDO * ALBEDO * .72;
	#endif
	ALPHA = .58 * amount / (.58 + amount);
}
