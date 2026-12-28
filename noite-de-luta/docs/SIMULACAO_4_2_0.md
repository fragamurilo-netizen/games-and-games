# CagePulse MMA 4.2.0 · Da proposta à reprise

Base da rodada 228 em 27 de dezembro de 2026. Godot 4.7.2, GL Compatibility, Android 261 e Windows. Esta linha reúne a 4.0.11 (`0e8341f3`), a 4.1.0 (`34a37104`) e a correção do alcance visual do direto na 4.1.1 (`6910b8d3`). A versão 4.1.1 é a referência das comparações.

## Como ver a luta

Em **Noite de lutas**, selecione **2D** ou **3D** e toque em **Demonstração · Lessa × Brook**. Os dois meio-médios são fictícios. A demonstração abre um mundo de exibição separado, preservando o card que estava em edição. A semente 412 fixa a criação e os planos iniciais. Só o motor decide como a luta se desenrola.

- Caio Lessa tem 188 cm, alcance de 196 cm, base canhota e plano para manter distância.
- Ian Brook tem 171 cm, alcance de 174 cm, base ortodoxa e plano para pressionar e buscar quedas.

No intervalo, toque nos tempos abaixo da leitura do córner para rever os exemplos daquele round. No modo com um canto sob sua gestão, **Delegar ao técnico** aplica a leitura antes de iniciar o round seguinte. Na reprise de uma luta com registro detalhado, abra **Leitura da luta**. Use a linha de tempo e as setas, depois **Rever lance**. A leitura informa as últimas avaliações disponíveis de cada lado. Uma ação obrigatória pode não ter opções comparáveis. Os percentuais são pesos relativos entre as alternativas da decisão, não previsões de vitória.

## O que mudou no jogo

**Simulação.** O modo normal já resolvia cada ação no `FightEngine`. A versão mantém esse motor para as exibições e as carreiras. Na trocação automática, projeta a distância do alvo no instante de chegada e considera passada e apoio, envergadura, técnica, zona do corpo e evasão. Um golpe que fica curto não registra acerto. A memória temporária de fintas, pivôs, pressão na grade e falhas ao levantar influencia escolhas quando há repetição. Evidência contrária reduz a confiança. O motor também acompanha as sequências observadas.

**Apresentação.** O evento carrega número, tempo, posição anterior e resultante, bases e gasto ativo. `fight_trace.gd` registra a avaliação real sob demanda, sem consumir sorteios. A narrativa acompanha a defesa que ocorreu. O palco 2D continua articulado, com correções de proporção, apoios, ordem das camadas e recuperação. Ele pode mudar o ponto de apoio em pleno movimento sem guardar uma imagem para cada técnica, corpo, ângulo e uniforme. Não houve medição de um segundo jogo completo de sprites pré-renderizados. No 3D foram ajustados a guarda, o giro do corpo, a aproximação, o contato no clinch, as transições no solo e a câmera. A malha e o gerador de corpos da 4.1.1 foram mantidos. As correções de contato usam alvos e raios aproximados.

**Identidade e propostas.** O retrato de estúdio ganhou ajustes no olhar, iluminação, assimetria e enquadramento. A tatuagem gerada no pescoço mantém o desenho, o lado e a semente ao envelhecer. A idade para esse sorteio é fixada no início ou, em partidas antigas, na primeira leitura pela versão nova. As propostas usam dados de prazo, condição, oportunidade e amostra de vídeo já disponíveis sem iniciar um camp ao abrir o convite. Na carreira, o histórico usa o resultado e a aparência guardados na época quando ainda disponíveis.

**Memória e compatibilidade.** `bout_recording.gd` acrescenta blocos opcionais compactados em `Bout.result`. Para lutas com destaques, `cast` guarda o par, idade, aparência, medidas e uniforme das assistidas, das da casa, de cinturão e de finais da VFL. `tape` traz a sequência longa das assistidas. A cada oito semanas, a limpeza guarda as últimas 12 sequências longas. Os destaques, cartões e a aparência de um evento retido sobrevivem a essa limpeza. Lutas vistas e títulos ficam por cinco anos, cards completos da liga do presidente por dois e lutas da equipe atual seguem a política da carreira. A busca parte dos lances gravados e prepara um trecho com até cinco eventos anteriores do mesmo round. Saves antigos sem imagem histórica usam a ficha disponível. Não se recupera a aparência exata de um registro que nunca a armazenou.

**Regulamento e calendário.** Em **Luta rápida → Regulamento**, a escolha de cotoveladas permite testar recortes da PFL e da ROAD FC. O evento guarda a escolha. Os outros critérios continuam seguindo o regulamento selecionado. A simulação diferencia efetividade, ameaça, controle, dedução e interrupção. No reality, a produção verifica a disponibilidade de cada participante e pode reagendar, recorrer a uma reserva ou dispensar um técnico impedido. Uma segunda conferência médica antes da pesagem e na virada protege quem continuou em tratamento após a data de alta prevista. Na liga do presidente, o caso abre a escolha de substituto. Um acordo de peso não substitui a alta. As ofertas emergenciais verificam a data de liberação ao listar e ao enviar. A suspensão por aposta cancela uma reserva que ficaria dentro da punição.

## O que foi exercitado

