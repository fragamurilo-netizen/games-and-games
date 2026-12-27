# Ensaios do boxe em CagePulse MMA 4.0.5

Rodada 220, código 252. O [guia do boxe](BOXE.md) descreve controles, agenda e carreira. Os ensaios locais usaram Godot 4.7.2 em Linux. As capturas usaram o renderizador de compatibilidade com Mesa llvmpipe em tela virtual X11.

## Quanto muda uma instrução

O ensaio `boxing_ring_probe` montou dois atletas de bases opostas, atributos iguais a 75, 178 cm de envergadura e 70 kg. Em cada condição, usou as mesmas 80 sementes de 400 a 479 e mudou apenas uma instrução do primeiro canto. A coluna central mostra os totais com os ajustes livres.

| Medida em 80 rounds | Livre | Com a ordem |
| --- | ---: | ---: |
| Jabs tentados com Jab duplo | 1.964 | 2.407 |
| Tentativas no tronco com Peito | 723 | 1.486 |
| Fintas com Finta | 244 | 731 |
| Giros com Pivô | 15 | 671 |
| Segundos do rival nas cordas com Cerco | 262 | 1.861 |
| Clinches com Amarrar | 34 | 415 |

O jab duplo aumentou as tentativas de jab em 22,6%. A entrada no peito aumentou as tentativas no tronco em 105,5%. Com Potência, o impacto médio por acerto subiu de 0,568 para 0,620 e o fôlego médio ao final caiu de 84,4% para 82,4%. São medidas internas do modelo. Não houve comparação controlada com outro jogo ou calibração com filmagens de boxe profissional.

O mesmo teste acompanhou 13.396 golpes em 24 confrontos de até seis rounds. Verificou alvos, identificação de socos, placar a cada lance, igualdade da simulação com e sem transmissão, três perfis de árbitro e seis de jurados. Alterar os cartões ocultos não mudou a orientação do treinador.

## Uma carreira mundial

Com `godot --headless --script res://tools/boxing_ring_probe.gd -- --temporada`, a bateria completa fez 31.405 verificações sem falha. A temporada de semente 531 começou com 294 atletas. A cada noite, o ensaio reabriu o arquivo, comparou os rankings masculino e feminino, os reinados e o estudo do atleta, e seguiu a partir dessa cópia.

| Amostra | Resultado |
| --- | ---: |
| Noites e tempo decorrido | 30 e 370 semanas |
| Lutas e rounds iniciados | 1.290 e 10.093 |
| Socos certos e tentados | 257.086 de 899.041 |
| Knockdowns | 772 |
| KO e TKO | 214 e 165 |
| Interrupções médicas incluídas nos TKO | 118 |
| Decisões unânimes, majoritárias e divididas | 708, 85 e 38 |
| Empates | 80 |
| Reinados encerrados | 75 |
| Tamanho do arquivo final | 1.996.588 bytes |

Na primeira execução houve uma troca de posições na quarta noite. A ficha gravava a nota com duas casas decimais, enquanto o ranking usava a precisão completa em memória. Após uniformizar a precisão, as duas listas coincidiram em todas as 30 reaberturas. Convém acompanhar a incidência de empates e interrupções médicas em outras sementes e distâncias.

## Córner, contratos e arquivos

- **Voz do córner** passou em 328 verificações por percurso. A instrução pedida aos 10 s ficou registrada aos 11 s. Os lances já entregues à animação mantiveram as mesmas referências. O teste cobriu cancelamento, pausa, segunda chamada recusada, barra em tela cheia, retomada no intervalo e reprodução integral do resultado.
- **Preparação** passou em 76 verificações do camp e 4.410 da agenda, incluindo 882 projeções nas 21 divisões. A academia passou em 70 verificações de gestão. O percurso da interface examinou mercado, contratações, troca de canto, calendário, dispensa e extrato.
- **Intervalo e resultado** passaram em 49 verificações por percurso, com as súmulas ocultas até o fim. As capturas cobrem PC, celular e, conforme o roteiro, tablet e paisagem.
- **Compatibilidade** incluiu uma carreira de boxe gerada na 4.0.4 com 19 reprises e um combate salvo no intervalo. As 19 lutas conservaram o resultado e a retomada preservou planos e saldo de US$ 15.953. A regressão do circuito compacto cobriu 32 noites, 512 lutas paralelas e 120 reprises.

## Integração e distribuição

Foram carregados 974 scripts sem erro. Passaram as simulações de 52 semanas e de dez anos em ambos os papéis de MMA, 1.200 lutas do ensaio de combate e a régua de incidentes. Nas simulações sequencial e paralela, a impressão das 26 semanas com 613 lutas permaneceu `6485df4094777e06`. O levantamento de idiomas foi executado. O texto novo está em português.

O motor Godot no Linux executou 18 verificações sobre os dados de cada exportação de Windows, Android e iOS, incluindo ampliação do circuito, instrução no ringue, gravação do intervalo e resultado. O APK de teste tem identificador `com.noitedeluta.mma.controle`, arquiteturas arm64-v8a e armeabi-v7a, alinhamento conferido e assinatura de teste v2 e v3. No Windows, extraia os arquivos juntos antes de iniciar `CagePulse.exe`.

Os testes não medem desempenho nativo em Windows, Android ou iPhone. A exportação de iOS gerou um projeto Xcode para compilar e assinar em um Mac. O exportador avisou sobre a opção de abertura `application/boot_splash/fullsize` e a indisponibilidade da criação de IPA no Linux. Algumas sessões de interface informaram duas instâncias de ObjectDB retidas no encerramento.
