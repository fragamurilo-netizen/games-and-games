# Validação visual 1.16 — proposta em revisão

A direção de caricatura, planos e quantização foi rejeitada pelo usuário. Não integra esta proposta. O patch experimental, as cinco iterações e as capturas produzidas naquela fase estão apenas em `build/fora-entrega/direcao-rejeitada/`, ignorado pelo Git. A função `_paint_lum` foi retirada; não deve ser replicada no combate.

Os três renders foram restaurados de `7fe1f7d` antes da reconstrução local. O par atual usa render real desse commit como antes e exatamente os mesmos quatro atletas como depois: Eduardo Santos Ferreira, Kirill Filippov, Inès Martin e Damián Sánchez.

- [Antes exato da base](../imagens/1.16.0/visual/revisao-base/antes/revisao.png)
- [Proposta V2 suave](../imagens/1.16.0/visual/revisao-base/depois/revisao.png)
- [Proveniência e hashes](../imagens/1.16.0/visual/proveniencia.json)

A galeria completa de 40 depois está suspensa até a revisão deste par, conforme pedido explícito. A base de 40 já está em `imagens/1.16.0/visual/antes/`. O elenco estável contém 20 homens e 20 mulheres e conserva integralmente os 20 registros de `imagens/1.15.0/atletas.json`; os demais vêm do roster de 60 copiado do build original. Não houve nova geração de identidades.

## Componentes reconstruídos

- Pálpebra superior cobre o polo superior da íris, mantendo seu diâmetro. A abertura inferior também respeita o globo ocular. Inclinação, assimetria, pálpebras individuais e maquiagem persistem.
- Dorso, ponta e asas do nariz formam uma superfície contínua. Asas recebem uma dobra curta; o contorno circular da ponta foi retirado. Largura, desvio, projeção e variações do genoma permanecem.
- Contorno das orelhas tem amostragem curva e variação de cartilagem menos pontuda. Couve-flor e estruturas internas continuam presentes.
- Lábios deixam de ter espessura amplificada em dobro; a sombra mentolabial fica curta e menos profunda. Cor, assimetria, volume individual, abertura e sorriso continuam disponíveis.
- Cabelo usa luz espacial comum entre calota e mechas. A franja tem raízes sobrepostas e suaves; mechas laterais começam acima e se fundem à calota. A massa traseira acompanha a altura da coroa, eliminando a segunda cúpula em Martin.
- Peitoral frontal passa de dois relevos ovais isolados a uma superfície em leque apoiada na caixa torácica. Sem quantização, novo atlas ou mudança na paleta de pele.

## Correções de equipamento isoláveis

Calçados substituem os pés descalços em agasalho/casual e acompanham a escala individual dos pés. Mangas continuam presas às articulações reais, com copa arredondada. O torso cobre a costura interna e a cintura da calça; shorts não atravessam a calça. Tatuagens ficam abaixo do tecido. Gola do retrato acompanha a roupa e deixa de produzir o aro branco sob a cabeça.

`AthleteAnatomy`, `FaceGen`, genoma, RNG, saves, sistemas e `Rig2D` não foram editados. A referência de 7,25 cabeças e a distribuição de massa compartilhada permanecem. Não há constante de estilo nova para o agente de combate copiar. A reconstrução é local aos componentes V2. `Portraits.VERSION` passa de 9 para 11 (a versão 10 foi usada pelo experimento rejeitado) para invalidar capturas antigas caso a proposta seja integrada.

## Verificação

