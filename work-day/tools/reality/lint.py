# Revisão estática dos scripts do reality, sem abrir o Godot. Acha: colchete aberto, variável repetida no mesmo escopo,
# ":=" com valor sem tipo (erro de compilação), preload inexistente e membro que não existe no módulo chamado.
import re, os, sys, time
from concurrent.futures import ProcessPoolExecutor
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
GENERIC = re.compile(r"(?<![\w.])(?:max|min|clamp|lerp|abs|sign|snapped|wrap|round|floor|ceil)\(")
DECL = re.compile(r"^(?:@\w+(?:\([^)]*\))? )*(?:static )?(?:func|var|const|signal|class|enum) (\w+)", re.M)
ENUM = re.compile(r"^enum\s*\w*\s*\{([^}]*)\}", re.M | re.S)
LOOSE = {"", "Variant", "RefCounted", "Object", "Dictionary", "Array"}
# nome do membro -> arquivo do objeto que ele guarda
INST = {"s": "sim/season.gd", "stage": "stage.gd", "hud": "ui/hud.gd", "g": "game.gd", "cam": "view/tv_camera.gd", "reactions": "reactions.gd", "anim": "view/avatar_animator.gd", "house": "view/house.gd"}
NATIVE = set("new free queue_free is_inside_tree get_node get_node_or_null add_child remove_child get_children get_child get_child_count position rotation rotation_degrees global_position global_transform transform visible basis scale name process_mode set get has_method call connect emit get_tree get_viewport get_parent size modulate show hide move_child has_signal set_meta get_meta has_meta script get_script call_deferred set_deferred mouse_filter z_index tree_exited find_child set_process look_at to_local to_global theme fov near far current make_current project_ray_origin project_ray_normal unproject_position is_position_behind attributes environment get_camera_transform set_anchors_preset is_queued_for_deletion get_class unproject cull_mask keep_aspect h_offset v_offset get_world_3d".split())


def clean(l):
    r, q, i = [], None, 0
    while i < len(l):
        c = l[i]
        if q:
            if c == "\\": i += 2; continue
            if c == q: q = None; r.append('"')
        elif c in "\"'": q = c; r.append('"')
        elif c == "#": break
        else: r.append(c)
        i += 1
    return "".join(r)


def top(e):
    d, r = 0, []
    for c in e:
        if c in ")]}": d -= 1
        if d == 0: r.append(c)
        if c in "([{": d += 1
    return "".join(r)


def flat(e):
    # como top(), mas grupo de conta (sem ser argumento de função ou índice) continua à vista
    r, st = [], []
    for i, c in enumerate(e):
        if c in "([{":
            call = c != "(" or (i > 0 and re.match(r"[\w\])\"]", e[i - 1]) is not None)
            if not any(st): r.append(c if call else " ")
            st.append(call); continue
        if c in ")]}" and st:
            call = st.pop()
            if not any(st): r.append(c if call else " ")
            continue
        if not any(st): r.append(c)
    return re.sub(r"\bif\b.*?\belse\b", " , ", "".join(r))


def members(t):
    m = set(DECL.findall(t))
    for e in ENUM.findall(t): m |= set(re.findall(r"\w+", e))
    return m


