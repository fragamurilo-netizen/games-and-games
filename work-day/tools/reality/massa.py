# Simula muitas temporadas sem tela, em paralelo, e procura padrões artificiais.
# python tools/reality/massa.py N [processos] [args extras: --part=20 --dias=90]
import subprocess, sys, json, collections, statistics as st, os
from concurrent.futures import ThreadPoolExecutor
G=os.environ.get("GODOT","D:/Downloads/MUR-Build/tools/Godot_v4.7.2-stable_win64.exe")
N=int(sys.argv[1]); P=int(sys.argv[2]) if len(sys.argv)>2 else 6; X=[a for a in sys.argv[3:]]
base=1000
for a in X:
    if a.startswith("--base="): base=int(a[7:])
def job(i):
    n=N//P+(1 if i<N%P else 0)
    if n==0: return ""
    try: r=subprocess.run([G,"--headless","--path",".","--","--tool=reality/season_test","--n=%d"%n,"--seed=%d"%(base+i*1000),"--json=1"]+X,capture_output=True,timeout=570)
    except subprocess.TimeoutExpired as e: return (e.stdout or b"").decode("utf8","replace")
    return r.stdout.decode("utf8","replace")+r.stderr.decode("utf8","replace")
with ThreadPoolExecutor(P) as ex: out="\n".join(ex.map(job,range(P)))
D=[json.loads(l[5:]) for l in out.split("\n") if l.startswith("JSON ")]
err=[l for l in out.split("\n") if "SCRIPT ERROR" in l or "NAO TERMINOU" in l or "FALHA" in l]
print("temporadas",len(D),"erros",len(err),collections.Counter(err).most_common(5))
if not D: sys.exit(1)
m=lambda k:[d[k] for d in D]
print("ms médio",round(st.mean(m("ms"))),"| conversas",round(st.mean(m("conv"))),"| confessionário",round(st.mean(m("conf")),1),"| grupos",round(st.mean(m("grupos")),1),"| casais",round(st.mean(m("casais")),2),collections.Counter(m("casais")).most_common(6),"| arcos",round(st.mean(m("arcos")),1))
f=collections.Counter()
for d in D: f.update(d["freq"])
print("interações/temporada:",", ".join("%s %.1f"%(k,v/len(D)) for k,v in f.most_common()))
e=collections.Counter()
for d in D: e.update(d["ev"])
print("sexo do campeão",collections.Counter(m("sexo")),"| idade",round(st.mean(m("idade")),1),"| estratégias vencedoras",collections.Counter(m("estr")).most_common())
T=D[0]["traits"].keys()
lift=sorted(((st.mean(d["traits"][k] for d in D)-st.mean(d["media"][k] for d in D))/0.185*len(D)**.5,k) for k in T)
print("traço do campeão (z):",[(k,round(z,1)) for z,k in lift[:6]],"...",[(k,round(z,1)) for z,k in lift[-8:]])
for k in ("votos_max","lideres","desist","unan","pareja","pop_camp","contr","repet","mentiras","quebras","paredoes_camp"):
    if k in D[0]: print(k,round(st.mean(m(k)),2),"min",min(m(k)),"max",max(m(k)))
