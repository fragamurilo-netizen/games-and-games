class_name GroomCatalog
extends RefCounted
## Ficha de cada cabelo (`look.hs`) e barba (`look.bd`): para quem serve, comprimento, tipo de fio, família e se é do que se
## usa em 2026/27. O índice é o mesmo de FaceGen.HAIR_STYLES e FaceGen.BEARDS. Arquivo gerado por
## tools/cortes/catalogo_jogo.py: mude lá.

const SIZES := ["raspado", "curto", "medio", "longo"]
const STRANDS := ["liso", "ondulado", "cacheado", "crespo"]
const HAIR_KINDS := ["afro", "bob", "cacho", "crop", "curto", "flow", "franja", "locs", "longo", "medio", "militar", "moicano", "mullet", "para tras", "pixie", "preso", "raspado", "repartido", "social", "topete", "tranca", "twist"]
const BEARD_SIZES := ["nenhuma", "sombra", "curta", "media", "longa"]
const BEARD_KINDS := ["barba", "bigode", "cavanhaque", "costeleta", "limpo", "por fazer"]
## Cinco letras por cabelo: sexo (x = os dois), comprimento, fio, família e atual.
const HAIR := (
	"m03q0x10e0m10s0m10t0m13e0x12c0x23a0x33h0x30i0x32p0m13l0m03q0m10n0x33u0m10t0m10g0x10n0m10q0m10t0m21j0m20j0m21m0x31p0x13v0"
	+ "m23a0m03q0x10d0m31i0m10g0x33u0x13a0m20p0x32c0m13e0m11n0m13h0m13t0x23a0m21j0m10t0m03q0m23u0m12l0m20j0x10g0m13h0m10s0m22c0"
	+ "m12c0m03q0m31p0x31p0m21m0m10d0m10l0m03q0m33h0x12c0m10n0x32u0m10t0x31i0m11g0m10t0x22c0m23u0x10g0x33h0m13h0m11t0x10g0x23c0"
	+ "x23p0m23u0x33u0m10t0x31i0m10t0m03q0m13a0x31p0m10t0m30g0x21j0m03q0m13e0m10t0m12c0m10g0m10n0m10n0m22c0m23a0m23a0x33u0x33h0"
	+ "x33u0m31p0x30i0f20b0m22m0m10l0m03q0m11t0m10t0m10d0m10t0x31p0x32c0m13h0m03q0m12c0x23p0m10t0m10t0m10s0m10s0m10g0m10t0m12c0"
	+ "m12c0m13a0m13a0m03q0m13v0m33h0m11s0m11s0m20j0m10n0m10e0m20j0m03q0m03q0m10t0m10g0m21j0x22c0x23a0m23a0m23u0m31p0x30i0m21j0"
	+ "m11t0m12c0m10s0m03q0m10g0m10t0m20j0x22c0m13a0m10t0m10s0m13a0m03q0m10n0m10l0m23h0m10g0m10d0m12c0m03q0m10t0m23a0m23a0m23a0"
	+ "m13v0m23u0m13a0m33h0m23p0m03q0m13a0m23l0m22c0m23a0m23c0m30i0m10g0m12l0m00q0m10t0m12c0m13a0m33u0m13v0m13v0m10t0m10t0m13l0"
	+ "m03l0m10l0m22c0m23a0m22c0x33u0m33h0x31i0x32c0x31p0m10m0m13l0m10t0m10n0m13a0m23u0m23a0m21m0x31i0m11s0x22c0m10n0m13v0m20j0"
	+ "m22c0m10n0m21j0m13a0m10t0m32p0m23u0x31p0m10t0x21m0m10g0m20j0m10t0m10n0m10n0m20i0x20i0m32c0m10t0m33u0x33u0x22m0m11t0x23u0"
	+ "f30u0f30u0x23u0m33u0f30u0m10q0m10t0m10g0m11n0m13a0m10g0m22c0m13a0m10g0m21j0m21j0m10d0m00q0m01q0m11d0m11t0m12c0m13a0m03q0"
	+ "m21m0x21i0m13v0m23h0m22l0m11g0x32u0x23u0x33u0x30u0x31p0x32p0x33u0x33u0f30i0x32c0x20j0m11t0m03q0m03q0m11d0m11t0m11g0m12c0"
	+ "m23a0m21l0m11n0m01q0m22m0m13h0m13a0m11n0m13v0m31g0m30h0m21t0m23a0f20j0x23u0x33u0x33u0x32u0x33u0f30p0x33u0f31p0f31i0x33u0"
	+ "x00q0x11n0x11d0x12c0x13a0x03q0x11g0x23c0x21m0x11t0x13h0x21j0x23u0x33u0x30u0f31u0x33u0x33u0f30p0f30p0f32p0f33u0x23p0f30p0"
	+ "f31p0x32u0f30i0f31i0f21b0f32c0f11o0x33u0x00q0x11d0x10g0x13a0x10n0x11t0x12c0x32m0x13l0x23u0f31u0f30u0f31u0f23u0f33u0f23u0"
	+ "f32u0f32u0f31p0f23p0f30p0f31i0f22b0f11o0x03q0x00q0x03q0x03q0x03q0x10d0x11d0x10t0x10n0f11g0x11t0x10t0x21j0x13a0x23a0x13a0"
	+ "x12c0x12c0x22m0x21m0x12l0x13h0f13h0x23u0f31u0f31u0f31u0f31u0f23u0f32u0f32u0f33u0f30u0f32u0f32u0f33u0f32u0f30p0f32p0f31p0"
	+ "f30p0f32p0f31b0f32c0f30i0f31i0f12o0f10o0x03q0x03q0x03q0x03q0x10g0x11d0x11d0x10e0x10t0x11t0x12c0x23a0x13a0f21m0f13h0x23u0"
	+ "f31u0f33u0f33u0f32u0f31u0f32u0f33u0f33u0f30p0f31p0f33p0f20b0f31i0f32c0f11o0f12o0m10d1m21f1m21m1m22c1m13a1m23u1x23v1f30b1"
	+ "f30u1f30i1m00q1m00q1m03q1m10k1m00k1m03q1m03q1m10e1m10e1m10d1m11d1m10d1m11d1m10d1m10g1m21g1m20g1m20g1m20r1m10g1m10t1m20t1"
	+ "m20t1m11t1m10t1m10t1m20s1m10s1m10s1m20n1m20n1m21n1m20r1m20j1m21j1m21f1m21j1m21j1m31i1m20p1m31p1m30u1m23u1m10m1m20m1m22m1"
	+ "m21m1m21m1m20m1m10l1m10l1m20l1m13l1m12c1m22c1m22c1m12c1m22c1m22c1m22c1m12c1m13a1m13a1m03a1m03q1m13a1m23a1m23a1m23a1m13a1"
	+ "m13v1m23v1m23v1m23v1m23u1m23u1m23u1m13u1m13u1m23u1m23u1m23u1m13h1m23h1m23h1x33h1m13h1x13h1m13h1f20b1f30b1f20b1f20b1f20b1"
	+ "f30b1f20b1f30b1f30b1f20e1f20e1f10e1f10e1f20e1f10e1f20m1f00e1f30j1f30c1f30i1f30i1f30i1f30i1f30i1f30i1f30i1f30c1f30i1f20a1"
	+ "f20a1f30u1f30u1f30u1f30u1f30u1f30u1f30p1f30p1f30p1f30p1f30p1f30p1f30p1f30p1f30u1f30u1f30u1f20u1f30u1f30v1f30h1f10u1f20u1"
	+ "f30u1f20v1f30v1f20u1f30u1")
