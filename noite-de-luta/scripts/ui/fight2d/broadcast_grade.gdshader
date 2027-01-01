shader_type canvas_item;
// A textura aqui contém só a arena. O placar é composto depois em
// resolução nativa. Os cinco pontos servem para a borda e para o detalhe.
uniform float vignette = .154;
uniform sampler2D palette : filter_linear, repeat_disable;
uniform float steps = 33.;
uniform vec3 shot = vec3(0.);
uniform float sharp = .30;
uniform float grade = 1.;
// 0: imagem limpa de jogo. 1: câmera de TV, com lente, sensor e cantos mais escuros.
uniform float air = 1.;
// Ajustes da pessoa (ViewTuning): brilho da luta e, no celular, a suavização leve das bordas.
uniform float bright = 1.;
uniform bool soft_edge = false;

float luma(vec3 c) {
	return dot(c,vec3(.2126,.7152,.0722));
}

// Trilinear em duas leituras bilineares. Centros de texel nos extremos
// de cada fatia impedem que a filtragem salte para outra cor.
vec3 film_color(vec3 c) {
	vec3 cell = clamp(c,0.,1.) * (steps - 1.);
	float z = min(steps - 2.,floor(cell.b));
	vec2 uv = (cell.rg + vec2(z*steps+.5,.5)) / vec2(steps*steps,steps);
	vec3 left = texture(palette,uv).rgb;
	vec3 right = texture(palette,uv+vec2(1./steps,0.)).rgb;
	return mix(left,right,cell.b-z);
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
	if (soft_edge && high-low > max(.045,high*.14)) {
		// Um degrau de contorno: andar ao longo dele, e não através, apaga a escada sem borrar a textura da pele.
		float nw = luma(texture(TEXTURE,at-px).rgb);
		float se = luma(texture(TEXTURE,at+px).rgb);
		float ne = luma(texture(TEXTURE,at+vec2(px.x,-px.y)).rgb);
		float sw = luma(texture(TEXTURE,at+vec2(-px.x,px.y)).rgb);
		vec2 along = vec2(sw+se-nw-ne, nw+sw-ne-se);
		float cramp = 1./(min(abs(along.x),abs(along.y)) + max((nw+ne+sw+se)*.031,.0078));
		along = clamp(along*cramp,vec2(-8.),vec2(8.)) * px;
		vec3 near = .5*(texture(TEXTURE,at-along*.1667).rgb + texture(TEXTURE,at+along*.1667).rgb);
		vec3 wide = .5*near + .25*(texture(TEXTURE,at-along*.5).rgb + texture(TEXTURE,at+along*.5).rgb);
		float got = luma(wide);
		raw = got < min(low,min(min(nw,ne),min(sw,se))) || got > max(high,max(max(nw,ne),max(sw,se))) ? near : wide;
		y = luma(raw);
	}
	// Evitar uma linha clara entre o personagem e as áreas escuras.
	// Suavizar em particular os pontos de alta frequência no alambrado.
	float alias = smoothstep(.08,.36,abs(y-luma(mean)));
	float weight = mix(sharp*1.15, -.12,edge);
	weight = min(weight,.34-.62*alias);
	vec3 c = clamp(raw+clamp((raw-mean)*weight,vec3(-.048),vec3(.048)),0.,1.);
	// Ajuste por plano antes do acabamento da transmissão. O centro
	// do ringue já recebe mais luz quando a câmera sobe.
	float v = luma(c);
	float dark = 1. - smoothstep(.09,.56,v);
	vec3 toned = film_color(c);
	float lift = shot.x * .26 * dark * v;
	lift += shot.y * (.40-v) * v * (1.-v) * .14;
	lift += shot.z * (v-.36) * v * (1.-v) * .25;
	toned += vec3(lift);
	// O modo limpo prioriza o gesto e preserva o branco de referência.
	c = mix(c,toned,grade*mix(.52,1.,air));
	vec2 q = (UV - .5) * vec2(1.,.9);
	float falloff = smoothstep(.31,.745,length(q));
	c = max(c,vec3(.0)) * (1. - vignette * mix(.35,1.,air) * falloff);
	// O preto fica preto e o branco não passa do branco: só o meio do tom sobe ou desce.
	COLOR = vec4(1. - pow(1. - min(c,vec3(1.)),vec3(bright)),1.);
}
