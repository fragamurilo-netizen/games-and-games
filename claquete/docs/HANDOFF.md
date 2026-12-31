# Handoff do Filmdom (antes, Claquete)

Versão 1.10.0, 31/12/2026: campanha Sete Latas, tutorial, regras da casa e menus em cinco grupos. A 1.9.0 está na `main` pela PR 359 (contém as PRs 342 e 334); os ajustes para a Play Store vieram pela PR 360. O arquivo Android segue na 1.9.0, código 2: quem gerar o próximo sobe o nome e o código no preset. Regras e receitas em `AGENTS.md`; veja também [design](GDD.md), [cobertura](COBERTURA.md) e [medições](DESEMPENHO.md).

## Novidades da 1.10: campanha, tutorial, regras da casa e menus

| O que entrou | Onde fica |
|---|---|
| Campanha Sete Latas: sete carreiras curtas, em sete épocas e cidades, cada uma ensinando um pedaço do jogo, com objetivos, três estrelas, herança e cartaz na parede | `scripts/sim/campanha.gd`, `data/campanha.json`, `tools/campanha_texto.py` |
| Sessões de cinejornal (cutscenes) na abertura, na entrada e no fecho de cada lata e na reabertura do Cine Aurora | `scripts/ui/cinejornal.gd`, `tools/telao/campanha.js`, `assets/vida/q_*.cena` |
| Cabine do projecionista: a sala da campanha, com as sete latas, a ficha de cada uma e o seu Nicanor | `scripts/ui/sala_campanha.gd` |
| Missão: o balão da Lia mostra o passo de agora, leva até o lugar, e um anel amarelo aponta o carretel, a aba ou o botão | `scripts/ui/missao.gd`, `scripts/ui/passo.gd` |
| Guia do primeiro filme nas carreiras livres: os mesmos oito passos da lata 1, sem prazo e sem prêmio | `Campanha.GUIA`, `Campanha.ligar_guia` |
| Como jogar: manual ilustrado em seis capítulos, mais os lugares e as teclas (ou os toques) | `scripts/ui/manual.gd` |
| As regras: etapa nova na criação da carreira, com quatro sessões prontas, oito ajustes, a Lia, as rivais, o guia e as heranças | `scripts/sim/regras.gd`, `scripts/ui/mesa_regras.gd` |
| Nova carreira com três portas: criar do zero, sortear ou um de seis começos prontos | `menu.gd` (`COMECOS`, `_nova`) |
| Lugares em cinco grupos: Estúdio, Gente, Criar, Lançar e Mundo; no celular, cinco abas e Tudo | `principal.gd` (`GRUPOS`), `carreteis.gd`, `hud_cel.gd` |

- **Campanha.** O texto das latas mora em `tools/campanha_texto.py`; `python3 tools/campanha_texto.py` grava `data/campanha.json`. Cada lata diz cidade, ano, casa, regras, preparo (filme já adiantado, olheiro, semanas), prazo, herança, quadros de abertura e de fecho e objetivos. Um objetivo tem `tipo` (o predicado em `Campanha._vale`), `txt`, `dica`, `lugar`, `aba`, `alvo`, `bonus` e `botao` (começo do texto dos botões que o anel deve apontar; `@tempo` aponta o Avançar). A partida de uma lata guarda o andamento em `m.estudio.campanha` e mora na vaga `campanha`, com cópias de tempo `c_*`; estrelas e heranças ficam em `user://campanha.cfg`. Só uma lata fica guardada por vez.
- **Medir e testar.** `--tool=campanha [--lata=id] [--n=3]` joga cada lata com o robô e mostra em que semana cada objetivo cai. `--tool=teste --so=campanha` confere a estrutura, se cada lata se vence com folga e as regras da casa. Cliques: `--tool=cliques --so=campanha`. Fotos: `--tool=cena --o=campanha --ver=sala|sessao|lata|missao|pronta|premio|emperrou|manual|nova|guia`.
- **Pinturas da campanha.** `q_*` em `tools/telao/campanha.js`, no dobro do tamanho (`dobro = 2`) porque enchem a tela. Sem Chromium na máquina, `NODE_PATH=/opt/node-tools/node_modules node tools/telao/gera_vida_node.js q_` pinta com `@napi-rs/canvas`; com Chromium, `node tools/telao/gera.js` segue valendo.
- **Regras da casa.** Ficam em `m.estudio.regras`. O padrão (`Regras.PADRAO`) não muda nada da simulação. Quem lê: `Mundo.custo_fixo`, prazo do banco (`Regras.banco`), `Producao` (imprevistos), `Bilheteria` (fatia das salas), `Critica`. Heranças: caderno, seguro, cartazista, faro, convite, antena e aurora, uma por lata.
- **Edição da loja.** A campanha não trava na semana 104: `Loja.travou` deixa passar a lata em andamento. A decisão de cobrar ou não pela campanha é de quem cuida da loja.
- **Falta.** Jogar a campanha inteira com as mãos, no PC e num celular de verdade; o equilíbrio das latas foi medido só com o robô. As pinturas `q_*` não têm versão com palavras em inglês e espanhol porque não levam palavras.

## Novidades da 1.9: Android, três idiomas e edição da loja

| O que entrou | Onde fica |
|---|---|
| Interface em pé para o celular, com toque em todos os lugares; o PC continua com a interface dele | `scripts/cel/`, `Ui.cel` |
| Português, inglês e espanhol: textos, títulos inventados, manchetes, biografias, logo e palavras dentro das pinturas | `scripts/fala.gd`, `data/idiomas/`, `tools/idiomas/`, `tools/telao/linguas.js` |
| Loja da edição Android: dois anos grátis por carreira, compra única `carreira_completa` e quatro extras | `scripts/sim/loja.gd`, `scripts/ui/balcao.gd`, `addons/GodotGooglePlayBilling/` |
| Nomes parecidos no lugar dos reais, só na edição da loja | `tools/loja/` |

