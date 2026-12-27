shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

// O mesmo documento ocupa uma célula de uma das três resoluções.
// O recuo de meio pixel impede que uma mesa mostre a borda de outra.
uniform sampler2D desktop_full : source_color, filter_linear, repeat_disable;
uniform sampler2D desktop_half : source_color, filter_linear, repeat_disable;
uniform sampler2D desktop_small : source_color, filter_linear, repeat_disable;
uniform vec2 desktop_size = vec2(832.0,468.0);
varying flat vec3 cell;

void vertex() {
	cell = INSTANCE_CUSTOM.rgb;
}

vec3 sample_window(sampler2D sheet, vec2 uv, vec2 tile) {
	vec2 at = cell.yz * tile;
	vec2 size = vec2(textureSize(sheet, 0));
	vec2 loc = clamp(uv*tile, vec2(0.5), tile-vec2(0.5));
	return texture(sheet, (at+loc)/size).rgb;
}

// Um traço de fonte pode ser mais fino que um pixel da câmera.
// Integra a área só na redução. Em detalhe basta uma amostra bilinear.
vec3 filtered_window(sampler2D sheet, vec2 uv, vec2 tile) {
	vec2 footprint = fwidth(uv);
	if (max(footprint.x*tile.x, footprint.y*tile.y) < 1.28) {
		return sample_window(sheet, uv, tile);
	}
	vec2 d = footprint*0.24;
	vec3 sum = sample_window(sheet, uv+d, tile);
	sum += sample_window(sheet, uv-d, tile);
	sum += sample_window(sheet, uv+vec2(d.x,-d.y), tile);
	sum += sample_window(sheet, uv+vec2(-d.x,d.y), tile);
	return sum*0.25;
}

void fragment() {
	vec3 color;
	if (cell.x < 0.5) {
		float light = step(abs(UV.x-0.5),0.025) * step(abs(UV.y-0.92),0.004);
		color = vec3(0.005,0.01,0.014) + light*vec3(0.015,0.10,0.08);
	} else if (cell.x < 1.5) {
		color = filtered_window(desktop_full, UV, desktop_size);
	} else if (cell.x < 2.5) {
		color = filtered_window(desktop_half, UV, desktop_size*0.5);
	} else {
		color = filtered_window(desktop_small, UV, desktop_size*0.25);
	}
	ALBEDO = color*0.89;
}
