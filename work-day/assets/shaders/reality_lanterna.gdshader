shader_type spatial;
render_mode unshaded;
uniform float ligada = 0.0;
varying float altura;
void vertex() {
	altura = VERTEX.y;
}
void fragment() {
	float n = max(dot(NORMAL,VIEW),0.0);
	float lampada = pow(n,2.3);
	float trama = 0.89 + 0.11*sin(altura*290.0);
	float aro = smoothstep(0.082,0.100,abs(altura));
	vec3 emissao = (1.25 + lampada*1.42)*COLOR.rgb + vec3(lampada*0.56);
	ALBEDO = mix(emissao*trama,vec3(0.20,0.08,0.02),aro)*ligada;
}
