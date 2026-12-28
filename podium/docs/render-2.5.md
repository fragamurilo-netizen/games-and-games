# Luz, campo e transmissão na versão 2.5

A câmera de transmissão usa os mesmos perfis de escala, MSAA, TAA e FSR 2 da versão anterior. A opção de sombra controla o atlas, as cascatas e a penumbra do refletor principal. Nenhuma mudança nesta frente altera a semente da partida, o atrito da grama ou os atributos dos atletas.

## Luz e sombras

O céu recebe posição da câmera e tempo de animação pelo vetor global `sky_motion`, registrado em `project.godot` e alimentado por `Lights`. As nuvens visíveis se movem em função do vento e da lente. Para a iluminação indireta, a posição das nuvens representa o instante de abertura da prova. A radiância ainda responde às mudanças de material, clima e direção da luz. O objetivo é evitar que cada panorama da TV invalide o mapa de iluminação. O comportamento de `TIME` e `POSITION` está descrito no [manual do shader de céu do Godot](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/sky_shader.html). O vetor global usa o [buffer de parâmetros globais do renderizador](https://github.com/godotengine/godot/blob/master/servers/rendering/renderer_rd/storage_rd/material_storage.cpp).

No perfil Alto o sol divide o campo em quatro faixas de profundidade. A terceira chega a 64 m para reduzir mudanças de penumbra no centro do campo. O piso final da sede dá a cor do rebote, com temperatura própria para manhã, tarde e chuva. Os apoios de mãos, corpo e pés têm uma margem de 3,2 m em volta do enquadramento para preservar o mergulho de um goleiro nas bordas da imagem. O recorte exclui a leitura de ossos para decalques fora da câmera. Os atletas continuam projetando sombra.

## Piso, torcida e lente

- Uma textura R8 de 256 × 256 com mipmaps, de aproximadamente 85 KiB, fornece as variações de vigor e umidade. Piso, cascas e folhas compartilham as amostras. A largura projetada da folha modera o reflexo na chuva.
- As marcações brancas recebem as sombras do estádio. A pintura analítica de longe usa faixas sem sobreposição em volta das linhas. Para o campo de 68 × 105 m, o teste mediu 1.904 m² de geometria transparente em 320 faixas, contra 7.314 m² do plano anterior. A tinta nas folhas e a malha de perto continuam ativas.
- A torcida usa cachecóis bicolores e reações locais ao lance. A bandeira muda de amplitude com a reação do setor. Só ginásios e arenas noturnas montam os lotes de celulares. Com movimento reduzido ficam as telas de celular e saem os flashes, os saltos e a ola. A equipe de apoio compartilha lotes por modelo em cada lateral.
- A lente diferencia fios estreitos de contornos largos e calibra o limiar de contraste pela luminância local. O filtro de borda reaproveita os vizinhos para traços horizontais e verticais. O caminho temporal continua com correção menor. As redes de quadra filtram as duas direções da trama separadamente. O placar é desenhado depois da correção.

## Reprodução

Em ambiente com o projeto importado e Godot 4.7.2 disponível, execute na raiz do jogo.

```sh
bash tools/run.sh luz25_test
bash tools/run.sh graphics_budget_test
bash tools/run.sh visual23_test
bash tools/run.sh football_crowd_test
bash tools/run.sh arena24_test --ev=fut_m,basq_m --sede=1 --q=2 --hora=tarde
```

Para conferir a imagem use uma pasta de saída existente. Inspecione o arco da grande área na câmera alta, os fios da rede na panorâmica, as sombras de contato em plano baixo, as bandeiras e os reflexos da quadra. Compare também o jogo de dia com o noturno.

```sh
RES=1280x720 bash tools/run.sh --foto arena24_test --ev=fut_m,basq_m --sede=1 --hora=tarde --q=2 --out=C:/temp
RES=1280x720 bash tools/run.sh --foto surface_stability_test --pasta=C:/temp/pisos
RES=1280x720 bash tools/run.sh --foto frame_profile --ev=fut_m --q=2 --sd=420 --partida=78 --start=8 --warm=90 --frames=600 --hz=60
```

No comparativo de tempo, use a mesma resolução, placa, API, versão do motor, parâmetros de execução e estado do cache. Mantenha `--meta=0` para a escala ficar em 100%. O teste sem tela confere a estrutura e não mede GPU, serrilhado em movimento ou tempo de apresentação. A área de pintura em metros quadrados representa a geometria máxima enviada. A fração ocupada na tela depende da câmera.
