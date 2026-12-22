# Swellborn: passagem de trabalho

Simulador de surf para PC em **Godot 4.7.2 (Forward+)**, em português do Brasil. É a refatoração do
antigo "Maré da Ilha", por isso a pasta ainda se chama `mare-da-ilha/`.

- **Branch:** `claude/project-thread-su2wkk` (continua a `claude/project-thread-0ego41`; ainda sem PR, que vai para `main`)
- **Abrir:** `mare-da-ilha/project.godot` no Godot 4.7.2. Na primeira vez o editor importa tudo (os
  `.import` não vão para o git).
- **Atualizado em:** 22/12/2026, versão 0.10.0, depois da água na areia.

## O que o dono pediu

Um simulador de surf hiper-realista, focado em **competição e free surf**, com jeito de mundo aberto na
ilha (andar, loja de pranchas, quiosque). Água, onda, areia e gráfico num "novo patamar". Só está pronto
quando estiver **superior a Virtual Surfing e Barton Lynch Pro Surfing**. Pedidos já feitos por ele:

| Pedido | Estado |
|---|---|
| Lugares reais em escala 1:1 | feito: 10 picos com relevo real |
| Ondas de tipos e tamanhos diferentes, com física | feito |
| Surfistas reais com aparência e estilo | feito: 28 atletas (14 homens, 14 mulheres); rostos ainda melhorando na branch `claude/project-thread-xb502h` |
| Criar surfista e customizar prancha | feito |
| Tubarão, dano, ragdoll ao cair | feito |
| Câmeras 1ª e 3ª pessoa, câmera lenta, melhores momentos, controle, comemoração, pular na água | feito |
| **Mergulhar na água** | feito e fotografado: larga a prancha, nada livre, recife, cardumes, tartaruga, raia, conchas, caderno do mar |
| **Facilitar muito os controles e a diversão** | feito: controle fácil é o padrão (ver abaixo), aula na água, combo, volta rápida ao pico |
| **Física da água na areia e areia 3D** | feito e fotografado (ver abaixo); falta medir numa placa de verdade |
| **Melhorar imensamente as animações** | em andamento: pé preso ao chão pronto; falta surfe, remada, subida e nado |
| Chuva realista, dia e noite, céu | feito |
| Personagem se molha e sua | feito |
| Músicas boas de surf e som forte | feito: 6 músicas originais, geradas de novo com a equalização nova (medida, ninguém ouviu ainda) |
| Interface profissional, nome comercial, logo e menu com cenas do jogo | feito |
| **Vento no cabelo e no calção** | feito e fotografado: calmo, forte, molhado e debaixo d'água |

Preferências dele: respostas curtas em português, ver fotos e vídeos do resultado, nada "fraquinho".

## Regras que não podem quebrar

- O repositório é **público**: sem logo de patrocinador, sem foto de atleta, sem chave, senha ou APK, sem
  dado pessoal.
- Não mexer nos outros jogos do repositório (`noite-de-luta/`, `cidades-vivas/`, `podio/`, `work-day/`).
- Só material livre (CC0, MIT, OFL) ou gerado aqui. O corpo humano é MakeHuman (CC0).
- Commits e textos em português.

## Rodar e testar

`godot` abaixo é o executável 4.7.2. Num Linux sem placa: `xvfb` + lavapipe funcionam, só que devagar.

```bash
cd mare-da-ilha
godot --path .                                                  # jogar
godot --headless --import --path .                              # importar e ver erro de script
godot --headless --fixed-fps 20 --path . -- --tool=teste_fluxo --parte=PARTE
#   PARTE: telas, ilha, tubarao, livre, facil, mergulho, bateria, circuito (cerca de meio minuto cada)
godot --headless --path . -- --tool=teste_facil --pico=noronha --jeito=novato --seg=300   # robô no controle fácil
#   jeito: novato, parado, aereo, errado
godot --path . --resolution 1600x900 -- --tool=foto_praia --pico=noronha --t=12.3 --gente=1 --cam=anda,lado --out=/tmp
godot --path . --resolution 960x540 -- --tool=video_jogo --cena=onda --seg=13 --fps=20 --out=/tmp/v   # quadros para vídeo
godot --headless --path . -- --tool=teste_surf --pico=pipeline --seg=120   # a IA surfa e mostra as notas
godot --path . --resolution 900x900 -- --tool=foto_elenco --ids=medina,moore --modo=rosto --ang=0 --out=/tmp/e
godot --path . --resolution 1600x900 -- --tool=foto_mar --pico=pipeline --cam=cartaz --out=/tmp/c
bash tools/exportar.sh /tmp/saida windows                       # ou linux; precisa dos modelos 4.7.2
```

