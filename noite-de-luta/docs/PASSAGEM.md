# Passagem do CagePulse MMA para quem continuar

Atualizada em 30/12/2026 (Brasília). Leia este arquivo primeiro. O histórico por versão está no [HANDOFF.md](HANDOFF.md), os rostos novos em [ROSTOS_4_22_0.md](ROSTOS_4_22_0.md) e as regras em [../AGENTS.md](../AGENTS.md).

## Frente da transmissão (31/12/2026)

Versão **4.46.0, código 309**, sobre a 4.45.0 dos mods, ramo `claude/project-thread-0r1grp`, rodada 275 do [HANDOFF.md](HANDOFF.md). Narrador e comentarista com voz, tela de confronto e placas novas: [TRANSMISSAO.md](TRANSMISSAO.md). Próximo passo desta frente: o dono ouvir as vozes e dizer o que trocar.

## Frente dos mods (31/12/2026)

Versão **4.45.0, código 308**, ramo `claude/project-thread-tdqe1y`, rodada 274 do [HANDOFF.md](HANDOFF.md). O jogador cria pacotes dentro do jogo e instala zip, planilha e fotos soltas. Como funciona: [MODS.md](MODS.md). Próximo passo desta frente: testar o seletor de arquivos num Android e, quando a página do mod.io for aprovada, avaliar a busca de pacotes de lá dentro do jogo (pede chave de API).
## Reforma do combate sobre a 4.43.0 (31/12/2026, em obra)

Ramo `claude/project-thread-ds3ky3` (continua `h5e50s` e já traz a biografia 4.44.0). O que já entrou, o que está quebrado e o próximo passo: [COMBATE_REALISTA.md](COMBATE_REALISTA.md); o pedido na íntegra: [COMBATE_REALISTA_PEDIDO.md](COMBATE_REALISTA_PEDIDO.md). **Não juntar à `main` antes de as provas listadas lá passarem.**

## Frente do perfil: biografia e linha do tempo (31/12/2026)

Versão **4.44.0, código 307**, ramo `claude/project-thread-fff65c`, rodada 273 do [HANDOFF.md](HANDOFF.md). O perfil ganhou as abas Biografia e Linha do tempo e a Ficha foi dividida em blocos. Como funciona, regras e limites: [BIOGRAFIA.md](BIOGRAFIA.md).

## Frente do boxe, das entradas e da apresentação (31/12/2026)

Versão **4.41.0, código 304**, ramo `claude/cagepulse-noite-de-boxe`, rodada 270 do [HANDOFF.md](HANDOFF.md). A entrada de qualquer luta 3D termina dentro do ringue ou do octógono, e a luta de boxe ganhou entrada, locutor, anúncio do vencedor, cinturão e entrevista. Como funciona e o que não foi testado: [NOITE_DE_BOXE.md](NOITE_DE_BOXE.md). Na mesma versão, o boxe ganhou quatro cinturões por categoria, unificação, prazo das entidades, exibição valendo cinturão e torneio (ver [BOXE.md](BOXE.md)). Próximo passo desta frente: perguntar ao dono se ele quer o boxe jogado no controle; mudar de categoria e exibição entre categorias também ficaram de fora.

## Frente de gráficos: imagem avançada da luta no PC (31/12/2026)

Versão **4.35.0, código 298**, ramo `claude/cagepulse-graficos-pc`, rodada 264 do [HANDOFF.md](HANDOFF.md). A exportação do PC abre no Forward+ e a luta 3D ganha refletores com sombra, contato e pele; o celular não muda. Como funciona, armadilhas e o que falta medir numa placa de verdade: [IMAGEM_PC.md](IMAGEM_PC.md). Segunda leva, **4.39.0, código 302**, ramo `claude/cagepulse-graficos-celular`, rodada 268: sombras dos lutadores na lona no celular, com chave em Opções. Próximo passo desta frente: medir quadros por segundo no PC e num celular do dono e, se ele pedir, a malha dos corpos (mãos, pés e rosto seguem os da 3.98.0).

## Frente de interface, carregamento e entrada (31/12/2026)

