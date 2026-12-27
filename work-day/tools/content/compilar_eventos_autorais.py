"""Validador e compilador de cenas autorais. Não executa expressões do Godot em Python."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent / "eventos_autorais"
HOURS = {
    "abre": [8.5, 10.75], "manha": [9, 11.95], "almoco": [12, 13.45],
    "tarde": [13.5, 17.9], "fecha": [16.5, 19], "dia": [9, 18.5],
}
GLOBAL = set("hora dia dinheiro estilo n media_humor media_estresse media_satisfacao projetos atrasados reputacao almoco expediente".split())
STATE = set("humor estresse energia motivacao satisfacao respeito medo simpatia bexiga fome social".split())
TRAITS = set("ambicao disciplina sociabilidade empatia temperamento orgulho etica lealdade romantismo excessos".split())
PERSON = GLOBAL | STATE | {"t_" + x for x in TRAITS} | set(
    "habilidade atracao caso recusou queixas assedio idade salario segredo segredos chefe_perto prazo hora_extra amigos crush".split()
)
PAIR = {"amizade_ab", "atracao_ab", "atracao_ba"}
COMPANIES = {"agencia", "advocacia", "atendimento"}
CUES = {"atento", "apreensivo", "aliviado", "discorda", "surpreso", "explica", "idea", "weigh", "stop", "hesitate"}
EFFECT_LIMITS = {"dinheiro": 6000, "reputacao": 5, "estilo": 5, "prazo": 2, "progresso": 8}


def _formula(src, names):
    if not src:
        raise ValueError("fórmula vazia")
    identifiers = set(re.findall(r"[a-z_][a-z_0-9]*", src))
    invalid = identifiers - names - {"and", "or", "not", "true", "false"}
    if invalid or not re.fullmatch(r"[a-z_0-9 .()<>!=+*/-]+", src):
        raise ValueError(f"variáveis de fórmula inválidas: {sorted(invalid)}")
    return src


def _effects(src, roles):
    out = []
    seen = set()
    for token in src.split():
        key, value = token.split("=", 1)
        target, stat = key.split(".", 1)
        if key in seen:
            raise ValueError("efeito repetido: " + key)
        seen.add(key)
        if target == "G" and stat in EFFECT_LIMITS:
            v = float(value)
            if not 0 < abs(v) <= EFFECT_LIMITS[stat]:
                raise ValueError("efeito financeiro/operacional fora da faixa: " + key)
            if stat == "prazo" and v != int(v):
                raise ValueError("prazo deve ser dias inteiros")
            out.append({stat: int(v) if v == int(v) else v})
        elif target == "ab" and stat == "amizade" and set(roles) == {"a", "b"}:
            v = float(value)
            if not 0 < abs(v) <= 12:
                raise ValueError("mudança de amizade fora da faixa")
            out.append({"relacao": ["a", "b"], "amizade": v})
        elif target in (set(roles) | {"todos"}) and stat in STATE:
            v = float(value)
            if not 0 < abs(v) <= 15:
                raise ValueError("mudança de estado fora da faixa")
            out.append({"alvo": target, "estado": {stat: v}})
        elif target in roles and stat == "consequencia" and value in {"sai_cedo", "revela_vida"}:
            out.append({"alvo": target, "consequencia": value})
        elif target in roles and stat == "salario" and 0 < float(value) <= 0.05:
            out.append({"alvo": target, "salario": float(value)})
        else:
            raise ValueError("efeito ou alvo não suportado: " + key)
    if not out:
        raise ValueError("escolha sem consequência simulada")
    return out


def _fields(row, count):
    parts = [x.strip() for x in row.split("|")]
    if len(parts) != count or not all(parts):
        raise ValueError(f"esperava {count} campos preenchidos")
    return parts


def _check_placeholders(text, roles):
    allowed = {"empresa"} | {role + suffix for role in roles for suffix in ("", "_nome", "_cargo")}
    used = set(re.findall(r"\{([^}]+)\}", text))
    if used - allowed or text.count("{") != text.count("}"):
        raise ValueError("marcador de personagem ou empresa inválido")
    if len(text) > 450:
        raise ValueError("texto excede 450 caracteres")


def from_packs():
    events = []
    ids, titles, contexts = set(), set(), set()
    for path in sorted(ROOT.glob("*.wd")):
        source = path.read_text(encoding="utf-8").splitlines()
        scopes = [line.split("=", 1)[1].strip() for line in source if line.startswith("# empresa=")]
        if len(scopes) > 1 or any(scope not in COMPANIES for scope in scopes):
            raise ValueError(f"{path.name}: filtro de empresa inválido")
        lines = [(n, s.strip()) for n, s in enumerate(source, 1)
                 if s.strip() and not s.lstrip().startswith("#")]
        # O cabeçalho de pacote preserva a gramática de duas escolhas dos volumes anteriores.
        counts = [line.split("=", 1)[1].strip() for line in source if line.startswith("# escolhas=")]
        if len(counts) > 1 or any(n not in {"2", "3"} for n in counts):
            raise ValueError(f"{path.name}: número de escolhas inválido")
        count = int(counts[0]) if counts else 2
        record = "# memorias" in source
        if len(lines) % (count + 1):
            raise ValueError(f"{path.name}: cada evento precisa de cabeçalho e {count} escolhas")
        for i in range(0, len(lines), count + 1):
            line, header = lines[i]
            try:
                eid, turn, gate, a, b, cue, title, text = _fields(header, 8)
                if not re.fullmatch(r"wdx_[a-z0-9_]+", eid) or eid in ids:
                    raise ValueError("ID inválido/duplicado")
                if title.casefold() in titles or text.casefold() in contexts:
                    raise ValueError("título ou situação repetidos")
                if turn not in HOURS:
                    raise ValueError("período inexistente")
                roles = {}
                if a != "-":
                    roles["a"] = _formula(a, PERSON)
                if b != "-":
                    if "a" not in roles:
                        raise ValueError("papel b sem a")
                    roles["b"] = _formula(b, PERSON | PAIR)
                _check_placeholders(title, roles)
                _check_placeholders(text, roles)
                choices = []
                for ii in range(1, count + 1):
                    option, response, fx = _fields(lines[i+ii][1], 3)
                    _check_placeholders(option, roles)
                    _check_placeholders(response, roles)
                    effects = _effects(fx, roles)
                    if record:
                        effects.extend({"alvo": role, "lembrar": response} for role in roles)
                    choice = {"texto": option, "resultado": response, "efeitos": effects}
                    cost = -sum(min(e.get("dinheiro", 0), 0) for e in effects)
                    if cost > 0:
                        if ii == count:
                            raise ValueError("opção final deve ser disponível sem caixa")
                        choice["requer"] = f"dinheiro >= {cost / 1000:g}"
                        if count == 3:
                            choice["texto"] += " (R$ " + f"{cost:,}".replace(",", ".") + ")"
                    for other in choices:
                        prior = [f for f in other["efeitos"] if "lembrar" not in f]
                        if (choice["texto"] == other["texto"] or response == other["resultado"]
                                or [f for f in effects if "lembrar" not in f] == prior):
                            raise ValueError("opções não têm consequências distintas")
                    choices.append(choice)
                if any("prazo" in f or "progresso" in f for c in choices for f in c["efeitos"]):
                    gate += " and projetos > 0" if "projetos" not in gate else ""
                e = {"id": eid, "titulo": title, "texto": text, "tipo": "evento", "chance": 0.0021,
                     "cooldown": 35, "lote": "social_v1", "horario": HOURS[turn], "condicao": _formula(gate, GLOBAL),
                     "papeis": roles, "escolhas": choices}
                if scopes:
                    e["empresa"] = scopes
                if cue != "-":
                    kind, actor, toward, *reply = cue.split(":")
                    allowed = set(roles) | {"chefe"}
                    if kind not in CUES or actor not in allowed or toward not in (allowed | {"-"}) or actor == toward:
                        raise ValueError("cue ou papel inválido")
                    e["cue"] = {"actor": actor, "kind": kind}
                    if reply:
                        if len(reply) != 1 or toward == "-" or reply[0] not in CUES:
                            raise ValueError("resposta ou interlocutor inválido")
                        e["cue"]["reply"] = reply[0]
                    if toward != "-":
                        e["cue"]["toward"] = toward
                ids.add(eid)
                titles.add(title.casefold())
                contexts.add(text.casefold())
                events.append(e)
            except ValueError as exc:
                raise ValueError(f"{path.name}:{line}: {exc}") from exc
    return events
