# Animações de captura

`ual.bin` e `ual.json` vêm da Universal Animation Library (versão Standard gratuita) do Quaternius,
licença CC0 1.0 (https://quaternius.com/packs/universalanimationlibrary.html). Cópia em glTF usada:
https://github.com/J-Ponzo/gltf-universal-animation-library (CC0).

Gerados por `tools/content/gerar_mocap.py <AnimationLibrary_Godot_Standard.gltf>`: para cada clipe e
quadro (30 por segundo), o giro de cada osso de origem no mundo em relação ao descanso e a direção de
descanso de cada osso. `scripts/actors/mocap.gd` (MocapClips) encaixa isso em qualquer corpo do jogo.

Clipes: parado, falando, andar, andar_formal, trote, sentado, sentado_falando, sentar, levantar,
mexer, pegar_mesa, empurrar, consertar_ajoelhado. Em uso hoje: parado e falando (tronco, braços,
cabeça e dedos), andar e andar_formal (corpo inteiro).
