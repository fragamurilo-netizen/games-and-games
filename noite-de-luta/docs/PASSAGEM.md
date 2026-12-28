# Passagem do CagePulse MMA para quem continuar

Atualizada em 28/12/2026, 16h10 (Brasília). Leia este arquivo primeiro. O histórico por versão está no [HANDOFF.md](HANDOFF.md) e as regras em [../AGENTS.md](../AGENTS.md).

## Onde está

| Item | Valor |
|---|---|
| Branch | `claude/cagepulse-continuar-4-18-colega-d3e1` |
| PR | [#337](https://github.com/fragamurilo-netizen/games-and-games/pull/337), rascunho, contra `claude/project-thread-luhy0v` (PR #336, a 4.18 do colega) |
| Versão no projeto | 4.20.0, código 279, **em andamento** |
| 4.19.0 fechada em | commit `170db14c` |
| Pasta no PC do dono | `C:\Users\fraga\Projetos\trabalho\cagepulse-continuar-4-18-colega-d3e1\noite-de-luta` |

Para o commit mais novo, veja a ponta da branch. Nada fica só no PC, fora o que a seção "Só no PC" lista.

## Pedidos do Murilo, nas palavras dele (28/12)

1. "colega tbm tinha recebido fotos para modelar atletas"
2. "Poder ver o roster de outras organizações também"
3. "e quem são os principais das outras ligas/promessas de outras ligas"
4. "Pedir pro assistente avisar quando puder assinar com alguem de outra organizaçao"
5. "Arte de LENDA/LEGEND nos atletas aposentados que são lendas do UFC ou viraram tbm"
6. "o rejeitar da luta fica mt t empo na tela e atrapalha"
7. "Entregue a 4.20 com as mudanças que eu pedi"
8. "retratos gerados melhores e mais realistas em relação as etnias"

## Pronto na 4.20

| Pedido | O que foi feito | Arquivos |
|---|---|---|
| 2 e 3 | Tela **Elencos** (menu e Mundo): principais, promessas até 25 anos, livres e elenco inteiro, por organização e categoria | `scripts/ui/screens/org_rosters_screen.gd`, `scripts/systems/org_watch.gd` |
| 4 | Aviso semanal na caixa de entrada e item na agenda do assistente, com botão de desligar. O empresário precisa ter assistente contratado | `org_watch.gd` (`week`), `assistant_desk.gd` (`_free_abroad`), `career.gd` |
| 5 | Cartaz dourado, placa e selo. Vale para lenda da história, Hall da Fama ou quem para com `Legacy.HOF_MIN` pontos | `scripts/ui/components/legend_art.gd`, `scripts/systems/legend_status.gd`, `fighter_screen.gd`, `legacy_screen.gd` |
| 6 | Aviso dura de 0,9 a 1,9 s e sai com um toque em qualquer lugar. Li "rejeitar da luta" como o aviso vermelho de recusa ao marcar luta | `scripts/autoload/ui_manager.gd` (`toast`, `_input`) |
| 8 | 117 países não tinham origem e geravam rosto e nome de inglês. O doador de osso, olho, nariz e boca agora vem da mesma origem. Raspado sem cor de ferrugem e menos grisalho antes dos 36 | `data/names/fight_names.json` (`origins`), `studio_portrait.gd` (`casting`, `KIN`), `rosto.gdshader`, `Portraits.VERSION` 114 |

Conferido em imagem: telas de Elencos, assistente, fichas de lenda, Hall da Fama e pranchas de etnia de homens e mulheres. A prova `elencos_runner` terminou com 0 falhas, **antes** dos últimos ajustes da tela (aba "Livres", nota repetida, "Aposentado" no cartaz). Rode de novo.

Pedido 1: **as fotos não foram achadas** nas pastas procuradas do PC nem na biblioteca do projeto. Peça para ele reenviar. Elas não podem entrar neste repositório, que é público.

A 4.19 está em [CONTATO_CORPO_4_19_0.md](CONTATO_CORPO_4_19_0.md). As notas da 4.20 ainda não foram escritas.

## Pela metade

1. **Bacia na guarda 3D** (`rebolado`): quase fechada, 9 de 10 medidas dentro do limite em 14 s de luta. Sobra "quadril sobre os pés", 0,59 U/s para um limite de 0,4. A causa era a troca de peso instantânea a cada passo, agora suavizada em `_load` (`capture_layer.gd`, `_stand`). Próxima tentativa: baixar `SETTLE_SLIDE` (0,34) e o fator 0,050 do `travel`. Confirme com os 40 s padrão da prova.
2. **Joelho no direto ao corpo** (`tranco`): 2,2 cm, piso de 5,0. Ele vem de `sink` em `fight_view_3d.gd` (`BUCKLE` 2,2).
3. **Jab** (`distancia-soco`): cotovelo em 127°, abaixo do limite de `LIMITS` na prova. Subir `_spatial_reach` do jab para 0,58 não mudou nada, então a distância é decidida em outro lugar.
4. **Resposta ao impacto** (`resposta-impacto`): 2 falhas que sobraram, não lidas.
5. **Elite em dez anos** (`decade_gate`): já tentados e desfeitos: mais talento na safra, aprendizado mais rápido perto do teto e envelhecimento mais lento. Agora está em `development.gd` a variável `last_mile`: o freio dos últimos pontos entra mais tarde para quem tem teto de 80 ou mais. **Ainda sem resultado.** Rode os dois papéis (`--years=10`, `--role=presidente`). Se não ajudar, desfaça.

## Testes

- **Passam depois de corrigidos:** `golpes`, `dedos-3d`, `style_motion`, `reality`, `contorno-membros`, `arcos`, `reacao`, `abertura-base`, `pes`, `arena-3d`, `palco-direto` e `contato-3d`. `golpes` e `contato-3d` passaram antes da última mudança na bacia.
- **Reprovam:** `rebolado`, `tranco`, `distancia-soco`, `resposta-impacto` e `decade_gate`.
- **Bateria local:** 164 de 207 rodaram. Ela correu enquanto o código mudava, então o resultado não vale como prova final. `visual` (`grooming_probe`) parou em erro de compilação passageiro e precisa rodar de novo.
- **Não rodaram:** os últimos da lista, a partir de `movement`, os de `tools/ci_transmission.sh` e os saves antigos.
- **Impressão de 26 semanas:** não foi conferida. Origens dos países e envelhecimento mudam o mundo, então espere diferença e regrave com `--write`.
- Sem teste em celular.

## Como rodar no Windows

- Godot 4.7.2: `C:\Users\fraga\Projetos\Vigiados-PC\Godot\Godot_v4.7.2-stable_win64_console.exe`.
- Prova: `--headless --path . --script res://tools/NOME.gd`, com `APPDATA` apontando para uma pasta descartável, para não tocar na carreira do dono.
- Imagem: sem `--headless`. Um `override.cfg` local com `no_focus` e posição fora da tela evita roubar o foco. Não o inclua no commit.
- Poucas provas por vez, em prioridade baixa: o dono joga nesse PC.
- A importação altera centenas de `.import`. Não os inclua no commit.
- Ferramentas novas: `tools/elencos_runner.gd` (pelo `design_shots.gd`) e `tools/etnias_realistas_sheet.gd`.

## APK

- Sai pela Action **APK do Noite de Luta** (`.github/workflows/apk-noite-de-luta.yml`). Nenhum APK da 4.19 ou da 4.20 foi conferido.
- Para instalar por cima do jogo do dono, o certificado precisa ser `353de71e…` (CN=CagePulse MMA). Essa chave **não está** no repositório nem nos segredos. Há registro dela em outro projeto do dono, de 21/12: `cagepulse-signing.zip`, na pasta Downloads do PC dele. Não a abri. Peça o ok dele antes de usar e nunca copie a chave ou a senha para o git, para um log ou para a conversa.
- Sem ela a Action assina com chave de teste. Esse APK não instala por cima, e desinstalar o jogo apaga a carreira. Avise o dono e peça para exportar a carreira antes.
- Confira sempre com `apksigner verify --print-certs`.

## Só no PC

Registros dos testes e imagens ficam numa pasta temporária e podem sumir. Nada deles é necessário para continuar. O dono tem outras pastas do jogo no PC: consulte, mas não apague nem edite.

## Próximo passo exato

1. Feche a bacia (item 1) e rode `rebolado`, `golpes`, `contato-3d`, `dedos-3d` e `tranco`.
2. Rode `decade_gate` nos dois papéis e decida se `last_mile` fica. Depois regrave `tests/mundo_26sem.txt`.
3. Leia `resposta-impacto`, o joelho e o jab. Se o prazo apertar, entregue e diga ao dono que ficaram.
4. Rode `elencos_runner` e o que falta da bateria. Os testes do GitHub rodam sozinhos no PR a cada envio.
5. Escreva as notas da 4.20 e a rodada 246 no `HANDOFF.md`, atualize o PR, gere o APK, confira a chave e registre a entrega no Painel de Jogos.

O dono ainda não respondeu se autoriza usar a chave do APK.
