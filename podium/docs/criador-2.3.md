# Criador de atletas

## Como experimentar

Em **Meus atletas**, escolha uma vaga e abra o editor. Em **Pessoa → Perfil**, escolha separadamente a mão e o pé dominantes. Fichas antigas usam o lado da mão como valor inicial para o pé. Quem prefere chutar com a esquerda e lançar com a direita agora pode guardar essa combinação.

Em **Pessoa → Movimento**, experimente a corrida de perfil e gire a câmera para conferir a abertura dos braços. O estilo natural preserva a variação que vem do corpo, da personalidade e da semente da pessoa. Existem mais sete pontos de partida, de passo curto a centro baixo, e oito ajustes independentes. O meio de cada controle preserva o estilo escolhido. O modo de movimento reduzido mantém a prévia parada.

Em **Corpo → Contornos**, ajuste deltoides, braços, dorsais, posterior da coxa, sóleo e posição do pico da panturrilha. Esses seis controles atuam sobre a superfície do corpo. Os modelos completos também alteram a musculatura e a gordura que entram no peso e na aptidão física. Escolher outro modelo preserva a altura, o rosto, o movimento e a roupa.

Em **Uniforme → Molde**, escolha o esporte antes de experimentar os conjuntos. Cada modelo novo combina folga, comprimentos, gola, mangas, tecido, brilho e desenho da camisa e do calção. Uma escolha individual de gola ou de estampa tem prioridade sobre o conjunto. A opção de alcance distingue a roupa pessoal da roupa da delegação. As modalidades com peças regulamentadas ou coladas ao corpo mantêm suas restrições.

## Catálogo

| Grupo | Adições | Total exibido |
| --- | ---: | ---: |
| Cortes, incluindo a opção sem cabelo | 10 | 54 |
| Barbas, incluindo a opção sem barba | 8 | 23 |
| Modelos de corpo | 8 | 18 |
| Moldes de roupa, incluindo o padrão da modalidade | 10 | 18 |

Os novos cortes transformam as mechas livres das bases existentes, com resposta das molas ou correntes de cabelo conforme a qualidade gráfica. As barbas usam máscaras sobre as coordenadas da boca, da mandíbula e das orelhas de cada rosto. As 54 miniaturas adicionais foram renderizadas pelo próprio Godot, com os dois tipos de corpo para cabelo e porte, um retrato para cada barba e um exemplo de cada conjunto.

## Integração

- `PlayerLooks` guarda o campo `pe` junto de `mao`. A assinatura fica em `spec.movimento`, os contornos em `spec.porte.contornos` e o uniforme em `spec.uni` por modalidade. A seleção do titular preserva a força e a semente da prova.
- `Manner` aplica cadência, recuperação da perna, atitude do tronco, giro dos ombros, impulso dos braços, cotovelo e arco das mãos. A corrida de pista e os deslocamentos que já passam pelo sistema compartilham o perfil. A velocidade pedida pela simulação continua sendo a referência. Gestos técnicos com contato marcado seguem seus clipes e alvos próprios. A aba de movimento apresenta uma amostra da corrida, sem trajetória pela pista.
- Os painéis existentes mantêm seus índices. Movimento ocupa 20 e Contornos ocupa 21. A prévia de corrida reutiliza a malha enquanto apenas o movimento varia.

## Verificação

| Ferramenta | Resultado no Godot 4.7.2 |
| --- | --- |
| `portrait_test` | 206 delegações, 22 abas, nenhuma falha |
| `molde_test` | 61 peças, 85.894 verificações, nenhuma falha |
| `closet_test` | 152 verificações, nenhuma falha |

O teste novo cobre a migração de uma ficha sem pé e sem contornos, desfazer e refazer, serialização em JSON, titular, uniformes independentes, malhas corporais distintas, sobreposição dos ajustes manuais, parâmetros de movimento e máscaras das barbas. As verificações foram feitas antes do último ajuste de interpolação dos controles e da reutilização da malha na prévia. Os retratos foram conferidos por amostragem. Esses ensaios não medem deslizamento de cada estilo em todas as provas, nem garantem ausência de interseções em combinações extremas de corpo e roupa.

Na conferência visual a 1.440 × 810, a câmera herdava a orientação das costas ao sair de Contornos e usava a altura do corpo anterior durante algumas trocas de ficha. A câmera agora considera a altura pedida durante a montagem e volta a uma orientação frontal ao sair das duas novas abas. As capturas após a correção mostram o corte Chanel em A, a barba Lenhador, o conjunto Polo retrô e a corrida Potência. A verificação por fotos cobre enquadramento e pose, sem medir a fluidez durante o ciclo inteiro.

```sh
bash tools/run.sh portrait_test
bash tools/run.sh molde_test
bash tools/run.sh closet_test
bash tools/run.sh --foto menu_shot --t=18 --telas=editor:4:0:grade:0:50,editor:5:1:grade:0:22,editor:15:1:grade:2:13,editor:20:0:grade:0:3
```
