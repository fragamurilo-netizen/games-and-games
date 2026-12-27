# Podium 1.5.0

## Como conferir a versão

A tela de abertura e o painel F3 mostram o número do projeto. No Windows, as propriedades do executável também trazem a versão do arquivo e do produto. O ZIP contém o jogo completo. O ícone, a marca, o formato de gravação e os padrões de imagem da versão anterior foram mantidos.

## De onde veio esta edição

A base é a integração da 1.3.0 em `c4f32b56`. Ela já inclui os trabalhos de futebol e basquete de `117857d4` e de tênis e skate de `3ad62e67`, inclusive o alcance na bola rasteira de `c691e18d`. As alterações de imagem, movimento e estratégia da [1.4](podium-1.4.md) permanecem no histórico.

A linha experimental chamada `podium-2.0` se separou em `f9102837`, antes dessas integrações. A numeração daquela linha não indica a data da última versão publicada. Daquele trabalho do Claude, adaptamos os módulos abaixo ao jogo atual.

| Origem | Integração na partida |
|---|---|
| `46a780c0` | Atributos e condição por prova, posições dos companheiros, clima e edição de 2028. O formato de grupos segue as opções do calendário da 1.3. |
| `9f24e7f7` | Leitura dos hábitos em raquetes, boxe, taekwondo, judô, luta e esgrima. A leitura se forma com as jogadas observadas e pode errar quando o jogador varia. |
| `f55c1fe1` | Ar, giro, quique, piso e trajetória para o golfe. A física de voo também recebe as rebatidas de beisebol, softbol e críquete. |

Os módulos foram transferidos por arquivo. As ferramentas antigas de fotos e os documentos de planejamento daqueles ramos ficaram fora da distribuição. Os demais esportes conservam as próprias rotinas de contato. As fases de 2028 e os encurtamentos de cada prova seguem as regras do jogo.

## Antes da largada

Depois da vinheta, use **Tab** ou o botão de visualização do controle para abrir **Comparar**. Também dá para clicar no comando. Se o botão foi remapeado, prevalece a ação escolhida pelo jogador. A comparação mostra o atleta do jogador à esquerda e o rival em destaque à direita. Em esportes coletivos, o cartão é dos representantes das seleções.

- Sem rival destacado, a primeira comparação é com o participante de maior força do dia. As setas laterais trocam o adversário e a câmera o acompanha. Use o mesmo comando para voltar à biografia.
- Os valores de 0 a 100 apresentam os fundamentos com maior peso na prova. A ordem é a mesma para todos os adversários daquela prova. A tela se adapta à escala da interface. O cartão também indica a preferência tática e a condição do rival.
- Cima e baixo mudam o plano de prova. O atleta preserva sua identidade e o sorteio da revanche. Em disputas de resistência, o custo do esforço depende do calor, do ritmo e das características físicas.
- No futebol, vale comparar a capacidade de passe, condução, desarme, finalização e cabeceio. As ações usam o atleta envolvido. O goleiro tem sua própria resposta à chegada da bola, à decisão de segurar e à defesa de pênaltis.
- No basquete, a finalização perto do aro, o arremesso de dois, a bola de três, o lance livre e o rebote usam fundamentos diferentes. O instante da soltura e a pressão da marcação continuam importantes.

O catálogo contém 156 provas de 51 esportes. O arquivo de atributos distribui as provas por 68 perfis de especialidade. Um fundamento como saque ou desarme é específico do perfil. A média ponderada é preservada quando se distribuem as aptidões do atleta. A condição do dia pode alterar a média. Equipamento e alcance anatômico continuam ligados ao corpo.

## Qualidade de imagem

Em **Opções → Imagem → Estabilidade 3D**, o modo **Superamostragem** usa o Forward+ para combinar antisserrilhado temporal e renderização acima da resolução de saída. A escala máxima é 2 por eixo. O aumento é limitado à área de 3840 × 2160. Acima disso o teto é a resolução da tela. Em 1080p, o custo pode chegar ao de uma cena em 4K. O painel F3 indica as dimensões solicitadas pelo jogo. Com a resolução automática ativa, a escala pode diminuir para sustentar a meta de quadros.

Em linhas pintadas muito finas, o shader usa a direção transversal da faixa para compensar a perda de cobertura durante a oscilação de câmera do filtro temporal. O eixo físico das marcações é preservado. O ajuste atua somente com TAA, fora das linhas analíticas do gramado.

## Como reproduzir

Execute na pasta `podium` com Godot 4.7.2.

```bash
bash tools/chk.sh
for test in atributos_test scouting_test reading_test fisica_test golfe_voo_test ball_test
do
  bash tools/run.sh "$test"
done
bash tools/provas.sh "fut_m basq_f tenis_m squash_f golfe" "1 2 3"
RES=640x360 TMO=480 bash tools/run.sh --foto surface_stability_test --pasta=/tmp/nativo
RES=640x360 TMO=480 bash tools/run.sh --foto surface_stability_test --pasta=/tmp/amostras --super
TMO=600 bash tools/run.sh --foto menu_shot --telas=comparar:tenis_m:1 --out=/tmp/fichas
```

A verificação gráfica mede a oscilação de cada superfície e a continuidade da tinta no meio da quadra. Comparações de luminância requerem a mesma resolução, cena e câmera. Um teste de física sem imagem não mede o desempenho de uma placa de vídeo.
