shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
// A porcelana tem malha própria e não muda de tamanho. Cada participante
// consome só a comida do seu prato, mesmo compartilhando a malha com outro.
instance uniform float porcao : hint_range(0.0,1.0) = 1.0;
uniform vec3 albedo : source_color;
uniform float rugosidade = 0.45;
varying vec3 local;

void vertex() {
	local = VERTEX*1000.0;
	float f = clamp(porcao,0.0,1.0);
	float altura = 0.20 + 0.80*sqrt(f);
	VERTEX.y = 0.003 + (VERTEX.y-0.003)*altura;
	VERTEX.xz *= 0.63 + 0.37*sqrt(f);
	VERTEX.z += 0.011*(1.0-f);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	// As garfadas retiram alimento a partir da beirada próxima de quem come.
	float limite = -105.0 + 182.0*(1.0-porcao);
	float sulco = 4.0*sin(0.20*local.x) + 2.5*sin(0.4*local.z);
	if (local.z+sulco < limite) discard;
	float trama = sin(local.x*2.6+local.z*1.5)*sin(local.y*4.1+local.z*2.2);
	float perto = 1.0-smoothstep(0.36,1.8,length(fwidth(local)));
	ALBEDO = albedo*(0.87+perto*0.065*trama);
	ROUGHNESS = clamp(rugosidade+0.085*perto*trama,0.2,0.95);
}
