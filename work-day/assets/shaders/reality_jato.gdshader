shader_type spatial;
render_mode cull_disabled;
varying float altura;
void vertex(){
	altura=VERTEX.y;
	float v=1.0+0.13*sin(altura*126.0+TIME*34.0);
	VERTEX.xz*=v;
}
void fragment(){
	float borda=1.0-abs(dot(NORMAL,VIEW));
	float brilho=sin(altura*152.0 + TIME*31.8);
	ALBEDO=vec3(0.64,0.85,0.91);
	ROUGHNESS=0.08;
	SPECULAR=0.82;
	ALPHA=0.32+0.23*borda+0.10*brilho;
}
