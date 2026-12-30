class_name Lustro
extends RefCounted
## Do que o logotipo é feito. Um só programa de vídeo lê a folha de tinta da Marca, tira dela o relevo e pinta ouro, neon,
## papel, vidro ou madeira. Também sabe revelar o logotipo: por dissolução, varredura, faixas, raio ou máquina de projeção.

const MATERIAIS := {"chapado": ["Tinta chapada", 0], "ouro": ["Ouro", 1], "prata": ["Prata polida", 2], "cobre": ["Cobre velho", 3], "neon": ["Tubo de neon", 4], "papel": ["Impressão gasta", 5], "gravura": ["Gravura", 6],
	"vidro": ["Vidro", 7], "madeira": ["Madeira entalhada", 8], "giz": ["Giz", 9], "holo": ["Holográfico", 10], "marmore": ["Mármore", 11], "relevo": ["Tinta em relevo", 12],
	"cromo": ["Cromo de carro", 13], "rose": ["Ouro rosé", 14], "gelo": ["Gelo", 15], "fogo": ["Fogo", 16]}
const EFEITOS := {"": "Limpo", "sombra": "Sombra", "halo": "Halo de luz", "contorno": "Contorno", "halo_sombra": "Halo e sombra", "bloco": "Bloco 3D", "longa": "Sombra longa"}
const REVELAR := {"some": 0, "varre": 1, "dissolve": 2, "faixas": 3, "raio": 4, "linhas": 5, "meio": 6, "persiana": 7}

