class_name Quadro
extends RefCounted
## Quadros ilustrados das cenas do filme, em 16:9: cenário, luz do momento e personagens em ação.

const CAIXA := Rect2(0, 0.9, 2, 1.125)
const FORA := {"rua": "rua", "horizonte": "montanhas", "patio": "rua", "praia": "praia", "telhado": "cidade", "ruinas": "templo", "campo": "campo", "castelo": "castelo", "nave": "nave", "palco": "palco", "teatro": "palco"}


static func textura(m: Mundo, f: Dictionary, k: int, w: int) -> ImageTexture:
	var d := dados(m, f, k)
	return Fabrica.textura("quadro|%s|%d|%d|%d" % [f.id, k, w, hash(d)], func(): return desenha(d, w))


## Tudo o que o desenho precisa, separado do Mundo para rodar em outra thread.
static func dados(m: Mundo, f: Dictionary, k: int) -> Dictionary:
	var c: Dictionary = f.cenas[k]
	var pers := []
	var iso: String = Banco.locacao(f.loc).get("iso", m.estudio.pais)
	for i in c.quem:
		var p: Dictionary = f.papeis[i]
		var ficha := {}
		if p.ator != "" and m.pessoa(p.ator).get("ficticio", false): ficha = Figurino.ficticia(m.pessoa(p.ator), m.ano())
		pers.append(Figurino.personagem(p, {"genero": f.genero, "epoca": f.epoca, "iso": iso, "tema": f.temas[0] if f.temas else ""}, hash(f.id), ficha))
	return {"set": c.set, "tipo": c.tipo, "noite": c.noite, "ext": c.ext, "pers": pers, "semente": hash([f.id, k]), "genero": f.genero, "epoca": f.epoca, "pb": f.formato in ["mudo", "pb"], "iso": iso}


static func desenha(d: Dictionary, w: int) -> Image:
	var h := int(w * 9.0 / 16.0)
	var s := Svg.new()
	var c := [Color("1a2233"), Color("4a5a78"), Color("c9a46a"), Color("e9d9b0")]
	Fundos.desenha(s, FORA.get(d.set, "janela"), c, d.semente, 1.9)
	var im := s.imagem(w, h, CAIXA, false)
	return im
