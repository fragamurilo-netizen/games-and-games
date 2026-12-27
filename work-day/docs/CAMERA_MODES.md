# Câmeras do Work Day

A vista inicial continua gerencial. Na barra inferior, escolha **Gerencial**, **Terceira pessoa** ou **Primeira pessoa**. V alterna entre elas. Durante o uso de um móvel, Esc cancela a ação. Pressione Esc novamente para voltar à gerência.

- Na **vista gerencial**, WASD ou as setas deslocam a câmera. Gire com o botão direito ou as teclas `[` e `]`. Arraste com o botão do meio e aproxime com a roda. Use E para interagir com móveis.
- **Terceira pessoa:** siga o chefe, gire com o botão direito e ajuste o afastamento pela roda. WASD/setas pedem trajetos curtos usando a mesma navegação do clique. Parede encurta o braço da câmera e a distância se recupera ao liberar a passagem.
- **Primeira pessoa:** câmera na altura dos olhos, com ajuste ao sentar/levantar, sem colocar o modelo do chefe na frente da lente. Mova o mouse para olhar; clique no centro para selecionar. Tab solta ou recaptura o cursor e botão direito recaptura. Quando solto, clique no HUD normalmente. WASD/setas usam a navegação do escritório.
- Eventos, menus modais e o editor liberam o cursor. O mouse não é recapturado sozinho ao fechar um modal. A câmera não altera o relógio, nem cancela uma ação do chefe em andamento.

Nas câmeras próximas as paredes não são recortadas. A detecção de obstáculo usa a planta e a área ocupada pelos móveis do escritório (as malhas do cenário são agrupadas, sem corpos físicos); ela não é um colisor exato por triângulo. Impacto de leitura dos menus, recorte visual fino e sensibilidade percebida ainda precisam de revisão em uma execução gráfica.

Segure **Shift** para correr a pé ou use **Shift + clique** no chão na visão gerencial. Em casa, **V** alterna entre as duas câmeras do personagem. **Tab** abre a planta e volta à caminhada. O mouse gira a câmera e a roda ajusta a distância em terceira pessoa.

## Validação automatizada

```sh
godot --headless --path work-day --import
godot --headless --path work-day -- --tool=running_test
godot --headless --path work-day -- --tool=first_person_view_test
godot --headless --path work-day -- --tool=home_play_test
godot --headless --path work-day -- --tool=camera_regression --empresa=agencia
godot --headless --path work-day -- --tool=camera_regression --empresa=advocacia
godot --headless --path work-day -- --tool=camera_regression --empresa=atendimento
```

O teste usa Game e HUD reais, passa por três botões, atalhos, cursor, modal, recorte, obstáculos, ponto de mira, relógio 20x/pausa e recuperação do enquadramento inicial. Não grava saves. Não é inspeção visual.
