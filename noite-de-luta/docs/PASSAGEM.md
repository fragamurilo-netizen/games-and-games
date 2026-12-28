# Passagem do CagePulse MMA para quem continuar

Atualizada em 28/12/2026, 15h50 (Brasília). Leia este arquivo primeiro. O histórico por versão está no [HANDOFF.md](HANDOFF.md) e as regras em [../AGENTS.md](../AGENTS.md).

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

1. **Bacia na guarda 3D** (`rebolado`, `quadril_probe`). A 4.18 aumentou o balanço de propósito e passou dos limites que a 3.94 fixou. Já reduzi `SETTLE_*` e `RHYTHM_*` em `capture_layer.gd`. Em 14 s de luta ainda passam:

   | Medida | Agora | Limite |
   |---|---|---|
   | Giro da bacia | 37,4 °/s | 36 |
   | Quadril sobre os pés | 0,85 U/s | 0,4 |
   | Sobe e desce | 0,53 U/s | 0,5 |
   | Giro do peito | 45,3 °/s | 40 |

   O quadril sobre os pés quase não mudou com esses ajustes. Suspeita não testada: `Footwork3D._shuffle` e a base mais longa da 4.18.
2. **Joelho no direto ao corpo** (`tranco`): 2,4 cm, piso de 5,0. Era 4,8 antes de eu acalmar a bacia. Subir `BUCKLE` de 2,0 para 2,2 em `fight_view_3d.gd` não bastou.
3. **Jab** (`distancia-soco`): o cotovelo chegava a 127°. Subi `_spatial_reach` do jab para 0,58 em `fight_stage_2d.gd` e **ainda não medi**. Depois rode também `golpes` e `contato-3d`.
4. **Curva compilada dos golpes** (`arena-3d`, 20 falhas): `_strike_keys` e `_moves_for` dão poses diferentes para o mesmo `direto`. Não investigado. Descubra qual das duas está certa antes de mexer na prova.
5. **Resposta ao impacto** (`resposta-impacto`, 2 falhas): a prova não conhecia o pé que rola no chute baixo (`yield_leg`) e a leitura da crista foi refeita. Falta ler as 2 que sobraram.
6. **`palco-direto`** reprovou e ainda não foi lido.
7. **Elite em dez anos** (`decade_gate`): na 4.18 o top 5 caía 3,2 pontos como empresário e 3,1 como presidente (limite 3,0). Mais talento na safra e aprendizado mais rápido não resolveram e foram desfeitos. Está em teste o desgaste por idade menor (`wear` 0,74 em `development.gd`). No ano 5: 83,0 para 80,4 e 83,0 para 80,3. Sem o ano 10 ainda.

## Testes

- **Passam depois de corrigidos:** `golpes`, `dedos-3d`, `style_motion`, `reality`, `contorno-membros`, `arcos`, `reacao`, `abertura-base` e `pes`.
- **Reprovam ou faltam medir:** os sete itens acima.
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
- Para instalar por cima do jogo do dono, o certificado precisa ser `353de71e…` (CN=CagePulse MMA). Essa chave **não está** no repositório nem nos segredos, e não sei onde ela está.
- Sem ela a Action assina com chave de teste. Esse APK não instala por cima, e desinstalar o jogo apaga a carreira. Avise o dono e peça para exportar a carreira antes.
- Confira sempre com `apksigner verify --print-certs`.

## Só no PC

Registros dos testes e imagens ficam numa pasta temporária e podem sumir. Nada deles é necessário para continuar. O dono tem outras pastas do jogo no PC: consulte, mas não apague nem edite.

## Próximo passo exato

1. Rode `distancia_soco_probe`, `strike_motion_probe` e `strike_contact_3d_probe` para validar o jab em 0,58.
2. Resolva a bacia e o joelho (itens 1 e 2). Se o prazo apertar, entregue a 4.20 e diga ao dono que esses dois ficaram.
3. Leia `arena-3d`, `resposta-impacto` e `palco-direto`.
4. Feche `decade_gate` nos dois papéis e regrave `tests/mundo_26sem.txt`.
5. Rode `elencos_runner` e o que falta da bateria. Os testes do GitHub rodam sozinhos no PR a cada envio.
6. Escreva as notas da 4.20 e a rodada 246 no `HANDOFF.md`, atualize o PR, gere o APK, confira a chave e registre a entrega no Painel de Jogos.
