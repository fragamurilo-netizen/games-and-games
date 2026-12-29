# Podium 2.2.0

A versão tem 166 provas de 53 esportes. Para experimentar as mudanças, jogue futebol de campo em Prova livre, alterne o lado de ataque e observe a cobertura defensiva. Na neve, compare a sequência de curvas do slalom gigante com as portas espaçadas da descida livre. As opções de imagem ficam no menu Imagem. F3 mostra a escala efetiva e os tempos de quadro.

Esta é uma etapa da revisão solicitada. As maiores mudanças de simulação estão no futebol de campo. O sistema de movimento compartilhado atende também outras modalidades. Ainda falta avaliar cada gesto específico nas 166 provas.

## Base e alcance da auditoria

A árvore inicial veio do commit `95d3e723` da versão 2.1.0. O arquivo de segurança local `podium-210.zip` contém o projeto antes das alterações. O inventário inicial cobriu 1.902 arquivos. A varredura final cobriu 1.918 arquivos e 334 referências estáticas sem apontar dependências literais ausentes. A cópia de medição da 2.1 recebeu somente instrumentos de teste. Os testes usaram uma pasta isolada para as preferências e os dados de jogador.

A auditoria percorreu os arquivos versionáveis, calculou hashes, comparou duplicatas e conferiu as referências literais, os dados e as dependências das provas. A inspeção do código e das imagens se concentrou nos sistemas afetados. Essa cobertura não equivale a avaliar visualmente cada textura ou clipe, ouvir cada gravação ou jogar todas as provas. O inventário encontrou duas miniaturas iguais, `numero_-1.jpg` e `numero_0.jpg`. O editor de uniformes ainda usa os dois identificadores.

O projeto usa Godot 4.7.2, Forward+, GDScript, shaders do Godot e recursos carregados em tempo de execução. Há uma cena principal, 34 famílias de simulação, animação procedural, clipes técnicos, malhas e sons locais. A nova versão não exige extensões nativas adicionais. Para testar a partir do código, use Godot, Git, Bash e Python 3. O script de fotos usa Pillow e o de exportação usa os modelos do Godot, zip e unzip. As licenças ficam em [Créditos](../CREDITOS.md). O importador de uniformes continua disponível. Nenhum pacote externo de modificações foi incorporado.

### Avaliação por sistema

A classificação descreve a condição encontrada na base diante do objetivo solicitado. A última coluna distingue as intervenções já feitas dos limites que permanecem.

| Sistema | Classe | Decisão e resultado |
| --- | --- | --- |
| Catálogo, edição, controles e robô | 1 · Excelente | Preservados. Os identificadores antigos continuam válidos. As seis provas usam as rotas existentes. |
| Trajetória, giro, atrito, condução e reposições | 2 · Funcional | Mantidos o integrador e a bola solta entre toques. O bloqueio passou a usar o caminho da bola no passo. |
| Impacto rápido em jogador de linha | 3 · Insuficiente | Teste contínuo entre a bola e volumes móveis de pernas, tronco e cabeça, com domínio ou desvio conforme preparo, velocidade e chuva. |
| Goleiro e defesa | 2 · Funcional | Preservadas as saídas e a previsão de alcance. A defesa considera desvio, tempo do mergulho e o lado menos exposto para o rebote. |
| Decisão individual e coordenação tática | 3 · Insuficiente | O portador considera chegada ao alvo, pressão futura, temperamento e opções de chute. A comissão adapta a cobertura durante a partida. O equilíbrio ofensivo ainda exige mais amostras. |
| Anatomia, rosto, pele, cabelo, uniforme e acessórios | 2 · Funcional | Porte por função, ajustes de distribuição muscular, proteção do slalom e atualização de expressões à distância. Permanecem os modelos, materiais e o editor da base. Falta uma revisão artística completa. |
| Apoio, giro e transições | 3 · Insuficiente | Giro livre limitado por velocidade e agilidade. Pé em balanço antecipa a pisada. Os clipes de contato mantêm o tempo do esporte. |
| Gestos, comemorações, arbitragem e reações | 2 · Funcional | Expressões, impactos e falas distantes passam com o tempo. A biblioteca de interações e a direção da arbitragem ainda precisam de ampliação. |
| Quadras, estádios, gramado e câmera | 2 · Funcional | Preservadas as dimensões, câmeras, iluminação local e arquibancadas. Marcas de carrinho compartilham um lote de até 48 instâncias. Faltam novos conjuntos arquitetônicos e revisão de redes em movimento. |
| Torcida e som de estádio | 2 · Funcional | Camisas, bandeiras, reação por setor e tensão acompanham o confronto. Os sons usam o acervo anterior. Falta conferir a mixagem em vários equipamentos. |
| Renderização, sombras, resolução e filtros | 2 · Funcional | Perfis reaproveitados, filtros e escala configuráveis, diagnóstico no F3 e uma passagem de lente compartilhada. Permanecem riscos de cintilação. |
| Desempenho nativo e diagnóstico | 3 · Insuficiente | Medição de intervalos, custo de simulação, CPU e GPU de desenho, memória e 1% low. A meta de 60 FPS não foi atingida no ensaio nativo de integração. |
| DLSS, DLAA, XeSS e geração de quadros | 4 · Inexistente | Sem ponte para esses SDKs nesta versão. A interface oferece apenas as opções disponíveis. |
| Opções, partidas e acessibilidade | 2 · Funcional | Novos controles gráficos com explicação de custo e conflitos. Duração, clima, dificuldade, assistência e câmeras seguem os menus existentes. |
| Esqui e snowboard | 2 · Funcional | Mais seis provas no mesmo motor, com perfis de velocidade, balizas, parciais e números de descidas próprios. |
| Outras disciplinas de inverno | 4 · Inexistente | O catálogo de inverno ainda contempla apenas esqui alpino e snowboard. Faltam também eventos dessas duas modalidades. |
| Arquitetura e verificação | 2 · Funcional | Contratos e testes extraídos do motor existente. O controlador dos esportes de equipe continua grande. A auditoria estática passou a integrar a verificação automática em Git. |

