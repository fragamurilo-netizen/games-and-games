class_name Comando
extends RefCounted
## O que o surfista quer fazer agora. O jogador e a IA preenchem a mesma ficha.

var lado := 0.0        # -1 esquerda .. 1 direita (olhando para o bico)
var peso := 0.0        # -1 peso atrás (curva fechada, freia) .. 1 peso na frente (acelera)
var remar := 0.0       # 0..1
var levantar := false  # ficar em pé / saltar no ar (soltou depois de comprimir)
var tubo := false      # agacha e se encolhe na parede
var furar := false     # joelhinho
var agarrar := false   # segura a borda no ar ou no tubo de costas
var girar := 0.0       # rotação no ar
var sentar := false
var sair := false      # sai da onda por trás
var correr := false
var andar := Vector2.ZERO  # em terra ou nadando, no plano do mundo
var mergulhar := false
var subir := false
var vertical := 0.0           # nado submerso: sobe (+) ou desce (-) para onde a câmera olha
var largar := false           # solta a prancha e mergulha
var tela := Vector2.ZERO      # direção crua na tela, para a câmera
