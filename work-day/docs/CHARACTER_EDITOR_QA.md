# Editor de funcionários: medidas, formas e comparação
Base de código do editor: `1b363e724d8bc8b79a09ce072fac9294856c12b0`. Godot 4.7.2.
## Uso
- **Corpo → Medidas:** altura em cm, peso estimado em kg. Mudar a altura conserva a massa estimada se a nova combinação couber na faixa do modelo. Fora dela é limitado à combinação mais próxima. É estimativa de jogo baseada na composição, não recomendação de saúde.
- **Contornos e definição:** tórax, busto, quadril, glúteos e grupos de definição têm controles próprios e não mudam o valor em kg. A roupa é gerada sobre as mesmas proporções; os controles não editam uma peça separadamente.
- **Rosto e cabelo:** 25 controles organizados por região, com enquadramento próximo. Os três presets mexem apenas em um subconjunto do contorno. Pintura, cabelo, marcas e outros genes ficam onde estavam.
- **Ver original:** comparação reversível sem mudar a ficha ou salvar. **Guardar/restaurar rascunho visual** vale durante a edição aberta e não grava no elenco. **Salvar** continua gravando o NPC por empresa e ID como antes.
- A prévia agrupa eventos de ajustes por 190 ms, constrói fora da thread principal e descarta uma construção obsoleta sem colocá-la no palco. Mantém as sete abas e repõe o foco no teclado após reconstruir controles.
## Validação
```sh
godot --headless --path work-day --editor --import --quit
godot --headless --path work-day -- --tool=character_editor_test
godot --headless --path work-day -- --tool=work_day_integration_test --empresa=agencia --qa-save
```
Use HOME/XDG descartáveis para a última opção e repita com `advocacia` e `atendimento`.
- 435 verificações de editor e 24 malhas em extremos, com dois perfis adultos por empresa. Mantidos pesos normalizados, rig com 60 ossos, duas superfícies e dados legados; comparação, preset e rascunho testados.
- No teste combinado, o editor usa também o patch de geometria/LOD do mesmo commit-base. Nenhum botão/rota da tela de escolha do protagonista, câmera do jogo, simulação ou formato de save foi alterado por este delta.
- Não foi feito teste visual Forward+ em janela nem medição de FPS. Ainda deve ser conferida a roupa em pose sentada e ao caminhar com as combinações extremas, pele/tecido em contraluz, e navegação real por mouse/teclado em diferentes resoluções. Malha e pesos válidos não provam ausência de interpenetração em todos os ângulos.
