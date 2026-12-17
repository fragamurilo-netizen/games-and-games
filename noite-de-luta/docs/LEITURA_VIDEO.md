# O que observar no replay da 3.0.0

Um bom teste do chute frontal começa alguns quadros **depois** de o pé chegar ao alvo. O joelho precisa voltar a dobrar enquanto a coxa ainda está alta. Quando a sola volta à lona, o quadril cede e o braço já está recuperando a guarda.

O estudo abaixo usa trechos dos dois vídeos enviados pelo jogador. Os tempos são os do arquivo, em minutos e segundos, e não o relógio do round. As observações são qualitativas. A câmera muda de posição, há cortes e parte dos gestos fica escondida. A amostragem não mede forças, ângulos articulares em 3D ou velocidade absoluta.

| Arquivo | Trecho observado | O que aparece | Aplicação ao jogo |
| --- | --- | --- | --- |
| Melhores Momentos UFC 335 | 09:58,5 a 09:59,6 | A perna sobe enquanto os dois ainda estendem as mãos. Entre 09:58,9 e 09:59,1 o joelho começa a voltar, antes do recuo da base. | O frontal recolhe a perna com a coxa alta. A sola muda de inclinação no toque e o apoio recebe a carga na volta. |
| UFC Fights You Need to Watch | 18:04,6 a 18:05,7 | A mão da frente continua no espaço entre os atletas enquanto o corpo junto à grade já está saindo para o lado. O adversário abre a base para acompanhá-lo. | Quem sai da pressão percorre um arco maior. O perseguidor ajusta o passo com um ritmo diferente. |
| Melhores Momentos UFC 335 | 11:56,7 a 11:57,9 | Um atleta recua em diagonal e ajusta a base enquanto o outro conserva o centro. O corte seguinte muda o relógio do round. | Separação entre movimento da dupla e aproximação de um só atleta. O novo ângulo da filmagem foi tratado como outro plano. |
| UFC Fights You Need to Watch | 09:09,8 a 09:13,1 | A distância aumenta e diminui sem uma sequência constante de golpes. O quadro acompanha a dupla e conserva os apoios. | A câmera segue o centro dos quadris, abre quando os apoios se afastam e evita perseguir um punho isolado. |
| Melhores Momentos UFC 335 | 02:06,4 a 02:08,9 | Na grade, o recuo para trás fica limitado. Há pressão no corpo, mudança de nível e perda de apoio. | Referência de inspeção para a transição da sola ao joelho e para o plano da grade. |
| UFC Fights You Need to Watch | 19:43,6 a 19:44,3 | No chute contra a defesa aparecem um som grave de apoio e um ataque curto mais áspero. | Camadas sintetizadas de peso, contato e atrito. A defesa muda a duração e a cor do som. |

As animações são procedurais. O material serviu de referência para o desenho e os testes. Nenhum quadro ou áudio da transmissão foi incorporado ao jogo e nenhum modelo foi retreinado. O palco combina atletas articulados em 2D, iluminação de superfície e projeção em perspectiva. Os planos ainda não permitem uma volta livre de 360° em torno de um corpo 3D.

## Repetir a inspeção

No [Windows](WINDOWS.md), use **Previa.cmd** depois da primeira importação. No terminal com o Godot 4.7.2 disponível, rode o comando abaixo na pasta do jogo.

```sh
godot --path . --resolution 888x600 --script res://tools/previa_luta.gd
```

Com a mesma dupla e os mesmos lances, compare o espaço entre os apoios, a perspectiva do árbitro, as sombras do pé de trás e a projeção do cotovelo mais próximo da câmera. Alterne os planos durante a pausa. O editor carrega o jogo normal com F5.

| Sonda | O que confere |
| --- | --- |
| `broadcast_probe` | Projeção de 240 pontos em quatro lentes e três tamanhos, saída de ângulo, modo de movimento reduzido e posição da mão no contato |
| `sole_contact_probe` | Sola no contato e nos quadros seguintes do chute frontal |
| `strike_path_probe` e `strike_reach_probe` | Distância da luva nas esquivas e alcance das técnicas dos dois lados |
| `limb_probe` e `feet_scan` | Flexão e giro entre quadros, direção dos pés em apoio |
| `regional_impact_probe` | Diferenças de defesa entre lesões em locais distintos e recuperação parcial após uma pausa |
| `som_luta_probe` | Seleção das camadas de som com impactos, desvios e proteção |

As medições de frequência de golpes e quedas têm outra fonte e outra amostra. Consulte a [referência de MMA](REFERENCIA_MMA.md) e a [comparação por estilo](ESTILOS_MMA.md).
