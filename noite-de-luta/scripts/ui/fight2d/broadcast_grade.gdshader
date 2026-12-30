shader_type canvas_item;
// A textura aqui contém só a arena. O placar é composto depois em
// resolução nativa. Os cinco pontos servem para a borda e para o detalhe.
uniform float vignette = .20;
uniform float sharp = .30;
uniform float grade = 1.;
// 0: imagem limpa de jogo. 1: câmera de TV, com lente, sensor e cantos mais escuros.
uniform float air = 1.;

float luma(vec3 c) {
	return dot(c,vec3(.25,.66,.09));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	// Barril de menos de 1% da objetiva de zoom. O quadro continua cheio até a borda.
	vec2 r = UV - .5;
	vec2 at = .5 + r * (1. + .030 * air * (dot(r,r) - .5));
	vec3 raw = texture(TEXTURE, at).rgb;
	vec3 n = texture(TEXTURE,at-vec2(0.,px.y)).rgb;
	vec3 s = texture(TEXTURE,at+vec2(0.,px.y)).rgb;
	vec3 e = texture(TEXTURE,at+vec2(px.x,0.)).rgb;
	vec3 w = texture(TEXTURE,at-vec2(px.x,0.)).rgb;
	vec3 mean = (n+s+e+w)*.25;
	float y = luma(raw);
	float low = min(min(luma(n),luma(s)),min(luma(e),luma(w)));
	float high = max(max(luma(n),luma(s)),max(luma(e),luma(w)));
	float edge = smoothstep(.09,.42,high-low);
	// Evitar uma linha clara entre o personagem e as áreas escuras.
	// Suavizar em particular os pontos de alta frequência no alambrado.
	float alias = smoothstep(.08,.36,abs(y-luma(mean)));
	float weight = mix(sharp*1.15, -.12,edge);
	weight = min(weight,.34-.62*alias);
	vec3 c = clamp(raw+clamp((raw-mean)*weight,vec3(-.048),vec3(.048)),0.,1.);
	// Curva de luminância comum aos canais para manter o tom de pele.
	// A parte alta curva gradualmente nos reflexos de pele, couro e cetim.
	float v = luma(c);
	float contrast = (v-.48)*v*(1.-v)*.32;
	vec3 toned = c + vec3(contrast);
	toned *= mix(vec3(.985,.995,1.022),vec3(1.012,1.003,.990),smoothstep(.065,.53,v));
	toned -= smoothstep(vec3(.765),vec3(1.),toned)*.044;
	toned = mix(vec3(luma(toned)),toned,.956);
	// A imagem limpa guarda metade da cor de transmissão.
	c = mix(c,toned,grade*mix(.5,1.,air));
	// O sensor de TV não chega ao preto total nem corta a luz alta de uma vez.
	c = mix(c, c*.972 + vec3(.0125,.013,.0155), air);
	vec2 q = (UV - .5) * vec2(1.,.9);
	float falloff = smoothstep(.31,.745,length(q));
	COLOR = vec4(max(c,vec3(.0)) * (1. - vignette * mix(.35,1.,air) * falloff),1.);
}
