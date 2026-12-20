# Elevador

No escritório, vá ao hall e use **Entrar no elevador**, ou pressione **L** para encaminhar o chefe a pé até o hall. Quando já estiver perto, L chama a cabine. Escolha o **1º andar**, o **Térreo** ou o **Estacionamento** depois de embarcar. Na cabine, **Sair neste andar** cancela o destino sem tirar o personagem dali.

Os andares têm planta e caminhos próprios. Você pode andar pelo piso e voltar à cabine com L para escolher o escritório. A empresa, o personagem e a câmera mantêm seu estado durante a viagem. O expediente continua se não estiver pausado. A equipe do escritório não segue o chefe automaticamente para os outros andares. Ações com pessoas e mesas do escritório exigem voltar até lá. Não há veículo dirigível neste recorte.

Se estiver aguardando um café, conclua ou cancele o pedido antes de viajar. Em diálogos modais, responda ao evento antes de escolher outro destino. Enquanto a cabine se desloca, as portas se fecham antes da troca de piso.

## Praça das Oficinas

No térreo, clique na fachada para ir até o comércio. Perto do destino, use **E**. Experimente a fonte, o café e o terminal. Há pessoas atendendo nos balcões, trânsito e pedestres. Cada empresa tem suas próprias vitrines e cores no mesmo traçado do bairro. A visita pode voltar à pauta de uma reunião. Para retornar, vá ao elevador e use **L**.

## Verificação

```sh
godot --headless --path work-day --import
godot --headless --path work-day -- --tool=street_test
godot --headless --path work-day -- --tool=elevator_regression --empresa=agencia
godot --headless --path work-day -- --tool=elevator_regression --empresa=advocacia
godot --headless --path work-day -- --tool=elevator_regression --empresa=atendimento
```

O teste percorre escritório → 1º andar → estacionamento → escritório, valida aproximação pela porta real, caminhada nos andares, sinais do painel, relógio, retorno ao mesmo elenco e manutenção dos modos de câmera. Não é revisão visual nem teste manual em Windows.