- **Celular.** `Ui.cel` liga a interface de toque: Android, ou `-- --celular --entalhe=34,16` no PC. Folhas de baixo para cima em `FolhaCel`; medidas e áreas seguras em `Cel`. Fotos: `tools/fotos_cel.sh` (`LG=en`, `CLARO=1`, `TELA=360x640`). Dedo de verdade, com alvos e rolagem: `tools/toque.sh`.
- **Idiomas.** O texto do código continua em português e é a chave. `Fala` traduz no caminho do Godot; texto desenhado à mão passa por `Fala.t`. Frase com `%s` vira molde. Texto novo: acrescente `português`, inglês e espanhol nos catálogos e rode `--tool=teste --so=idiomas`. `--idioma=en --faltas` anota o que ficou sem tradução. Pintura com palavra: `LINGUA=en node tools/telao/gera.js nome`.
- **Loja.** Só existe com a etiqueta `loja` do preset Android. `loja_teste` faz os botões funcionarem sem cobrar. Para ver no PC: `-- --celular --loja`. Produtos para criar na Play: `carreira_completa` (não consumível) e `aporte_1`, `aporte_2`, `aporte_3`, `carta_prestigio` (consumíveis). O limite vale também para O Último Rolo, que é uma carreira comum a partir de 2012. Teste: `--so=loja`.
- **Edição da loja.** `bash tools/loja/edicao_loja.sh PASTA [teste]` copia o projeto e troca os nomes das pessoas. O projeto em si não muda. Títulos de filmes, estúdios, prêmios e festivais reais continuam. Exporte a cópia pelo preset `Android`. Pacote `com.gameoverdrive.filmdom`, versão 1.9.0, código 2; o próximo arquivo precisa de código maior.
- **Chave.** O Filmdom tem chave própria, guardada fora do GitHub, na pasta privada do projeto. Não use a do Cage Pulse.
- **App Bundle.** `bash tools/loja/edicao_loja_aab.sh PASTA`, numa cópia feita por `edicao_loja.sh`, instala o modelo Android do Godot, liga o plugin de compras e exporta o `.aab` assinado. O cabeçalho do script diz quais variáveis ele lê. Nunca suba um arquivo assinado com outra chave.
- **O que só a edição da loja limita.** O estilo dos bastidores para em "Com polêmicas" (sem temas adultos) e a mesa de efeitos esconde sangue e nudez, para bater com a classificação declarada no Google. O PC continua com tudo. Palavrões em títulos reais saem mascarados por `aplica_nomes.py`.
- **Estúdio da avaliação.** Quem analisa o jogo no Google não pode comprar: um estúdio com um nome secreto não trava na semana 104. O código guarda só o resumo (`Loja.AVALIACAO`); o nome fica na pasta privada da chave.
- **Privacidade.** O menu do celular abre a política publicada em `docs/filmdom/privacidade` do site.
- **Falta.** Testar num celular de verdade e fazer uma compra real no teste interno.

## Novidades da 1.8

| O que entrou | Onde fica |
|---|---|
| Luz do isométrico calculada ponto a ponto: sol por horário, sombra de um prédio no outro, cantos escuros, postes, vidro, tijolo, telha e grama | `arte/solar.gd`, `arte/iso.gd`, `cenas/cena_iso.gd` |
| Barba e bigode em tufos 3D, com crespos de verdade; fios mais finos, risca e trança que passa por trás | `arte/barbas.gd`, `arte/madeixas.gd`, `arte/pelos.gd` |
| Corpo com sombra projetada do queixo, da lapela, do braço e da saia; pele na mesma exposição do rosto | `arte/molde.gd`, `arte/corpo.gd` |
| Ator das cenas em malha contínua: o corpo é desenhado e iluminado inteiro uma vez, e a malha dobra sem emenda | `arte/interpretacao.gd`, `Corpo.partes` |
| Cenário fotografado: sombra entre as camadas, reflexo no piso, luz de lâmpada e fundo fora de foco | `arte/cinema.gd` |
| Película com brilho, halo, grão e aberração da lente; câmera na mão | `ui/toca_trailer.gd` |
| Trailer em inglês regravado com o mesmo roteiro e a mesma trilha | `ferramentas/promo_en.gd` |

- **Atuação.** `Interpretacao.pose(tipo, …)` devolve os ângulos de cada osso; `pose_viva()` escolhe a pose de partida. Tipo novo de ação entra em `pose`. Objeto na mão passa por `Interprete.segura`, em `quadro.gd`. Desenhar um ator custa cerca de 0,8 ms.
- **Expressão nova da mesma pessoa** sai de `Corpo.rosto_novo`, que reaproveita o cabelo pronto. Não monte outro corpo para trocar a boca.
- **Abertura do trailer.** `toca_trailer.gd` carrega som, texto e quadros nessa ordem e começa quando há folga (`_com_folga`). Quem grava ou fotografa liga `tudo = true` para esperar todos os quadros. Sem placa de vídeo, na nuvem, começa em cerca de 11 s e termina de carregar em 55 s.
- **Shader.** O Godot recusa `TEXTURE` como argumento de função. Em `solar.gd` a leitura das faces é a macro `ACHA`.
- **Folhas para conferir:** `arte barbas`, `arte fantoche` e, com janela, `--tool=cena --o=atores --tipos=dialogo,luta --plano=geral --tempos=4`.

