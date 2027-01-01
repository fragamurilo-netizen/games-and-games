# Como testar a luta na 4.53

Em **Luta rápida**, escolha uma jaula. Em **Pausa → Comandos da luta**, selecione **Jogo** e **Amador**. Em pé, com as dicas ligadas, o dourado indica uma continuação treinada e o verde mostra uma brecha. Vale para toque, controle e teclado.

## Em pé

**Distância.** Mova com WASD ou o analógico esquerdo. Meça com o jab. Teste o gancho de longe e de perto segurando a direção do rival e apertando a mão da frente. No limite, a luva pode só raspar. Compare a força do direto quando o rival entra e quando recua.

**Um-dois.** Com a esquerda à frente e a direção solta, use U → I (□ → △ no PlayStation, X → Y no Xbox). Na base canhota, inverta. Peça o direto enquanto o jab volta. A sequência treinada ganha tempo se o jab tocar o alvo ou a guarda e houver alcance, equilíbrio e fôlego.

**Aparo.** Aperte Shift (R1 ou RB) pouco antes de um jab ou direto na cabeça. O aparo vale nos primeiros 145 ms da guarda alta. Ao ler **Mão desviada**, peça o direto. Ele sai após a recuperação.

**Cancelamento.** Repita o um-dois. Antes de o direto sair, aperte Shift ou C (guarda baixa, R2 ou RT). Só um novo aperto cancela o golpe em espera. Um golpe já lançado segue até o fim.

**Memória do rival.** Repita retas para provocar uma saída lateral. Insista nos chutes e ele pode encurtar. Após duas guardas baixas, pode buscar a cabeça. Ele observa golpes executados e defesas mostradas. Varie o ataque ou dê uma pausa para quebrar o padrão.

## No chão

- Na meia-guarda por baixo, segure Shift contra o martelo de quem ergueu o tronco. Ao ver **Espaço para sair**, tente raspar (↓), repor (↑) ou levantar (X). No controle, mova o analógico direito para baixo ou para cima, respectivamente, ou clique L3 para levantar. A vantagem vale uma tentativa.
- Perto da grade, faça a ponte com Q + ↑ (L1 ou LB com o analógico direito para cima). Ao ver **Apoio na grade**, tente levantar. Pernas cansadas reduzem o impulso. Por cima, toque o analógico esquerdo para trás e cole o peito para dificultar a saída.
- Na finalização, aperte F ou R3 quando puder trocar a chave. A barra percorre o arco da nova pegada. Mude a direção para corrigir o movimento.

## Comparação com a 4.52

| Ensaio | 4.52 | 4.53 |
|---|---:|---:|
| Ganchos certeiros a 1,06 m | 24/64 | 0/64 |
| Diretos executados quando pedidos logo após o aparo | 0/58 | 58/58 |
| Um-dois executados com pedido 267 a 300 ms antes do fim da recuperação | 0/70 | 70/70 |
| Escolhas de direto com desvio após duas retas, no canto 0 | 0/512 | 86/512 |
| Raspagens após martelos defendidos na meia-guarda | 30/90 | 46/90 |

Usamos as mesmas sementes no Godot 4.7.2. Executar o comando não garante acerto. As provas não medem a latência do aparelho. Para repetir, rode na pasta `noite-de-luta` o seguinte trecho.

```sh
for prova in contato_real resposta_jogo rival_adaptacao grappling_real
do
  godot --headless --path . --script "res://tools/${prova}_probe.gd"
done
```
