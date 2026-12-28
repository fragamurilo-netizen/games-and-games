"use strict";
// Tela do Painel de Jogos. O endereço guarda a aba e o jogo: #/galeria/podium
const $ = (s, r = document) => r.querySelector(s);
const abas = [["entregas", "Entregas"], ["linha", "Linha do tempo"], ["comparar", "Comparações"], ["galeria", "Imagens e vídeos"], ["pc", "No computador"]];
let D = null, etag = "", busca = "", pre = {};
const ui = { periodo: 0, dia: null, tipo: "", modoCmp: "imagens", va: "", vb: "", quantos: 40 };

// ---- montagem de elementos (texto sempre como texto, nunca como HTML) ----
function el(tag, props, ...filhos) {
  const [nome, ...cls] = tag.split(".");
  const e = document.createElement(nome || "div");
  if (cls.length) e.className = cls.join(" ");
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k.startsWith("on")) e.addEventListener(k.slice(2), v);
    else if (k === "cor") e.style.setProperty("--c", v);
    else if (k === "style" || k.includes("-") || k === "for" || k === "role") e.setAttribute(k, v);
    else e[k] = v;
  }
  e.append(...filhos.flat(9).filter(f => f != null && f !== false && f !== ""));
  return e;
}
const svg = (tag, a, ...f) => { const e = document.createElementNS("http://www.w3.org/2000/svg", tag); for (const k in a) e.setAttribute(k, a[k]); e.append(...f.flat()); return e; };
const bt = (t, f, c = "", p = {}) => el("button.bt" + c, { type: "button", onclick: f, ...p }, t);

// ---- dados ----
async function carregar() {
  const r = await fetch("/api/estado", { headers: etag ? { "If-None-Match": etag } : {} });
  if (r.status === 304) return;
  if (!r.ok) { avisar((await r.json().catch(() => ({}))).erro || "Não consegui ler os dados."); return; }
  etag = r.headers.get("ETag") || "";
  D = await r.json();
  for (const k of ["jogos", "entregas", "midias", "comparacoes", "repos", "pastas", "pacotes"]) D[k] ||= [];
  indexar();
  desenhar();
}
function indexar() {
  pre = { jogo: {}, midia: {}, entrega: {}, porEntrega: {} };
  D.jogos.forEach(j => pre.jogo[j.id] = j);
  D.midias.forEach(m => { pre.midia[m.id] = m; m.t = Date.parse(m.data); if (m.entrega) (pre.porEntrega[m.entrega] ||= []).push(m); });
  D.entregas = D.entregas.filter(e => !e.oculta && pre.jogo[e.jogo]);
  D.entregas.forEach(e => { e.t = Date.parse(e.data); pre.entrega[e.id] = e; e.texto = limpar([pre.jogo[e.jogo].nome, e.versao, e.titulo, ...(e.itens || [])].join(" ")); });
  D.entregas.sort((a, b) => b.t - a.t);
  D.midias.sort((a, b) => b.t - a.t);
  D.comparacoes.sort((a, b) => Date.parse(b.data) - Date.parse(a.data));
  for (const j of D.jogos) {
    j.ents = D.entregas.filter(e => e.jogo === j.id);
    j.pacs = D.pacotes.filter(p => p.jogo === j.id);
    j.versao = [...j.ents.filter(e => e.versao && (e.status === "entregue" || e.no_pc)).map(e => e.versao), ...j.pacs.map(p => p.versao).filter(Boolean)].sort(cmpVersao).pop() || "";
    const jog = j.pacs.filter(p => p.jogavel).sort((a, b) => cmpVersao(a.versao || "0", b.versao || "0") || Date.parse(a.data) - Date.parse(b.data));
    j.jogar = jog.pop();
  }
  D.ordem = D.jogos.filter(j => !j.arquivado).sort((a, b) => (b.ents[0]?.t || 0) - (a.ents[0]?.t || 0));
}
const limpar = s => s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
function cmpVersao(a, b) { const x = a.split("."), y = b.split("."); for (let i = 0; i < 4; i++) { const d = (+x[i] || 0) - (+y[i] || 0); if (d) return d; } return 0; }
async function mandar(rota, corpo) {
  const r = await fetch("/api/" + rota, { method: "POST", headers: { "X-Painel": "1", "Content-Type": "application/json" }, body: JSON.stringify(corpo || {}) });
  const v = await r.json().catch(() => ({ erro: "O painel não respondeu direito." }));
  if (!r.ok) throw new Error(v.erro || "Não deu certo.");
  return v;
}
async function enviarArquivos(lista, jogo, entrega) {
  const f = new FormData();
  for (const a of lista) f.append("arquivo", a, a.name || "imagem.png");
  const r = await fetch(`/api/enviar?jogo=${encodeURIComponent(jogo || "")}&entrega=${encodeURIComponent(entrega || "")}`, { method: "POST", headers: { "X-Painel": "1" }, body: f });
  const v = await r.json().catch(() => ({ erro: "O envio falhou." }));
  if (!r.ok) throw new Error(v.erro);
  return v;
}
const tentar = (f, ok) => async () => { try { await f(); if (ok) avisar(ok); } catch (e) { avisar(e.message); } };
let tAviso;
function avisar(t) { const a = $("#aviso"); a.textContent = t; a.classList.add("on"); clearTimeout(tAviso); tAviso = setTimeout(() => a.classList.remove("on"), 4200); }

// ---- datas ----
const fDia = new Intl.DateTimeFormat("pt-BR", { day: "2-digit", month: "short" }), fSem = new Intl.DateTimeFormat("pt-BR", { weekday: "long" }), fHora = new Intl.DateTimeFormat("pt-BR", { hour: "2-digit", minute: "2-digit" });
const meiaNoite = t => { const d = new Date(t); d.setHours(0, 0, 0, 0); return +d; };
const dias = t => Math.round((meiaNoite(Date.now()) - meiaNoite(t)) / 864e5);
const quando = t => { const d = dias(t); return d <= 0 ? "hoje" : d === 1 ? "ontem" : d < 30 ? `há ${d} dias` : fDia.format(t).replace(".", ""); };
const diaTxt = t => fDia.format(t).replace(".", "").replace(" de ", " ");
const plural = (n, a, b) => `${n.toLocaleString("pt-BR")} ${n === 1 ? a : b}`;
const tam = n => n > 1e9 ? (n / 1e9).toFixed(1).replace(".", ",") + " GB" : Math.max(1, Math.round(n / 1e6)) + " MB";

