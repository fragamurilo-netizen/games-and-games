# Work Day: segunda casa, compra e mudança

Este é o registro da térrea. O próximo imóvel é tratado em [QA do Jardim](QA_HOME_JARDIM_777.md).

Delta privado sobre a integração de 263 arquivos já verificados (Work Day em 77727ca mais operações e casa compacta). Este corte adiciona **só a térrea**, a próxima compra após a compacta. Jardim e mansão não são compráveis nem cenários de fachada. A planta compacta original se mantém idêntica nos dados; não se ampliou a mesma construção com escala.

## Planta e uso

Entrada à direita por uma varanda com pilares, sala em faixa transversal, corredor íntimo com duas portas laterais de verdade, cozinha de serviço, pátio lateral independente. O pátio tem duas ligações praticáveis: a sala de jantar em uma extremidade e a cozinha na outra. O corredor chega ao quarto e ao banho sem atravessar o pátio ou a zona de serviço. A altura, as aberturas, a composição dos cômodos, os materiais de madeira e piso e as posições dos objetos são próprios. A circulação respeita a mobília, os vãos, paredes e cercas. Lia percorre os espaços e usa falas do lugar em que está. TV, sofá, cozinha, banho, cama, corretora e rua usam os IDs do ciclo anterior, sem misturar objetos, moradores ou economia do escritório.

O jogador começa na calçada. Use WASD e E. A corretora está no acesso à rua; sua placa/caixa é um ponto do cenário. O menu diferencia imóvel já possuído, saldo insuficiente, proposta disponível e imóvel não implementado. Pode conferir a proposta sem gastar; é necessário selecionar e confirmar **Comprar e mudar**. Só após confirmar no checkpoint, a casa nova substitui a anterior numa transição breve. A compra não faz o turno dia 4 virar dia 5. Na manhã seguinte, o portão retorna à empresa normal.

Com a renda pessoal de simulação já existente, R$ 14.000 iniciais mais R$ 4.300 por expediente encerrado, a térrea custa R$ 28.000. No ciclo testado: R$ 26.900 ao fim do terceiro expediente, ainda insuficiente; R$ 31.200 no quarto, saldo final de R$ 3.200. O QA fecha trabalho de verdade pela lógica de projetos, prazos e contratos; não injeta saldo, muda preço ou usa o caixa corporativo para a compra. Trata-se da regra atual de renda pessoal do jogo, não de salário/desempenho variável ou modelo financeiro de mercado.

## Save, repetição e orçamentos

- O mesmo checkpoint embarca identidade de campanha/empresa/avatar, estado da casa, projetos, caixa da empresa e relatório. O corte não altera o protocolo de turno, IDs dos projetos, tomadores dos contratos, nem eventos. O gasto debita centavos só do saldo pessoal. Compra repetida e salto de degrau são rejeitados.
- A compacta continua legível em v1. O primeiro imóvel adicional é escrito como envelope v2 para impedir que uma versão anterior com backup v1 restaure a casa antiga automaticamente. A versão atual lê v1 e v2 e não aceita uma térrea disfarçada em v1. O nome histórico do arquivo permanece, assim perfis anteriores continuam localizáveis.
- Falha de escrita deixa as duas coisas de pé: a cena da compacta e seu saldo. Não há teleporte nem novo débito em caso de confirmação repetida. Uma reabertura durante a noite restaura a casa correta na entrada pela rua, com carteira, estado e necessidades (não restaura a coordenada exata do jogador). Depois de dormir e sair pela rua, reabertura na empresa preserva o nível comprado.
- Custos estáticos em QA: 142 instâncias de malha, 1.704 triângulos estáticos e 34 corpos sólidos na térrea, excluindo os dois corpos animados, luzes e indicador. Não medimos FPS, VRAM, sombras ou aparência em GPU/Windows.

## QA com perfis descartáveis

No Godot 4.7.2, importe a cópia isolada. Crie um diretório descartável diferente por empresa. O primeiro processo roda quatro turnos de verdade no Game, caminha na compacta, usa a corretora, força um erro de IO apenas no fixture e compra. O segundo abre a térrea e percorre as portas, objetos e família antes de dormir e voltar. O terceiro reabre na manhã da empresa e confere a propriedade e os projetos. Use os cenários `agencia`, `advocacia` e `atendimento`.

```bash
export QDIR="$(mktemp -d)"
export XDG_DATA_HOME="$QDIR/data" XDG_CONFIG_HOME="$QDIR/config" XDG_CACHE_HOME="$QDIR/cache"
godot --headless --path . --import
empresa=agencia
for fase in acquire reopen morning; do
  godot --headless --path . --fixed-fps 60 -- --tool=qa_home_terrea_777 --empresa="$empresa" --phase="$fase"
done
for fase in full reload; do
  extra=''
  if [ "$fase" = reload ]; then extra=--verify-reopen; fi
  godot --headless --path . --fixed-fps 60 res://tools/home_777_reconstruction_test.tscn -- --company="$empresa" $extra
done
```

Gate esperado: `HOME_TERREA_777` e `HOME_777_CHECKS` com zero falhas, sem `SCRIPT ERROR` nem erros de engine. Estes são testes headless com entradas determinísticas e física do Godot, não um playtest visual nem uma experiência inteira publicada.
