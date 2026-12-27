# Podium 1.7.0

## Como jogar

- Em **Duelo local**, escolha a prova e passe o controle depois da tentativa. As duas pessoas enfrentam a mesma prova, com as mesmas condições, elenco e dificuldade. O placar compara as marcas, com desempate pela colocação quando aplicável. A revanche inverte a ordem de largada. Esse modo é independente da carreira.
- **Prova livre** e **Duelo local** incluem o slalom de esqui e o snowboard paralelo, feminino e masculino. Em duração regulamentar são duas descidas, com soma dos tempos e acréscimo de 2,5 s por porta perdida no regulamento do jogo. Os 156 eventos de verão continuam disponíveis na campanha.
- Em **Opções → Acessibilidade**, selecione Acessível, Competitivo ou Simulação. Há ajustes independentes de assistência lateral nas raquetes, direção dos passes, sensibilidade a gestos, janela de precisão e suavização da prancha.
- Em **Meus atletas → Corpo → Porte por prova**, escolha um conjunto de proporções preservando identidade, rosto, roupa e demais traços. As medidas são referências estatísticas e respeitam limites do esqueleto. Consulte [medidas por modalidade](medidas-atletas.md) e [referências complementares](modalidades-complementares.md).

## Verificação no Godot 4.7.2

Com os recursos importados, rode `bash tools/chk.sh`. Para um teste individual, use `godot --headless --path . -- --tool=local_match_test`. Substitua o nome da ferramenta conforme o caso.

| Área | Verificação |
| --- | --- |
| Regras de alternância e marcas | local_match_test |
| Slalom e snowboard | winter_test |
| Perfis de assistência | play_options_test |
| Proporções e roupa | proportions_test, garment_fit_test |
| Contato com rodas, piso e bola | wheel_contact_test, surface_contact_test, control_contact_test |
| Transmissão e duração | broadcast_test, regulation_test |

Para repetir as provas, use `LOTE=10 JOBS=2 bash tools/provas.sh "ski_m ski_f snow_m snow_f bmx_race_m mtb_f boxe_m boxe_f" "1 2 3"`. O lote usa uma instância do motor por semente e registra cada resultado e a passagem pela apresentação. Para medir descontinuidades durante os primeiros segundos, use `python3 tools/continuidade.py --help`. Em lutas, mudanças de base e cortes, confira também os quadros em torno dos alertas.

## Imagem

A luz de quadra combina rebote da superfície, preenchimento lateral, sombras de contato e exposição ajustada para a câmera de TV. As capturas comparáveis usam a mesma resolução, semente, câmera e renderizador. Luma da imagem exibida é uma medida relativa em 8 bits. Ela não equivale à iluminância física de um estádio. A prévia em OpenGL não reproduz todos os efeitos de Forward+. Para medir desempenho de GPU e fluidez em 4K, use a máquina de destino.
