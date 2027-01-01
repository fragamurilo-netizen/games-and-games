"""Bases dos vídeos, com os instrumentos do jogo. DUR=n python3 bed.py sons saida.wav FORMA  (uma letra por 2 s: a b c d x)"""
import sys; sys.path.insert(0,'/home/user/games-and-games/claquete/tools/marca')
forma=sys.argv[3]
from estudio import *
from estudio import _c
TEMA=[(0,1.0,7),(1.0,0.5,5),(1.5,0.5,3),(2.0,1.5,0),(3.5,0.5,3),(4.0,1.0,5),(5.0,1.0,7),(6.0,2.0,5)]
for i,k in enumerate(forma):
    t=i*2.0
    if i==0: pancada(0)
    if k=='a': compasso(t,pizz=0.28,grave=0.5,tique=0.18,bat=0.6)
    if k=='b': compasso(t,piano=0.2,pizz=0.26,grave=0.56,tique=0.16,bat=0.9,cordas=0.045)
    if k=='c': compasso(t,piano=0.24,pizz=0.24,grave=0.6,tique=0.16,bat=1.0,cordas=0.06,metal=0.12,coro=0.08)
    if k in 'bc' and i%4==1: melodia(t,TEMA[:4] if i+2>len(forma) else TEMA,0.09)
    if k=='x':
        pancada(t,1.2); naipe(t,3.2,[-12,0,4,7,12],0.08,2600,0.04,0.8); [toca('metais',t,D(q)+12,0.34,0,0.6) for q in (0,4,7,12)]; toca('sino',t+0.5,14-12,0.15,0.2,0.8); toca('sino',t+0.75,21-12,0.15,-0.2,0.8)
    if i and forma[i-1]!=k and k!='x': pancada(t,0.7); toca('sopro',t-0.2,0,0.25)
fecha()
