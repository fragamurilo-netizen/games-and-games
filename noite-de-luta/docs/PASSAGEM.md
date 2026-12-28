# Passagem do CagePulse MMA para quem continuar

Atualizada em 28/12/2026, 19h50 (Brasília). Leia este arquivo primeiro. O histórico por versão está no [HANDOFF.md](HANDOFF.md), as notas desta versão em [CARTAZES_ENCARADA_4_21_0.md](CARTAZES_ENCARADA_4_21_0.md) e as regras em [../AGENTS.md](../AGENTS.md).

## Onde está

| Item | Valor |
|---|---|
| Branch | `claude/project-thread-luhy0v` |
| PR | [#336](https://github.com/fragamurilo-netizen/games-and-games/pull/336). Já contém a 4.19 e a 4.20 (PR #337) |
| Versão no projeto | 4.21.2, código 283. Arte dos cartazes leve por padrão |
| Último APK entregue ao dono | 4.21.2 (283), assinado com a chave dele |

## Pedidos do dono para a 4.21, nas palavras dele (28/12)

1. "um gancho entra um pouco no rosto a 30 quadros por segundo, o quadril balança demais na guarda, a mão do soco reto chega perto demais da cabeça e o nível da elite cai um pouco além do limite em dez anos de carreira de empresário. Corrija isso"
2. "aprofunde as estatisticas e o scouting"
3. "Crie também artes personalizadas para cada noite de luta, inspiradas no UFC real"
4. "como temos os bonecos 3d podemos fazer essas artes assim trabalhadas e tal" (junto de quatro folhas de cartazes do UFC)
5. "E fazer a encarada de vdd, com video"
6. "E ai sim mande o apk dnv"

## Estado de cada pedido

| Pedido | Estado |
|---|---|
| 1, luta e elite | Pronto. `rebolado` com as dez medidas dentro do limite e portão de dez anos aprovado nos dois papéis no GitHub |
| 2, estatísticas e scouting | Pronto |
| 3 e 4, cartazes com atletas 3D | Pronto, inclusive no topo da página do evento |
| 5, encarada | Pronta, com botão na página do evento. Conferida em imagem |
| 6, APK | Entregue em 28/12, na pasta Downloads do dono |

Da 4.20, continua aberto: **fotos de atletas que o dono citou**. Não foram achadas no PC nem na biblioteca do projeto. Ele precisa reenviar.

Limites conhecidos: tatuagens de verdade pedem foto de corpo inteiro, ombros seguem de 2 a 5 cm acima da tabela, e nada foi medido em celular.

## Próximo passo exato

1. Confira se os testes do PR #336 passaram no commit mais novo. Na 4.21.0 só reprovaram `ufc_fightwear` e `indice-de-rostos`, corrigidos na 4.21.1.
2. Espere o retorno do dono sobre a 4.21.2. Ele achou a 4.21 lenta por causa da arte dos cartazes; veja a rodada 249 do `HANDOFF.md`.

## Conferir em imagem

- `XDG_DATA_HOME` descartável, com tela (não `--headless`), `--script res://tools/design_shots.gd -- --runner=NOME --out=PASTA`.
- `cartazes_shots_runner --page=0|1|2` e `encarada_shots_runner --from=0 --to=17 --fps=0.5 [--hot=1] [--names=A,B]`.
- No Linux sem placa de vídeo, o driver de software cai. Rode com `GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true`. É defeito do driver, não do jogo.

## APK

- Sai pela Action **APK do Noite de Luta** (`.github/workflows/apk-noite-de-luta.yml`), assinado com chave de teste. **Esse arquivo não instala por cima do jogo do dono, e desinstalar apaga a carreira.** Nunca o entregue.
- O dono autorizou assinar com a chave dele. Ela está só no PC dele, em `Downloads\cagepulse-signing.zip`, e nunca sai de lá: nem para o git, nem para log, nem para a conversa.
- Caminho usado na 4.21.1, direto no PC do dono: `export_presets.cfg` temporário com `package/signed=false` e os modelos Android de `AppData\Roaming\Godot\export_templates`, depois `zipalign` e `apksigner` com a senha lida do arquivo, sem mostrar. A cópia temporária da chave foi apagada.
- Caminho usado na 4.20: calcular fora do PC os resumos SHA-512 do bloco de assinatura v2/v3, pedir ao PC só a assinatura deles (RSA PKCS#1 v1.5) e montar o APK final.
- Entregue apenas se `apksigner verify --print-certs` mostrar `353de71e…`.

## Cuidados

- As fotos dos atletas ficam no PC do dono e não entram no repositório, que é público, nem no APK.
- Os cartazes são desenho próprio inspirado nas referências. Não copie peça oficial.
- O dono joga e trabalha nesse PC. Rode poucas provas por vez lá e não mexa nas pastas de outros jogos.
- Sem teste em celular físico.