// ---- rota ----
function rota() { const [, a, j] = location.hash.split("/"); return { aba: abas.some(x => x[0] === a) || a === "ajustes" ? a : "entregas", jogo: pre.jogo?.[j] ? j : "" }; }
const ir = (aba, jogo) => { location.hash = `#/${aba}${jogo ? "/" + jogo : ""}`; };
addEventListener("hashchange", () => { ui.quantos = 40; ui.dia = null; desenhar(); scrollTo(0, 0); });

function desenhar() {
  if (!D) return;
  const r = rota(), j = pre.jogo[r.jogo];
  const y = scrollY, rolo = $(".rolo")?.scrollLeft;
  document.body.style.setProperty("--c", j ? j.cor : "var(--tinta)");
  document.title = (j ? j.nome + " · " : "") + "Painel de Jogos";
  lado(r); topo(r);
  const t = $("#tela");
  t.replaceChildren(...[({ entregas: telaEntregas, linha: telaLinha, comparar: telaComparar, galeria: telaGaleria, pc: telaPC, ajustes: telaAjustes })[r.aba](r, j)].flat(9).filter(Boolean));
  if ($(".rolo") && rolo != null) $(".rolo").scrollLeft = rolo;
  scrollTo(0, y);
}
function lado(r) {
  const aba = r.aba === "ajustes" ? "entregas" : r.aba, pos = $("#lista")?.scrollTop || 0;
  const lomb = (id, nome, v, sub, cor) => el("button.lomb" + (id ? "" : ".todos"), { cor, "aria-current": String(r.jogo === id && r.aba !== "ajustes"), onclick: () => ir(aba, id) }, el("i"), el("div", {}, el("b", { style: "display:block" }, nome), sub && el("small", {}, sub)), el("span.num", {}, v));
  const falhas = D.repos.filter(x => x.erro).length;
  $("#lado").replaceChildren(el("h1", {}, "Painel de Jogos"),
    el("div", { id: "lista" }, lomb("", "Todos os jogos", "", "", "var(--meia)"), D.ordem.map(j => lomb(j.id, j.nome, j.versao, j.ents[0] ? quando(j.ents[0].t) : "sem entregas", j.cor))),
    el("div", { id: "pe" }, bt("Novo jogo", () => formJogo()), el("a.bt", { href: "#/ajustes" }, falhas ? "Ajustes (1 aviso)".replace("1 aviso", plural(falhas, "aviso", "avisos")) : "Ajustes"), el("small", {}, D.lendo ? "Atualizando…" : "Atualiza sozinho")));
  $("#lista").scrollTop = pos;
}
function topo(r) {
  if (document.activeElement?.id === "busca") { document.querySelectorAll("nav a").forEach((a, i) => { a.href = `#/${abas[i][0]}${r.jogo ? "/" + r.jogo : ""}`; abas[i][0] === r.aba ? a.setAttribute("aria-current", "page") : a.removeAttribute("aria-current"); }); return; }
  $("#topo").replaceChildren(
    el("nav", { "aria-label": "Telas" }, abas.map(([id, n]) => el("a", { href: `#/${id}${r.jogo ? "/" + r.jogo : ""}`, "aria-current": id === r.aba && "page" }, n))),
    el("input", { type: "search", id: "busca", placeholder: "Buscar", value: busca, "aria-label": "Buscar", oninput: e => { busca = e.target.value; ui.quantos = 40; ui.dia = null; desenhar(); } }),
    bt("Nova entrega", () => formEntrega(null, r.jogo), ".cheio"));
}
const acha = texto => { const b = limpar(busca).split(/\s+/).filter(Boolean); return b.every(p => texto.includes(p)); };
const filtroMidia = m => acha(limpar([pre.jogo[m.jogo]?.nome, m.titulo, pre.entrega[m.entrega]?.versao, pre.entrega[m.entrega]?.titulo].join(" ")));

// ---- peças ----
function capaDe(j) { return pre.midia[j.capa] || D.midias.find(m => m.jogo === j.id && m.tipo === "imagem" && !m.composta) || D.midias.find(m => m.jogo === j.id && m.tipo === "imagem"); }
function mini(m, lista, grande) {
  const p = { type: "button", title: m.titulo, "aria-label": m.titulo, onclick: () => visor(m, lista) };
  if (m.tipo === "video") return el("button.mid", p, el("video", { src: `/midia/${m.id}#t=1`, preload: "metadata", muted: true, playsInline: true }), el("span.play", {}, "Vídeo"));
  const i = el("img", { src: "/mini/" + m.id, loading: "lazy", decoding: "async", alt: "" });
  if (grande && m.l) i.style.aspectRatio = `${m.l}/${m.a}`;
  return el("button.mid", p, i);
}
const nomesFonte = { chatgpt: "registrado pelo ChatGPT", claude: "registrado pelo Claude", ia: "registrado por IA", app: "escrito por você", pasta: "achado no computador", local: "do histórico no computador" };
function cartao(e, comJogo) {
  const j = pre.jogo[e.jogo], ms = pre.porEntrega[e.id] || [];
  return el("article.ent", { cor: j.cor },
    el("header", {}, comJogo && el("b", {}, j.nome), e.versao && el("b.num", {}, e.versao), el("span.num", {}, fHora.format(e.t)), nomesFonte[e.fonte] && el("span", {}, nomesFonte[e.fonte]), e.status === "andamento" && el("span.and", {}, e.no_pc ? "no computador, falta juntar no GitHub" : dias(e.t) > 14 ? "nunca foi juntado" : "em andamento")),
    el("h3", {}, e.titulo),
    e.itens?.length === 1 ? el("p.meia", { style: "max-width:78ch;margin-top:4px" }, e.itens[0]) : e.itens?.length ? el("ul", {}, e.itens.map(i => el("li", {}, i))) : "",
    ms.length ? el("div.tira", {}, ms.slice(0, 6).map(m => mini(m, ms)), ms.length > 6 && el("button.mid.mais", { onclick: () => visor(ms[6], ms) }, `+${ms.length - 6}`)) : "",
    el("div.pes", {}, e.link && el("a.lk", { href: e.link, target: "_blank", rel: "noreferrer" }, "Ver no GitHub"), el("button.lk", { onclick: () => formEntrega(e) }, "Editar")));
}
function porDia(lista, comJogo) {
  const r = []; let d = 0, caixa;
  for (const e of lista) {
    const x = meiaNoite(e.t);
    if (x !== d) { d = x; caixa = el("div"); r.push(el("section.dia", {}, el("h2", {}, dias(x) === 0 ? "Hoje" : dias(x) === 1 ? "Ontem" : diaTxt(x), el("small", {}, dias(x) < 2 ? diaTxt(x) : fSem.format(x).replace("-feira", ""))), caixa)); }
    caixa.append(cartao(e, comJogo));
  }
  return r;
}
const vazio = (t, s, ...b) => el("div.vazio", {}, el("b", {}, t), s, b.length ? el("div.acoes", { style: "margin-top:14px;display:flex;gap:8px" }, b) : "");
let olho;
function aosPoucos(lista, f) {
  olho?.disconnect();
  const r = [f(lista.slice(0, ui.quantos))];
  if (lista.length > ui.quantos) {
    const m = bt(`Mostrar mais (${lista.length - ui.quantos})`, () => { ui.quantos += 60; desenhar(); });
    olho = new IntersectionObserver(x => x[0].isIntersecting && m.click(), { rootMargin: "900px" }); olho.observe(m); r.push(m);
  }
  return r;
}

