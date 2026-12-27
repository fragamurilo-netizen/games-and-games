shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D knots : filter_linear, repeat_disable;
uniform vec3 yarn : source_color;
uniform vec2 grid;
uniform float gauge;
varying vec3 braid;
vec3 net_point(vec2 u) {
	return textureLod(knots,(clamp(u,vec2(0.),vec2(1.))*(grid-1.)+0.5)/grid,0.).xyz;
}
void vertex(){
	// A seção de cada corda gira com o pano. Um único mapa de posições
	// move os fios, as bainhas e a fita, sem reconstruir os tubos no CPU.
	vec2 u = VERTEX.xy;
	float angle = VERTEX.z;
	vec3 p = net_point(u);
	vec2 d = vec2(.36)/grid;
	vec3 a = net_point(u+vec2(d.x,0.))-net_point(u-vec2(d.x,0.));
	vec3 b = net_point(u+vec2(0.,d.y))-net_point(u-vec2(0.,d.y));
	vec3 surface = normalize(cross(b,a));
	vec2 tangent = UV;
	vec3 direction = normalize(a * tangent.x + b * tangent.y);
	vec3 across = normalize(cross(surface, direction));
	float edge = UV2.x;
	vec3 radial = cos(angle)*surface + sin(angle)*across;
	braid = vec3(atan(radial.y,radial.x),dot(u*grid,tangent),edge);
	if(edge < 0.0){
		NORMAL = surface * cos(angle);
		VERTEX = p + NORMAL * 0.003;
	} else {
		float k = gauge * edge;
		// de longe o fio nunca fica mais fino que um terço de pixel: não pisca nem some na câmera do jogo
		float px = length((MODELVIEW_MATRIX * vec4(p, 1.0)).xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		k = max(k, min(px * 0.34, gauge * 3.2));
		VERTEX = p + radial*k + surface * (UV2.y*gauge*0.42);
		NORMAL = radial;
	}
}
void fragment(){
	float phase = braid.y*172.0 + braid.x*3.0;
	float detail = cos(phase)*(1.0-smoothstep(0.7,3.0,fwidth(phase)));
	ALBEDO = braid.z < 0.0 ? vec3(0.94,0.95,0.97) : yarn * (0.95 + 0.05*detail);
	ROUGHNESS = 0.65 + 0.09*detail;
	SPECULAR = 0.35;
}
