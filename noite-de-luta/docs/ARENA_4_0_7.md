# CagePulse MMA 4.0.7 · Gráficos da luta 3D

## Como ver a nova iluminação

No Windows, extraia a pasta inteira e deixe o executável e o arquivo PCK juntos. Em **Opções → Gráficos → Perfil do PC**, escolha **Qualidade**. Confira se **Luz e câmera de cinema na luta** está ligada. Entre em uma nova luta e escolha **3D**.

Esse perfil usa o nível Ultra com meta de 60 FPS. A duração de cada quadro depende do computador. Se quiser regular a resolução separadamente, use **Automático** e ajuste **Qualidade da luta em 2D e 3D**. A troca vale na próxima luta.

No Android, experimente primeiro **Equilibrado**. O perfil **Fluido** reduz os efeitos e busca 60 FPS. São metas de configuração. A validação local foi feita em Linux e os arquivos de vídeo foram capturados quadro a quadro.

## Onde observar as diferenças

| Momento | O que observar |
| --- | --- |
| Um jab e a volta à guarda | O cotovelo dobra sem encurtar o antebraço. A mão livre fica próxima à face e a luva que bate volta com o ombro. |
| Chute frontal alto | O quadril avança pelo alcance que falta. O antepé acompanha a superfície estimada da cabeça quando o motor registra acerto. |
| Pivô e troca de base | O contato junto ao pé se estreita na ponta. As sombras de braços e pernas se espalham e perdem intensidade com a altura. |
| Combinação | A câmera acompanha o centro dos quadris. A abertura protege cabeça, luvas e pés e a lente demora mais para fechar entre os golpes. |
| Câmera próxima | A pele reage à flexão do cotovelo e joelho. A transpiração, as luvas e o cetim respondem de maneiras diferentes à luz. |
| Plano geral | A grade mostra os elos entrelaçados. A arquibancada ganha fileiras, escadas, luz e foco variáveis. Os telões recebem nomes e relógio quando existe um placar ativo. |

No PC com nível Alto ou Ultra, até 45 projeções por atleta representam 15 partes do corpo sob três direções de luz, agrupadas em uma malha por atleta. No Equilibrado e nos níveis superiores de celular, há uma direção de sombra difusa. O nível Desempenho conserva as marcas de apoio mais simples.

## Capturas para conferir

- **Comparar.html** abre sem internet. As cinco comparações mostram os mesmos instantes, com a mesma dupla e a mesma sequência da luta em 4.0.6 e 4.0.7. Arraste o divisor e amplie para ver os detalhes. Como a câmera mudou, os contornos das duas imagens podem sair de alinhamento.
- **Luta-3D.mp4** reúne duas trocas da mesma simulação, com um corte de tempo entre elas. São 135 quadros de jogo a 30 FPS, em 896 × 504, sem áudio. O vídeo usa o nível Alto e o placar da transmissão.
- **Gancho-3D.png** mostra a câmera da transmissão sem o placar. **Chute-3D.png** é uma captura de teste em 1600 × 900 com câmera posicionada manualmente e um lance de chute alto. A imagem vem da superfície 3D antes da composição do placar e do ajuste final de cor.
- **CagePulse-4.0.7-Ensaios.zip** inclui capturas de contato, os planos da arena e registros dos testes locais.

## Verificação local

| Área | Amostra e resultado |
| --- | --- |
| Scripts | 985 carregados, nenhum erro de compilação |
| Guarda, bloqueio, esquiva e golpe | 48 lances por frequência, com 1.042 quadros a 30 Hz e 1.711 a 60 Hz. Variação máxima medida de 0,00005% no comprimento dos segmentos dos braços |
| Contato | Maior erro de superfície de 0,065 altura de cabeça a 30 Hz e inferior a 0,0001 a 60 Hz. A estimativa de 1,4 cm usa a escala de 21,5 cm por unidade |
| Luz e câmera | 2.930 verificações com o renderizador de compatibilidade. No teste de enquadramento, 80 quadros com 133 apoios de sola e 95 pivôs |
| Movimento e anatomia | 88 verificações de pele em movimento e 32 atletas na sonda de anatomia. A varredura de 36.614 quadros não detectou inversões de pé |
| Arena | 31 perfis de local, 140 verificações de cenografia e 13 de torcida |
| Simulação | 1.200 lutas e 52 semanas em cada papel de carreira. A referência de 26 semanas e 613 lutas coincidiu nos modos sequencial e paralelo |
| Exportação | 23 verificações sem falha sobre os dados de cada um dos três pacotes no Godot 4.7.2 para Linux |

Os testes de contato comparam juntas com superfícies geométricas estimadas. Eles não medem semelhança fotográfica. Uma torção forte ainda pode fazer o cós atravessar uma pequena parte do tronco. O recorte da câmera e a luz podem destacar esse defeito. Os atletas das demonstrações são adultos fictícios. A comparação de imagens cobre as duas versões do CagePulse. Não houve medição direta de paridade com outro jogo.

O APK de teste usa `com.noitedeluta.mma.controle`, versão 254, com assinaturas v2 e v3 para ARM de 32 e 64 bits. O projeto de iOS requer assinatura e um Mac com Xcode para gerar o IPA. O Godot registrou um aviso sobre a opção da tela de abertura no iOS e dois objetos pendentes ao encerrar alguns testes de interface. Ainda faltam testes nativos em Windows, Android e iOS e medições de desempenho e temperatura nesses aparelhos.
