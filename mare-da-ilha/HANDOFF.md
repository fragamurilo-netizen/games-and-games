# Swellborn: passagem de trabalho

Simulador de surf para PC em **Godot 4.7.2 (Forward+)**, em português do Brasil. É a refatoração do
antigo "Maré da Ilha", por isso a pasta ainda se chama `mare-da-ilha/`.

- **Branch:** `claude/project-thread-0ego41` (ainda sem PR; o PR vai para `main`)
- **Abrir:** `mare-da-ilha/project.godot` no Godot 4.7.2. Na primeira vez o editor importa tudo (os
  `.import` não vão para o git).
- **Atualizado em:** 22/12/2026, durante a física do vento.

## O que o dono pediu

Um simulador de surf hiper-realista, focado em **competição e free surf**, com jeito de mundo aberto na
ilha (andar, loja de pranchas, quiosque). Água, onda, areia e gráfico num "novo patamar". Só está pronto
quando estiver **superior a Virtual Surfing e Barton Lynch Pro Surfing**. Pedidos já feitos por ele:

| Pedido | Estado |
|---|---|
| Lugares reais em escala 1:1 | feito: 10 picos com relevo real |
| Ondas de tipos e tamanhos diferentes, com física | feito |
| Surfistas reais com aparência e estilo | 22 atletas (14 homens, 8 mulheres); faltam 6 mulheres |
| Criar surfista e customizar prancha | feito |
| Tubarão, dano, ragdoll ao cair | feito |
| Câmeras 1ª e 3ª pessoa, câmera lenta, melhores momentos, controle, comemoração, pular na água | feito |
| Mergulhar e fazer tudo que um surfista faz | feito, falta conferir em imagem |
| Chuva realista, dia e noite, céu | feito |
| Personagem se molha e sua | feito; a altura da água na pele foi corrigida hoje, falta conferir em imagem |
| Músicas boas de surf e som forte | 6 músicas originais e efeitos; falta regerar a trilha com o EQ novo |
| Interface profissional, nome comercial, logo e menu com cenas do jogo | feito |
| **Vento no cabelo e no calção** | em andamento (ver abaixo) |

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
#   PARTE: telas, ilha, tubarao, livre, bateria, circuito (cada uma leva cerca de meio minuto)
godot --headless --path . -- --tool=teste_surf --pico=pipeline --seg=120   # a IA surfa e mostra as notas
godot --path . --resolution 900x900 -- --tool=foto_elenco --ids=medina,moore --modo=rosto --ang=0 --out=/tmp/e
godot --path . --resolution 1600x900 -- --tool=foto_mar --pico=pipeline --cam=cartaz --out=/tmp/c
bash tools/exportar.sh /tmp/saida windows                       # ou linux; precisa dos modelos 4.7.2
```

`--tool=NOME` roda `testes/NOME.gd`; o cabeçalho de cada arquivo lista as opções. Os testes sem tela
não passam pelo vento nem pela água da placa de vídeo, então mudança visual precisa de foto.

Última rodada do `teste_fluxo` inteiro (antes do vento): todas as partes sem erro. Depois do vento, só
`livre` foi repetida: 6 conferidos, 0 erros.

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
| `pacote-agua/` | cópia da água para outros projetos (o Pódio usa). Sai de `python3 tools/empacota_agua.py`: rode de novo se mexer nos shaders do mar |

Eixos: X ao longo da praia, **+Z para a areia**, Y para cima. `lado` +1 é esquerda, −1 é direita. Fase da
onda: −1 a 0 armando, 0 a 1 lábio caindo, 1 a 2 tubo, 2 a 3 espumeiro. `mar.vento` positivo é terral.

## Em andamento: vento no cabelo e no calção

Partículas na placa de vídeo, a partir do tecido do Pódio.

1. `tools/humanos/fisica_cabelo.py` gera `assets/humanos/makehuman/cabelo_fisica.{json,bin}`: de onde
   cada ponto do cabelo pende e quais mechas se tocam.
2. `mh_body.gd`: `_sim_cabelo()` e `_calcao()` montam os dados. A constante `FIOS` diz quanto cada
   penteado se segura. Roupa com `"solto": true` em `clothes.json` usa a malha nova.
3. `assets/shaders/vento.glsl` faz a conta; `scripts/gente/vento.gd` manda rodar a cada quadro.
4. `corpo.ar` recebe vento, superfície da água, corrente e quanto está molhado, em `atleta.gd` `_em_volta()`.
5. O material lê a forma pronta (`solto_tex`) em `character_cards*.gdshader` e `character.gdshaderinc`.

**Conferido:** compila, monta e desenha sem erro. Parado, o calção ficou largo e reto e o cabelo comprido
cai nos ombros.
**Falta conferir:** vento forte, surfando, molhado, debaixo d'água, no replay e em câmera lenta, e o custo
numa placa de verdade. Para desligar e comparar: `Vento.ligado = false`.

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

1. Terminar e ajustar o vento (acima).
2. Seis surfistas mulheres em `data/surfistas.json`: Sawyer Lindblad, Lakey Peterson, Isabella Nichols,
   Nadia Erostarbe, Bettylou Sakura Johnson e Tyler Wright (as próximas do ranking de 2026). Copie uma
   ficha feminina existente e troque medidas, rosto, estilo e cores.
3. Retratos: feitos em 22/12/2026 com `foto_elenco --modo=rosto` (512 x 512).
4. Exportar para Windows, abrir e conferir o menu. O Linux já exportou e abriu; o Windows ainda não foi
   gerado nenhuma vez.
5. Conferir em imagem: mergulho, nado, aéreo, 1ª pessoa, ragdoll, melhores momentos, resultado da bateria
   e do circuito, oficina de prancha, ajustes, tela de controles.
6. Regerar a trilha (`tools/som/trilha.py`) com a equalização nova e ouvir.
7. Mandar ao dono as fotos do menu e do criador de surfista e um vídeo com o surfista na onda (prometidos).
8. Medir a velocidade numa placa de vídeo de verdade: até aqui tudo rodou por software.
9. Comparar lado a lado com Virtual Surfing e Barton Lynch Pro Surfing e abrir o PR para `main`.

## Problemas conhecidos

- Nas atletas de rabo ou trança loira, o topo do cabelo preso ainda mostra as fitas de frente.
- Os rostos femininos ainda são parecidos entre si; falta variar mais os números de `rosto` nas fichas.
- A areia está um pouco alaranjada.
- Visto de cima, o tubarão mostra pequenos rasgos na borda da imagem.
- Os PNG de cabelo passaram por `tools/humanos/achata_cabelo.py`; não rode de novo sobre eles, só sobre os
  originais do MakeHuman.
- Depois de trocar uma imagem em `assets/`, rode `godot --headless --import` antes de fotografar.
