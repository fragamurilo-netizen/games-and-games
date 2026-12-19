# Work Day: mansão, quarta planta residencial

Delta interno sobre 271 blobs já conferidos: Casa Compacta, Térrea e Jardim, mais operações nas três empresas. A mansão é a quarta e última progressão deste catálogo. Os três planos anteriores e as 132 entradas de eventos permanecem byte-equivalentes nos respectivos dados verificados, sem alteração de outras frentes.

## Planta, objetos e circulação

As duas alas com corredor de fundo formam um U ao redor do pátio central. O portão, varanda e o acesso pela rua seguem o eixo do pátio. Há três aberturas separadas para os espaços internos: ala oeste com sala, banho e quarto; ala leste com cozinha/ilha e sala de jantar; galeria de fundo que se conecta ao corredor íntimo. Bancos, canteiros e espelho d'água estático estruturam a circulação sem fingir portas ou bloquear os vãos. O quarto pode ser alcançado pela ala oeste ou pela galeria. Banho, TV, sofá, refeição, sono, família, corretora e saída mantêm a lógica original, com ancoragens próprias. O ângulo mais amplo da mansão é opt-in pelo dado da planta e não muda a câmera das outras três.

Orçamento estático calculado no Godot: 190 meshes, 2.280 triângulos e 46 sólidos, sem corpos animados, luzes e indicador. Não equivale a FPS, VRAM ou qualidade gráfica verificada. A geometria foi exercitada em física headless; sem captura visual, exportação, Windows ou lançamento.

## Compra e checkpoint

O preço é R$ 151.000 e continua dependente do saldo pessoal, nunca do caixa empresarial. A regra já usada dá R$ 14.000 iniciais e R$ 4.300 pessoais após cada expediente fechado. Mantendo todas as compras na ordem (Térrea R$ 28.000 e Jardim R$ 69.000), o 54º expediente deixa R$ 149.200, abaixo do preço; o 55º deixa R$ 153.500 e R$ 2.500 após confirmar o pagamento da mansão. A regra do jogo não pretende simular salários de mercado, despesas pessoais ou empréstimos.

O mesmo checkpoint grava débito e mudança de imóvel. Antes de completar o commit, a cena anterior continua aberta. Falha de IO e confirmação repetida não debitam duas vezes. O tier da mansão passa a gravar no envelope v4, e os envelopes anteriores continuam legíveis, com versões antigas incapazes de converter silenciosamente a mansão em um imóvel menor. A compra não antecipa o próximo turno. Em caso de falha na gravação da volta, retoma-se a mesma tentativa de abertura da manhã sem repetir avanço ou pagamento. Reabrir durante a noite volta à entrada da casa com estado, carteira, campanha e trabalho preservados; não restaura o metro exato da última posição.

## QA reproduzível, sem perfil pessoal

Rode cada empresa em um novo diretório descartável, com Godot 4.7.2. A etapa de aquisição acelera apenas deslocamentos domésticos repetitivos das casas anteriores por fixture; todos os prazos, falas, contratos, receitas/despesas e passagens de expediente são do Game real, sem injeção de saldo, de trabalho ou de calendário. O teste de geometria do novo imóvel é de cápsula nativa e exige atravessar as aberturas, chegar a cada ação e voltar pela rua. Os erros de escrita são provocados exclusivamente no diretório descartável de QA. Segundo e terceiro processos reabrem o save, fecham a noite e verificam a manhã 56.

```bash
export QDIR="$(mktemp -d)"
export XDG_DATA_HOME="$QDIR/data" XDG_CONFIG_HOME="$QDIR/config" XDG_CACHE_HOME="$QDIR/cache"
godot --headless --path . --import
empresa=agencia # repetir com advocacia e atendimento em outros QDIRs
for fase in acquire reopen morning; do
  godot --headless --path . --fixed-fps 60 -- --tool=qa_home_mansao_777 --empresa="$empresa" --phase="$fase"
done
```

Gate completo requer `HOME_MANSAO_777` com zero falhas nas nove combinações, sem erros de script ou engine. Não confunda teste headless com a experiência inteira testada por uma pessoa.