## Novidades da 1.7

| O que entrou | Onde fica |
|---|---|
| Corpos com a mesma luz do rosto: mapa de altura do corpo e da roupa, com pregas, músculos, couro, cetim e lã | `arte/molde.gd` |
| Braços, mãos com dedos e unhas, pernas, calças, saias e calçados refeitos; peso numa perna só, mão no bolso, na cintura e no queixo | `arte/membros.gd`, `arte/corpo.gd` |
| Ator articulado das cenas exibidas, com gomos que emendam sem costura | `arte/interpretacao.gd` |
| Boneco isométrico com membros afinados, mãos, sapatos, lapelas e gomos de saia | `arte/boneco.gd` |
| Miniaturas do mesmo rosto saem de um desenho só; retrato que ninguém mais espera sai da fila | `arte/fabrica.gd` |
| Trailer em inglês, com humor e sem letra miúda | `ferramentas/promo_en.gd`, `tools/marca/trilha_en.py` |

- **Molde.** Enquanto a figura é desenhada em cor lisa, `Svg` repete cada forma no `Molde`, que guarda volume, material e dobra. No fim, `Corpo._ilumina` põe a luz por cima. Para uma peça nova: `molde.material`, `molde.parte(contorno, …)`, `s.forma(…)`, e depois `prega`, `bolha` e `sulco`. O que é estampa vai entre `mudo += 1` e `mudo -= 1`.
- **Folhas para conferir corpo:** `arte provador`, `arte fantoche` (articulado), `arte boneco_zoom` (isométrico), `arte tempo` (custo).
- **Quem segura a textura.** Ler `_tex[chave].get_reference_count()` já soma um. Use `Fabrica._em_uso`. A conta errada fazia a limpeza da memória nunca soltar nada e podia travar a fila de retratos.

## Novidades da 1.6

| O que entrou | Onde fica |
|---|---|
| Motor de rostos refeito: relevo com sombra projetada, cabelo em mechas, barba, óculos, golas, capuz e tecido | `arte/{relevo,feicoes,rosto,madeixas,cabelo,moda,corpo}.gd` |
| Sessão de fotos: giro, luz, fundo e semblante de cada pessoa; osso e detalhes próprios para quem não tem descrição | `arte/identidade.gd`, `arte/aparencia.gd`, `Fabrica.pinta_busto` |
| 4.848 artistas descritos um a um, com códigos novos de queixo, nariz, pálpebra, sobrancelha, covinha e boca | `data/fonte/rostos.txt`, `tools/pipeline/rostos.py` |
| Gaveta de retratos: o desenho pronto fica em `user://retratos/<versão>` e abre na hora. Desligada no editor e sem janela | `arte/fabrica.gd` |
| Agenda do ano: avançar até uma semana, voltar por uma lata, desfazer a volta, contador na tela | `sim/agenda_casa.gd`, `ui/folhinha.gd`, `ui/contagem.gd` |
| Escritório: mesa da presidência, contas no papel com a ponte de 26 semanas, prédio em corte, álbum dos anos e parede de conquistas | `ui/mesa_presidencia.gd`, `ui/tela_escritorio.gd`, `tools/telao/mesa.js` |
| Passaporte aberto, palco da sabatina, porta do clube e vitrine das produtoras | `ui/tela_viagens.gd`, `ui/tela_acervo.gd`, `ui/tela_bastidores.gd`, `ui/tela_bilheteria.gd` |

- **Partes novas do teste de cliques:** `agenda` e `mesa`. A lista está em `PARTES` e em `tools/ci.sh`.
- **Pose na foto.** `Identidade.posar` vale para `retrato` e `cartao`. Quem precisa do rosto de frente passa `"solto": true`.

## Novidades da 1.5

| O que entrou | Onde fica |
|---|---|
| Cinco rolos de filme no menu do lado, Central (M), claquete na barra e pausa de intervalo | `ui/{carreteis,central,intervalo,quadro_lugar}.gd`, `sim/pulso.gd` |
| Decisões em cena ilustrada, com um ingresso por resposta | `ui/{decisao,bilhete}.gd`, `tools/telao/{vida,casos,cartoes}.js` |
| Carreira em álbum; personalidade, história de família e momentos pessoais | `ui/album_carreira.gd`, `sim/vivencia.gd` |
| Criação: camarim, sala de viagens, mesa do contrato e o jornal do dia | `ui/{penteadeira,mapa,mesa_viagem,mesa_contrato,primeira_pagina}.gd` |
| Ateliê do logotipo com materiais, luz, letreiro e abertura animada | `arte/{logotipo,marca,lustro}.gd`, `ui/{emblema,abertura,oficina_marca}.gd` |
| Música original em dez bandas de época e sons de interface | `arte/{trilha,sons}.gd`, `ui/cabine.gd` |
| A página encolhe só o que falta quando a janela é estreita ou a letra é grande | `principal.gd`, `_ajusta_pagina` |

## Novidades da 1.4