`--tool=NOME` roda `testes/NOME.gd`; o cabeçalho de cada arquivo lista as opções. Os testes sem tela
não passam pelo vento nem pela água da placa de vídeo, então mudança visual precisa de foto.

Última rodada: `ilha` e `livre` sem erro depois da água na areia. As outras partes passaram antes dela.
Sem placa, abra no máximo duas janelas do jogo de uma vez: quatro já estouraram a memória.

## Onde está cada coisa

| Pasta | O que tem |
|---|---|
| `scripts/mar/` | `mar.gd` é o mar inteiro: séries, onde quebra, altura em qualquer ponto. `perfis.gd` lê a tabela de ondas |
| `scripts/surf/` | `surfista.gd` física da prancha e estados; `piloto.gd` IA; `juiz.gd` nota; `dano.gd`; `comando.gd` entrada comum a jogador e IA |
| `scripts/gente/` | `corpo.gd` esqueleto por cinemática e ragdoll; `anima.gd` estado físico vira pose; `atleta.gd` junta corpo, prancha, cordinha e pele molhada; `vento.gd` cabelo e calção |
| `scripts/actors/body/mh_body.gd` | monta o corpo MakeHuman: pele, cabelo, roupa, calção |
| `scripts/mundo/` | céu, relevo, flora, cenário, areia, chuva, barco, tubarão |
| `scripts/jogo/` | `jogo.gd` amarra tudo; `sessao.gd` uma sessão no pico; `cinegrafista.gd` câmeras; `gravador.gd` replay; `circuito.gd`, `bateria.gd`, `perfil.gd` (save em `user://swellborn.json`), `som.gd` |
| `scripts/ui/` | `menu.gd` navegação, `telas.gd` conteúdo de cada tela, `hud.gd`, `tema.gd` |
| `data/` | `surfistas.json` (atletas), `picos/*.json` (picos), `clothes.json` (roupas) |
| `assets/telas/` | `pico_<id>.jpg` e `rosto_<id>.jpg` (retratos dos 28 atletas; gere de novo se mudar rosto ou cabelo) |
| `tools/` | geradores: `ondas/` (simulação da onda), `relevo/`, `som/`, `flora/`, `marca/`, `humanos/` |
| `pacote-agua/` | cópia da água para outros projetos (o Pódio usa). Sai de `python3 tools/empacota_agua.py`: rode de novo se mexer nos shaders do mar. A água nova inclui `praia.gdshaderinc`: confira o pacote antes de mandar ao Pódio |

Eixos: X ao longo da praia, **+Z para a areia**, Y para cima. `lado` +1 é esquerda, −1 é direita. Fase da
onda: −1 a 0 armando, 0 a 1 lábio caindo, 1 a 2 tubo, 2 a 3 espumeiro. `mar.vento` positivo é terral.

## Controle fácil, aula e mergulho

- `scripts/surf/facil.gd` (classe `Facil`) decide pelo jogador: cima e baixo sobem e descem a parede,
  Espaço pega a onda, fica em pé e faz a manobra que cabe ali (segurar = aéreo), Shift é o tubo. O tempo
  certo vira `s.merito`, que pesa na nota. Fácil, normal e simulação trocam em Ajustes, `Controle`.
- `scripts/jogo/aula.gd` é a primeira aula, em 7 passos; `sessao.gd` cuida de combo, volta ao pico e dicas.
- `scripts/mundo/vida.gd` é a vida marinha e as conchas. `surfista.gd` `_nadar()` nada para onde a câmera
  olha, com fôlego; `largar()` e `montar_de_novo()` soltam e pegam a prancha.

## Água na areia e areia 3D

- `assets/shaders/varrido.glsl` com `scripts/mar/varrido.gd`: água rasa em volumes finitos numa faixa de
  256 x 40 m, célula de 25 cm, 100 passos por segundo. A onda entra como um rolo pela borda de fora (`borda()`)
  e a força dele é o `0.34 * H`. Sai um mapa de fundura, nível e velocidade e outro de espuma, umidade,
  lâmina e risco. O jogo lê um resumo por metro com `mar.varrido.em(x, s)`.
