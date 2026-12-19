# Work Day · Câmeras, vídeo, RH e convívio
Esta revisão é um delta da candidata C (Wave10 + composição anterior de `claude/work-day-nova-geracao` em `c8dca6a9ced89f63d56eb663bcc027fefc831113`). Não aplica a Campanha alternativa do Claude, não cria um segundo gravador de carreira e não consulta serviços externos.

## Controles e consequências
- **C** gira em torno do chefe; **O** acompanha o chefe de perto. **Esc** volta à gerência. São opções de visualização nas áreas de trabalho: as paredes permanecem erguidas, não há registro de imagens e as ações de chefia não são disparadas pelos controles da câmera. Fora das áreas permitidas e dentro de uma tela modal não entram. Em casa, **O** ainda alterna o ângulo doméstico.
- **F8** alterna Baixa, Média, Alta e Ultra; a opção também existe no menu inicial. O perfil fica no arquivo local de vídeo, separado da campanha. O escritório ajusta escala, AA, malhas e distância de animação, luz/sombras e efeitos adequados ao renderizador. Não transplanta a sequência completa de luz/sol do outro ramo. A casa recebe AA e escala; shaders de casa preservados.
- **RH / H** leva a personagem à sala de RH pela planta do escritório; **H** na sala abre as abas. Anúncio debita a empresa e precisa de mesa; candidatos aparecem na agenda do RH, podem recusar salário e, quando aceitam, só entram no dia combinado. O elenco efetivado participa da folha e reaparece na mesma mesa depois de recarregar. Desligamento requer confirmação e mostra a rescisão calculada no mesmo critério do débito. A edição passa a constar no próximo marco válido do expediente. Candidatos não contratados aparecem numa fila do painel, não como visitas 3D.
- **F** perto de Lia: propõe uma atividade do horário e ambiente, com tempo e necessidades reais. Os quatro imóveis usam a própria planta; não há efeito sem proximidade/visibilidade, nem benefício repetido ao recarregar. O diálogo por **E** e os demais objetos e necessidades continuam. É o convívio com a integrante da família já existente, não filhos/pets adicionados.

## Guarda de estado
Calendário, escritório, trajeto e casa seguem o gravador transacional Wave10. As versões 1 a 4 continuam legíveis; o envelope 5 indica um RH com registros. Não abra uma campanha v5 numa distribuição anterior que não conhece o RH. O estado de contratação/mesa/salário e o RNG do RH são restaurados antes dos Workers. Fechar o turno e repetir uma confirmação com falha não debita ou paga de novo. O ponto de viagem da parada até o imóvel mantém a transição Wave10; não virou um percurso contínuo a pé dirigível.

## QA
No diretório deste jogo, com Godot 4.7.2 e perfil de teste descartável (por exemplo, um diretório diferente em `XDG_DATA_HOME` no Linux):
- `--headless --fixed-fps 60 --path . -- --tool=qa_view_hr --empresa=agencia --phase=view`; depois `hr` e `reopen` no mesmo perfil. Repetir nas outras empresas com novo perfil.
- `--tool=qa_household_four --phase=play` testa visita e atividade pelos quatro imóveis (crédito como fixture, apenas no teste).
- `--tool=qa_four_one_campaign --phase=close` e, no mesmo perfil de teste, `stop`, `sleep`, `morning` cruzam os sistemas no mesmo save em processos distintos. `atendimento` e `advocacia` usam seus próprios perfis de teste.
- Os testes automatizados não substituem benchmark de GPU e teste físico no Windows.
