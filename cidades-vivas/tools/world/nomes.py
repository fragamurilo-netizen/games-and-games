"""Nomes de rua para as vias geradas. Segue o costume brasileiro: gente com título (Rua Doutor,
Rua Coronel, Rua Professora), santos, datas, e bairros temáticos (árvores, aves, pedras, rios).
Na favela e nas vilas os becos têm nome curto de uso (Beco da Paz, Travessa Sete, Escadaria do
Cruzeiro). Tudo inventado a partir de data/names.json: nenhum nome é copiado de mapa real."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

TIT_M = ["Doutor", "Coronel", "Major", "Capitão", "Padre", "Professor", "Vereador", "Desembargador", "Engenheiro", "Comendador",
         "Maestro", "Tenente", "Cônego", "Deputado", "Senador", "Marechal", "Frei", "Monsenhor", "Brigadeiro", "Conselheiro"]
TIT_F = ["Dona", "Professora", "Doutora", "Irmã", "Madre", "Enfermeira", "Vereadora", "Maestrina"]
SANTOS = ["São Bento", "Santa Luzia", "São Jorge", "Santo Antônio", "São Sebastião", "Santa Rita", "São Judas", "Santa Clara", "São Miguel",
          "Nossa Senhora da Penha", "Nossa Senhora das Graças", "São Lázaro", "Santa Edwiges", "São Roque", "Santa Bárbara", "São Cristóvão",
          "Santo Expedito", "São Benedito", "Santa Terezinha", "Nossa Senhora do Carmo", "São Vicente", "Santa Cecília", "São Caetano",
          "Bom Jesus", "Divino Espírito Santo", "Nossa Senhora da Conceição", "São Geraldo", "Santa Inês", "São Mateus", "Santa Helena"]
DIAS = ["Primeiro", "Dois", "Três", "Quatro", "Cinco", "Seis", "Sete", "Oito", "Nove", "Dez", "Onze", "Doze", "Treze", "Quatorze", "Quinze",
        "Dezesseis", "Dezessete", "Dezoito", "Dezenove", "Vinte", "Vinte e Um", "Vinte e Dois", "Vinte e Quatro", "Vinte e Cinco",
        "Vinte e Seis", "Vinte e Sete", "Vinte e Oito", "Vinte e Nove", "Trinta"]
MESES = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"]
TEMAS = {
    "arvores": ("das", ["Acácias", "Paineiras", "Quaresmeiras", "Sibipirunas", "Aroeiras", "Figueiras", "Mangueiras", "Jabuticabeiras",
                        "Palmeiras", "Pitangueiras", "Castanheiras", "Seringueiras", "Goiabeiras", "Laranjeiras", "Embaúbas", "Canelas",
                        "Imbuias", "Perobas", "Cerejeiras", "Amoreiras", "Caneleiras", "Oliveiras", "Nogueiras", "Tipuanas", "Sapucaias",
                        "Braúnas", "Copaíbas", "Andirobas", "Sucupiras", "Cabreúvas", "Guabirobas", "Araucárias", "Macieiras", "Magnólias"]),
    "arvores_m": ("dos", ["Ipês", "Jacarandás", "Cedros", "Jequitibás", "Jatobás", "Angicos", "Eucaliptos", "Pinheiros", "Coqueiros", "Flamboyants",
                          "Manacás", "Cajueiros", "Buritis", "Carvalhos", "Ciprestes", "Guapuruvus", "Ingás", "Araçás", "Pequizeiros", "Bambus",
                          "Cambuís", "Abacateiros", "Limoeiros", "Plátanos", "Salgueiros", "Juazeiros", "Umbuzeiros", "Tamarindos"]),
    "flores": ("das", ["Rosas", "Hortênsias", "Orquídeas", "Violetas", "Margaridas", "Azaleias", "Camélias", "Dálias", "Begônias", "Bromélias",
                       "Tulipas", "Papoulas", "Gardênias", "Açucenas", "Petúnias", "Glicínias", "Primaveras", "Samambaias", "Avencas",
                       "Sempre-Vivas", "Onze-Horas", "Alamandas", "Buganvílias", "Verbenas", "Zínias", "Madressilvas"]),
    "flores_m": ("dos", ["Lírios", "Girassóis", "Cravos", "Jasmins", "Crisântemos", "Antúrios", "Gerânios", "Narcisos", "Copos-de-Leite",
                         "Miosótis", "Amores-Perfeitos", "Hibiscos", "Agapantos", "Gladíolos", "Jacintos", "Lisiantos"]),
    "aves": ("dos", ["Sabiás", "Bem-te-vis", "Canários", "Tucanos", "Pardais", "Colibris", "Curiós", "Pintassilgos", "Tico-Ticos", "Sanhaços",
                     "Beija-Flores", "Periquitos", "Papagaios", "Gaviões", "Quero-Queros", "Azulões", "Cardeais", "Tangarás", "Inhambus",
                     "Uirapurus", "Bicudos", "Coleiros", "Trinca-Ferros", "Anus", "Jaburus", "Tuiuiús", "Flamingos", "Pelicanos", "Albatrozes"]),
    "aves_f": ("das", ["Andorinhas", "Garças", "Araras", "Gaivotas", "Rolinhas", "Seriemas", "Corujas", "Maritacas", "Juritis", "Saíras",
                       "Cotovias", "Jandaias", "Siriemas", "Patativas", "Arapongas", "Graúnas", "Águias", "Cegonhas", "Codornas", "Perdizes"]),
    "pedras": ("", ["Topázio", "Ametista", "Turmalina", "Esmeralda", "Safira", "Ágata", "Ônix", "Quartzo", "Granada", "Opala", "Jade", "Rubi",
                    "Berilo", "Água-Marinha", "Cristal", "Diamante", "Pérola", "Coral", "Âmbar", "Jaspe", "Turquesa", "Granito", "Basalto", "Mármore"]),
    "rios": ("", ["Rio Jaraqui", "Rio Paulânia", "Rio das Pedras", "Rio Capim-Santo", "Rio Buriti", "Rio da Prata", "Rio Aurora", "Rio Verde",
                  "Rio Tamanduá", "Rio Preto", "Rio Pardo", "Rio do Peixe", "Rio Claro", "Rio Bonito", "Rio Formoso", "Rio Vermelho", "Rio Novo",
                  "Rio das Antas", "Rio da Onça", "Rio Dourado", "Rio Manso", "Rio Turvo", "Rio Pequeno", "Rio Grande da Serra"]),
    "estados": ("", ["Costa Verde", "Porto Aurora", "Nova Paulânia", "Serra Azul", "Ribeira do Norte", "Planalto Central", "Itaúna", "Capim-Santo",
                     "Santa Edwiges", "Buriti Alto", "Terra Nova", "Boa Esperança", "Santa Rita", "Porto da Balsa", "Prainha do Sossego"]),
    "mar": ("", ["Maré Alta", "Arrebentação", "Farol", "Timoneiro", "Jangada", "Veleiro", "Escuna", "Âncora", "Bússola", "Estrela-do-Mar",
                 "Ressaca", "Enseada", "Restinga", "Pescador", "Marisco", "Sargaço", "Concha", "Baleeira", "Atalaia", "Rosa dos Ventos",
                 "Marujo", "Canoa", "Cais", "Trapiche", "Sambaqui", "Caravela", "Saveiro", "Barlavento", "Sotavento", "Alvorada"]),
}
BECO = ["da Paz", "da Esperança", "do Sossego", "da Amizade", "da União", "da Vitória", "do Cruzeiro", "da Caixa d'Água", "do Campinho",
        "da Mina", "da Bica", "do Mirante", "da Laje", "da Pedreira", "do Chafariz", "da Capela", "da Fé", "do Progresso", "da Alegria",
        "da Liberdade", "da Saudade", "do Trabalho", "da Luz", "do Sol", "da Lua", "das Estrelas", "do Cajueiro", "da Mangueira", "do Bambuzal",
        "da Jaqueira", "do Coqueiro", "da Biquinha", "do Valão", "da Ponte", "da Pinguela", "do Barro", "da Ladeira", "do Alto", "de Baixo",
        "do Meio", "da Curva", "da Subida", "da Descida", "do Rosário", "da Glória", "da Boa Vista", "da Fonte", "da Horta", "do Bananal"]


class StreetNamer:
    def __init__(self, rng):
        self.rng = rng
        n = json.loads((ROOT / "data/names.json").read_text())
        self.m, self.f, self.sob = n["m"], n["f"], n["sobrenomes"]
        self.used = set()
        self.theme = {}
        self.count = {}

    def _pick(self, arr):
        return arr[int(self.rng.integers(len(arr)))]

    def _person(self):
        rng = self.rng
        fem = rng.random() < 0.3
        first = self._pick(self.f if fem else self.m)
        s1 = self._pick(self.sob)
        s2 = self._pick(self.sob)
        nome = first + " " + s1 + ((" " + s2) if rng.random() < 0.45 and s2 != s1 else "")
        r = rng.random()
        if r < 0.55:
            nome = self._pick(TIT_F if fem else TIT_M) + " " + nome
        return nome

    def _theme_for(self, did, estilo):
        if did not in self.theme:
            if estilo in ("favela", "palafitas"):
                self.theme[did] = "beco"
            elif estilo in ("centro_historico", "centro_alto", "torres", "alpino"):
                self.theme[did] = "gente"
            else:
                opts = ["gente", "gente", "gente", "gente", "arvores", "arvores_m", "flores", "flores_m", "aves", "aves_f", "pedras", "rios", "estados"]
                if estilo in ("orla_alta", "porto"):
                    opts += ["mar", "mar", "mar"]
                self.theme[did] = self._pick(opts)
        return self.theme[did]

    def name(self, cls, did, estilo):
        rng = self.rng
        th = self._theme_for(did, estilo)
        for _ in range(40):
            if cls == "avenida":
                r = rng.random()
                if r < 0.62:
                    base = "Av. " + self._person()
                elif r < 0.8:
                    base = "Av. " + self._pick(SANTOS)
                else:
                    base = "Av. %s de %s" % (self._pick(DIAS), self._pick(MESES))
            elif th == "beco":
                kind = self._pick(["Travessa", "Travessa", "Beco", "Beco", "Viela", "Escadaria", "Rua"]) if cls == "viela" else "Rua"
                r = rng.random()
                if r < 0.5:
                    base = "%s %s" % (kind, self._pick(BECO))
                elif r < 0.78:
                    base = "%s %s" % (kind, self._pick(SANTOS))
                else:
                    k = self.count.get(did, 0) + 1
                    self.count[did] = k
                    base = "%s %s" % (kind, DIAS[(k - 1) % len(DIAS)] if k <= len(DIAS) else str(k))
                    base += " · %d" % did if False else ""
            elif th == "gente" or rng.random() < 0.18:
                r = rng.random()
                kind = "Alameda" if estilo in ("mansoes", "condominio", "casas_nobres") and rng.random() < 0.6 else ("Travessa" if cls == "viela" else "Rua")
                if r < 0.72:
                    base = "%s %s" % (kind, self._person())
                elif r < 0.88:
                    base = "%s %s" % (kind, self._pick(SANTOS))
                else:
                    base = "%s %s de %s" % (kind, self._pick(DIAS), self._pick(MESES))
            else:
                prep, words = TEMAS[th]
                kind = "Alameda" if estilo in ("mansoes", "condominio", "casas_nobres", "chales") else ("Travessa" if cls == "viela" else "Rua")
                base = ("%s %s %s" % (kind, prep, self._pick(words))).replace("  ", " ")
            key = (base, did if th == "beco" else 0)
            if key not in self.used:
                self.used.add(key)
                return base
        return base
