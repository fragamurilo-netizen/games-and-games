# Água do Swellborn para outros projetos

Pasta pronta para copiar para `res://agua/` de um projeto **Godot 4.7.2, Forward+**. Não usa nada de fora dela.
Classes: `AguaPiscina`, `AguaSurf`, `AguaMar`, `AguaPerfis`, `AguaSpray`, `AguaTexturas`.

```bash
git fetch origin claude/project-thread-0ego41
mkdir -p podium/agua
git archive origin/claude/project-thread-0ego41:mare-da-ilha/pacote-agua | tar -x -C podium/agua
rm podium/agua/.gdignore            # ele só existe para o jogo de surf ignorar esta pasta
git apply podium/agua/exemplo-natacao.patch   # opcional: natação já ligada (feito sobre 20cb6333)
```

Ao exportar, o filtro de inclusão precisa ter `agua/dados/*.bin, agua/picos/*.json` (são lidos crus).

## Piscina (`piscina.gd`)

Ondinha simulada na placa de vídeo (equação de onda em grade de 6 cm, 120 passos por segundo): esteira em V, raia que
segura a onda, borda que devolve parte, espuma que fica onde o pé bateu. A água refrata, absorve o vermelho com a
distância e faz cáustica no fundo e no corpo de quem está embaixo dela, sem mexer nos materiais do cenário.

```gdscript
var ag := AguaPiscina.nova(self, Vector2(50, 25), Vector3(0, -0.12, 0), {"sol": sol, "raias": [-10.0, -7.5]})
ag.sozinha = false                      # a prova manda no tempo (câmera lenta, replay)
# todo quadro
ag.nadador(pos, vel)                    # cada um que está na superfície
ag.avancar(dt)
ag.olhar(camera, environment)           # troca para a vista de baixo quando a câmera afunda, e volta
# eventos
ag.bracada(ponto_da_mao)                # mão entrando
ag.bate(pos, 1.5, 0.45)                 # mergulho 1,5; virada 0,8; chegada 0,5; salto ornamental até 3
```

- `sol` é a `DirectionalLight3D` da cena; `ceu` é a cor linear da luz ambiente. Se a luz mudar, chame `ag.luz()`.
- Opções: `mexida` (0 espelho, 1 agitada), `absorve`, `espalha`, `causticas`, `respingos`, `malha` (m).
- O fundo e as paredes precisam ser opacos e aparecer na profundidade: é deles que saem a refração e a cor.
- Uma mesma `AguaPiscina` serve para natação, salto ornamental, nado artístico e polo.
- O corpo fica natural com o centro uns 8 cm abaixo da superfície.
- A câmera tem de estar dentro ou fora: metade de cada não é tratada.

## Surfe (`surf.gd`)

Onda com perfil saído de simulação de escoamento, que quebra de verdade (lábio, tubo, espumeiro), com respingo e
fundo. Picos em `picos/`: teahupoo (surfe de Paris 2024), pipeline, snapper, bells, jbay, cloudbreak, uluwatu,
saquarema, noronha, nazare.

```gdscript
var s := AguaSurf.novo(self, "teahupoo", {"sol": sol, "altura": 2.4})
s.sozinho = false
# todo quadro
s.avancar(dt)
s.seguir(surfista.global_position)      # malha fina e respingo em volta dele
# onda
var o := s.proxima()                    # próxima da série; quebra no pico em o.chegada (relógio s.mar.t)
var x := s.x_da_quebra(o)               # onde o lábio toca agora; ande à frente: x + s.mar.lado * 5
var q := s.lugar(o, x, 140.0)           # {pos, normal, agua, fase, altura}; coluna 88 crista, 140 parede, 200 cavado
```

- Eixos: X ao longo da praia, +Z para a areia. `s.mar.lado` = +1, a onda corre para +X.
- `fase`: menor que 0 armando, 0 a 1 lábio caindo, 1 a 2 tubo, maior que 2 espuma.
- Outras consultas em `s.mar`: `altura_em(x, z)`, `onda_em(x, z)`, `coluna_perto(...)`, `turbulencia(x, z)`, `praia_z(x)`.
- Física de prancha, IA que surfa e juiz já existem no jogo: `mare-da-ilha/scripts/surf/{surfista,piloto,juiz,comando}.gd`.
  Dependem do corpo e do mundo do Swellborn; servem de base, não rodam sozinhos.

## Manutenção

`mar.gd`, `perfis.gd`, `texturas.gd`, `spray.gd`, `dados/`, `picos/` e quase todos os shaders são gerados do jogo por
`python3 mare-da-ilha/tools/empacota_agua.py`. São feitos à mão aqui: `piscina.gd`, `surf.gd`,
`shaders/{piscina,gotas,gotas_proc}.gdshader` e `shaders/ondinhas.glsl`.