| Ensaio | Resultado observado |
|---|---|
| Simulação rápida e narrada | 261 ações esportivas iguais, inclusive relógio, cartões, dano e estado final do gerador de sorteios. O registro da demonstração inclui 271 eventos com os marcadores. |
| Alternância de câmera | O ensaio percorreu as telas em GL, mudou a visualização durante a queda e enviou as notificações de suspensão e retomada. Cada versão coincidiu com seu próprio motor. Foram 328 eventos na 4.1.1 e 271 na 4.2.0. |
| Carreira e reprise | Repetir a resolução não duplicou vitória, crédito nem alteração de ranking no caso de teste. O registro recuperou o lutador e o kit após três temporadas simuladas e alterações de ficha. |
| Efeito do córner | 300 pares, 30 por instrução, primeiro round idêntico. Do ritmo baixo para o alto houve 7,31 → 12,26 tentativas por minuto no segundo round. Priorizar quedas levou as entradas de 0,20 a 1,70. Nenhum plano venceu todos os confrontos. |
| Oportunidades | A instrução por baixo deixou todas as métricas do segundo round iguais em 22 de 30 pares. Em 21 deles não houve controle do rival. As médias só comparam rounds que ambos os ramos alcançaram. |
| Diagnóstico | Em 16 pares houve 3.678 leituras. Em 2.940 havia três opções. Foram registrados 481 desvios, 1.233 bloqueios e 26 ocorrências fora do alcance. Outros 144 pares tiveram resultados coincidentes. |
| Agenda e arquivo | O card de três lutas reabriu e a biblioteca preservou o evento. Testes de substituição e suspensão e da segunda temporada do reality passaram. Cópias de carreiras das versões 3.48.0, 3.99.0 e 4.1.1 avançaram quatro semanas e voltaram do disco. |
| Alta médica | A cópia da semana 187 trazia a luta 8735 marcada com mais cinco semanas de recuperação de cirurgia na costela. Ao avançar, a luta foi cancelada e o cartel e o histórico do atleta 399 ficaram intactos. |
| Movimento | A varredura de 36.524 quadros não detectou pés virados para trás. A sonda de mãos e pés passou em 4.570 poses 2D. |
| Contato | 40 técnicas e 480 contatos no teste de movimento. Na sequência controlada, 173/170 cm contra 192/204 cm de altura/alcance, foram 510 quadros a 1× e 1.830 a 0,25×. O maior deslocamento medido do apoio foi de 0,0016 e 0,0003 unidade de cena, respectivamente. |
| Retratos | 24 fichas, seis variações de contexto, 24 imagens distintas em cada uma das quatro vistas. A revisão visual mostrou guardas parecidas nos números 03 e 04 e silhuetas parecidas na pesagem de 07 e 09. A meta de reconhecimento humano de 20 em 24 segue pendente. |
| Mundo | Em 26 semanas com a semente 2027, os caminhos sequencial e paralelo produziram 615 lutas e a impressão `b48e8742b4a324af`. O alcance, as decisões e o afastamento de atletas indisponíveis mudaram intencionalmente a referência anterior de 613 lutas. |

## Repetição dos testes

Na pasta `noite-de-luta`, com um perfil de testes vazio e acesso a OpenGL para as três últimas chamadas, execute

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/bout_recording_probe.gd -- --json=/tmp/luta.json
godot --headless -s res://tools/fight_trace_probe.gd
godot --headless -s res://tools/elbow_profile_probe.gd
godot --headless -s res://tools/reality_clearance.gd
godot --headless -s res://tools/clearance_booking.gd
godot --headless --fixed-fps 30 -s res://tools/design_shots.gd -- --runner=fight_night_runner --out=/tmp/card
godot --headless -s res://tools/broadcast_contact_probe.gd
godot --headless -s res://tools/corner_pairs.gd -- --pairs=300 --out=/tmp/pares.csv
python3 tools/corner_summary.py /tmp/pares.csv
godot --headless -s res://tools/calendar_audit.gd -- --years=5 --role=presidente --seed=2027 --csv=/tmp/temporadas.csv
godot --headless -s res://tools/world_fingerprint.gd -- --sequencial
godot --headless -s res://tools/world_fingerprint.gd -- --paralelo
godot --headless -s res://tools/release_compat_probe.gd -- --in=res://tests/saves/3.99.0-empresario-26sem.json.gz
godot --resolution 600x1066 --fixed-fps 30 -s res://tools/design_shots.gd -- --runner=distance_duel_runner --out=/tmp/duelo
godot -s res://tools/design_shots.gd -- --runner=athlete_identity_sheet --contextos --out=/tmp/identidade
godot -s res://tools/design_shots.gd -- --runner=offer_preview_runner --out=/tmp/propostas
```

## Limites que importam para a revisão

- Em câmera lenta, as esferas de referência das cabeças se sobrepuseram em 0,015 unidade de cena aos 6,933 s da raspagem no relógio da sonda. O teste mede articulações e contatos selecionados. Não descarta interseções nos dedos, ombros, tecido ou cabelo.
- A reprise mantém parâmetros visuais e dados do combate, sem embutir uma cópia de cada gerador e shader antigos. Mudanças futuras de renderização podem mudar pixels. A leitura detalhada depende da retenção do registro longo.
- O teste de pausa mantém o processo na memória. Falta exercitar a interrupção real do Android, o reconhecimento por pessoas, o som em dispositivo, o desempenho em GPU móvel e a execução nativa no Windows. O teste de navegação em GL informa duas instâncias de ObjectDB pendentes ao encerrar, nas duas versões.
- Os perfis históricos tratam recortes de regras. Consulte as [regras unificadas da ABC](https://www.abcboxing.com/unified-rules/) e a [orientação sobre julgamento de julho de 2025](https://www.abcboxing.com/wp-content/uploads/2025/08/ABC-MMA-Scoring-Criteira-Clarification-7.2025.pdf). A emenda de agosto de 2026 tem implementação solicitada para novembro de 2027. A adoção varia por comissão.
