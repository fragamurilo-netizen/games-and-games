# Passagem do CagePulse MMA para quem continuar

Atualizada em 28/12/2026, 18h55 (Brasília). Leia este arquivo primeiro. O histórico por versão está no [HANDOFF.md](HANDOFF.md), as notas desta versão em [CARTAZES_ENCARADA_4_21_0.md](CARTAZES_ENCARADA_4_21_0.md) e as regras em [../AGENTS.md](../AGENTS.md).

## Onde está

| Item | Valor |
|---|---|
| Branch | `claude/project-thread-luhy0v` |
| PR | [#336](https://github.com/fragamurilo-netizen/games-and-games/pull/336). Já contém a 4.19 e a 4.20 (PR #337) |
| Versão no projeto | 4.21.0, código 281, **em andamento** |
| Último APK entregue ao dono | 4.20.0 (280), assinado com a chave dele |

## Pedidos do dono para a 4.21, nas palavras dele (28/12)

1. "um gancho entra um pouco no rosto a 30 quadros por segundo, o quadril balança demais na guarda, a mão do soco reto chega perto demais da cabeça e o nível da elite cai um pouco além do limite em dez anos de carreira de empresário. Corrija isso"
2. "aprofunde as estatisticas e o scouting"
3. "Crie também artes personalizadas para cada noite de luta, inspiradas no UFC real"
4. "como temos os bonecos 3d podemos fazer essas artes assim trabalhadas e tal" (junto de quatro folhas de cartazes do UFC)
5. "E fazer a encarada de vdd, com video"
6. "E ai sim mande o apk dnv"

## Estado de cada pedido

| Pedido | Estado | Arquivos |
|---|---|---|
| 1, luta | Pronto. `arcos`, `contato-3d` a 60 e a 30 quadros e `stance_broadcast` sem falhas | `capture_layer.gd`, `strike_contact_3d.gd`, `fight_view_3d.gd`, `guard_read.gd` (`home`), `mat_motion_2d.gd` |
| 1, `rebolado` | Falta: "sobe e desce" empata no limite (0,52). Baixe `RHYTHM_DIP` de 0,046 para cerca de 0,042 | `capture_layer.gd` |
| 1, elite | Empresário passou no portão de dez anos (82,8 no ano 1, 81,0 no ano 10). Falta rodar `--role=presidente` | `promotions.gd` (`_call_elite`, `ELITE_ROOM`) |
| 2 | Pronto. Falta suavizar a projeção do dossiê: um atleta de 18 anos sobe de 54 a 87 em três anos (baixe `pull`) | `fight_splits.gd`, `scout_dossier.gd`, `stat_map.gd`, `scout_charts.gd`, `fighter_stats_screen.gd`, `scout_desk_kit.gd` |
| 3 e 4 | Nove composições prontas com atletas 3D. Falta usar os mesmos atletas no topo da página do evento | `scripts/ui/night_art/` |
| 5 | A cena roda do começo ao fim. Falta acabamento (abaixo) e o botão na página do evento | `scripts/ui/faceoff/` |
| 6 | Falta. Só depois dos testes | seção APK |

### Encarada: o que falta

- Punhos da pose final tapam o rosto: baixe e abra o alvo de `Arm.FIST` em `faceoff_actor.gd`.
- Nos planos por cima do ombro aparece a borda do painel: alargue a parede em `_build_set`.
- O dirigente fica meio escondido e parado. O preto atrás precisa de mais luz.
- Botão "Ver encarada" ao lado de "Ver cartaz" em `event_poster.gd` (`_full`), chamando `FaceoffFilm.open(w, ev, luta principal)`.

## Próximo passo exato

1. Feche o que falta acima.
2. Rode a bateria inteira, `elencos_runner`, `fighter_stats_runner`, `scout_desk_runner`, `cartazes_shots_runner`, os saves antigos e o portão de dez anos nos dois papéis.
3. Regrave `tests/mundo_26sem.txt` com `--write`: `_call_elite` muda o mundo.
4. `godot --headless --path . --import` e `python3 tools/gen_screen_warmup.py`, porque há classes e shaders novos. Os `.import` alterados ficam fora do commit.
5. Complete as notas da 4.21, a rodada 247 do `HANDOFF.md` e o texto do PR #336.
6. Gere, assine, confira e entregue o APK.

## Conferir em imagem

- `XDG_DATA_HOME` descartável, com tela (não `--headless`), `--script res://tools/design_shots.gd -- --runner=NOME --out=PASTA`.
- `cartazes_shots_runner --page=0|1|2` e `encarada_shots_runner --from=0 --to=17 --fps=0.5 [--hot=1] [--names=A,B]`.
- No Linux sem placa de vídeo, o driver de software cai. Rode com `GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true`. É defeito do driver, não do jogo.

## APK

- Sai pela Action **APK do Noite de Luta** (`.github/workflows/apk-noite-de-luta.yml`), assinado com chave de teste. **Esse arquivo não instala por cima do jogo do dono, e desinstalar apaga a carreira.** Nunca o entregue.
- O dono autorizou assinar com a chave dele. Ela está só no PC dele, em `Downloads\cagepulse-signing.zip`, e nunca sai de lá: nem para o git, nem para log, nem para a conversa.
- Caminho usado na 4.20: calcular fora do PC os resumos SHA-512 do bloco de assinatura v2/v3, pedir ao PC só a assinatura deles (RSA PKCS#1 v1.5) e montar o APK final.
- Entregue apenas se `apksigner verify --print-certs` mostrar `353de71e…`.

## Cuidados

- As fotos dos atletas ficam no PC do dono e não entram no repositório, que é público, nem no APK.
- Os cartazes são desenho próprio inspirado nas referências. Não copie peça oficial.
- O dono joga e trabalha nesse PC. Rode poucas provas por vez lá e não mexa nas pastas de outros jogos.
- Sem teste em celular físico.
