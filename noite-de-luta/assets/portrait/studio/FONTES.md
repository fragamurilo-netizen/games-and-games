# Retratos de estúdio do CagePulse

As pranchas `m1.png`, `m2.png`, `w1.png` e `w2.png` foram geradas para o jogo com o gerador de imagens da OpenAI. São 36 atletas adultos fictícios em roupa de treino, 18 homens e 18 mulheres. Cada prancha contém nove recortes transparentes. Nenhuma foto do elenco ou do aparelho entra nessas pranchas.

O jogo usa as medidas de `scripts/generation/studio_portrait.gd` para encaixar olhos, nariz, boca, cabelo e contorno. O genoma do atleta controla as proporções, e a semente mantém as escolhas entre sessões. Algumas combinações preservam partes juntas, como o bigode com a boca e as tranças com os ombros. É possível reconhecer um mesmo corte de cabelo ou contorno em retratos diferentes.

As fotos locais, as aparências de atletas reais e os rostos com referência digitalizada seguem os caminhos já existentes. O editor permite alterar proporções do retrato de estúdio. Os controles específicos do desenho, como as opções do catálogo de penteados e as marcas de rosto, usam o desenho detalhado. Desfazer essas personalizações restaura o retrato gerado.

## Verificação

Com renderização gráfica e pasta de dados de teste, use o comando abaixo na raiz do jogo.

```
godot --audio-driver Dummy --resolution 390x460 --script res://tools/design_shots.gd -- --runner=studio_portrait_runner --out=/tmp/retratos --lote --amplo
```

A galeria de 24 atletas usa a fila de retratos do jogo e seleciona contornos diferentes. As duas amostras de 64 atletas usam sementes consecutivas da sequência de teste. O lote amplo renderiza 8.192 retratos de cada sexo em grupos de 64. O teste compara os pixels da área da face e de uma versão reduzida para 16 × 16 em cinza. Ele mede repetições exatas. Semelhanças visuais e qualidade das emendas precisam de inspeção humana.

O argumento opcional `--editor` abre uma carreira de teste, compara a chave da ficha com a prévia, muda a largura da face, seleciona um formato desenhado e desfaz a última alteração. Para essa verificação, use uma janela de pelo menos 390 × 844.
