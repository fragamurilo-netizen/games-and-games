# Elevador

No escritório, vá ao hall e use **Entrar no elevador**, ou pressione **L** para encaminhar o chefe a pé até o hall. Quando já estiver perto, L chama a cabine. Escolha o **1º andar** ou **Estacionamento** depois de embarcar. Na cabine, **Sair neste andar** cancela o destino sem tirar o personagem dali.

Os dois andares têm planta e caminhos próprios. Você pode andar pelo piso e voltar à cabine com L para escolher o escritório. O mesmo chefe retorna; trocar de andar não reinicia a empresa nem a câmera. O expediente continua se não estiver pausado. A equipe do escritório não segue o chefe automaticamente para os outros andares. Ações com pessoas e mesas do escritório exigem voltar até lá. Não há veículo dirigível neste recorte.

Se estiver aguardando um café, conclua ou cancele o pedido antes de viajar. Em diálogos modais, responda ao evento antes de escolher outro destino. Enquanto a cabine se desloca, as portas fecham; o piso só troca sob essa transição.

## Gate automatizado

```sh
godot --headless --path work-day --import
godot --headless --path work-day -- --tool=elevator_regression --empresa=agencia
godot --headless --path work-day -- --tool=elevator_regression --empresa=advocacia
godot --headless --path work-day -- --tool=elevator_regression --empresa=atendimento
```

O teste percorre escritório → 1º andar → estacionamento → escritório, valida aproximação pela porta real, caminhada nos andares, sinais do painel, relógio, retorno ao mesmo elenco e manutenção dos modos de câmera. Não é revisão visual nem teste manual em Windows.
