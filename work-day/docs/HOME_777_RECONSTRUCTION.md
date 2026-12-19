# Work Day: casa reconstruída em 77727ca

Este é o registro do primeiro corte da casa, antes de integrá-la ao Game. Para a composição atual com as operações e o novo checkpoint compartilhado, veja [QA da casa integrada](QA_HOME_OPERACOES_777.md).

Corte privado de código. **Reconstrução funcional, não recuperação byte a byte** do pacote combinado perdido. O jogo original não recebeu o hook. Sem assets externos, alteração de Game/OfficeSim/HUD, export ou aprovação gráfica. Uma das quatro casas é explorável neste corte: a compacta, com entrada da rua, cozinha, dormitório, banheiro, sala e saída para o quintal. Os outros imóveis aparecem como indisponíveis, não como compra falsa.

- Mundo 3D separado por SubViewport; colisão nativa, vãos reais, corpos já usados no Work Day e câmera de dois ângulos. WASD anda, O muda ângulo, E usa o alvo próximo. Um alvo não funciona fora da distância útil ou através de um sólido. Os cenários usam medidas aproximadas em metros; não há passagem sem colisão.
- Banho, TV, sofá, jantar, conversa e dormir alteram necessidades e/ou tempo, com retorno visível no HUD. A conversa única por noite depende da rotina da Lia. Ela atravessa cozinha/porta/quintal pelo mesmo cenário, preservando sua pessoa. Dormir pede confirmação e chega a 07h30, antes de liberar a volta pelo portão.
- A casa apenas recebe um pagamento pessoal informado pelo host, guarda centavos e nunca toca o caixa empresarial. Nova tentativa de abrir a mesma noite não repete o pagamento; a escrita deve completar antes de publicar o estado novo. Backup válido recupera escrita parcial e save mais novo não é sobrescrito. Compatibilidade de filesystem e render do Windows ainda não foram medidas.
- Autoridade única da persistência residencial: módulo `home_reconstruction.gd`, esquema 1. Não serializa objetos do Godot nem estados do OfficeSim. O arquivo da casa não constitui um save da empresa. A compacta tem caminho atual de progresso; os três preços são rascunhos de valores, não economia balanceada.

## Contrato de composição (ainda sem hook no Game publicado)

1. Preparar `Flow` por empresa após montar o host. Passar aparência e sexo do protagonista adulto; adicionar o CanvasLayer diretamente a um nó que continue processando quando o host pausar a simulação. Conferir `prepare(company_id, appearance)` e o resultado; não ignorar erro de save.
2. Um só callback de `hud.next_day_request`. No relatório fechado, bloquear a interação do escritório, persistir o checkpoint de escritório fechado se ele estiver disponível e abrir a noite por `enter_after_report(sim.day, int(sim.hour * 60.0), personal_payout_cents)`. Se a hora do escritório não estiver em horas decimais, passar explicitamente o minuto do relógio no contrato. Enquanto a casa estiver ativa, bloquear navegação e atalhos do escritório; não desativar o CanvasLayer residencial. No erro preserve o relatório, não avance simulação ou salário. O modo v1 não deve coexistir com outra rotina de pagamento doméstico.
3. Conectar **um** consumidor a `morning_departure(expected_day)`. Só chamar `sim.next_day()` quando `sim.day_over` e `sim.day + 1 == expected_day`; se o save de escritório já registrou a manhã esperada, não chamar novamente. Após o checkpoint de manhã confirmado no escritório, chamar `office_checkpoint_ack(expected_day)` e restaurar entrada do escritório. Em erro de checkpoint, não esconda a casa; `release_departure(code)` libera a tentativa. Em uma nova tentativa do mesmo processo, detectar a manhã já avançada antes de operar de novo.
4. Após fechar o processo de jogo, só retomar a casa se houver estado de escritório reiniciável para esse mesmo dia (noite já fechada), ou a manhã esperada já persistida. É preciso verificar a identidade de campanha antes de ligar o módulo em produção: o recorte v1 guarda por empresa, não por slot/sexo. Propagar um identificador de campanha comum aos dois saves e reconciliar por dia/fase. Não fazer o save residencial gravar escala, tarefas, contratos ou caixa do escritório e não reiniciar a campanha silenciosamente.
5. Guard de tela: não instanciar a casa na criação de personagens, no elevador ou durante eventos do expediente. Caso falte integração persistente real nas demais empresas, manter o módulo opt-in privado; o jogo original continua sem o hook.

## Próximo corte: três plantas, não variações de escala

| Imóvel | Partido e rota | Vida cotidiana e usos |
| --- | --- | --- |
| Compacta (implementada) | 8 × 7 m, cozinha central e quartos laterais; corredor contínuo entre calçada e quintal. | Jantar simples, sofá perto da entrada, quarto reservado, caixa de correio como corretora e encontro no quintal. |
| Térrea | Entrada pela varanda deslocada; corredor lateral atrás da sala até a suíte; corredor de serviço e saída alternativa pela varanda. | Mesa familiar entre copa e pátio lateral; banheiro e quarto sem atravessar a cozinha; receber alguém no banco da varanda. |
| Com jardim | Planta em L: uma ala íntima, uma de convívio, pátio útil no vão. Rotas independentes pelo corredor interno e pela saída atrás da cozinha. | Refeição com vista para jardim; rotina muda entre sala de dentro e horta/quintal; caixa de correio na entrada, varanda com destino próprio. |
| Mansão | Planta em U, pátio central, galeria e alas de descanso e serviço. Duas rotas entre alas; não uma sala enorme escalada. | Sala de estar/TV distinta da área de recepção, suíte com banheiro realmente acessível; locais domésticos distribuídos em zonas para a família, sem teleportes. |

Os três planos devem ser validados antes de liberar a próxima compra: móveis com alvos no lado livre, corredor ≥ 1,1 m, collider integral, portas nos dois eixos, saída e rota em torno da casa, sete ações/serviços atuais, compra com dinheiro pessoal, retorno sem repetir pagamento. Não remover a casa atual durante a compra: concluir transição no retorno/fade ou no próximo fim de expediente, com `tier` persistente e cena remontada apenas após commit. Não elevar o padrão gráfico sem comparação GPU; budget inicial 35–45 sólidos e materiais reaproveitados na maior planta.

## QA

A cena de ferramenta `res://tools/home_777_reconstruction_test.tscn` usa `OfficeSim` oficial com perfil descartável e liga o callback explicitamente, não a UI oficial do jogo. Não use o argumento `--script` para esse teste: no Godot 4.7.2 ele não resolveu DB/autoload em scripts compilados antes da árvore. Rodar da raiz da cópia, com Godot 4.7.2:

```bash
set -e
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --import
for company in agencia advocacia atendimento; do
  godot --headless --path . --fixed-fps 60 res://tools/home_777_reconstruction_test.tscn -- --company="$company"
  godot --headless --path . --fixed-fps 60 res://tools/home_777_reconstruction_test.tscn -- --company="$company" --verify-reopen
done
```

O primeiro processo por empresa força o fechamento oficial do expediente no fixture e dirige uma cápsula com velocidade normal para alcançar objetos; não é um playtest humano nem uma jornada natural completa. O segundo reabre o save em outro processo. A validação cobre layout/colisão, ações, estados, erro de disco simulado por diretório ausente, save truncado no fixture e callback de retorno. Não mede FPS/VRAM/reprodução audiovisual. Procure `HOME_777_CHECKS` com última coluna zero e ausência de `SCRIPT ERROR`/erros de engine.
