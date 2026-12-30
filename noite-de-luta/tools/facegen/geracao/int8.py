"""Transformer em int8 para máquinas sem AMX (VNNI): escala por fila (token) na entrada e equalização por canal medida em duas imagens."""
import torch, os, warnings
warnings.filterwarnings("ignore")
torch.backends.quantized.engine = "onednn"
FORA = ("embed", "modulation", "norm_out", "time", "guidance")
class Lin(torch.nn.Module):
    """bf16 guardado, fp32 na conta; mede o maior valor de cada canal depois da escala por fila."""
    def __init__(s, l, mede): super().__init__(); s.w = l.weight.data; s.b = l.bias; s.c = torch.zeros(l.in_features) if mede else None
    def forward(s, x):
        x = x.float()
        if s.c is not None:
            q = x.reshape(-1, x.shape[-1]); q = q / q.abs().amax(-1, keepdim=True).clamp_min(1e-6)
            s.c = torch.maximum(s.c, q.abs().quantile(.999, 0) if q.shape[0] < 3000 else q.abs().amax(0))
        return torch.nn.functional.linear(x, s.w.float(), None if s.b is None else s.b.float())
class Lin8(torch.nn.Module):
    def __init__(s, w, c):
        super().__init__(); w = w.float(); c = c.clamp_min(c.max() * 1e-3).sqrt(); s.i = 1 / c
        w = w * c; e = w.abs().amax(1).clamp_min(1e-8) / 127
        q = torch.quantize_per_channel(w, e.double(), torch.zeros(w.shape[0], dtype=torch.long), 0, torch.qint8)
        s.p = torch.ops.quantized.linear_prepack(q, None)
    def forward(s, x):
        x = x.float() * s.i; k = x.abs().amax(-1, keepdim=True).clamp_min(1e-6)
        return torch.ops.quantized.linear_dynamic(x / k, s.p, False) * k
def percorre(m):
    for nome, f in list(m.named_modules()):
        for k, c in list(f.named_children()): yield f, k, f"{nome}.{k}", c
def prepara(m, arq):
    """Com a medida pronta, já troca por int8. Sem ela, devolve a função que troca depois de medir."""
    C = torch.load(arq) if os.path.exists(arq) else None
    for f, k, n, c in percorre(m):
        if isinstance(c, torch.nn.Linear):
            fora = any(t in n for t in FORA)
            if fora or C is None: setattr(f, k, Lin(c, not fora))
            else: setattr(f, k, Lin8(c.weight.data, C[n]))
            del c
    for p in list(m.parameters()): p.data = p.data.float()
    if C is not None: return None
    def fecha():
        C = {n: c.c for f, k, n, c in percorre(m) if isinstance(c, Lin) and c.c is not None}; torch.save(C, arq)
        for f, k, n, c in percorre(m):
            if isinstance(c, Lin) and n in C: setattr(f, k, Lin8(c.w, C[n])); c.w = None
    return fecha
