"""Onde os scripts leem e gravam. CORPO3D_DIR é a pasta de trabalho (padrão: a pasta temporária do sistema)."""
import os, tempfile
AQUI=os.path.dirname(os.path.abspath(__file__))
JOGO=os.path.normpath(os.path.join(AQUI,'../../..')); REPO=os.path.dirname(JOGO)
DIR=os.environ.get('CORPO3D_DIR',os.path.join(tempfile.gettempdir(),'corpo3d')); os.makedirs(DIR,exist_ok=True)
def em(nome): return os.path.join(DIR,nome)