## Quatro letras por barba: tamanho, bigode, família e atual.
const BEARD := (
	"00e011f021a031a020c011b010f021c011f041a011f011b010c021a021c030a011b021a021c041c011b011b011c021c041a021a021a011f041a011c0"
	+ "31a011b021a011c021a010f021a041a011b011b011b011f041a041a020a021a011f020c021a031c031a021a011f011b011b011c020c031c020a020a0"
	+ "41a041a011f021c011f010d011f011f031a021a011b010c041a041a011c021a021a031c011f041a011f011f021a021a031a021a011f010c011c011c0"
	+ "11f020a021a011f011c011b031a041a011b011c011f021a011c031a021c011c011c010f011f021a031c021a021a011f011c041a021a011c010d011f0"
	+ "41a021a011f031a021c021a011f011f011f011f020c021a021c021a021c021c041a041a031a031a021a021a011c021a021a011c020a011f031a021a0"
	+ "41a021a011f011c021a011c021a040c021a021a031a021c011f020a021a021a021a011f030a011f011f011b011b030c041c021a020a021a031a031a0"
	+ "31a041a040a041a041a011f011f011c011b011b021c031c030c031c021a020a021a021a031a030a031a031a040a041a041a011f011f010f011b011c0"
	+ "11b021c031c030c021a021a021a031a031a031a040a041a041a011f011f011b021c021a021a021a031a030a031a041a041a011f011f011f011f011b0"
	+ "11b011b011c020c021c031c021c021a021a021a020a021a031a031a031a030a031a041a041a041a011f011f011f011b011c021c031c021a011f021a0"
	+ "31a031a031a031a041a041a021a111f141a121c111f111f121a111f121a121a121a121a121a121a131a131a121a121a121a121a121a131a141a141a1"
	+ "40a141a141a141a141a141a141a131c121a121a121a141c121c121c111b111b111b111f111b121a120d121a121a1")


## {id, nome, sexo ("m", "f" ou ""), comprimento, fio, familia, atual}
static func hair(i: int) -> Dictionary:
	var at := clampi(i, 0, HAIR.length() / 5 - 1) * 5
	return {"id": at / 5, "nome": FaceGen.HAIR_STYLES[at / 5], "sexo": "" if HAIR[at] == "x" else HAIR[at], "comprimento": SIZES[int(HAIR[at + 1])],
		"fio": STRANDS[int(HAIR[at + 2])], "familia": HAIR_KINDS[HAIR.unicode_at(at + 3) - 97], "atual": HAIR[at + 4] == "1"}


## {id, nome, tamanho, bigode, familia, atual}
static func beard(i: int) -> Dictionary:
	var at := clampi(i, 0, BEARD.length() / 4 - 1) * 4
	return {"id": at / 4, "nome": FaceGen.BEARDS[at / 4], "tamanho": BEARD_SIZES[int(BEARD[at])], "bigode": BEARD[at + 1] == "1",
		"familia": BEARD_KINDS[BEARD.unicode_at(at + 2) - 97], "atual": BEARD[at + 3] == "1"}


static func hair_count() -> int:
	return HAIR.length() / 5


static func beard_count() -> int:
	return BEARD.length() / 4
