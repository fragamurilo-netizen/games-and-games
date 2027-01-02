# A linguagem de cartaz e fita (4.63.0)

Todo menu fora da luta segue uma ideia só: **cartaz de luta impresso em duas tintas, e fita de esparadrapo no que se
aperta**. Este guia é para quem vai fazer ou mexer numa tela. Uma tela pronta para copiar: `scripts/ui/screens/venue_screen.gd`.

## Cinco regras

1. **Uma peça grande, poucas linhas, uma ação.** A página abre com um cartaz que já mostra o que está em jogo, segue com
   três a seis linhas que decidem alguma coisa e termina com a ação no rodapé. O resto fica atrás de uma linha que abre
   uma folha.
2. **Fita só marca o que se aperta ou onde se está.** Vermelha na ação principal e na escolha do menu, branca nas ações
   de um bloco, preta na linha escolhida dentro do papel. Nenhum enfeite usa fita.
3. **Cor só quando quer dizer alguma coisa.** Verde sobe, vermelho desce ou é prazo de hoje, ouro é cinturão
   (`ChampBelt.GOLD`; `UIColors.GOLD` é vermelho). A cor do papel vem da liga (`OrgLook`), nunca escolhida na tela.
4. **A escolha acontece na página.** Trocar um valor muda o cartaz e as contas na hora, sem janela de confirmar. Janela
   só para o que gasta dinheiro ou não volta.
5. **Palavra de quem trabalha com luta.** "Camp, falta um mês", "Bolsa", "Oferecer a luta". Nada de explicar a tela,
   nada de número que não muda uma decisão.

## O que não entra

Rótulo miúdo em maiúsculas em cima do título, traço ao lado do rótulo, cartão dentro de cartão, pastilha colorida sem
função, quadradinhos de número (KPI), ícone para cada linha, seta ">" em tudo, borda colorida de um lado, degradê,
brilho, " • " separando dados, letra espaçada, imagem gerada por IA, tela de "carregando" vazia.

## O esqueleto

```gdscript
func refresh() -> void:
	var c := reset()
	hide_footer()
	var p := FightPoster.of_bout(w, b, ev)          # a peça grande
	var page := beside(HubKit.sized(p), 1.2)        # em pé abre a página; deitado e no PC vira a coluna da esquerda
	var opts := OptionList.new()                    # o que se ajusta
	opts.add(OptionRow.pick(I18n.t("Arena"), [["ginasio", "Ginásio"], ["estadio", "Estádio"]], now, _pick))
	page.add_child(opts)
	page.add_child(HubKit.index([                   # o que se abre
		ProgrammeLine.make(I18n.t("Loja da arena"), "US$ 90 mil", _shop)]))
	DuelSheet.answers(footer(), [                   # o que se decide
		[I18n.t("Recusar"), "GhostButton", _no],
		[I18n.t("Aceitar"), "PrimaryButton", _yes]])
```

- `max_content_width = 1600` ou `1700` nas páginas em duas colunas.
- A peça da esquerda cabe em `HubKit.free_height(tem_abas)`. Nada de medida fixa no PC.
- Numa lista em que cada linha tem o seu cartaz, `look.follow(botao, chave, monta)` troca a peça da esquerda com o foco.
- No controle, `name = "PCDefault"` no botão que deve abrir com o foco.

## Qual peça usar