| O que entrou | Onde fica |
|---|---|
| Nome em inglês, logo, ícone, abertura e versão no executável | `assets/marca`, `tools/marca/logo.js`, `project.godot`, `export_presets.cfg` |
| Partidas do Claquete copiadas na primeira abertura; a pasta antiga fica intacta | `sim/heranca.gd` |
| Trailer do jogo: 12 cenas gravadas do próprio jogo e trilha composta aqui | `ferramentas/promo.gd`, `tools/marca/trilha.py`, `tools/promo.sh` |
| Ateliê do logotipo do estúdio | `arte/logotipo.gd`, `ui/atelie_marca.gd`, `ui/vinheta.gd`; botão em **Meu selo** e na criação |
| Personagem principal com modelos, marcas, maquiagem, cores livres, foto e jeito; troca de visual na carreira | `ui/editor_fundador.gd`, `ui/visual.gd`, `arte/marcas.gd` |
| Botões que fazem a tarefa sozinhos | `sim/atalhos.gd`, `ui/escalacao.gd` |
| Estrelato: gente inventada que vira estrela | `sim/estrelato.gd`, `ui/tela_estrelato.gd` |
| Voltar no tempo, avançar até uma data, pausas e tamanho da interface | `ui/opcoes.gd` |
| Todo mundo com retrato colorido, sem fotografias | `data/fonte/rostos.txt` (4.163 famosos descritos um a um; os outros, aproximados pelos registros) |

- **Marca.** `estudio.marca.logo` vazio quer dizer partida antiga: `Vinheta` desenha a marca do jeito antigo. Filme lançado guarda a sua em `filme.marca`; antes da estreia vale a da casa (`Trailer.marca_de`).
- **Trailer do jogo.** Nenhum ator, estúdio ou prêmio real aparece. `Promo._partida` troca o elenco da partida por gente inventada antes de gravar.
- **Nome.** A busca na internet não achou outro jogo chamado Filmdom. Isso não é pesquisa de registro de marca.

## Novidades da 1.3

| O que entrou | Onde fica |
|---|---|
| Menu do lado, barra única no alto, busca geral (Ctrl+K), modo claro e escuro | `ui/hud.gd`, `ui/procura.gd`, cores em `ui/ui.gd` (`Ui.sobre_painel` acerta letra colorida nos dois modos) |
| Lia, a assistente: próximo passo, faz por você, cuida de áreas, entende pedido escrito | `sim/assistente.gd`, `ui/painel_lia.gd` |
| Sortear estúdio, fundador, nomes de personagem e roteiro inteiro, com travas por peça | `sim/sorteio.gd`, aba **Sortear uma ideia** em Roteiros |
| Notas no estilo Rotten Tomatoes. Filme real mostra só números; a frase de consenso é só para filme da partida | `sim/tomate.gd`, `ui/tomatometro.gd` |
| Capas: 71 ideias visuais, 13 escolas, 16 paletas, campanha completa por filme | `arte/`, `sim/cartaz.gd`, `sim/versoes.gd`, `data/capas.json` |
| Trailers com 6 jeitos de montar; filme na sala com até cinco planos por cena, emendas de época e letreiros | `sim/trailer.gd`, `sim/negativo.gd`, `arte/quadro.gd` |
| Franquias: sequência, capítulo final, prelúdio, spin-off, volta depois de anos, encontro, recomeço, refilmagem | `sim/franquias.gd`, `ui/sagas.gd` |
| Envelhecimento dos 5 aos 90 anos; mirins e adolescentes inventados | `arte/`, `sim/mirins.gd` |
| Exibição, janelas e streaming; na era dos estúdios a fatia da casa é maior e o Brasil tem cota de tela | `sim/exibicao.gd`, `sim/plataformas.gd`, `sim/bilheteria.gd` |
| Elencos com família, ofício e apoio | `sim/conjunto.gd` |
| Selo no estilo da A24: manifesto, fãs, compra em festival, diretores da casa, loja | `sim/selo.gd`, `ui/tela_selo.gd` |
| Seis casas rivais com chefe, temperamento, cofre e filmes; lances sobre data, roteiro, elenco, sociedade e aposta | `sim/concorrentes.gd`, `ui/tela_rivais.gd` |

- **Casas rivais.** São sempre inventadas, com chefe inventado, e só falam de filmes da partida. O sorteio delas corre à parte (`Concorrentes._a_parte`), por isso não muda a partida de quem joga com a mesma semente. `op.rivais = false` em `Mundo.novo` desliga.
- **Mirins e adolescentes.** Sempre inventados. Romance, escândalo, assédio, favores e temas +18 só existem a partir dos 18 anos, sem conteúdo retroativo. A trava está em `Mirins` e o grupo de testes `mirins` a confere em cada sistema. Sistema novo que mexa com pessoas precisa passar por ela.
- **Fotos das telas novas:** `rival`, `rival:placar`, `rival:roteiro`, `rival:parceria`, `saga`, `lia`, `lia:piloto`, `busca`. `CLARO=1` fotografa no modo claro.

### O que falta depois da 1.3

1. Abrir o executável num Windows de verdade e ouvir trailers e filmes: aqui só dá para medir o som.
2. Equilíbrio com gente jogando. O robô devolve entre 0,9 e 1,4 vez o que gasta, de 1925 a 2027; estúdio médio brasileiro em 1950 segue difícil.
3. Prêmios nos anos em que a base tem os filmes reais: o vencedor sai pela nota e às vezes surpreende.
4. Mais rostos descritos em `data/fonte/rostos.txt` (hoje 4.163). Não há fotografias no jogo, por pedido da pessoa em 29/12.

## Novidades da 1.2

