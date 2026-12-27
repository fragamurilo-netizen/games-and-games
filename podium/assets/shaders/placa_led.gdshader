shader_type spatial;
// Placa de publicidade de LED: módulos com emenda, pontinhos de LED de perto, brilho próprio (mais forte em ginásio
// escuro) e troca de anúncio a cada poucos segundos, varrendo de lado. UV2 = metros ao longo da placa e altura.
// COLOR.a = 0 nas costas e na tampa (caixa escura).
global uniform float crowd_light;
uniform sampler2D tex : source_color, filter_linear, repeat_enable;
uniform sampler2D ads : source_color, filter_linear_mipmap, repeat_disable;
uniform float troca = 11.0;           // segundos entre anúncios
void fragment() {
	if (COLOR.a < 0.5) {
		ALBEDO = vec3(0.025, 0.03, 0.045);
		ROUGHNESS = 0.55;
	} else {
		vec2 m = UV2;
		float cyc = TIME / troca + floor(m.x / 40.0) * 0.37;
		float sw = step(fract(UV.x), clamp((fract(cyc) - 0.92) / 0.08, 0.0, 1.0));
		float row = mod(floor(UV.y*4.0) + floor(cyc) + sw, 6.0);
		float vertical = clamp(fract(UV.y*4.0),0.025,0.975);
		vec3 c = texture(tex,vec2(UV.x,(floor(row*0.5)+step(4.5,row)+vertical)*0.25)).rgb;
		if (row==1.0 || row==3.0) {
			float sponsor = row==3.0 ? 1.0 : 0.0;
			vec2 uv = vec2(fract(UV.x*2.0),(vertical+sponsor)*0.5);
			c = textureGrad(ads,uv,dFdx(UV)*2.0,dFdy(UV)*2.0).rgb;
		}
		float wx = fwidth(m.x);
		float near = clamp(1.0 - wx / 0.012 * 1.6, 0.0, 1.0);
		vec2 g = fract(m / 0.012) - 0.5;
		float led = mix(1.0, smoothstep(0.5, 0.28, length(g)) * 1.6, near);
		float seam = smoothstep(0.5 - wx / 0.96 - 0.004, 0.5 - wx / 0.96 * 0.3, abs(fract(m.x / 0.96) - 0.5));
		seam = max(seam, smoothstep(0.5 - fwidth(m.y) / 0.5 - 0.008, 0.5, abs(fract(m.y / 0.5 + 0.5) - 0.5)) * 0.6);
		float glow = 1.0 + 0.10 * sin(m.x * 0.7 - TIME * 1.8);
		ALBEDO = c * 0.30 * (1.0 - 0.25 * seam);
		EMISSION = c * led * (1.0 - 0.20 * seam) * glow * mix(1.15, 1.0, crowd_light);
		ROUGHNESS = 0.3;
		SPECULAR = 0.5;
	}
}
