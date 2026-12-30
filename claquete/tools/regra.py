"""Mede cada grupo em processo próprio. O limite é individual e não esconde a última saída."""
import resource
import subprocess
import sys
import time

grupo, _, parte = sys.argv[1].partition(":")
inicio = time.monotonic()
args = ["godot", "--headless", "--path", ".", "--", "--tool=teste", "--so=" + grupo]
if parte:
    args.append("--parte=" + parte)
try:
    codigo = subprocess.run(args, timeout=420).returncode
    estado = "concluído" if not codigo else f"falha de processo ({codigo})"
except subprocess.TimeoutExpired:
    codigo, estado = 124, "tempo esgotado (420 s)"
pico = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
print(f"Grupo {sys.argv[1]} | {time.monotonic()-inicio:.2f} s | pico RSS {pico/1024:.1f} MiB | {estado}")
sys.exit(codigo)
