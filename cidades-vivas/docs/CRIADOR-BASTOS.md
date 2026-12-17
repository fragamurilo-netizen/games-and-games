# Bastos: criador do protagonista

Abra **Personalizar Bastos** no menu inicial. Escolha um dos três perfis e,
na coluna da esquerda, uma seção. Arraste a figura ou use os botões de giro.
As vistas de corpo, tronco e rosto também podem ser escolhidas manualmente.
Os seletores de cor aceitam um tom livre ou uma amostra da paleta da cidade.

**Salvar e usar perfil** grava os três rascunhos e seleciona o perfil em foco.
**Cancelar**, Esc ou B descarta a sessão inteira, inclusive uma restauração.
Restaurar seção ou perfil afeta só o rascunho escolhido. O menu não inicia
uma partida nem reinicia a história. Essa versão guarda perfis de **aparência**;
o diário e as escolhas de Maré Alta têm seu próprio salvamento.

## O que muda

- O catálogo original de `data/bastos.json` tem 79 ajustes em dez seções. A
  estrutura masculina exibe a barba; a feminina, o busto. São 78 disponíveis
  para cada estrutura. A idade segue a ficha 01, de 25 a 38 anos.
- O sobrenome Bastos, a família, a semente visual e a chave com abridor não
  são editáveis. A chave fica guardada se não houver passador. O chapéu
  recolhe o cabelo sem apagar o corte escolhido.
- A prévia usa a mesma malha local, materiais e esqueleto de HumanBuilder.
  Somente o trabalho mais recente entra na cena. Não há imagem de outro jogo,
  nova textura externa nem geração de arquivo por quadro.
- Ao entrar no jogo, a ficha ativa alimenta a cápsula de colisão, o ator e
  `player.looks`, que Maré Alta consulta para retratos. Os perfis locais
  `user://bastos_v1.json` contêm apenas ajustes permitidos. Sem arquivo
  ou com JSON truncado, vale a ficha original de `data/config.json`.

## Verificação

Na pasta do jogo, após importar com Godot 4.7.2:

```sh
bash tools/ci_run.sh bastos_test --rapido
bash tools/ci_run.sh bastos_test
```

A versão completa também percorre Título → Mundo Livre → jogador na cidade
e confere a consulta de aparência da campanha. O teste usa dados temporários.
Verificar visualmente sob iluminação de rua, nas duas câmeras, no diário e
com controle físico antes de fechar o aceite gráfico.

Continuam fora deste recorte voz, traços, motivações narrativas, tatuagens em
camadas e crescimento com o tempo. Os controles de rosto não correspondem
a todos os previstos no capítulo 3 do GDD.