- Abra **Elenco → Ficha → Provador** em 2027. Troque o traje, o calçado, as cores e a pose. **Vestir e guardar** grava apenas o conjunto pessoal. O figurino de cada filme tem vida própria. As 32 opções de roupa aparecem aos poucos desde 1992.
- O editor do fundador permite ajustar ombros, busto e tórax, cintura, quadris e pernas separadamente. Em **Filmes → Preparação**, compare o estado atual de um intérprete fictício adulto com o esperado no papel antes do sinal verde. O campo **Depois das filmagens** permite manter o porte ou voltar ao habitual em 40 semanas ou dois anos. A evolução semanal está em `sim/constituicao.gd`. A ficha do personagem é guardada no papel para preservar a aparência da obra.
- Em **Montagem → Efeitos**, escolha o plano e ajuste a ação, o clima, a posição, a intensidade e o instante de entrada. Em **Trailer**, as escolhas ficam nos próprios cortes. Para testar cenas adultas use uma partida com temas adultos e uma obra de classificação 18. **Suavizar** permite ocultá-las durante a sessão. As cenas de criatura, de banho no lago e do Guardião do Arco são desenhos originais independentes do elenco.
- O grupo de testes `oficina` cobre persistência, progressão semanal, figurinos, climas, classificação e cópia. Para reproduzir o curta de teste em Godot, use `godot --path . -- --tool=cena --o=trailer --oficina=filme --copia=1`. Troque `--copia=1` por `--editado=1` para o trailer de demonstração. Ambos contêm material para maiores de 18 anos.
- Para a migração, mantenha uma cópia dos jogos salvos na versão anterior. O teste econômico de três anos ainda registra uma partida sem lançamentos com o robô da produtora independente brasileira de 2027. A simulação usa uma única semente por cenário.

## Novidades da 1.1

- F3 abre o Camarim da partida. Em uma ficha fictícia, compare iluminação, ângulos e idades na **Prova de câmera**. Veja também as abas de conversa, carreira, filmografia e prêmios. Teste uma promessa, salve, recarregue e inicie um piloto ou filme com o papel combinado.
- A identidade visual vem de `arte/identidade.gd` e do motor de desenho. `arte/interpretacao.gd` articula o corpo durante a cena e `arte/sala_cinema.gd` desenha a sala. Não há fotos sintéticas. As fotos documentais já existentes mantêm os créditos originais.
- `sim/trajetoria.gd` cuida do histórico, da reputação, dos compromissos e do memorial. O teste de migração abriu uma partida da 1.0. Guarde uma cópia antes de gravar com a nova versão. A migração inversa não foi testada.
- Para reproduzir a validação, execute `bash tools/dev.sh testar` e `bash tools/dev.sh windows` com Godot 4.7.2. Os grupos `trajetoria` e `direcao` exercitam carreira e montagem. A partida automática do independente brasileiro de 2027 ficou sem lançamentos no ensaio de três anos com uma semente. Revisar a escolha de roteiro e os custos de entrada antes de tirar conclusões de equilíbrio. A execução nativa do pacote no Windows continua pendente.

## Por onde começar

1. Em **Criar minha carreira**, escreva a biografia, escolha a origem profissional e distribua 18 pontos. A opção Intérprete não é necessária para atuar. Compare três sedes. Escolha a origem do capital, verifique votos, custos, semanas em caixa e confirme. A sala alugada começa com uma vaga fixa.
2. Para uma estreia mais rápida, use **Jogar O Último Rolo** e **Abrir o estúdio**. A sugestão editável é Echo Park Films em Los Angeles, 2012, semente 713. Os três finalistas estão na Diretoria. É possível mudar a história ou arquivar o projeto.
3. **Diretoria** reúne Agenda, Contratar, Equipe, Caderno, Reunião, Direitos e Anuário. O relógio começa parado. Compare a resposta ao corte de verba, o calendário dos planos e o caixa mínimo. Confirmar a proposta é uma operação separada.
4. No filme em desenvolvimento, use **Produzir e atuar**. Atribua um papel e defina 0%, 50% ou 100% do cachê. A reserva de agenda é única. Para dirigir e atuar ao mesmo tempo, delegue a produção. Em **Séries** pode assumir um papel e produzir com crédito por temporada, sem um segundo pagamento.
5. No set, grave e compare tomadas. Na montagem, escolha onde mostrar a pista e revise a cópia. Em Ateliê, Prancheta, Ideias, aplique uma referência disponível. Em Séries, experimente **Cartaz da série**. Ao estrear, confira o repasse líquido além da bilheteria. As pré-vendas, os festivais exclusivos e os contratos em vigor podem impedir uma venda.
6. No menu de pausa, guarde três partidas além da automática. A troca de carreira preserva a automática como **Carreira anterior**. Para manter uma carreira por mais de uma troca, guarde uma cópia manual. A migração de uma partida sem perfil não recobra capital.

7. Pressione **F1** para abrir o guia contextual ou **F2** para a Cinemateca. A coleção aceita uma lembrança por título, favoritos, busca e ordenação. A lista só mostra obras lançadas. Os filmes de uma empresa anterior continuam disponíveis para consulta.
8. Em **Minha carreira**, **Convites**, selecione o tipo de trabalho, revise o prazo, o início, o bônus e o cachê. Os controles em **Opções** incluem pausa uma semana antes do vencimento e preferências de tela e áudio. Use F11 para alternar tela cheia.
9. Em **Legado**, venda a participação, resolva os compromissos pendentes e abra outra produtora. A empresa anterior ganha um livro próprio em **Bilheteria**, **Produtoras**. A ficha separa os resultados antes e depois da saída.
10. Para testar uma reprise, escolha negociar os direitos por território quando o filme sair de cartaz. Na Cinemateca, selecione o país, o tamanho do circuito e o programa. Confira o resultado após duas a quatro semanas.

## Como continuar no código