Segunda leva: **4.30.0, código 293**, ramo `claude/cagepulse-interface-telas`, rodada 259 do [HANDOFF.md](HANDOFF.md); a lista das 93 telas e o que falta em cada uma está em [INTERFACE_TELAS.md](INTERFACE_TELAS.md).

Versão **4.26.0, código 289**, ramo `claude/cagepulse-interface-entrada`, sobre a 4.25.0 do áudio (PR #361). O que entrou, como medir e o que ficou de fora: rodada 255 do [HANDOFF.md](HANDOFF.md). A frente da luta combinou a 4.31.0 (código 290). Atenção ao `override.cfg` e ao `scripts/boot/boot.gd`: é por eles que o jogo abre com a tela viva; a regra está em "Entrada do jogo" no [AGENTS.md](../AGENTS.md).

## Onde está

| Item | Valor |
|---|---|
| Branch | `claude/project-thread-ujz6ex` |
| PR | [#341](https://github.com/fragamurilo-netizen/games-and-games/pull/341), sobre o #336. Junta a frente dos pontos fortes, a #339 (carreiras) e a #340 (lutas) |
| Versão no projeto | 4.23.0, código 286, na branch `claude/project-thread-raxd2y` (sobre o #341). O #346, da arena, entra depois dela |
| Último APK entregue ao dono | 4.22.1 (285), assinado com a chave dele em 30/12: `Downloads\CagePulse-MMA-4.22.1-assinado.apk` no PC. A 4.22.0 (284) foi entregue horas antes |

## Pedidos do dono para a 4.22 (29/12)

1. Um novo padrão nas lutas, a partir do vídeo "BEST UFC FIGHTS FROM 2026". Pronto: [LUTAS_4_22_0.md](LUTAS_4_22_0.md).
2. Carreiras com subida e queda, pedidos dos atletas e notícias melhores. Pronto: [FASES_CARREIRA.md](FASES_CARREIRA.md).
3. Pontos fortes e fracos de todo atleta, curiosidades, recordes e a silhueta com foto baixada. Pronto: [LEITURA_ATLETA_4_22.md](LEITURA_ATLETA_4_22.md).
4. Banco novo de rostos, com etnia realista e sem repetir pessoa. Pronto: [ROSTOS_4_22_0.md](ROSTOS_4_22_0.md).

Da 4.20, continua aberto: **fotos de atletas que o dono citou**. Não foram achadas no PC nem na biblioteca do projeto. Ele precisa reenviar.

Limites conhecidos: tatuagens de verdade pedem foto de corpo inteiro, ombros seguem de 2 a 5 cm acima da tabela, e nada foi medido em celular. Nas capturas do Linux que montam o boneco 3D da ficha (`generated_cast_runner`, `career_editor_shots_runner`), o Godot aborta depois de tudo pronto, ao sair. Já era assim antes da 4.22, só acontece no encerramento e a causa não foi achada.

## Próximo passo exato

1. Confira se os testes do PR #341 passaram no commit mais novo.
2. Espere o retorno do dono sobre a 4.22, principalmente dos rostos.

## Estilo próprio de cada atleta (4.38.0, 31/12)

`OwnStyle` dá a cada atleta as armas, as combinações, a queda, o chão e a guarda dele, no Mundo real, no fictício e na loja. Leia [ESTILO_PROPRIO.md](ESTILO_PROPRIO.md) antes de mexer em repertório ou guarda. A guarda por atleta entra por `Rig2D.capture_style`; `Capture.OWN` segue valendo, e a cópia dela em `estilos_proprios.json` é a que chega à loja. Pendente: ninguém jogou, e as 136 fichas à mão pedem o olho do dono.

## Motor da luta 3D: onde cada frente encaixa (31/12)

A frente "Animações, chão e impacto da luta" cuida do motor: `scripts/ui/fight2d/` e as sondas de luta em `tools/`.
Detalhe em [LUTA_3D.md](LUTA_3D.md), seção "A pose fica inteira".

A ordem de um quadro, em `FightView3D._stage_cast`: pose de cada atleta (`_pose_fighter`: desenho do palco, captura,
passos, chute, chão) → `Steady` firma a pose → `Apart` afasta os corpos → luz de contato → fita da reprise.

**Estilo por lutador** entra antes do `Steady`, sem mexer nele:

- Guarda, inclinação, altura das mãos e ritmo: `Capture.STYLES` (por escola) e `Capture.OWN` (por atleta), lidos em
  `Capture._style_of`. `Rig2D.capture_style` passa por cima dos dois e é o ponto para um estilo gerado por atleta.
- Passada: `style_motion.gd` (`GAIT`: cadência, comprimento, altura da sola, abertura) e `Footwork.STEP_RISE`.
- Chutes de assinatura: `Capture.OWN_KICKS` e `kick_layer_3d.gd`.
- O `Steady` só exige que a pose seja possível. Se um estilo pedir algo que ele corta (cintura torcida além de 66
  graus, pé virado além de 105 da bacia), mude o limite em `steady_3d.gd` com a sonda `defeitos_probe.gd` na mão,
  não desligue o passo.

**Modo novo** (boxe completo, por exemplo): o palco já tem `brain.boxing` e `Rig2D.boxing`. O `Steady` e o `Apart` não
olham o modo. O que muda por modo fica em `_pose_fighter` e no palco. Rode `defeitos_probe.gd`, `corpos_probe.gd` e
`strike_contact_3d_probe.gd -- --boxing` depois de mexer.

**Imagem** (para a frente dos gráficos): nada da luta ficou travado por imagem. Um resto conhecido é de pose, não de
imagem: de joelhos, o tornozelo fica rente à lona e o pé passa um pouco da linha da canela.

Quem cria fita nova para a reprise acrescenta no fim de `brain.capture_tape[i]` e trata o índice em
`Capture.between` e `Capture.turned`. Esquecer deixa a câmera lenta sem a correção.


## Conferir em imagem

- `XDG_DATA_HOME` descartável, com tela (não `--headless`), `--script res://tools/design_shots.gd -- --runner=NOME --out=PASTA`.
- `cartazes_shots_runner --page=0|1|2` e `encarada_shots_runner --from=0 --to=17 --fps=0.5 [--hot=1] [--names=A,B]`.
- No Linux sem placa de vídeo, o driver de software cai. Rode com `GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true`. É defeito do driver, não do jogo.

## APK

- Sai pela Action **APK do Noite de Luta** (`.github/workflows/apk-noite-de-luta.yml`), assinado com chave de teste. **Esse arquivo não instala por cima do jogo do dono, e desinstalar apaga a carreira.** Nunca o entregue.
- O dono autorizou assinar com a chave dele. Ela está só no PC dele, em `Downloads\cagepulse-signing.zip`, e nunca sai de lá: nem para o git, nem para log, nem para a conversa.
- Caminho usado na 4.21.1, direto no PC do dono: `export_presets.cfg` temporário com `package/signed=false` e os modelos Android de `AppData\Roaming\Godot\export_templates`, depois `zipalign` e `apksigner` com a senha lida do arquivo, sem mostrar. A cópia temporária da chave foi apagada.
- Caminho usado na 4.22.0: o APK da Action vai em partes de 24 MB para `Downloads\cagepulse-4.22` do PC, é juntado lá e assinado lá com o `apksigner.jar` do Android (só Java). A chave é lida do zip para uma pasta temporária fora do Downloads.
- Caminho usado na 4.20: calcular fora do PC os resumos SHA-512 do bloco de assinatura v2/v3, pedir ao PC só a assinatura deles (RSA PKCS#1 v1.5) e montar o APK final.
- Entregue apenas se `apksigner verify --print-certs` mostrar `353de71e…`.

## Cuidados

- As fotos dos atletas ficam no PC do dono e não entram no repositório, que é público, nem no APK.
- Os cartazes são desenho próprio inspirado nas referências. Não copie peça oficial.
- O dono joga e trabalha nesse PC. Rode poucas provas por vez lá e não mexa nas pastas de outros jogos.
- Sem teste em celular físico.
