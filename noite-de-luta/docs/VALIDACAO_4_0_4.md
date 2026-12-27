# CagePulse MMA 4.0.4 • Da trocação à luta no chão

Rodada 219, código 251. [Como lutar](CONTROLE.md) traz os comandos, os sinais de defesa e uma sequência de treino. Esta versão foi testada no Godot 4.7.2 para Linux com o renderizador de compatibilidade. As capturas usaram Mesa llvmpipe em uma tela virtual X11 e comandos automatizados.

## O que mudou para quem luta

O controle direto ganhou defesa ativa de canela, aparo de retas, combinações treinadas e disputas de posição. O rival considera as defesas já executadas ao escolher entre atacar a perna, mudar de altura, curvar um soco ou fechar a distância. Ao disputar a pegada ou mudar de postura, os dois lados podem encontrar uma abertura. Preparar uma ação gasta fôlego e não pontua por si só.

As câmeras 2D e 3D usam os eventos do mesmo motor. A nova movimentação de braço, apoio, clinch e solo também aparece na transmissão dos lances correspondentes. Os novos comandos e leituras do adversário entram quando há um canto sob controle direto. O modo de simulação automática preserva as regras e os resultados da carreira.

## Ensaios com as mesmas duplas

Cada par mantém atletas, semente e tempo. O ensaio de defesa altera o comando ou o momento em que ele começa. Nos ensaios de combinação e de luta agarrada, a segunda execução retira somente a vantagem da ação preparatória. A tabela conta os pares em que a preparação abriu uma oportunidade. Os números descrevem os casos ensaiados e não são probabilidades universais.

| Situação | Pares | Com a ação no tempo certo | Comparação |
|---|---:|---:|---:|
| Chute baixo recebido | 96 | 9 com canela erguida | 61 sem comando |
| Jab recebido | 96 | 8 com aparo | 24 com guarda mantida |
| Direto que acertou depois do jab | 216 | 86 | 71 |
| Inversão de controle depois da esgrima | 88 | 51 | 29 |
| Martelada que acertou após recuperar a postura | 96 | 67 | 48 |
| Raspagem depois de amarrar | 74 | 15 | 10 |
| Reposição depois da ponte | 112 | 59 | 45 |
| Passagem depois de firmar o controle | 112 | 56 | 45 |

Em outra série, 40 de 56 tentativas de amarrar quebraram a postura durante a martelada. A defesa preservou o golpe que o oponente já tinha iniciado. O ensaio de trocação também verificou socos fora de alcance, recuperação da perna, leitura de repetições, interrupção por aparo e os comandos de toque, teclado e controle. Foram 1.513 verificações em `direct_striking_probe.gd` e 6.680 em `direct_grapple_probe.gd`, sem falhas.

## Lutas completas e movimento

A sonda `direct_play_probe.gd -- --n=48 --seed=19` completou 192 lutas sem falhas de integridade. Os quatro roteiros são automatizados e incluem comportamentos deliberadamente repetitivos.

| Roteiro | Vitórias | Derrotas | Outros resultados | Fôlego final médio |
|---|---:|---:|---:|---:|
| Repetir jab | 4 | 43 | 1 | 24,4% |
| Variar | 28 | 20 | 0 | 37,9% |
| Agarrar | 31 | 17 | 0 | 63,1% |
| Manter a guarda | 0 | 48 | 0 | 44,5% |

- **Trajetórias.** Dez situações de golpes, com 30 poses de preparação, impacto e recolhimento, foram reproduzidas sem divergência na sonda de arcos. A sonda de séries acompanhou 181 quadros.
- **Clinch e solo.** A sonda de movimento conferiu 3.840 quadros sem falhas. A de palco registrou 16 apoios de joelho e 20 posições da luva na defesa de queda.
- **Contato.** A execução rápida de `exchange_motion_probe.gd` mediu nove acertos de punho e dez contatos de perna em cada vista. A distância média registrada para os punhos foi zero. Para as pernas foi 0,02055 em 3D e 0,02156 em 2D, nas unidades da sonda. O maior afastamento de perna em 3D foi 0,11435. O contato ainda pode mostrar pequenas folgas ou interseções, sobretudo quando os corpos se cruzam.
- **Mãos e pés.** A sonda 2D passou em 4.570 poses. A 3D registrou 64 pivôs e 261 apoios, deslizamento médio de 0,001014 e erro de reprise de 0,0000028. A varredura de pés passou em 36.614 quadros, sem pé invertido.
- **Controles.** Passaram 350 verificações do motor direto, 1.879 de aberturas, 44 de leitura tática, 90 de controle de videogame, 50 de queda e quadril e 1.468 de escolas. Também passaram as sondas de PC, Luta rápida, troca de câmera e retorno à carreira.

## Simulação e compatibilidade

O Godot verificou 961 scripts sem erro. O português é o idioma de referência. A varredura heurística de traduções ainda lista de 9.289 a 9.302 entradas ausentes por idioma nos seis outros catálogos.

O teste geral com 1.200 lutas e semente 7 terminou com 13,9% de nocautes, 17,2% de nocautes técnicos, 16,8% de finalizações, 51,7% de decisões e 0,3% de empates. Outro lote de 1.200 lutas, com semente 11, passou nas verificações de incidentes e interrupções.

As carreiras de empresário e presidente completaram 52 semanas e passaram também no teste de dez anos com semente 2027. No décimo ano havia 976 e 979 atletas ativos, respectivamente. Em 26 semanas e 613 lutas, a execução sequencial e a paralela repetiram a referência `6485df4094777e06`. O formato da carreira foi preservado. As 13 carreiras antigas da pasta de testes abriram, avançaram quatro semanas e foram regravadas sem falha.

A interface fictícia oferece duas capas. A segunda usa os dois atletas gerados inclusive quando os bonecos estão desligados. A verificação de opções percorreu a galeria nos dois modos, conferiu a origem dos atletas e voltou ao menu. Passaram 60 verificações no perfil de celular e 63 no de PC.

## Pacotes e limites

O Android de teste usa o identificador `com.noitedeluta.mma.controle`, inclui ARM64 e ARMv7 e passou nas verificações de alinhamento e assinatura v2 e v3 com chave de teste. Os ZIPs do Windows e do Xcode passaram no teste de integridade. No Godot para Linux, os três conjuntos de dados exportados passaram em 13 verificações por plataforma, incluindo a abertura da Luta rápida, o botão Checar, o comando por teclado, a troca de câmera e o isolamento da carreira.

Não houve teste nativo no Windows, Android ou iOS. O projeto Xcode exige macOS e assinatura para instalar. A exportação do iOS avisou sobre uma propriedade opcional da tela de abertura. O Godot avisou sobre dois objetos ainda vivos ao encerrar as sondas de controle e dos pacotes, e oito ao encerrar a de Luta rápida. A captura por software não serve para medir o desempenho na GPU do jogador. Os movimentos são procedurais e a fidelidade visual depende da posição e da câmera.