// ---- telas ----
function telaEntregas(r, j) {
  const lista = D.entregas.filter(e => (j ? e.jogo === j.id : !pre.jogo[e.jogo].arquivado) && acha(e.texto));
  const cima = j ? cabeca(j) : !busca && el("section.estante", { "aria-label": "Jogos" }, D.ordem.map(x => {
    const c = capaDe(x), u = x.ents[0];
    return el("button.caixa", { cor: x.cor, onclick: () => ir("entregas", x.id) }, el("i"), el("div.foto", {}, c && el("img", { src: "/mini/" + c.id, alt: "", loading: "lazy" })),
      el("div.t", {}, el("b", {}, x.nome, el("span.num", {}, x.versao)), el("p", {}, u ? `${quando(u.t)}: ${u.titulo}` : "Nenhuma entrega registrada ainda.")));
  }));
  if (!lista.length) return [cima, busca ? vazio("Nada encontrado", "Nenhuma entrega tem essas palavras.") : vazio("Nenhuma entrega ainda", "Quando o Claude ou o ChatGPT entregar uma versão deste jogo, ela aparece aqui sozinha.", bt("Registrar a primeira", () => formEntrega(null, j?.id), ".cheio"))];
  return [cima, ...aosPoucos(lista, l => porDia(l, !j))];
}
function cabeca(j) {
  const c = capaDe(j), ms = D.midias.filter(m => m.jogo === j.id).length;
  return el("section.capa", { cor: j.cor }, c && el("img", { src: "/midia/" + c.id, alt: "" }), el("div", {},
    el("h2", {}, j.nome, " ", el("span.num", {}, j.versao)), j.desc && el("p", {}, j.desc),
    el("p.num", {}, [plural(j.ents.length, "entrega", "entregas"), plural(ms, "imagem ou vídeo", "imagens e vídeos"), j.ents[0] && "última " + quando(j.ents[0].t)].filter(Boolean).join(" · ")),
    el("div.acoes", {}, j.jogar && bt(`Jogar ${j.jogar.versao || ""}`.trim(), tentar(() => mandar("abrir", { id: j.jogar.id, modo: "jogar" }), "Abrindo o jogo…"), ".cheio"), (j.local || D.central && (j.repo || j.ents.some(e => e.pr))) && bt("Abrir código", tentar(() => mandar("abrir", { id: j.id, modo: "codigo" }))), bt("Editar jogo", () => formJogo(j))),
    j.copias?.length ? el("details.copias", {}, el("summary", {}, plural(j.copias.length, "pasta sua ligada", "pastas suas ligadas")), j.copias.map(p => el("div", {}, el("span", {}, el("b", {}, p), el("small", {}, D.copias?.[p] || "conferindo")), bt("Abrir", tentar(() => mandar("abrir", { id: j.id, modo: "copia", pasta: p })))))) : ""));
}
function telaLinha(r, j) {
  const base = D.entregas.filter(e => (!j || e.jogo === j.id) && acha(e.texto) && !(!j && pre.jogo[e.jogo].arquivado));
  if (!base.length) return vazio("Linha do tempo vazia", busca ? "Nenhuma entrega tem essas palavras." : "As entregas aparecem aqui conforme chegam.");
  const hoje = meiaNoite(Date.now()), primeiro = meiaNoite(Math.min(...base.map(e => e.t)));
  const ini = ui.periodo ? Math.max(primeiro, hoje - (ui.periodo - 1) * 864e5) : primeiro;
  const nd = Math.round((hoje - ini) / 864e5) + 1, larg = Math.max(innerWidth - ($("#lado").offsetWidth < innerWidth ? $("#lado").offsetWidth : 0) - 250, 300);
  const px = Math.max(ui.periodo === 7 ? 60 : 13, larg / nd), W = px * nd, jogos = (j ? [j] : D.ordem).filter(x => base.some(e => e.jogo === x.id)), H = 26 + jogos.length * 42;
  const s = svg("svg", { width: W, height: H, role: "group", "aria-label": "Entregas por dia" });
  let ultimoTxt = -99;
  for (let i = 0; i < nd; i++) {
    const d = new Date(ini); d.setDate(d.getDate() + i);
    const marca = nd <= 14 || (nd <= 45 ? d.getDay() === 1 : d.getDate() === 1 || d.getDate() === 15);
    if (marca) s.append(svg("line", { x1: i * px, x2: i * px, y1: 20, y2: H, stroke: "var(--linha)" }));
    if ((marca || i === 0) && i * px - ultimoTxt > 50 && W - i * px > 40) { ultimoTxt = i * px; const t = svg("text", { x: i * px + 3, y: 13 }); t.textContent = diaTxt(+d); s.append(t); }
  }
  jogos.forEach((x, l) => {
    const y = 26 + l * 42 + 21, g = {};
    base.filter(e => e.jogo === x.id && e.t >= ini).forEach(e => (g[Math.round((meiaNoite(e.t) - ini) / 864e5)] ||= []).push(e));
    s.append(svg("line", { x1: 0, x2: W, y1: y, y2: y, stroke: "var(--linha)" }));
    for (const [i, es] of Object.entries(g)) {
      const cx = i * px + px / 2, dia = meiaNoite(es[0].t), raio = Math.min(4 + Math.sqrt(es.length) * 2.6, 15), sel = ui.dia === dia + x.id;
      const abre = () => { ui.dia = sel ? null : dia + x.id; desenhar(); };
      const v = es.map(e => e.versao).filter(Boolean).sort(cmpVersao).pop();
      const p = svg("g", { class: "ponto", tabindex: 0, role: "button", "aria-label": `${x.nome}, ${diaTxt(dia)}: ${plural(es.length, "entrega", "entregas")}` }, svg("rect", { x: cx - Math.max(px / 2, raio), y: y - 20, width: Math.max(px, raio * 2), height: 40, fill: "transparent" }), svg("circle", { class: "n", cx, cy: y, r: raio, fill: x.cor, stroke: sel ? "var(--tinta)" : "var(--folha)", "stroke-width": sel ? 3 : 1.5 }));
      const tt = svg("title", {}); tt.textContent = `${diaTxt(dia)}${v ? " · " + v : ""}\n${es.slice(0, 6).map(e => e.titulo).join("\n")}${es.length > 6 ? `\n+${es.length - 6}` : ""}`; p.append(tt);
      p.addEventListener("click", abre); p.addEventListener("keydown", k => { if (k.key === "Enter" || k.key === " ") { k.preventDefault(); abre(); } });
      s.append(p);
    }
  });
  const seg = el("div.seg", {}, [[7, "7 dias"], [30, "30 dias"], [0, "Tudo"]].map(([n, t]) => el("button", { "aria-pressed": String(ui.periodo === n), onclick: () => { ui.periodo = n; ui.dia = null; desenhar(); } }, t)));
  const rolo = el("div.rolo", {}, s);
  if (!$(".rolo")) requestAnimationFrame(() => rolo.scrollLeft = 1e6);
  const lista = base.filter(e => ui.dia ? meiaNoite(e.t) + e.jogo === ui.dia : e.t >= ini);
  return [el("div.linhaops", {}, seg, el("span.meia", {}, ui.dia ? "Mostrando só o dia escolhido." : `${plural(lista.length, "entrega", "entregas")}. Bolinha maior é dia com mais entregas; clique para ver.`), ui.dia && bt("Ver tudo", () => { ui.dia = null; desenhar(); }, ".peq")),
    el("section.trilhos", {}, el("div.nomes", {}, jogos.map(x => el("button", { onclick: () => ir("linha", j ? "" : x.id) }, x.nome))), rolo), ...aosPoucos(lista, l => porDia(l, !j))];
}
function telaComparar(r, j) {
  const seg = el("div.seg", {}, [["imagens", "Antes e depois"], ["versoes", "Duas versões"]].map(([m, t]) => el("button", { "aria-pressed": String(ui.modoCmp === m), onclick: () => { ui.modoCmp = m; desenhar(); } }, t)));
  if (ui.modoCmp === "versoes") return [el("div.linhaops", {}, seg), duasVersoes(j)];
  const pares = D.comparacoes.filter(c => (!j || c.jogo === j.id) && pre.midia[c.antes] && pre.midia[c.depois]).map(c => ({ c, t: Date.parse(c.data), jogo: c.jogo, titulo: c.titulo }));
  const usadas = new Set(D.comparacoes.flatMap(c => [c.antes, c.depois]));
  const juntas = D.midias.filter(m => m.composta && !usadas.has(m.id) && (!j || m.jogo === j.id)).map(m => ({ m, t: m.t, jogo: m.jogo, titulo: m.titulo }));
  const tudo = [...pares, ...juntas].filter(x => acha(limpar(pre.jogo[x.jogo].nome + " " + x.titulo))).sort((a, b) => b.t - a.t);
  const peca = m => m.tipo === "video" ? el("video", { src: `/midia/${m.id}#t=1`, preload: "metadata", muted: true }) : el("img", { src: "/mini/" + m.id, alt: "", loading: "lazy" });
  return [el("div.linhaops", {}, seg, bt("Nova comparação", () => formComparar(j?.id), ".cheio")),
    tudo.length ? el("div.pares", {}, tudo.map(x => el("button.cmp", { onclick: () => x.c ? visorPar(x.c) : visor(x.m, juntas.map(y => y.m)) },
      el("div.duo" + (x.m ? ".uma" : ""), {}, x.c ? [peca(pre.midia[x.c.antes]), peca(pre.midia[x.c.depois])] : peca(x.m)),
      el("p", {}, el("b", {}, x.titulo), el("br"), `${pre.jogo[x.jogo].nome} · ${quando(x.t)}${x.c ? " · arraste para comparar" : ""}`))))
      : vazio("Nenhuma comparação aqui", "Escolha duas imagens ou dois vídeos do jogo, ou solte arquivos com “antes” e “depois” no nome que o par se forma sozinho.", bt("Nova comparação", () => formComparar(j?.id)))];
}
function duasVersoes(j) {
  if (!j) return vazio("Escolha um jogo na lista ao lado", "Depois é só escolher as duas versões para ver o que mudou em cada uma.");
  const vs = [...new Map(j.ents.filter(e => e.versao).map(e => [e.versao, e])).keys()].sort(cmpVersao).reverse();
  if (vs.length < 2) return vazio("Ainda não há duas versões", "Este jogo precisa de pelo menos duas entregas com número de versão.");
  const a = vs.includes(ui.va) ? ui.va : vs[1], b = vs.includes(ui.vb) ? ui.vb : vs[0];
  const lado = (v, k) => el("div", {}, el("select", { "aria-label": "Versão", onchange: e => { ui.va = a; ui.vb = b; ui[k] = e.target.value; desenhar(); } }, vs.map(x => el("option", { selected: x === v }, x))), j.ents.filter(e => e.versao === v).map(e => cartao(e)));
  const [x, y] = [a, b].sort(cmpVersao), meio = j.ents.filter(e => e.versao && cmpVersao(e.versao, x) > 0 && cmpVersao(e.versao, y) < 0);
  return [el("p.meia", { style: "margin-bottom:14px" }, meio.length ? `Entre elas saíram mais ${plural(meio.length, "entrega", "entregas")}.` : "Nenhuma entrega entre as duas."), el("div.versus", {}, lado(a, "va"), lado(b, "vb"))];
}
function telaGaleria(r, j) {
  const todas = D.midias.filter(m => (!j || m.jogo === j.id) && filtroMidia(m)), lista = todas.filter(m => !ui.tipo || m.tipo === ui.tipo), n = t => todas.filter(m => !t || m.tipo === t).length;
  return [el("div.linhaops", {}, el("div.seg", {}, [["", "Tudo"], ["imagem", "Imagens"], ["video", "Vídeos"]].map(([t, x]) => el("button.num", { "aria-pressed": String(ui.tipo === t), onclick: () => { ui.tipo = t; ui.quantos = 40; desenhar(); } }, `${x} ${n(t)}`))),
    bt("Adicionar arquivos", () => formMidia(j?.id), ".cheio"), el("span.meia", {}, "Você também pode arrastar arquivos para cá.")),
    ...(lista.length ? aosPoucos(lista, l => el("div.mural", {}, l.map(m => el("figure.peca", {}, mini(m, lista, true), el("figcaption", {}, el("b", {}, m.titulo), el("br"), [!j && pre.jogo[m.jogo]?.nome, pre.entrega[m.entrega]?.versao, quando(m.t)].filter(Boolean).join(" · "))))))
      : [vazio("Nada por aqui ainda", "Arraste imagens e vídeos para esta tela ou solte na pasta Entrada, dentro da pasta do jogo.", bt("Abrir a pasta Entrada", tentar(() => mandar("abrir", { modo: "entrada" }))))])];
}
function telaPC(r, j) {
  const l = D.pacotes.filter(p => (!j || p.jogo === j.id) && pre.jogo[p.jogo] && acha(limpar(pre.jogo[p.jogo].nome + " " + p.nome)));
  if (!l.length) return vazio("Nenhuma versão encontrada", D.pastas.length ? "Procuro jogos nas pastas: " + D.pastas.join(", ") : "Diga em Ajustes em quais pastas procurar.", el("a.bt", { href: "#/ajustes" }, "Escolher pastas"));
  const tipo = { pasta: "Pasta extraída", exe: "Programa", zip: "Arquivo zip", apk: "Android (apk)" };
  return [el("p.meia", { style: "margin-bottom:10px" }, "Versões que estão nas pastas ", D.pastas.join(", "), "."), el("div.larga", {}, el("table", {}, el("thead", {}, el("tr", {}, ["Jogo", "Versão", "Arquivo", "Tipo", "Tamanho", "Chegou", ""].map(t => el("th", {}, t)))),
    el("tbody", {}, l.map(p => el("tr", {}, el("td", {}, el("b", {}, pre.jogo[p.jogo].nome)), el("td.num", {}, p.versao || ""), el("td.meia", {}, p.nome), el("td", {}, tipo[p.tipo]), el("td.num", {}, p.tam ? tam(p.tam) : ""), el("td", {}, quando(Date.parse(p.data))),
      el("td.fim", {}, p.jogavel && bt("Jogar", tentar(() => mandar("abrir", { id: p.id, modo: "jogar" }), "Abrindo o jogo…"), ".peq.cheio"), " ", bt("Mostrar na pasta", tentar(() => mandar("abrir", { id: p.id, modo: "pasta" })), ".peq")))))))];
}
function telaAjustes() {
  const pastas = el("textarea", { rows: 3, value: D.pastas.join("\n"), spellcheck: false });
  const linhas = el("div", { style: "display:grid;gap:8px" });
  const linha = x => linhas.append(el("div.dupla", {}, el("input", { type: "text", value: x.nome || "", placeholder: "dono/repositório", "aria-label": "Repositório" }), el("select", { "aria-label": "Jogo quando o título não diz" }, el("option", { value: "" }, "Descobrir pelo título"), D.jogos.map(j => el("option", { value: j.id, selected: x.jogo_padrao === j.id }, "Se não souber: " + j.nome))), x.erro && el("p.falha", { style: "grid-column:1/-1" }, x.erro)));
  D.repos.forEach(linha);
  const salvar = tentar(() => mandar("ajustes", { pastas: pastas.value.split("\n"), repos: [...linhas.children].map(l => ({ nome: $("input", l).value, jogo_padrao: $("select", l).value })) }), "Ajustes salvos.");
  const est = l => l.erro ? "erro: " + l.erro : l.ligado ? "Ligado" : l.existe ? "Desligado" : "Não encontrado neste computador";
  const ligar = v => async () => { try { const r = await mandar("conectar", { ligar: v }); D.ligacoes = r; desenhar(); avisar(v ? "Pronto. Feche e abra o ChatGPT e o Claude para valer." : "Conexões desligadas."); } catch (e) { avisar(e.message); } };
  const arq = D.jogos.filter(j => j.arquivado);
  return [
    el("section.bloco", { style: "border:0;padding-top:0" }, el("h2", {}, "ChatGPT e Claude"), el("p", {}, "Com a conexão ligada, a IA registra cada versão com um único pedido curto. As outras atualizações, do GitHub e das pastas, não usam IA e não gastam nada."),
      el("div.estado", {}, D.ligacoes.map(l => [el("b", {}, l.nome), el("span", {}, est(l))])), el("div", { style: "display:flex;gap:8px;flex-wrap:wrap" }, bt("Ligar todos", ligar(true), ".cheio"), bt("Desligar", ligar(false)))),
    el("section.bloco", {}, el("h2", {}, "De onde vêm as novidades"), el("label", {}, "Pastas com versões dos jogos", el("small", {}, "Uma por linha. Versões, capturas e vídeos com o nome do jogo entram sozinhos."), pastas),
      el("b", { style: "font-size:14px" }, "Repositórios do GitHub"), linhas, el("div", { style: "display:flex;gap:8px;flex-wrap:wrap" }, bt("Adicionar repositório", () => linha({})), bt("Salvar", salvar, ".cheio"), bt("Buscar novidades agora", tentar(() => mandar("sincronizar"), "Buscando…")))),
    D.central ? el("section.bloco", {}, el("h2", {}, "Central de projetos"), el("p", {}, "O código de todos os projetos fica em ", el("b", {}, D.central), ". O painel busca o GitHub sozinho. Abra essa pasta no Codex e no Claude: cada tarefa ganha uma pasta própria, a partir da versão mais nova."), el("div", {}, bt("Abrir a central", tentar(() => mandar("abrir", { modo: "codigo" }))))) : "",
    el("section.bloco", {}, el("h2", {}, "Pasta Entrada"), el("p", {}, "Solte imagens e vídeos em Entrada, dentro da pasta do jogo. Eles vão para a galeria em segundos. Nomes com “antes” e “depois” viram comparação, e um número de versão no nome liga o arquivo à entrega."), el("div", {}, bt("Abrir a pasta Entrada", tentar(() => mandar("abrir", { modo: "entrada" }))))),
    arq.length ? el("section.bloco", {}, el("h2", {}, "Jogos arquivados"), el("div", { style: "display:flex;gap:8px;flex-wrap:wrap" }, arq.map(j => bt(j.nome, () => formJogo(j))))) : "",
    el("p.meia", {}, `Painel ${D.versao}. Seus dados ficam em ${D.raiz}, com uma cópia por dia.`)];
}