## Como os sistemas se conectam

- `TeamSport` avança a bola e arbitra a posse. `FootballBlock` calcula o primeiro impacto com um defensor de linha numa bola rápida. Quem já desliza pelo chão não bloqueia como se estivesse em pé. Se as luvas já alcançaram a bola antes do defensor, vale a primeira defesa. Um desvio de chute que ia para dentro conserva o autor do chute.
- `Tatica` decide para o portador e o robô. `football_strategy.gd` mantém uma comissão por lado, reutiliza os perfis de `Rival` e observa uma entrada no terço final por ataque. Uma substituição conserva a função, troca o perfil individual e limpa a pose anterior. [Decisões, arquibancada e testes](ia-e-torcida.md).
- `Mover` regula a orientação e `Apoios` controla as pisadas. No teste de meia-volta a 60 Hz, o deslize medido passou de 0,393 para 0,055 m/s no perfil masculino e de 0,311 para 0,047 m/s no feminino. O ensaio cobre a virada no lugar. As referências de competição e os limites estão em [Movimento e atletas](movimento-atletas.md).
- `Save` guarda as opções, `Gfx` aplica a qualidade e `Game` exibe as dependências entre as opções. A mudança de escala não reduz a frequência do raciocínio esportivo. [Compatibilidade e medições](diagnostico-imagem.md).
- `winter_line.gd` fornece o perfil de pista para o esquiador, o cenário e as balizas. A neve recebe a linha central amostrada. No modo Regulamentar, o gigante soma duas descidas. Super-G e descida livre têm uma única tentativa em todas as durações. A penalização por porta perdida é uma convenção do jogo.

## Atletas e inverno