def check(f):
    os.chdir(ROOT); t = open(f, encoding="utf8").read(); out = []
    lines = [clean(l) for l in t.split("\n")]
    mt = {m[0]: (m[1] or "?").strip() for m in re.findall(r"^(?:@\w+(?:\([^)]*\))? )*(?:static )?var (\w+)(?:: ?([\w\[\], .]+?))?(?= *(?:=|:=|$|:))", "\n".join(lines), re.M)}
    alias = {}
    for a, p in re.findall(r"const (\w+)\s*:?=\s*preload\(\"res://([^\"]+)\"\)", t):
        if not os.path.exists(p): out.append((0, "preload inexistente " + p))
        elif p.endswith(".gd"): alias[a] = p
    mem = {}
    def mof(p):
        if p not in mem:
            x = open(p, encoding="utf8").read(); mem[p] = members(x)
            b = re.search(r"^extends (?:\"res://([^\"]+)\"|(\w+))", x, re.M)
            if b and b.group(1): mem[p] = mem[p] | mof(b.group(1))
            elif b and b.group(2) not in ("RefCounted", "Node", "Node3D", "Control", "Camera3D", "Object"):
                g = globals_().get(b.group(2)); mem[p] = mem[p] | (mof(g) if g else {"*"})
        return mem[p]
    gl = {}
    def globals_():
        if not gl:
            gl["_"] = None
            for d, _, fs in os.walk("scripts"):
                for x in fs:
                    if x.endswith(".gd"):
                        m = re.search(r"^class_name (\w+)", open(os.path.join(d, x), encoding="utf8").read(4000), re.M)
                        if m: gl[m.group(1)] = os.path.join(d, x).replace("\\", "/")
        return gl
    depth, scope, seen = 0, [], set()
    def typ(n):
        for _, sc in reversed(scope):
            if n in sc: return sc[n]
        return mt.get(n)
    for n, c in enumerate(lines, 1):
        if not c.strip(): continue
        start = depth
        for ch in c:
            if ch in "([{": depth += 1
            elif ch in ")]}": depth -= 1
        if depth < 0: out.append((n, "fecha colchete a mais")); depth = 0
        ind = len(c) - len(c.lstrip("\t")); b = c.strip()
        if start == 0:
            m = re.match(r"^(?:static )?func \w*\((.*)\)", c)
            if m or ind == 0:
                scope = [(1, {})] if m else []
                if m:
                    for p in re.findall(r"(\w+)(?:: ?([\w\[\], .]+?))?(?: ?:?= ?[^,]+)?(?:,|$)", m.group(1)): scope[0][1][p[0]] = p[1] or ""
            while len(scope) > 1 and scope[-1][0] > ind: scope.pop()
            m = re.match(r"^for (\w+)(?:: ?([\w\[\]]+))? in", b)
            if m and scope: scope.append((ind + 1, {m.group(1): m.group(2) or ("int" if re.search(r" in (?:range\(|\d|[\w.]+\.size\(\)|\w+:)", b) else "")}))
            m = re.match(r"^var (\w+)\s*(?::\s*([\w\[\], .]+?))?\s*(:?=|$)\s*(.*)$", b)
            if m and scope:
                nm = m.group(1)
                if any(nm in sc for i, sc in scope if i <= ind): out.append((n, "ERRO var repetida: " + nm))
                if scope[-1][0] != ind: scope.append((ind, {}))
                infer = m.group(3) == ":=" or b.startswith("var %s :=" % nm)
                scope[-1][1][nm] = "?" if infer else (m.group(2) or "")
        m = re.match(r"^(?:static )?var (\w+) := (.+)$", b)
        if m and start == 0:
            e = m.group(2).strip().rstrip("\\"); tp = top(e)
            if not re.search(r" as \w|==|!=|<|>|\band\b|\bor\b|\bnot\b|\bin\b|\bis\b", tp):
                if GENERIC.search(tp): out.append((n, "ERRO := genérica: " + e[:90]))
                else:
                    fl = flat(re.sub(r"\((?:[^()]|\([^()]*\))* as \w+\)(?:\.\w+)*", "TIPADO", e))
                    if re.search(r" [-+*/%] ", fl) or " , " in fl:
                        for x, y in re.findall(r"(?<![\w.\"])([a-z_]\w*)((?:\.\w+|\[\]|\(\))+)", fl):
                            ty = typ(x)
                            if ty is not None and ty.split("[")[0] in ("", "Variant", "RefCounted", "Object", "Dictionary", "Array") and not re.search(r"\.(?:size|length)\(\)$", y): out.append((n, "ERRO := conta com valor sem tipo (%s: %s): %s" % (x, ty or "Variant", e[:80]))); break
                    h = re.match(r"^-?(\w+)((?:\.\w+|\[\]|\(\))*)$", tp)
                    if h and h.group(2):
                        ty = typ(h.group(1)); ch = h.group(2)
                        if h.group(1) in alias:
                            fn = re.match(r"\.(\w+)", ch); src = open(alias[h.group(1)], encoding="utf8").read()
                            d = re.search(r"^(?:static )?func %s\(.*\)\s*(->)?" % (fn.group(1) if fn else "_"), src, re.M)
                            if fn and d and not d.group(1): out.append((n, "ERRO := de função sem tipo: " + e[:90]))
                        elif ty is not None and ty.split("[")[0] in LOOSE and not (ty.startswith("Array[") and ch == "[]") and not re.search(r"\.(?:size|has|is_empty|find|keys|values|duplicate|hash|slice|filter|map|any|all|get_child_count|get_children|get_tree|get_viewport|get_parent|create_tween|global_position|position|basis|transform|global_transform|scale|rotation|modulate|join)(?:\(\))?$", ch): out.append((n, "ERRO := sem tipo (%s: %s): %s" % (h.group(1), ty or "Variant", e[:80])))
        for a, k in re.findall(r"(?<![\w.\"])(\w+)\.(\w+)", c):
            p = alias.get(a)
            if p is None and a in INST and not f.endswith(INST[a]) and a in mt and not any(a in sc for _, sc in scope) and mt[a] in LOOSE | {"?"}: p = "scripts/reality/" + INST[a]
            if p and (a, k) not in seen:
                ms = mof(p)
                if k not in ms and k not in NATIVE and "*" not in ms: seen.add((a, k)); out.append((n, "ERRO %s.%s não existe em %s" % (a, k, p)))
    fn = re.findall(r"^(?:static )?func (\w+)", t, re.M)
    for x in sorted(set(y for y in fn if fn.count(y) > 1)): out.append((0, "ERRO função repetida: " + x))
    if depth: out.append((0, "ERRO colchetes abertos no fim: %d" % depth))
    return [(f, a, b) for a, b in out]


if __name__ == "__main__":
    t0 = time.time(); os.chdir(ROOT)
    fs = [os.path.join(d, x).replace("\\", "/") for b in ("scripts/reality", "tools/reality") for d, _, z in os.walk(b) for x in z if x.endswith(".gd")]
    with ProcessPoolExecutor(max(2, min(4, (os.cpu_count() or 4) // 2))) as ex: res = [y for r in ex.map(check, fs, chunksize=6) for y in r]
    for x in res: print("%s:%d %s" % x)
    print("%d arquivos, %d avisos, %.1f s" % (len(fs), len(res), time.time() - t0)); sys.exit(1 if res else 0)