const CODIGO := """
shader_type canvas_item;
uniform vec3 cor1 : source_color = vec3(1.0);
uniform vec3 cor2 : source_color = vec3(1.0, 0.7, 0.2);
uniform vec3 fundo : source_color = vec3(0.1);
uniform int material = 0;
uniform float sombra = 0.0;
uniform float halo = 0.0;
uniform float contorno = 0.0;
uniform float bloco = 0.0;
uniform float longa = 0.0;
uniform float fundura = 1.0;     // quanto o corpo da letra corre: igual para o símbolo e para o nome
uniform float chao = 0.0;        // reflexo no piso: some de cima para baixo
uniform float tempo = 0.0;
uniform float passa = -1.0;      // onde está o reflexo que atravessa a peça, de 0 a 1
uniform float acende = 1.0;      // neon e halo ligados
uniform float aparece = 1.0;
uniform int modo = 0;
uniform vec3 cor_borda : source_color = vec3(1.0, 0.75, 0.3);
uniform float quente = 0.0;      // metal saindo da forja
uniform float alfa = 1.0;
uniform float brilho = 1.0;
uniform float pixel = 0.0;       // lado do quadradinho, para o fliperama
uniform float treme = 0.0;       // fita de vídeo fora do lugar
uniform float foco = 0.0;        // lente desregulada

float sorte(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float grao(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sorte(i), sorte(i + vec2(1, 0)), f.x), mix(sorte(i + vec2(0, 1)), sorte(i + vec2(1, 1)), f.x), f.y);
}
float nuvem(vec2 p) { return grao(p) * 0.5 + grao(p * 2.03 + 7.1) * 0.25 + grao(p * 4.1 + 3.7) * 0.15 + grao(p * 8.3) * 0.10; }
float cheio(vec4 q) { return q.a * (1.0 - q.b / max(q.r + q.g + q.b, 0.001)); }
vec3 ouro(float r) {
	vec3 c = mix(vec3(0.17, 0.07, 0.01), vec3(0.58, 0.31, 0.05), smoothstep(0.0, 0.34, r));
	c = mix(c, vec3(0.96, 0.69, 0.22), smoothstep(0.30, 0.56, r));
	c = mix(c, vec3(1.0, 0.93, 0.66), smoothstep(0.58, 0.80, r));
	return mix(c, vec3(1.0, 0.99, 0.93), smoothstep(0.86, 1.0, r));
}
vec3 prata(float r) {
	vec3 c = mix(vec3(0.10, 0.11, 0.14), vec3(0.42, 0.45, 0.52), smoothstep(0.0, 0.40, r));
	c = mix(c, vec3(0.20, 0.22, 0.28), smoothstep(0.40, 0.49, r) * (1.0 - smoothstep(0.49, 0.56, r)));
	c = mix(c, vec3(0.80, 0.86, 0.94), smoothstep(0.52, 0.74, r));
	return mix(c, vec3(1.0), smoothstep(0.80, 0.98, r));
}
vec3 cobre(float r, float v) {
	vec3 c = mix(vec3(0.14, 0.04, 0.02), vec3(0.55, 0.22, 0.10), smoothstep(0.0, 0.40, r));
	c = mix(c, vec3(0.88, 0.48, 0.28), smoothstep(0.36, 0.66, r));
	c = mix(c, vec3(1.0, 0.84, 0.70), smoothstep(0.74, 1.0, r));
	return mix(c, vec3(0.30, 0.56, 0.48) * (0.45 + r * 0.8), smoothstep(0.54, 0.72, v) * 0.75);
}

vec3 rose(float r) {
	vec3 c = mix(vec3(0.20, 0.06, 0.06), vec3(0.60, 0.29, 0.27), smoothstep(0.0, 0.36, r));
	c = mix(c, vec3(0.95, 0.68, 0.60), smoothstep(0.32, 0.60, r));
	c = mix(c, vec3(1.0, 0.89, 0.85), smoothstep(0.60, 0.82, r));
	return mix(c, vec3(1.0), smoothstep(0.86, 1.0, r));
}
vec3 cromo(float r) {   // céu, linha do horizonte e chão, como num para-choque
	vec3 c = mix(vec3(0.30, 0.20, 0.13), vec3(0.93, 0.83, 0.70), smoothstep(0.0, 0.42, r));
	c = mix(c, vec3(0.05, 0.08, 0.15), smoothstep(0.42, 0.47, r));
	c = mix(c, vec3(0.30, 0.56, 0.86), smoothstep(0.50, 0.72, r));
	return mix(c, vec3(1.0), smoothstep(0.74, 0.95, r));
}
vec3 gelo(float r) {
	vec3 c = mix(vec3(0.12, 0.30, 0.50), vec3(0.42, 0.70, 0.90), smoothstep(0.0, 0.40, r));
	c = mix(c, vec3(0.82, 0.95, 1.0), smoothstep(0.36, 0.70, r));
	return mix(c, vec3(1.0), smoothstep(0.74, 0.96, r));
}
vec3 fogo(float v) {
	vec3 c = mix(vec3(1.0, 0.98, 0.78), vec3(1.0, 0.80, 0.22), smoothstep(0.0, 0.35, v));
	c = mix(c, vec3(0.98, 0.38, 0.06), smoothstep(0.32, 0.66, v));
	return mix(c, vec3(0.48, 0.06, 0.03), smoothstep(0.64, 1.0, v));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 tam = 1.0 / px;
	float n = max(0.0, log2(min(tam.x, tam.y) / 120.0));
	vec2 uv = UV;
	if (pixel > 0.5) uv = (floor(UV * tam / pixel) + 0.5) * pixel / tam;
	if (treme > 0.0) uv.x += (sorte(vec2(floor(UV.y * 46.0), floor(tempo * 14.0))) - 0.5) * treme * step(0.62, sorte(vec2(floor(UV.y * 7.0), floor(tempo * 6.0))));
	if (modo == 7) uv.x += (mod(floor(UV.y * 9.0), 2.0) < 0.5 ? 1.0 : -1.0) * (1.0 - aparece) * 0.9;
	vec4 q0 = foco > 0.02 ? textureLod(TEXTURE, uv, foco) : texture(TEXTURE, uv);
	n += foco;
	float c0 = cheio(q0);
	float soma = max(q0.r + q0.g, 0.001);
	float apoio = clamp(q0.g / soma, 0.0, 1.0);
	vec3 tinta = mix(cor1, cor2, apoio);
	float c1 = cheio(textureLod(TEXTURE, uv, n));
	float c2 = cheio(textureLod(TEXTURE, uv, n + 1.0));
	float c3 = cheio(textureLod(TEXTURE, uv, n + 2.0));
	float c4 = cheio(textureLod(TEXTURE, uv, n + 3.0));
	vec2 e = px * exp2(n) * 1.3;
	float gx = 0.0, gy = 0.0;
	for (int i = 0; i < 2; i++) {
		float l = n + float(i) * 1.1;
		float k = i == 0 ? 0.62 : 0.9;
		vec2 w = e * (1.0 + float(i) * 0.8);
		gx += (cheio(textureLod(TEXTURE, uv + vec2(w.x, 0.0), l)) - cheio(textureLod(TEXTURE, uv - vec2(w.x, 0.0), l))) * k;
		gy += (cheio(textureLod(TEXTURE, uv + vec2(0.0, w.y), l)) - cheio(textureLod(TEXTURE, uv - vec2(0.0, w.y), l))) * k;
	}
	vec3 nrm = normalize(vec3(-gx, -gy, 0.75));     // aponta para fora da peça
	vec2 pp = UV * tam / min(tam.x, tam.y);         // unidades iguais nos dois eixos
	float luz = clamp(0.52 - nrm.y * 0.62 - nrm.x * 0.26 + (0.5 - UV.y) * 0.16, 0.0, 1.0);
	float feixe = passa > -0.5 ? exp(-pow((UV.x + (UV.y - 0.5) * 0.30 - passa) * 9.0, 2.0)) : 0.0;
	float a = c0;
	vec3 c = tinta;
	vec3 soma_luz = vec3(0.0);
	if (material == 1 || material == 2 || material == 3 || (material >= 11 && material <= 15)) {
		float ond = nuvem(pp * vec2(2.2, 7.0) + tempo * 0.03) - 0.5;
		float r = clamp(luz + ond * 0.16 + feixe * 0.45, 0.0, 1.0);
		if (material == 1) c = mix(ouro(r), ouro(clamp(r * 0.86 + 0.05, 0.0, 1.0)) * mix(vec3(1.0), cor2 * 1.25 + 0.12, 0.65), apoio);
		else if (material == 2) c = mix(prata(r), prata(r) * mix(vec3(1.0), cor2 * 1.3 + 0.1, 0.70), apoio);
		else if (material == 3) c = cobre(r, nuvem(pp * 3.6 + 2.0));
		else if (material == 11) {
			float veio = abs(nuvem(pp * 2.6 + nuvem(pp * 5.0) * 0.8) - 0.5);
			vec3 base = mix(vec3(0.42, 0.40, 0.40), mix(vec3(0.97, 0.95, 0.91), tinta, apoio * 0.6), smoothstep(0.0, 0.10, veio));
			c = base * (0.42 + r * 0.92);
		} else if (material == 13) {   // o horizonte corta a letra sempre na mesma altura
			float h = clamp(0.5 + (0.52 - UV.y) * 0.80 + (r - 0.5) * 0.42, 0.0, 1.0);
			c = mix(cromo(h), cromo(h) * mix(vec3(1.0), cor2 * 1.35 + 0.1, 0.75), apoio) + pow(r, 8.0) * 0.5;
		}
		else if (material == 14) c = mix(rose(r), rose(r) * mix(vec3(1.0), cor2 * 1.3 + 0.1, 0.55), apoio);
		else if (material == 15) {
			float trinca = 1.0 - smoothstep(0.0, 0.045, abs(nuvem(pp * 4.2 + 3.0) - 0.5));
			c = mix(gelo(r), tinta, apoio * 0.35) + trinca * 0.22;
		} else c = tinta * (0.46 + r * 1.02) + pow(r, 9.0) * 0.55;
		c = mix(c, c * 0.35, (1.0 - smoothstep(0.35, 0.80, c1)) * 0.55 * smoothstep(0.30, 0.75, c2));       // filete escuro na quina
		c = mix(c, mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.92, 0.55), clamp(quente * 1.25 - 0.25 + (c3 - 0.6) * 0.4, 0.0, 1.0)), smoothstep(0.0, 0.5, quente));
		soma_luz += vec3(1.0, 0.45, 0.12) * quente * c4 * 0.8;
	} else if (material == 4) {
		float tubo = 1.0 - smoothstep(0.02, 0.44, abs(c1 - 0.5));
		float piscada = acende;
		c = mix(tinta * 0.28 + 0.03, mix(tinta, vec3(1.0), 0.70 * smoothstep(0.35, 1.0, tubo)), piscada);
		a = max(tubo, c0 * 0.16 * piscada);
		soma_luz += tinta * piscada * (c3 * 0.55 + c4 * 0.75);
	} else if (material == 5) {
		float g = nuvem(UV * tam * 0.16);
		float falha = smoothstep(0.60, 0.72, nuvem(UV * tam * 0.055 + 9.0));
		vec4 q2 = texture(TEXTURE, UV + px * vec2(2.0, 1.4) * exp2(n) * 0.35);
		apoio = clamp(q2.g / max(q2.r + q2.g, 0.001), 0.0, 1.0);
		c = mix(cor1, cor2, max(apoio * step(0.01, q2.a), 0.0)) * (0.90 + 0.16 * g);
		a = c0 * (1.0 - falha * 0.55) * (0.93 + 0.07 * g);
	} else if (material == 6) {
		float f = UV.y * tam.y / exp2(n) * 0.62 + (c2 + c3) * 3.4;
		float larg = mix(0.30, 0.94, 1.0 - luz * 0.95);
		float linha = smoothstep(larg + 0.16, larg - 0.16, abs(fract(f) - 0.5) * 2.0);
		float borda = 1.0 - smoothstep(0.06, 0.34, abs(c1 - 0.62));
		a = c0 * max(linha, borda);
	} else if (material == 7) {
		float aro = smoothstep(0.92, 0.42, c1) * c0;
		float esp = pow(clamp(luz * 1.12 + feixe * 0.6, 0.0, 1.0), 7.0);
		c = mix(tinta * (0.62 + 0.30 * luz), vec3(1.0), clamp(aro * 0.55 + esp, 0.0, 1.0));
		a = c0 * clamp(0.62 + aro * 0.34 + esp, 0.0, 1.0);
	} else if (material == 8) {
		float anel = sin((pp.y * 11.0 + nuvem(pp * vec2(1.3, 6.0)) * 5.0) * 6.283);
		vec3 m = mix(vec3(0.30, 0.15, 0.07), vec3(0.66, 0.40, 0.20), 0.5 + 0.35 * anel);
		m = mix(m, m * mix(vec3(1.0), cor2 * 1.3, 0.7), apoio) * (0.88 + 0.22 * nuvem(pp * vec2(6.0, 60.0)));
		c = m * (0.42 + luz * 1.06) + feixe * 0.12;
	} else if (material == 9) {
		float g = nuvem(UV * tam * 0.42) * 0.65 + sorte(floor(UV * tam)) * 0.35;
		a = c0 * smoothstep(0.26, 0.62, g + c2 * 0.22) * 0.94;
		c = mix(vec3(0.96, 0.95, 0.91), tinta, 0.55);
	} else if (material == 10) {
		float h = nrm.x * 0.8 + nrm.y * 0.6 + pp.x * 0.45 + pp.y * 0.75 + tempo * 0.12;
		vec3 iris = 0.62 + 0.38 * cos(6.283 * (h + vec3(0.0, 0.33, 0.67)));
		c = mix(iris, vec3(1.0), pow(luz, 6.0)) * (0.55 + luz * 0.62) + feixe * 0.4;
		c = mix(c, c * tinta * 1.2, 0.25);
	} else if (material == 16) {
		float lingua = nuvem(vec2(pp.x * 6.0, pp.y * 3.2 + tempo * 1.1)) * 0.55 + nuvem(vec2(pp.x * 14.0, pp.y * 7.0 + tempo * 2.0)) * 0.25;
		c = fogo(clamp((1.0 - UV.y) * 0.72 + lingua * 0.75 - 0.16, 0.0, 1.0));
		c = mix(c, c * tinta * 1.25, apoio * 0.35) * (0.72 + luz * 0.5);
		soma_luz += vec3(1.0, 0.42, 0.10) * (c3 * 0.35 + c4 * 0.55) * acende;
	}
	if (material != 4) c += feixe * (material == 0 || material == 5 || material == 6 || material == 9 ? 0.28 : 0.10) * c0;
	// revelação
	float limiar = 1.0;
	float beira = 0.0;
	if (modo == 1) { float v = UV.x + (nuvem(UV * 6.0) - 0.5) * 0.06; limiar = smoothstep(aparece * 1.16, aparece * 1.16 - 0.10, v); beira = exp(-pow((v - aparece * 1.16 + 0.04) * 26.0, 2.0)); }
	else if (modo == 2) { float v = nuvem(pp * 5.0) * 0.8 + nuvem(pp * 17.0) * 0.2; float k = aparece * 1.3 - 0.15; limiar = smoothstep(v - 0.05, v + 0.05, k); beira = (1.0 - smoothstep(0.0, 0.12, abs(v - k))) * step(aparece, 0.995); }
	else if (modo == 3) { float faixa = floor(UV.x * 14.0); limiar = step(fract(UV.x * 14.0), clamp(aparece * 2.2 - faixa / 14.0 * 1.2, 0.0, 1.0)); }
	else if (modo == 4) { float v = length((UV - 0.5) * tam / max(tam.x, tam.y)) * 1.7; limiar = smoothstep(aparece * 1.2, aparece * 1.2 - 0.12, v); beira = exp(-pow((v - aparece * 1.2 + 0.05) * 18.0, 2.0)) * step(aparece, 0.995); }
	else if (modo == 5) { float v = UV.y; limiar = smoothstep(aparece * 1.1, aparece * 1.1 - 0.05, v + (sorte(vec2(floor(UV.y * 60.0), 1.0)) - 0.5) * 0.08); beira = exp(-pow((v - aparece * 1.1 + 0.02) * 34.0, 2.0)) * step(aparece, 0.995); }
	else if (modo == 6) limiar = smoothstep(aparece * 0.56, aparece * 0.56 - 0.03, abs(UV.x - 0.5));
	else if (modo == 7) limiar = smoothstep(0.0, 0.25, aparece);
	else limiar = aparece;
	a *= limiar;
	c = mix(c, cor_borda * 1.5, clamp(beira, 0.0, 1.0) * 0.85);
	// contorno, sombra e halo ficam atrás da peça
	float volta = 0.0;
	vec3 atras = vec3(0.0);
	if (contorno > 0.0) { float o = smoothstep(0.02, 0.22, c2) * contorno * limiar; atras = fundo * 0.55; volta = o; }
	if (sombra > 0.0) {
		float s = cheio(textureLod(TEXTURE, UV - px * exp2(n) * vec2(2.6, 4.2), n + 1.2)) * sombra * limiar;
		atras = mix(atras, atras * volta, s) * step(0.001, volta);
		volta = max(volta, s * 0.62);
	}
	if (bloco > 0.0 || longa > 0.0) {   // o corpo da letra corre na diagonal, atrás da face
		float corre = 0.0, fundo_ = 1.0;
		for (int i = 1; i <= 16; i++) {
			float q = cheio(textureLod(TEXTURE, UV - px * exp2(n) * vec2(0.62, 0.86) * float(i) * fundura * mix(1.0, 2.1, longa), max(0.0, n - 1.5)));
			if (q > corre + 0.02) fundo_ = float(i) / 16.0;
			corre = max(corre, q);
		}
		corre *= limiar;
		vec3 lado_c = bloco > 0.0 ? cor2 * mix(0.80, 0.42, fundo_) : vec3(0.0);
		float lado_a = corre * (bloco > 0.0 ? 1.0 : 0.40);
		atras = mix(atras, lado_c, lado_a);
		volta = max(volta, lado_a);
	}
	vec3 final_c = mix(atras, c, a);
	float final_a = a + volta * (1.0 - a);
	final_c = final_a > 0.001 ? (atras * volta * (1.0 - a) + c * a) / final_a : c;
	// luz que vaza: neon, forja e halo clareiam o que está em volta
	soma_luz += (halo > 0.0 ? mix(cor2, cor1, 0.5) * (c3 * 0.30 + c4 * 0.62) * halo : vec3(0.0)) * limiar;
	float forca = clamp(max(soma_luz.r, max(soma_luz.g, soma_luz.b)), 0.0, 1.0) * (1.0 - final_a) * limiar;
	vec3 cor_luz = forca > 0.001 ? soma_luz / max(max(soma_luz.r, max(soma_luz.g, soma_luz.b)), 0.001) : vec3(0.0);
	final_c = (final_c * final_a + cor_luz * forca) / max(final_a + forca, 0.001);
	float piso = chao > 0.0 ? smoothstep(0.30, 1.0, UV.y) * chao : 1.0;
	COLOR = vec4(final_c * brilho, clamp(final_a + forca, 0.0, 1.0) * alfa * piso);
}
"""
static var _shader: Shader