- A estrutura de gravação permanece na versão 2. `sim/convites.gd` inicializa a agência na fundação ou migração. `sim/rivais.gd` transfere o catálogo para uma casa única na troca de estúdio. O pressuposto do código legado é que só se pode sair sem compromissos de distribuição.
- `sim/mostra.gd` usa uma fila em `diretoria.sessoes` e um registro por evento em `filme.mostras`. O valor bruto é dividido com sócios uma vez. `ui/tela_cinemateca.gd` lê os resultados. `ui/guia.gd` só recomenda ações. `preferencias.cfg` vive no diretório de dados, fora das vagas.
- O CI exercita as preferências e a busca vazia em `teste_vagas.gd`, a reserva e reabertura da mostra em `teste_diretoria.gd`, os compromissos contíguos em `teste_fundador.gd`, a empresa transferida em `teste_mercado.gd` e o ajuste de legibilidade em `teste_direcao.gd`.

- `sim/fundador.gd`, `sedes.gd` e `palcos.gd` separam biografia e patrimônio do estúdio, filiais, participação, agenda e espaços de rodagem. `diretoria.gd`, `pauta.gd` e `licencas.gd` cuidam de contratação, caderno, planejamento, território e restauração. Os caminhos são relativos a `scripts/`.
- `sim/negativo.gd` guarda as tomadas e uma edição independente. O filme de demonstração usa a semente 334 do teste de direção. A situação inicial jogável usa a 713 e não predetermina a vitória ou o resultado financeiro.
- `sim/circuito.gd` reúne a demanda dos filmes antes de dividir as sessões de cada praça. `rivais.gd` mantém a renda acumulada. Em `sim/series.gd`, as parcelas derradeiras absorvem diferenças de arredondamento. `sim/investigacao.gd` é a origem das consultas do anuário.
- Altere as receitas de cartaz em `data/fonte/cartazes.json` e rode `bash tools/dev.sh dados`. A saída mantém mapas separados de filme e série. `sim/arte_acervo.gd` aplica a referência sem consumir o sorteio da partida. `arte/gravuras_acervo.gd` acrescenta desenhos específicos. Use `bash tools/dev.sh arte cartazes --ate=512 --colunas=16 --w=106` ou `--ids=Q220741,Q1079`.
- A base pessoal tem 261 códigos de origem. A sede requer dados de mercado. Há 67 mercados, 45 cidades cadastradas e opções regionais. Só há conversão para reais e won nos anos cobertos em `sedes.gd`. A moeda das contas é o dólar da época.

## Limitações e próximos testes

- A galeria tem 512 estudos específicos e releituras por afinidade para as outras obras. É preciso continuar a curadoria por título, especialmente TV antiga e mercados pequenos. Os nomes brasileiros restantes exigem confirmação editorial. Há 4.163 perfis descritos um a um; os demais usam traços aproximados.
- O convite externo usa um ciclo resumido de contratação, filmagem, pagamento e crítica. A bilheteria de um convite não entra no circuito de salas. A antiga empresa do jogador disputa as salas com suas próprias produções. A delegação cobre operações específicas. Não há simulação de toda conversa, carreira de cada assistente nem todas as decisões de um conselho.
- A IA ainda acumula caixa excessivo em algumas carreiras brasileiras longas. Distribuição, prêmios nacionais e o risco dos pequenos estúdios precisam de mais sessões humanas. A reportagem e a interpretação da crítica usam regras e trechos escritos. As cenas são ilustrações montadas sobre o negativo do jogo.
- A reprodução completa de um trailer na primeira abertura ainda pode esperar vários segundos. Os picos de som foram medidos. Falta avaliação auditiva e partida manual no Windows. O teste automatizado do Windows executa o binário sem janela.

## O que a pessoa pediu

1. Jogo de PC novo, feito **na nuvem** (não no computador dela), dentro do `games-and-games`: simulador do mundo do
   cinema, com criação de filmes e contratação de atores. Todos os atores famosos do mundo com foto, história,
   biografia e atributos. Extremamente completo e profundo, com GDD e uma pipeline fácil, rápida e escalável.
2. "Mil vezes mais denso, profundo, com telas de jogo mesmo" (nada de painel ou planilha), fotos recortadas dos atores
   e muito mais atores, de todo o mundo. Usar o máximo da nuvem.
3. Sistema profundo e realista de capas, sistema robusto de notas, redes sociais, notícias, cenas do filme, prêmios,
   toda a história do cinema, séries, atores de séries, filmes, Brasil, Coreia, todos os países.
4. Atores com altura certa, peso e envelhecimento. Bonecos 2D o mais parecidos possível com os atores de verdade, na
   lista de elenco e na ficha, com régua de altura. O resultado foi aprovado ("Po ficou BOM!!").
5. Gosta de estatísticas: quer uma central de verdade.
6. O jogo é pessoal, não será vendido. Nomes reais de prêmios, filmes e séries podem ser usados.
7. **Decisão que vale sobre as anteriores:** nada de 3D. "Gere apenas um robusto motor de rostos e corpos procedurais";
   o resto é um 2D isométrico robusto para o estúdio, as premiações etc., e um ateliê robusto de capas.
8. Gerador de nomes, gerador de capas e olheiros de novos talentos.
9. Capas ainda melhores, "10x mais possibilidades", e trailers com muito capricho.
10. Polêmicas, casais, favores em troca de papéis e temas +18, **só com personagens inventados**, com opção de desligar no
    início da partida. Sexo só sugerido. Pedir sexo em troca de papel aparece como assédio, com denúncia e consequência.