- `agua.gdshader` troca a superfície pela simulada a partir de 10 m antes da linha d'água (`v_zona`).
- `assets/shaders/areia.glsl` com `scripts/mundo/areia.gd`: relevo que se repete a cada 25,6 m e mapa de
  pegadas de 20 m com 2 cm por célula. `pisar()` carimba; a areia escorrega e a água apaga.
- `mundo.gd` `_malha_fina()`: malha de 5 cm em volta da câmera. A malha antiga some onde a fina aparece.
- A forma da praia está em **três lugares iguais**: `mar.gd` `_areia()`, `praia.gdshaderinc` e `varrido.glsl`.
- `scripts/gente/pes.gd` prende no lugar o pé que pisou, acompanha o relevo, deixa a pegada e empurra a água.
- Sem placa de vídeo (testes sem tela) tudo isso se desliga e o mar usa a conta antiga (`frente_varrido`).
- `pow(x, 2.0)` com x negativo dá buraco na malha: use `qd(x)`.

## Vento no cabelo e no calção

Partículas na placa de vídeo, a partir do tecido do Pódio.

1. `tools/humanos/fisica_cabelo.py` gera `assets/humanos/makehuman/cabelo_fisica.{json,bin}`: de onde
   cada ponto do cabelo pende e quais mechas se tocam.
2. `mh_body.gd`: `_sim_cabelo()` e `_calcao()` montam os dados. A constante `FIOS` diz quanto cada
   penteado se segura. Roupa com `"solto": true` em `clothes.json` usa a malha nova.
3. `assets/shaders/vento.glsl` faz a conta; `scripts/gente/vento.gd` manda rodar a cada quadro.
4. `corpo.ar` recebe vento, superfície da água, corrente e quanto está molhado, em `atleta.gd` `_em_volta()`.
5. O material lê a forma pronta (`solto_tex`) em `character_cards*.gdshader` e `character.gdshaderinc`.

**Conferido em imagem:** parado, vento forte, molhado e debaixo d'água. Falta o custo numa placa de verdade.
Para desligar e comparar: `Vento.ligado = false`.

## Surfistas: cabelo, rosto e lycra (22/12/2026)

- `tools/humanos/cabelo_blender.py` penteia os cabelos `surf_curto`, `surf_medio`, `surf_rabo`, `surf_tranca`
  e `surf_longo` no Blender (`pip install bpy scipy`) e escreve em `cartoes.json` e `cartao_surf.png`.
  `--blend=PASTA` guarda as cenas. Depois dele, rode `tools/humanos/fisica_cabelo.py`.
- `tools/humanos/rosto_fino.py` gera a subdivisão da cabeça e da roupa colada (`rosto_fino`, `justa_fina`);
  `mh_body.gd` aplica em `_cabeca_fina()` e `_casca_fina()`. Os 60 ossos e a pose de descanso não mudaram.
- `foto_elenco` aceita `--cartao=penteado` para provar um cabelo em qualquer atleta.
- Montar um corpo ficou mais demorado e a malha mais pesada; falta medir numa placa de verdade.
- **Tripo:** ainda não usado. Depende de liberar o site no ambiente e da conta do dono.

## O que falta, em ordem

1. Animações muito melhores em `anima.gd`: surfe, remada, subida, sentado, nado, transições.
2. Fotografar a queda, o replay, a 1ª pessoa nova e o resultado da bateria e do circuito.
3. Exportar para Windows de novo e conferir. Já exportou sem erro uma vez, mas nunca foi aberto num Windows.
4. Mandar ao dono o vídeo do surfista na onda e do mergulho.
5. Medir a velocidade numa placa de vídeo de verdade: até aqui tudo rodou por software.
6. Comparar com Virtual Surfing e Barton Lynch Pro Surfing e abrir o PR para `main`.

## Problemas conhecidos

- Nas atletas de rabo ou trança loira, o topo do cabelo preso ainda mostra as fitas de frente.
- Os rostos femininos ainda são parecidos entre si; falta variar mais os números de `rosto` nas fichas.
- A areia está um pouco alaranjada.
- Visto de cima, o tubarão mostra pequenos rasgos na borda da imagem.
- Os PNG de cabelo passaram por `tools/humanos/achata_cabelo.py`; não rode de novo sobre eles, só sobre os
  originais do MakeHuman.
- Depois de trocar uma imagem em `assets/`, rode `godot --headless --import` antes de fotografar.
