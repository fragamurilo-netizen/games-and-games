#[compute]
#version 450
// Copia a cor da cena para uma textura à parte (o filtro de lente lê vizinhos e não pode ler e
// escrever a mesma imagem). Usado por scripts/world/lens_fx.gd.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D color_image;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D copy_image;
layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 pad;
} p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) {
		return;
	}
	imageStore(copy_image, px, imageLoad(color_image, px));
}