// ---- formulários ----
function abrirForm(titulo, campos, salvar, extra, larga) {
  const d = $("#janela"), falha = el("p.falha", { role: "alert" }), ok = el("button.bt.cheio", { type: "submit" }, "Salvar");
  d.className = larga ? "larga" : "";
  d.replaceChildren(el("form", { onsubmit: async ev => { ev.preventDefault(); ok.disabled = true; falha.textContent = ""; try { await salvar(); d.close(); } catch (e) { falha.textContent = e.message; } ok.disabled = false; } },
    el("h2", {}, titulo), campos, falha, el("div.fim", {}, extra, bt("Cancelar", () => d.close()), ok)));
  if (!d.open) d.showModal();
  return d;
}
const selJogo = v => el("select", {}, !v && el("option", { value: "" }, "Escolha"), D.jogos.map(j => el("option", { value: j.id, selected: j.id === v }, j.nome)));
function solta(ini = []) {
  const arquivos = [...ini], nota = el("div");
  const mostra = () => nota.textContent = arquivos.length ? plural(arquivos.length, "arquivo pronto", "arquivos prontos") + ": " + arquivos.map(a => a.name).join(", ") : "";
  const mais = l => { arquivos.push(...[...l].filter(a => /^(image|video)\//.test(a.type))); mostra(); };
  const inp = el("input", { type: "file", multiple: true, accept: "image/*,video/*", onchange: () => mais(inp.files) });
  const cx = el("div.solta", { ondragover: e => { e.preventDefault(); cx.classList.add("em"); }, ondragleave: () => cx.classList.remove("em"), ondrop: e => { e.preventDefault(); e.stopPropagation(); cx.classList.remove("em"); mais(e.dataTransfer.files); } }, "Arraste imagens e vídeos ou ", el("button.lk", { type: "button", style: "font-size:inherit", onclick: () => inp.click() }, "escolha arquivos"), inp, nota);
  mostra(); return { cx, arquivos };
}
function formEntrega(e, jogo) {
  const j = selJogo(e?.jogo || jogo), v = el("input", { type: "text", value: e?.versao || "", placeholder: "1.2.0" }), t = el("input", { type: "text", value: e?.titulo || "", required: true }), i = el("textarea", { rows: 5, value: (e?.itens || []).join("\n") }), st = el("select", {}, el("option", { value: "entregue" }, "Entregue"), el("option", { value: "andamento", selected: e?.status === "andamento" }, "Em andamento")), s = solta();
  const d0 = new Date(e?.t || Date.now()); d0.setMinutes(d0.getMinutes() - d0.getTimezoneOffset());
  const dt = el("input", { type: "datetime-local", value: d0.toISOString().slice(0, 16) }), dt0 = dt.value;
  abrirForm(e ? "Editar entrega" : "Nova entrega", [el("div.dupla", {}, el("label", {}, "Jogo", j), el("label", {}, "Versão", v)), el("label", {}, "Título", t), el("label", {}, "O que mudou", el("small", {}, "Uma mudança por linha."), i), el("div.dupla", {}, el("label", {}, "Situação", st), el("label", {}, "Data", dt)), s.cx], async () => {
    if (!j.value) throw new Error("Escolha o jogo.");
    const c = { jogo: j.value, versao: v.value, titulo: t.value, itens: i.value.split("\n"), status: st.value, data: dt.value !== dt0 ? dt.value : "" };
    let id = e?.id;
    if (e) await mandar("entrega", { ...c, id }); else id = (await mandar("registrar", c)).id;
    if (s.arquivos.length) await enviarArquivos(s.arquivos, j.value, id);
    avisar("Entrega salva."); await carregar();
  }, e && bt("Apagar", async () => { if (await certeza("Apagar esta entrega?", "As imagens dela continuam na galeria.")) { await mandar("apagar", { tipo: "entrega", id: e.id }); carregar(); } }, ".erro.esq"));
}
function formJogo(j) {
  const n = el("input", { type: "text", value: j?.nome || "", required: true }), desc = el("input", { type: "text", value: j?.desc || "" }), cor = el("input", { type: "color", value: j?.cor || "#2f6fde", style: "height:40px;width:100%;padding:3px" }), ap = el("input", { type: "text", value: (j?.apelidos || []).join(", ") }), loc = el("input", { type: "text", value: j?.local || "" }), rep = el("input", { type: "text", value: j?.repo || "", placeholder: "dono/repositório" }), cop = el("textarea", { rows: 3 }, (j?.copias || []).join("\n")), arq = el("input", { type: "checkbox", checked: !!j?.arquivado });
  abrirForm(j ? "Editar jogo" : "Novo jogo", [el("div.dupla", {}, el("label", {}, "Nome", n), el("label", {}, "Cor", cor)), el("label", {}, "Descrição", desc), el("label", {}, "Outros nomes", el("small", {}, "Separados por vírgula. Ajudam a reconhecer arquivos e PRs."), ap), el("label", {}, "Repositório do GitHub", rep), el("label", {}, "Pasta no computador", el("small", {}, "Só para projeto que não está no GitHub."), loc), el("label", {}, "Pastas que você já tem", el("small", {}, "Cópias de um projeto do GitHub neste computador, uma por linha."), cop), j && el("label.ck", {}, arq, "Arquivar (some das listas, mas nada é apagado)")], async () => {
    const r = await mandar("jogo", { id: j?.id || "", nome: n.value, desc: desc.value, cor: j || cor.value !== "#2f6fde" ? cor.value : "", apelidos: ap.value.split(","), arquivado: arq.checked, capa: j?.capa || "", repo: rep.value, sub: j?.sub || "", local: loc.value, copias: cop.value.split("\n") });
    await carregar(); if (!j) ir("entregas", r.id);
  }, j && [bt("Juntar com outro jogo", () => formJuntar(j), ".esq"), !j.ents.length && !D.midias.some(m => m.jogo === j.id) && bt("Apagar", async () => { if (await certeza(`Apagar ${j.nome}?`, "Ele não tem entregas nem imagens.")) { await mandar("apagar", { tipo: "jogo", id: j.id }); ir("entregas"); carregar(); } }, ".erro")]);
}
function formJuntar(j) {
  const s = el("select", {}, D.jogos.filter(x => x !== j).map(x => el("option", { value: x.id }, x.nome)));
  abrirForm(`Juntar ${j.nome}`, [el("p", {}, `Entregas, imagens e comparações de ${j.nome} passam para o jogo escolhido, e ${j.nome} vira outro nome dele. Não dá para separar depois.`), el("label", {}, "Passar tudo para", s)], async () => { await mandar("juntar", { de: j.id, para: s.value }); await carregar(); ir("entregas", s.value); });
}
function formMidia(jogo, arquivos = [], aoFim) {
  const s = solta(arquivos), j = selJogo(jogo), e = el("select");
  const enche = () => e.replaceChildren(el("option", { value: "" }, "Nenhuma"), ...(pre.jogo[j.value]?.ents || []).slice(0, 60).map(x => el("option", { value: x.id }, `${x.versao ? x.versao + " · " : ""}${x.titulo}`.slice(0, 80))));
  j.onchange = enche; enche();
  abrirForm("Adicionar imagens e vídeos", [s.cx, el("div.dupla", {}, el("label", {}, "Jogo", j), el("label", {}, "Entrega", e))], async () => {
    if (!s.arquivos.length) throw new Error("Escolha pelo menos um arquivo.");
    if (!j.value) throw new Error("Escolha o jogo.");
    const r = await enviarArquivos(s.arquivos, j.value, e.value);
    avisar(plural(r.midias.length, "arquivo guardado", "arquivos guardados") + (r.pares ? ` e ${plural(r.pares, "comparação criada", "comparações criadas")}` : "") + "."); await carregar(); aoFim?.();
  });
}
function formComparar(jogo) {
  const j = selJogo(jogo), t = el("input", { type: "text", placeholder: "Opcional" }), g = el("div.escolha"); let sel = [];
  const enche = () => { const l = D.midias.filter(m => m.jogo === j.value).slice(0, 150); g.replaceChildren(...(l.length ? l.map(m => { const k = sel.indexOf(m.id), b = mini(m); const n = b.cloneNode(true); n.setAttribute("aria-pressed", k >= 0); if (k >= 0) n.append(el("em", {}, k ? "Depois" : "Antes")); n.onclick = () => { sel = k >= 0 ? sel.filter(x => x !== m.id) : [...sel.slice(-1), m.id]; const y = g.scrollTop; enche(); g.scrollTop = y; }; return n; }) : [el("p.meia", { style: "grid-column:1/-1" }, j.value ? "Este jogo ainda não tem imagens." : "Escolha o jogo para ver as imagens.")])); };
  j.onchange = () => { sel = []; enche(); }; enche();
  abrirForm("Nova comparação", [el("div.dupla", {}, el("label", {}, "Jogo", j), el("label", {}, "Título", t)), el("p.meia", {}, "Clique primeiro no antes e depois no depois."), g], async () => {
    if (sel.length !== 2) throw new Error("Escolha duas imagens ou dois vídeos.");
    const r = await mandar("comparar", { antes: sel[0], depois: sel[1], titulo: t.value }); await carregar();
    const c = D.comparacoes.find(x => x.id === r.id); if (c) visorPar(c);
  }, null, true);
}
function certeza(t, s) {
  return new Promise(ok => { const d = $("#janela"); let r = false; d.className = ""; d.replaceChildren(el("form", { onsubmit: e => e.preventDefault() }, el("h2", {}, t), el("p", {}, s), el("div.fim", {}, bt("Cancelar", () => d.close()), bt("Apagar", () => { r = true; d.close(); }, ".erro")))); d.addEventListener("close", () => ok(r), { once: true }); if (!d.open) d.showModal(); });
}

// ---- visor ----
let teclas = null, voltarFoco = null;
function abreVisor(titulo, sub, acoes, palco) {
  const v = $("#visor"); if (v.hidden) voltarFoco = document.activeElement;
  v.replaceChildren(el("div.barra", {}, el("div.t", {}, el("b", {}, titulo), el("small", {}, sub)), acoes, bt("Fechar", fechaVisor)), palco);
  v.hidden = false; document.body.style.overflow = "hidden"; v.querySelector(".barra .bt:last-child").focus({ preventScroll: true });
}
function fechaVisor() { $("#visor").hidden = true; $("#visor").replaceChildren(); document.body.style.overflow = ""; teclas = null; voltarFoco?.focus?.({ preventScroll: true }); }
addEventListener("keydown", e => { if ($("#visor").hidden || $("#janela").open) return; if (e.key === "Escape") fechaVisor(); else teclas?.(e); });
function visor(m, lista = [m]) {
  const i = lista.indexOf(m), j = pre.jogo[m.jogo], e = pre.entrega[m.entrega], vai = n => { const x = lista[(i + n + lista.length) % lista.length]; if (x) visor(x, lista); };
  const palco = el("div.palco", {}, m.tipo === "video" ? el("video", { src: "/midia/" + m.id, controls: true, autoplay: true, loop: true }) : el("img", { src: "/midia/" + m.id, alt: m.titulo, onclick: () => palco.classList.toggle("real"), title: "Clique para ver no tamanho real" }));
  abreVisor(m.titulo, [j?.nome, e?.versao, diaTxt(m.t), lista.length > 1 && `${i + 1} de ${lista.length}`].filter(Boolean).join(" · "), [
    lista.length > 1 && [bt("Anterior", () => vai(-1)), bt("Próxima", () => vai(1))],
    m.tipo === "imagem" && j && j.capa !== m.id && bt("Usar como capa", tentar(async () => { await mandar("jogo", { ...j, ents: undefined, pacs: undefined, jogar: undefined, capa: m.id }); await carregar(); }, "Capa trocada.")),
    bt("Renomear", () => { const t = el("input", { type: "text", value: m.titulo, required: true }); abrirForm("Renomear", [el("label", {}, "Título", t)], async () => { await mandar("midia", { id: m.id, titulo: t.value }); fechaVisor(); await carregar(); }); }),
    bt("Apagar", async () => { if (await certeza("Apagar este arquivo?", "Ele sai do painel e da pasta do painel, e não dá para desfazer.")) { await mandar("apagar", { tipo: "midia", id: m.id }); fechaVisor(); carregar(); } }, ".erro")], palco);
  teclas = k => { if (k.key === "ArrowLeft") vai(-1); if (k.key === "ArrowRight") vai(1); };
}
function visorPar(c, modo) {
  const a = pre.midia[c.antes], d = pre.midia[c.depois], video = a.tipo === "video"; modo ||= video ? "lados" : "deslizar";
  const cria = m => m.tipo === "video" ? el("video", { src: "/midia/" + m.id, muted: true, loop: true, autoplay: true, playsInline: true }) : el("img", { src: "/midia/" + m.id, alt: m.titulo, draggable: false });
  const x = cria(a), y = cria(d), selo = (t, l) => el("span.selo", { style: l }, t); let palco, troca;
  if (modo === "lados") palco = el("div.palco", {}, el("div.lados", {}, el("div", {}, x, selo("Antes", "left:10px")), el("div", {}, y, selo("Depois", "right:10px"))));
  else {
    const cima = el("div.cima", {}, x), fio = el("div.fio"), sa = selo("Antes", "left:10px"), sd = selo("Depois", "right:10px"), q = el("div.quadro", {}, y, cima, sa, sd);
    palco = el("div.palco", {}, q);
    if (modo === "deslizar") {
      const faixa = el("input", { type: "range", min: 0, max: 100, step: .1, value: 50, "aria-label": "Posição da comparação" });
      const pinta = () => { cima.style.clipPath = `inset(0 ${100 - faixa.value}% 0 0)`; fio.style.left = faixa.value + "%"; };
      const move = e => { const r = q.getBoundingClientRect(); faixa.value = (e.clientX - r.left) / r.width * 100; pinta(); };
      faixa.addEventListener("pointerdown", e => { faixa.setPointerCapture(e.pointerId); move(e); }); faixa.addEventListener("pointermove", e => { if (e.buttons || e.pointerType === "mouse") move(e); });
      faixa.oninput = pinta; pinta(); q.append(fio, faixa);
    } else {
      let ver = false; troca = () => { ver = !ver; cima.style.visibility = ver ? "visible" : "hidden"; sa.hidden = !ver; sd.hidden = ver; }; troca(); q.style.cursor = "pointer"; q.onclick = troca;
    }
    const mede = () => { if (!q.isConnected) return; const l = d.l || y.videoWidth || 16, h = d.a || y.videoHeight || 9, W = palco.clientWidth - 24, H = palco.clientHeight - 14, k = Math.min(W / l, H / h); q.style.width = l * k + "px"; q.style.height = h * k + "px"; };
    new ResizeObserver(mede).observe(palco); y.addEventListener("loadedmetadata", mede);
  }
  if (video) { y.addEventListener("play", () => { x.currentTime = y.currentTime; x.play(); }); y.addEventListener("pause", () => x.pause()); y.addEventListener("timeupdate", () => { if (Math.abs(x.currentTime - y.currentTime) > .15 && x.duration >= y.currentTime) x.currentTime = y.currentTime; }); }
  abreVisor(c.titulo, `${pre.jogo[c.jogo]?.nome} · ${a.titulo} → ${d.titulo}`.replace("→", "e"), [
    el("div.seg", {}, [["deslizar", "Deslizar"], ["lados", "Lado a lado"], ["alternar", "Alternar"]].map(([m, t]) => el("button", { "aria-pressed": String(m === modo), onclick: () => visorPar(c, m) }, t))),
    video && bt("Pausar ou tocar", () => y.paused ? y.play() : y.pause()),
    bt("Trocar os lados", tentar(async () => { const n = await mandar("comparar", { antes: c.depois, depois: c.antes, titulo: c.titulo }); await mandar("apagar", { tipo: "comparacao", id: c.id }); await carregar(); visorPar(D.comparacoes.find(z => z.id === n.id), modo); })),
    bt("Apagar", async () => { if (await certeza("Apagar esta comparação?", "As duas imagens continuam na galeria.")) { await mandar("apagar", { tipo: "comparacao", id: c.id }); fechaVisor(); carregar(); } }, ".erro")], palco);
  teclas = k => { if (troca && (k.key === " " || k.key.startsWith("Arrow"))) { k.preventDefault(); troca(); } };
}

// ---- arrastar arquivos para qualquer lugar, colar imagem, atualizar sozinho ----
addEventListener("dragover", e => { if (e.dataTransfer?.types.includes("Files")) { e.preventDefault(); document.body.classList.add("arrasta"); } });
addEventListener("dragleave", e => { if (!e.relatedTarget) document.body.classList.remove("arrasta"); });
addEventListener("drop", e => { document.body.classList.remove("arrasta"); if (!e.dataTransfer?.files.length) return; e.preventDefault(); if (!$("#janela").open) formMidia(rota().jogo, [...e.dataTransfer.files]); });
addEventListener("paste", e => { const f = [...(e.clipboardData?.files || [])]; if (f.length && D && !$("#janela").open) formMidia(rota().jogo, f); });
let tRes; addEventListener("resize", () => { clearTimeout(tRes); tRes = setTimeout(() => D && rota().aba === "linha" && desenhar(), 200); });
let adiada = false;
function ligarEventos() {
  const s = new EventSource("/api/eventos");
  // Com um formulário aberto a tela espera, para não apagar o que está sendo escrito.
  s.onmessage = () => { if (rota().aba === "ajustes" && document.activeElement?.closest("#tela")) adiada = true; else carregar(); };
  s.onerror = () => { if (s.readyState === 2) setTimeout(ligarEventos, 3000); };
}
addEventListener("focusout", () => { if (adiada) { adiada = false; setTimeout(() => !document.activeElement?.closest("#tela") && carregar(), 300); } });
carregar().then(ligarEventos);