11. Motor 2D muito melhor, todos os artistas desenhados por ele e capas **realistas**, inspiradas nos grandes cartazes.
12. Em 29/12: telas mais fáceis, claro e escuro; assistente; sortear estúdio, nomes e roteiro; elencos completos; "poder fazer tipo uma A24"; retrato e corpo melhores; muito mais capas; trailers e filmes caprichados; notas estilo Rotten Tomatoes; sequências, spin-offs e trilogias; envelhecimento mais realista; atores mirins e adolescentes; bilheteria e streaming realistas; começar nos EUA; rivais e um mundo de cinema vivo.
13. Na tarde de 29/12: nome em inglês e logo mais comerciais, trailer do jogo, mais personalização do personagem e do logotipo do estúdio, mais botões que fazem a tarefa, conserto do sorteio com cadeado, qualidade de vida, gente fictícia que fica famosa, nenhuma foto e 100% do mundo com retrato.
14. Em 30/12, depois da 1.6: "Rosto está ótimo, mas os corpos 2d precisam acompanhar o nivel de qualidade + procure skill de
    edição e monte um trailer em ingles, bem superior e até meio engraçado e tal. sem microcopy".
15. Depois da 1.7: trailers e filmes "imensamente MELHORADOS, caprichados, realistas", isométrico mais detalhado, rosto e corpo
    mais detalhados, "com sombra boa", animações caprichadas, cabelos e barbas melhores. "GOSTO do atual, mas podemos melhorar."
    O trailer em inglês ficou ótimo e foi refeito "do mesmo jeito".

## Limites que continuam valendo

- Nenhuma fotografia no jogo (decisão da pessoa em 29/12): todo mundo é desenhado pelo motor 2D.
- Boneco de ator real é ilustrado, feito pelo motor de rostos. Nunca um rosto realista fabricado a partir da foto.
- As medidas de rosto já tiradas (`data/fonte/medidos.json`) são só traços de desenho.
- Nas capas e nas cenas os personagens são genéricos ou silhuetas. Só ator inventado pelo jogo empresta o próprio rosto.
- Nada inventado que manche gente real: crime, doença, vício, romance, morte, fala, má conduta. Gente real só maior de 18 anos.
- Mirim e adolescente é sempre inventado e fica fora de romance, escândalo, assédio, favores e temas adultos até os 18.
- Rede social do jogo: só contas fictícias falam. Crítica negativa fala do filme, não da pessoa.
- Quem não tem descrição própria ganha um retrato colorido com traços aproximados pelos registros. O arquivo guarda só traços de desenho, nunca etnia. Altura e peso estimados aparecem como aproximados.

## Estado

| Parte | Situação |
|---|---|
| Base mundial (`data/mundo`): 43.183 pessoas, 47.134 filmes, 11.977 séries | Pronta |
| Títulos no Brasil | 25.458 aberturas de artigo consultadas, 15.983 títulos com indicação brasileira no campo de lançamento e 1.328 com rótulo pt-BR. Ver COBERTURA.md |
| Simulação (`scripts/sim`) | Pronta |
| Motor 2D de rostos, corpos, figurino, bonecos, prédios, luz e cenários (`scripts/arte`) | Pronto |
| Rosto esculpido ponto a ponto (`relevo.gd`, `feicoes.gd`, cabelo fio a fio em `cabelo.gd`, dobras em `tecido.gd`) | Pronto. `fino: false` no `op` desliga em figura pequena, que é o que mantém a simulação rápida |
| Capas realistas: 18 arranjos `real_*` (`capa_real.gd`), 20 paisagens `filme_*` (`paisagem.gd`), 15 escolas com `"real": true` em `data/capas.json` | Pronto; o gerador abre nelas ("Realistas de cinema") |
| Capas: composições, escolas, símbolos, letras, paletas e técnicas de impressão; ateliê e gerador | Pronto |
| Trailers: montagem, trilha sintetizada, frases e sala de exibição (`trailer.gd`, `toca_trailer.gd`, `som.gd`) | Pronto |
| Olheiros e casa de talentos | Teste aberto e de química em dupla acessíveis no elenco |
| Clube Refletor (bastidores): casais, favores, crises, denúncias, censura, tom adulto | Pronto |
| Séries: criação, piloto, venda, episódios, audiência, viradas | Pronto |
| Viagens e festivais: 75 cartões-postais (`postal.gd`), comitiva, visitas, passaporte | Pronto |
| Jornal da época, público e linha do tempo (`jornal.gd`, `tela_jornal.gd`) | Pronto |
| Estatísticas (`dados.gd`, `tela_dados.gd`): rankings, casa, duelo, século, conexões | Pronto |
| Acervo (`acervo.gd`, `tela_acervo.gd`, `data/movimentos.json`): prateleiras, 48 movimentos, sabatina, coleção, ficha de obra | Pronto |
| Noite de estreia e noite de prêmio em isométrico (`scripts/cenas/noite*.gd`) | Pronto |
| Menu com ano, país e nível de polêmica | Pronto |
| Set de filmagem em isométrico com os bonecos do elenco | Set isométrico, marcação e tomadas comparáveis |

Pendências pequenas: `roteiros.json` tem chaves sem uso (`culturas`, `lingua_cultura`, `complementos`, `generos.*.titulos`);
a nota do título já afeta a campanha. O prêmio local (Grande Otelo) ainda demanda ajuste e algumas combinações
de capa saem com título pouco legível. Séries, bastidores e festivais só foram equilibrados com o robô, não com gente jogando.

## As noites

- `Noite` é a base: palco `CenaIso`, coluna da direita e uma lista de passos `[segundos, função]` que anda sozinha ou no clique.
  A simulação já decidiu tudo antes; a cena só revela. `fim()` precisa mostrar o resultado completo para quem pula.