A seleção de modalidades considera a [lista de provas alpinas](https://stillmed.olympics.com/media/Documents/Olympic-Games/Milano-Cortina-2026/qualification-system/Qualification-System-for-Alpine-Skiing.pdf). Os resultados de 2026 ajudaram a definir a força relativa das seleções por prova e categoria. Por exemplo, Brasil e Suíça aparecem entre os primeiros no gigante masculino. As listas completas incluem escolhas de balanceamento. A referência foi o [caderno de resultados da FIS](https://medias3.fis-ski.com/pdf/2026/AL/5184/2026AL5184.pdf#page=54).

O primeiro teste de biografias no Linux apontou seis especialidades ausentes. O catálogo passou a ter três técnicas e uma fala de chegada próprias para cada disciplina nova. O calendário de Mundiais e o clube agora usam a modalidade das fichas de inverno. As dez listas de tradição esportiva também estão no gerador de delegações.

O país orienta o sorteio de nomes, cores e tradição competitiva. A geração do porte acrescenta variações individuais por modalidade e posição. Não se atribuíram traços anatômicos ou habilidade com base na etnia. O jogo mantém identidades fictícias. As referências de Paris e Milão-Cortina estão vinculadas no [estudo de movimento](movimento-atletas.md).

A cobertura atual é de dez eventos de neve, incluindo os dois slaloms e os dois gigantes paralelos anteriores. O [programa de inverno](https://support.olympics.com/hc/en-gb/articles/43002667811219-What-sports-are-in-the-Olympic-Winter-Games-Milano-Cortina-2026) ainda exige motores de pista de gelo, contato no gelo, salto, manobras, trenós, resistência e precisão. Reaproveitar o controle de borda do esqui como única física desses esportes descaracterizaria as provas.

## Verificação em campo

A comparação usou o mesmo `fluxo_test` nos dois projetos. O instrumento lê os contadores do lançamento e da recepção. Antes ele inferia passes por mudança de dono, perdia tentativas que saíam e podia incluir desarmes. O relatório agora conserva a causa da perda até a troca de posse. Cada execução cobre até 180 segundos do primeiro confronto masculino.

| Semente | Completos na 2.1 | Completos na 2.2 | Passes por posse, 2.1 → 2.2 | Finalizações, 2.1 → 2.2 | Trombadas sem bola/min, 2.1 → 2.2 |
| --- | --- | --- | --- | --- | --- |
| 1 | 49/61 | 47/58 | 3,5 → 2,6 | 2 → 4 | 1,1 → 1,5 |
| 2 | 51/60 | 50/56 | 3,4 → 3,8 | 5 → 8 | 0,4 → 0,4 |
| 3 | 43/57 | 39/55 | 1,9 → 1,6 | 7 → 7 | 1,5 → 1,1 |

No agregado, 143 de 178 passes na 2.1 (80,3%) e 136 de 169 na 2.2 (80,5%). As seis janelas não registraram teleportes no critério do teste. Na terceira semente, 70,9% de acerto e 1,6 passe por posse ficaram abaixo das referências internas. As faixas são estimativas do projeto. Três sementes não permitem afirmar melhora geral.

Dois amistosos curtos com quatro formações diferentes registraram 291 decisões válidas. Os dois foram aos pênaltis. As quatro finalizações no tempo normal pedem mais observação, principalmente de ataques contra linhas recuadas. Validade do alvo não mede a qualidade da escolha.

## Reprodução

```sh
python3 tools/auditar.py
bash tools/chk.sh
LOTE=5 JOBS=3 TMO=1800 bash tools/provas.sh "ski_m ski_f snow_m snow_f ski_gigante_m ski_gigante_f ski_super_g_m ski_super_g_f ski_descida_m ski_descida_f fut_m fut_f futsal_m futsal_f areia_m areia_f basq_m basq_f b3_m b3_f" "1 2 3"
bash tools/fotos.sh "fut_m 9,14" "ski_gigante_m 11,14" "ski_super_g_f 11,14" "ski_descida_f 11,14"
godot --headless --path . -- --tool=football_strategy_test --matches
godot --headless --path . -- --tool=football_block_test
godot --headless --path . -- --tool=football_read_test
godot --headless --path . -- --tool=winter_test
for n in 1 2 3; do godot --headless --path . -- --tool=fluxo_test --ev=fut_m --sd="$n" --max=180; done
```

O lote principal terminou 60 execuções de 20 provas. Depois da correção de arrancada na recepção, o futebol de campo masculino e feminino completou novamente as três sementes. A compilação da ferramenta `check` percorreu 447 scripts. As verificações dirigidas incluíram 295 condições de inverno, 149 de leitura e domínio, 37 de bloqueios e gramado, 29 de torcida e 30 de lances do basquete. A validação de controle usou entradas simuladas. A exportação x86-64 com pacote incorporado concluiu a descida livre feminina via controle simulado e repetiu as 37 verificações de bloqueios e marcas de carrinho. O arquivo ZIP inclui o SHA-256 do executável. A distribuição local não tem assinatura digital. O lote local não cobre o catálogo inteiro, controles físicos, jogos longos em cada arena ou todas as combinações de GPU e resolução.
