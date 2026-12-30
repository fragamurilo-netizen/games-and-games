"""Assa os mapas de sangue e dano (data/corpo3d/sangue.bin) a partir do molde do corpo.
python3 tools/corpo3d/sangue/assar.py [saida.bin]   precisa de numpy, scipy, numba e pillow; leva poucos minutos.
1. mapa.py abre o rosto e o tronco do molde em mapas de posição. 2. rosto.py solta gotas em cada ferida e as faz descer
pela pele (corre.py), em pé e deitado, e desenha corte, roxo e esfolado. 3. tronco.py faz o mesmo do pescoço à cintura.
4. gravar.py junta tudo com reduções que não apagam o filete fino. As provas em imagem ficam em $SANGUE_TMP."""
import os, subprocess, sys
AQUI=os.path.dirname(os.path.abspath(__file__))
saida=os.path.abspath(sys.argv[1]) if len(sys.argv)>1 else os.path.join(AQUI,'../../../data/corpo3d/sangue.bin')
for passo in ('mapa.py','rosto.py','tronco.py','gravar.py'):
    subprocess.run([sys.executable,os.path.join(AQUI,passo)]+([saida] if passo=='gravar.py' else []),check=True)
