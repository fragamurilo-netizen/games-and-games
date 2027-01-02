# Interface e direção de arte

Desde a 4.63.0 os menus seguem a linguagem de cartaz e fita: as peças, as regras e o que não entra estão em
[INTERFACE_CARTAZ.md](INTERFACE_CARTAZ.md). Este arquivo guarda as referências esportivas e a conferência visual.

## A leitura da tela

As referências esportivas são a [capa do UFC Brasil](https://www.ufc.com.br/), os [eventos](https://www.ufc.com.br/events) e os [rankings](https://www.ufc.com.br/rankings). A informação que identifica a luta vem primeiro. Quem luta, onde, quando e qual é a próxima ação precisam continuar legíveis em 390 × 844 e em 1280 × 720. As telas do jogo têm navegação própria, com foco e atalhos no PC.

- **Capas.** O menu do mundo real usa as [fotografias de acervo](../assets/ui/menu/FONTES.md). A área escura que recebe os comandos fica fora do rosto. A capa fictícia tem tratamento, personagens e identidade próprios. Para testar a diferença, volte ao menu depois de trocar de mundo.
- **Eventos.** A próxima luta principal dá título à noite. A hierarquia de data, praça e organização se repete na agenda. Quando falta um confronto confirmado, a cidade pode identificar o evento. Confira uma revanche, um card numerado e uma noite regional.
- **Rankings.** Verifique o campeão, os números das posições e as mudanças de classificação. Teste a alternância entre categorias, peso por peso masculino e feminino e a abertura de uma ficha. O nome e o cartel precisam continuar juntos ao trocar de coluna no PC.
- **Ficha.** Um atleta tem uma identidade durante a carreira. Nomes, equipe, adversários e cartel levam a páginas do próprio jogo. A documentação de pesquisa e os créditos ficam separados das informações esportivas.
- **Acabamento.** Reserve vermelho para a ação, para o estado selecionado e para o canto. Evite enfeites repetidos acima dos painéis. Use distância, tamanho da letra e alinhamento para agrupar dados. Confirme o foco por teclado e os rótulos tocáveis depois de cada mudança.
- **Retratos.** Em **Opções → Retratos**, toque na imagem ou no botão **Realista** ou **2D**. A ficha continua a mesma. O primeiro estilo usa a foto local quando disponível e admite os retratos de estúdio dos personagens. Atletas sem foto podem receber a ilustração do jogo. A escolha de estilo afeta os retratos dos atletas e preserva a biblioteca de fotos, o editor de imagens e as capas. O tipo de transmissão da luta é independente.

## Conferência a cada revisão

Execute na pasta do jogo. O primeiro comando testa os painéis, as arenas, a torcida, o contato, as diferenças de guarda e as preferências de interface. Os demais geram capturas com o renderizador de compatibilidade para inspeção. Cada execução usa um perfil vazio.

```sh
bash tools/ci_transmission.sh
for runner in interface_regression_runner ranking_event_layout_runner studio_pose_runner grooming_pairs_runner
do
  for modo in celular pc
  do
    pasta="$(mktemp -d)"
    tela=390x844
    extra=""
    if [ "$modo" = pc ]
    then
      tela=1280x720
      extra=--pc
    fi
    echo "$runner $modo $pasta"
    XDG_DATA_HOME="$pasta" XDG_CONFIG_HOME="$pasta" godot --resolution "$tela" --script res://tools/design_shots.gd -- --runner="$runner" --out="$pasta" $extra
  done
done
```

No Linux sem monitor, use `xvfb-run -a` antes do comando do Godot. Compare as imagens no tamanho de uso e em ampliação. Confira os recortes em torno da orelha e do maxilar, a ligação do pescoço com as clavículas, as luvas e a mão no cinturão. Retorne à tela anterior com o botão Voltar e confira se a opção escolhida continua ativa ao reabrir o jogo.
