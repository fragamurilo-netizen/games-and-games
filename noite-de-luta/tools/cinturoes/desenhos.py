"""Catálogo de desenhos de cinturão. O nome é o do arquivo que o jogo lê (ver scripts/ui/belts/belt_designs.gd)."""
import legado
import casas
import heroi

# Só na edição pessoal: lembram cinturões de ligas reais e a edição da loja apaga estes arquivos.
PESSOAIS = {
    "legado": legado.legado_completo,
    "pesado": legado.pesado_completo,
    "real": heroi.real,
}

# Desenhos originais, nas duas edições.
COMUNS = {n: getattr(casas, n) for n in ("mundial", "louro", "asas", "brasao", "sol", "jaula", "deco", "colmeia")}
COMUNS.update({n: getattr(heroi, n) for n in ("eclipse", "cume", "mare", "presa", "barra", "xerife", "colar", "liga", "corrente", "bravura")})

TODOS = {**PESSOAIS, **COMUNS}
# Estes o jogo mostra de perto com mais frequência e levam o atlas inteiro no celular.
GRANDES = {"legado", "eclipse", "pesado"}