- `anatomy_probe`: 20 identidades; medidas, equipamento, persistência e idade; zero falhas.
- `identity_probe`: 1.000 únicas em 1.000, distância mínima 0,047116; largura 0,69–0,91; zero falhas. Tempo desta execução: 17.743 ms.
- `check_scripts`: 215 scripts, zero erros após cache 11 e ajustes do runner.
- Editor: abas cabelo/rosto/corpo/roupa, mudança de altura/morfologia/roupa, salvar, leitura do arquivo, Original e nova leitura do arquivo passaram. Restauração em memória é exata; a comparação do disco usa a precisão existente de `Fighter.to_dict` (look a 0,001). [Captura de roupa](../imagens/1.16.0/visual/editor/04-roupa.png).
- Cleanup do runner: recolhe pré-cargas, espera cabeças/cache, libera a cena e mundos de teste. O aviso caiu de 38 ObjectDB + 1 recurso em uso informado na base para **2 RefCounted com contagem zero, sem recurso em uso** no XDG novo. Esse resíduo não está resolvido.
- `git diff --check` e compilação Python da ferramenta de comparação passaram.

Godot 4.7.2, `DISPLAY=:17`, áudio Dummy, Mesa llvmpipe. Todos os runners usam `XDG_DATA_HOME`, `XDG_CONFIG_HOME` e `XDG_CACHE_HOME` dentro de `noite-de-luta/build/visual-1.16/`, exclusivos deste worktree. A medição de render/cache usa diretórios novos separados por fase; não representa desempenho em Android. O agente principal mede combate e integração.

Para reproduzir o par, executar `tools/identity_visual_sheet.gd -- --mode=revisao --roster=<atletas.json absoluto> --out=<pasta absoluta>` com resolução 1240x1360. O antes deve rodar em cópia do projeto extraída de `7fe1f7d`, com apenas essa ferramenta adicionada; nunca comparar com uma captura do experimento rejeitado.

## Limites e qualidade observada

As duas imagens foram abertas e inspecionadas. Santos tem menor exposição superior do branco dos olhos; as orelhas de Filippov/Sánchez perderam as pontas e Martin não apresenta mais o degrau horizontal da franja nem a cúpula dupla. O resultado segue em revisão: o corpo frontal ainda é rígido, a transição entre ombro e torso é pouco natural e o nariz muito claro de Filippov ainda merece atenção. Não se declara aceite visual nem melhoria final.

Fotografia de referência de atleta real segue indisponível: a etapa anterior registrou bloqueio de Wikimedia/UFC (403) e nenhuma foto adequada foi fornecida. Não foi inventada nem substituída por IA. Nenhum teste em celular físico foi realizado.

## Desempenho observado

O probe monta os mesmos 40 retratos, com três tamanhos, em processos novos. Em seguida solicita 40 texturas de 220 px com diretório de cache novo e repete 4.000 solicitações ao cache em memória. Geração/reuso não alteraram os specs nem o RNG do mundo; 40 texturas foram geradas em cada fase e nenhuma textura adicional foi criada no reuso. Isso não é uma nova galeria visual de 40.

| Tamanho | Base média / p95 (ms) | Revisão média / p95 (ms) |
|---|---:|---:|
| 64 px | 199.64 / 500.42 | 546.90 / 849.70 |
| 112 px | 167.49 / 237.04 | 658.05 / 877.13 |
| 220 px | 538.40 / 999.49 | 1437.66 / 1870.35 |

As 40 texturas levaram 14.575 s na base e 32.402 s na revisão. As 4.000 solicitações de reuso levaram 10.585 ms e 75.921 ms, respectivamente, com zero novas texturas.

**Carga concorrente diferente:** a base foi medida enquanto o editor e sondas externas trabalhavam; durante a revisão havia mais quatro processos de `fight_distribution` do agente principal. Os valores acima são tempos de parede observados, não uma comparação controlada. Não demonstram ganho nem quantificam uma regressão causada pelo patch. Na revisão, o processo acumulava cerca de 37 s de CPU em 153 s decorridos ao concluir a montagem, evidenciando a contenção. É necessário repetir em ambiente isolado para comparação de desempenho e em aparelho físico para avaliar Android.

Relatórios brutos: [base](../imagens/1.16.0/visual/validacao/desempenho-antes.json) e [revisão, cache 11](../imagens/1.16.0/visual/validacao/desempenho-depois.json).