- `principal.gd/_camada` abre `NoiteEstreia` para a pendência `estreia` e `NoiteGala` para `festa` (que guarda `cerimonia` e `ano`).
- O discurso é `Premios.discurso`, um por noite: equipe, público, cinema ou próximo filme.
- Foto: `noite:estreia:3` (quarto momento), `noite:gala:2`, `noite:venceu:3:fim` (vitória montada só para a imagem).

## Olheiros: o desenho

- Antes do primeiro título a fama na base é zero, então dá para descobrir gente real antes da fama (em 1950, Clint
  Eastwood e Sean Connery aos 20 anos). De 2025 em diante quase não há desconhecidos reais: usa-se novato inventado.
- `m.olheiros = {equipe, candidatos, relatorios, casa}`, em `Mundo._campos()`, criado em `novo()` e `abrir()`, andando em `avancar()`.
- Olheiro tem olho (margem do relatório), faro (quantas pessoas vê), contatos e jeito (viés). Missão: país, fonte, o que
  procura, semanas e custo. O relatório traz talento **com margem de erro**, que o teste de câmera diminui.
- Contrato de revelação: anos, salário, cachê travado. Aulas somam em `vivo.treino`, idioma em `vivo.fala`. Rival pode fechar antes.
- Tela com mapa das buscas, caderno de talentos (relatório datilografado), casa de talentos e equipe.

## Verificação

- `bash tools/dev.sh testar rapido` usa 23 processos de regras e verifica as vagas em diretório descartável, sem tocar nas partidas. `bash tools/dev.sh testar` acrescenta 49 capturas. Para medir só uma parte, use `python3 tools/regra.py bastidores:2`. O teste de vagas isolado recusa rodar sem a pasta de teste.
- Para reproduzir os cenários, rode `bash tools/dev.sh balanco 6 3` e `CARREIRA=1 bash tools/dev.sh balanco 30 1 2012:BR:medio 2027:US:gigante`. O gerador de dados roda sem internet a partir dos arquivos compactados. `bash tools/dev.sh windows` inclui créditos e checa os pacotes de imagens.

- `bash tools/dev.sh testar` roda tudo o que o GitHub roda. Um grupo por vez: `-- --tool=teste --so=regras` (dados, regras, talentos, bastidores, series, viagens, jornal, estatisticas, acervo, noites, partidas).
- A integração executa quatro grupos com o próprio executável no Windows. A revisão de origem passou na execução 52425796644 em Linux e Windows. Consulte o resultado da última revisão no PR. A validação das telas usa renderização por software no Linux.
- Para ver uma tela sem jogar: `LISTA='nome|lugar|{"aba":"x"}|alvo' bash tools/fotos.sh`. O robô joga as semanas, salva a vaga
  e grava as imagens em `build/telas`. Alvos: `filme:FASE`, `pessoa:Q123`, `escala:p0`, `solta:x`, `rua:1.7`, `caderno:titulo`, `faz:metodo:args`, `rola:600`,
  `fest:cannes:sessao`, `noite:estreia:3`.

## Dados e coleta

- `coletar_mundo.py` busca na Wikidata (SPARQL) e na Wikipédia em português; cada resposta fica em `build/cache` e ele
  retoma de onde parou. `SO_CACHE=1` monta só com o que já foi lido. `guardar` comprime em `data/fonte/coleta`.
- `montar_mundo.py` gera `data/mundo` a partir de `data/fonte`; `teste_pipeline.py` confere sem rede.
- Colunas de `gente.json`: id, nome, bits, sexo, nascimento, mmdd, morte, país, local, país de nascimento, altura (negativa =
  aproximada), peso, línguas, talento, atributos, ano em que a fama começa, fama a cada 5 anos (2 dígitos), prêmios, ofícios, descrição.
- Colunas de `filmes.json`: id, título, inglês, ano, n, nota, gêneros, países, elenco, direção, roteiro, música, fotografia,
  montagem, bilheteria (negativa = estimada), custo, duração, língua, produtoras.
- Colunas de `series.json`: id, título, inglês, ano, fim, n, nota, gêneros, países, elenco, criação, episódios, temporadas, canal.
- Fotos: `upload.wikimedia.org` recusa quase tudo a partir da nuvem (429). Uma conexão só, respeitando `Retry-After`.
  Com fotos novas: `medir.py medir 100000 4`, `medir.py fichas`, `rostos.py` (precisa de mediapipe, opencv, numpy, pillow e
  dos pacotes `libegl1 libgles2`).

## Achados técnicos

- `Image.load_svg_from_string` (ThorVG) desenha sem tela e em threads. `mask`, `mix-blend-mode` e `text` não funcionam.
  Traço muito fino some: `Svg` multiplica tudo por 100. Desfoque dentro de recorte vaza: use `borrao()` e `suave()`.
- `var x :=` falha quando o valor vem de Dictionary ou de `Callable.call`. Classe nova só é vista depois de `dev.sh importar`.
- Script rodado com `-s` não enxerga os autoloads. Dentro da árvore, use `set_anchors_and_offsets_preset`.
- Paisagem é pintada numa folha de até 420 px em ponto flutuante e ampliada. Não passe disso: o custo é por ponto, em GDScript.
- `Image.create_from_data` com float pede `.to_byte_array()`. Ampliar com Lanczos deixa anel claro na borda; use cúbica ou bilinear.
- Isométrico: `((x − y) * 0,8165, (x + y) * 0,4082 − z) * escala`. Lote em 20 px por metro, bonecos em 30.
