# CagePulse MMA 4.0.3 • Guarda, apoio e revanche

Rodada 218, código 250. [Como jogar](CONTROLE.md) descreve os comandos e a revanche. A versão usa Godot 4.7.2 com o renderizador de compatibilidade. Os testes locais rodaram em Linux. As capturas usaram uma janela virtual X11 com Mesa llvmpipe. Os comandos das lutas foram automatizados.

## Mãos, pés e imagem

| Verificação | Resultado |
|---|---|
| Varredura de pés 2D | 36.614 quadros em poses masculinas e femininas, nenhum pé virado para trás |
| Abertura dos dedos e apoio 2D | 4.570 poses, variação máxima de 0,0172 unidade do desenho |
| Mãos e pés 3D | 4 socos, 1 aparo, 2 pegadas, 65 pivôs e 261 amostras de apoio. Deslizamento médio de 0,000999 na escala da sonda |
| Reprise | Maior diferença de 0,0000028 entre as poses amostradas em sete contatos, abaixo do limite de 0,0005 |
| Sequência com queda defendida | 6 quadros de apoio no jab, 16 apoios de joelho e 20 posições da luva |
| Malha contra a lona | Dois atletas durante 224 quadros. O ponto mais baixo chegou a 0,026 unidade de cena abaixo da superfície |

O teste de apoio avalia a posição das juntas. A conferência da malha mede a superfície da pele e detecta interseções que podem escapar ao teste das juntas. A sombra de contato em alto e ultra usa uma aproximação por volumes da pose. Os controles de lesões e a resposta do dano continuam disponíveis em 2D e 3D.

A arte de abertura é uma ilustração estática. O cartaz de confronto usa as fichas da exibição e, nas configurações elegíveis, o estúdio 3D do jogo. No celular, o perfil **Equilibrado** habilita a versão 3D do cartaz para fichas fictícias sem foto. A vista da luta pode ser escolhida separadamente.

## Decisões do adversário

A sonda `direct_openings_probe.gd` alternou os lados de uma dupla fictícia de 70 kg. Cada par repetiu os mesmos comandos e a mesma semente com a vantagem de precisão habilitada e desabilitada. As contagens se referem a esse experimento, sem extrapolação para outras divisões.

| Ação | Tentativas por condição | Aberturas detectadas | Acertos com vantagem | Acertos sem vantagem |
|---|---:|---:|---:|---:|
| Esquiva seguida de direto | 144 | 129 | 78 | 56 |
| Finta seguida de chute baixo | 144 | 76 | 66 | 59 |

Em 256 escolhas por cenário, a preferência por atacar abaixo do rosto passou de 108 para 152 após duas guardas altas. As fintas passaram de 26 para 96 após esquivas repetidas. Em 128 respostas após o sprawl provocado por uma finta de queda, o rival escolheu as mãos 99 vezes. A sonda passou em 1.879 verificações.

O motor passou em 336 verificações de controle direto, 44 de tática, 87 de comandos de controle e 1.468 de escolas. A amostra das escolas abrangeu 31 bases e 47 golpes. A carreira de teste chegou ao segundo round e terminou por finalização.

### Quatro estratégias automatizadas

O ensaio `direct_play_probe.gd -- --n=48 --seed=19` encerrou 192 lutas sem falha de integridade. Cada linha reúne uma política fixa de comando. Os valores descrevem essas rotinas.

| Estratégia | Vitórias | Derrotas | Outros | Fôlego médio ao fim |
|---|---:|---:|---:|---:|
| Repetir jab | 3 | 43 | 2 | 25,0% |
| Variar | 31 | 17 | 0 | 37,0% |
| Agarrar | 27 | 21 | 0 | 58,7% |
| Manter a guarda | 0 | 48 | 0 | 43,7% |

## Telas e compatibilidade

O menu inicial coube sem rolagem a 1280 × 720, 1600 × 900, 390 × 844, 1688 × 780 e 1000 × 1440. A Luta rápida e a abertura do card de cinco lutas couberam a 1600 × 900 e 390 × 844. A galeria passou em 24 verificações. A navegação por teclado, a troca de carreira, a escolha de estilos, o retorno da TV, a revanche, a troca de vista e a reabertura da noite passaram pelas sondas. A opção **Comparar** continua disponível nos cards com sete confrontos ou resultados acumulados.

A verificação de scripts examinou 955 arquivos sem erro. O catálogo em português é a referência. A busca heurística de traduções ainda lista entre 9.258 e 9.271 entradas ausentes por idioma nos outros seis catálogos.

### Simulação e exportação

O portão de dez anos passou com a semente 2027 nos dois papéis. A simulação terminou com 976 atletas ativos na carreira de empresário e 979 na de presidente. No décimo ano foram computadas 1.241 e 1.307 lutas, respectivamente.

O APK de teste é identificado como `com.noitedeluta.mma.controle`, com ABIs ARM64 e ARMv7. A verificação confirmou assinatura v2 e v3 e alinhamento. Os arquivos ZIP de Windows e Xcode passaram na verificação de integridade. Cada um dos três conjuntos de dados exportados passou em 12 verificações no Godot para Linux. Elas incluem a existência das artes, a coleção de exemplo, o card de cinco lutas, a reabertura após simular, o cartaz, o duelo de estilos, os comandos, a troca de vista e o isolamento da carreira.

Em uma cópia limpa do código-fonte, o Godot tentou ler o tema antes de gerar os arquivos de fontes durante a primeira importação. A verificação dos 955 scripts passou depois da geração. Uma nova importação abriu o tema sem erros.

## Limites

A taxa de 24 quadros por segundo dos vídeos resulta de um passo fixo de simulação. Renderizar quadro a quadro nesta máquina não mede o desempenho em um PC de jogos. Os testes de comandos e a janela de celular são emulados. A experiência de jogar por longos períodos, a latência em controle físico, a temperatura dos aparelhos e a comparação com jogos comerciais exigem avaliação presencial.

O Godot ainda avisa sobre objetos pendentes ao encerrar determinadas sondas da interface. O exportador de Xcode também avisou sobre a propriedade de abertura `application/boot_splash/fullsize`. A compilação e assinatura de iOS dependem de macOS e Xcode.