static func limpa() -> void:
	_shader = null


## Um material novo para esta marca. Cada parte do logotipo tem o seu, para poder aparecer em momentos diferentes.
static func material(d_: Dictionary) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODIGO
	var m := ShaderMaterial.new()
	m.shader = _shader
	veste(m, d_)
	return m


static func veste(m: ShaderMaterial, d_: Dictionary) -> void:
	var d := Marca.completa(d_)
	m.set_shader_parameter("cor1", Color(d.cores[1]))
	m.set_shader_parameter("cor2", Color(d.cores[2]))
	m.set_shader_parameter("fundo", Color(d.cores[0]))
	m.set_shader_parameter("cor_borda", Color(d.cores[2]).lightened(0.25))
	m.set_shader_parameter("material", MATERIAIS.get(d.material, MATERIAIS.chapado)[1])
	m.set_shader_parameter("sombra", 1.0 if "sombra" in d.efeito else 0.0)
	m.set_shader_parameter("halo", 0.85 if "halo" in d.efeito else 0.0)
	m.set_shader_parameter("contorno", 1.0 if d.efeito == "contorno" else 0.0)
	m.set_shader_parameter("bloco", 1.0 if d.efeito == "bloco" else 0.0)
	m.set_shader_parameter("longa", 1.0 if d.efeito == "longa" else 0.0)