| Preciso mostrar | Peça |
| --- | --- |
| Uma luta | `FightPoster.of_bout / of_offer / of_pair` (vaga aberta: `open_seats`) |
| Uma luta com os corpos em 3D | `MatchPoster.table()`; no boxe, `BoxKit.duel` e `BoxKit.solo` |
| Um atleta, a equipe, um prêmio, um cinturão vago | `AthletePoster.of_athlete / of_team / of_prize / of_vacant` |
| Os inscritos de um torneio | `CrowdPoster.make` |
| A capa de um modo ou uma lista vazia | `ModeKit.cover(nome, foto, parte)`, `HubKit.idle(recado, foto)` |
| Uma palavra e dois ou três dados | `PaperStrip.make` |
| O card inteiro | `CardBill.of_event`; uma linha solta, `CardBill.Row.meet(...).about(...)` |
| Contas, classificação, placar | `PaperTable.make(título, colunas, linhas, tinta).bill() / .versus()` dentro de `PaperSheet.of` |
| Uma pessoa numa lista | `PaperRow.of` no papel, `NamePlate.of` fora dele |
| Um ajuste com valor | `OptionRow.pick / toggle / gauge`, sempre dentro de `OptionList` |
| Um assunto que abre uma folha | `ProgrammeLine.make` |
| Uma resposta (coletiva, pedido, contrato) | `AnswerRow.make(escolha, frase, ação, [["+ 4 de moral", true]], "US$ 20 mil")` |
| Fatos de uma proposta | `DuelSheet.facts([[nome, valor, cor?]])`, aviso com `DuelSheet.warn` |
| Filtro com muitas opções | `PickSheet.open`, vários juntos em `PickSheet.filters` |
| Lista comprida | `UIKit.fill_rows(caixa, quantos, monta, primeiros, de_cada_vez)` |
| A arena por dentro | `SeatPoster` |
| A capa de uma liga e o alto da página dela | `LeaguePoster.make`, `LeagueMast.make` (as pontas passam para a liga vizinha) |
| Uma lista curta impressa | `PaperSheet.list(título, linhas)` com `PaperRow.of / .nobody / .plain / .known` |
| Um nome e o que vale para ele (regulamento) | `PaperTable.make(...).facts()` |
| Recordes e murais | `RecordBookKit.board(tela, entradas)` |
| Uma proposta de luta, um recado | `FightTicket.of_offer`, `NewsClip.letter` |
| Os números de um atleta contra a categoria | `AthleteKit.stats_sheet`, `AthleteKit.target_rows` |
| Uma notícia, uma fala, uma foto de alguém | `Newspaper.lead / story / aside / quote / picture` dentro de `Newspaper.sheet` |

O jornal (`Newspaper`) é o único lugar com papel cinza, foto em retícula e letra com serifa (`Fonts.news`), e só no texto
corrido. A manchete é `Newspaper.Banner`: cada linha alarga ou aperta até encher a medida.

Folha por cima: `UIManager.open_sheet(func() -> Control: ...)`. Ela já sai em papel rasgado.

Título grande é `PosterLabel.make(palavras, altura)`: a letra alarga ou aperta até encher a linha. Nunca use
`PosterLabel` para frase. Texto novo passa por `I18n.t`.

## Conferir

Fotos em segundos, com carreiras já salvas (prepare uma vez com `--preparar`; o cabeçalho de `tools/fotos_runner.gd`
explica as opções):

```sh
xvfb-run -a -s "-screen 0 2600x1700x24" godot --audio-driver Dummy --fixed-fps 60 --path . --resolution 390x844 \
  --script res://tools/design_shots.gd -- --runner=fotos_runner --papel=presidente --out=/tmp/fotos --telas=venue:event=@event,org
```

Repita com `--resolution 844x390` (celular deitado) e `--resolution 1280x720 --pc`. Olhe a foto no tamanho de uso e
pergunte: dá para saber em dois segundos o que está em jogo e onde se aperta? Se a resposta pede ler um parágrafo, falta
desenho. Depois passe a tela com teclado ou controle: todo botão precisa mostrar a fita quando ganha o foco.

Provas na automação: `menus-navegacao`, `toques`, `interface-426`, `opcoes-celular`, `opcoes-pc`, `pausa`, `gongo`
(do LUTAR e da revanche até o sino) e `luta-rapida-deitado`.

Classe nova: importe o projeto e rode `python3 tools/gen_screen_warmup.py`.

## Mouse por cima

- `RowOverlay` é a camada de toque que fica **atrás** do conteúdo da linha (`UIKit.attach_row_overlay`). O fundo dela é cheio.
- `CoverOverlay` é a camada de toque que fica **por cima** do desenho (cartaz, ingresso, recorte, mapa). É só um véu. Nunca use
  `RowOverlay` por cima: com o mouse, o cartaz inteiro some.
- Confira com `tools/mouse_por_cima_runner.gd`, com tela (compara a imagem) ou sem (confere os estilos).
