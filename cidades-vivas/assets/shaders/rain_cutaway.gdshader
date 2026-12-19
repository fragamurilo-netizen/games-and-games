shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled;

uniform vec4 rain_ink : source_color = vec4(0.78, 0.84, 0.9, 0.35);
uniform mat4 shelter_inverse;
uniform vec2 shelter_half_size;
uniform float cut_floor_world_y;
varying vec3 drop_world;

void vertex() {
	// Rain streaks keep their vertical axis in the orthographic cutaway.
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 x = normalize(cross(up, MAIN_CAM_INV_VIEW_MATRIX[2].xyz));
	vec3 z = cross(x, up);
	mat4 world_billboard = mat4(vec4(x, 0.0), vec4(up, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * world_billboard;
	drop_world = (world_billboard * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// When walls/roof are cut away, a near-camera drop can overlay the floor even
	// above the physical roof. Only hide the projection over the visible interior.
	vec3 back = INV_VIEW_MATRIX[2].xyz;
	if (abs(back.y) > 0.05) {
		vec3 on_floor = drop_world - back * ((drop_world.y - cut_floor_world_y) / back.y);
		vec2 floor_local = (shelter_inverse * vec4(on_floor, 1.0)).xz;
		if (all(lessThan(abs(floor_local), shelter_half_size))) {
			discard;
		}
	}
	ALBEDO = rain_ink.rgb;
	ALPHA = rain_ink.a;
}
