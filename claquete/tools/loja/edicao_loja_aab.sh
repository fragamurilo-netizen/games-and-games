#!/usr/bin/env bash
# Gera o App Bundle (AAB) da Play Store, com o plugin de compras ligado, a partir da pasta montada por edicao_loja.sh.
# Uso: bash tools/loja/edicao_loja_aab.sh PASTA_DA_LOJA        (só altera a cópia)
# Precisa do Godot com os modelos Android, Java 17 ou mais novo, o Android SDK 36 configurado no editor e a chave de envio
# do Filmdom em GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER e _PASSWORD.
# MAVEN_ESPELHO: endereço que substitui o Maven Central quando ele recusa conexões (nuvem).
set -euo pipefail
dir="${1:?informe a pasta da edição da loja}"
[[ -f "$dir/data/edicao_loja.json" ]] || { echo "$dir não é uma edição da loja." >&2; exit 1; }
grep -q 'loja_teste' "$dir/export_presets.cfg" && { echo "Esta cópia é a de teste, com loja de mentira. Monte outra sem 'teste'." >&2; exit 1; }
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?falta a chave de envio}"
python3 -I - "$dir" <<'P'
import re, sys
d = sys.argv[1]
p = d + "/export_presets.cfg"
t = open(p, encoding="utf-8").read()
for k, v in {"gradle_build/use_gradle_build": "true", "gradle_build/export_format": "1"}.items():
    t, n = re.subn(rf"(?m)^{re.escape(k)}=.*$", f"{k}={v}", t)
    if n != 1:
        sys.exit(f"Não achei {k} no preset Android.")
open(p, "w", encoding="utf-8").write(t)
p = d + "/project.godot"
t = open(p, encoding="utf-8").read()
if "[editor_plugins]" not in t:
    open(p, "a", encoding="utf-8").write('\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/GodotGooglePlayBilling/plugin.cfg")\n')
P
[[ -d "$dir/.godot/imported" ]] || godot --headless --path "$dir" --import
if [[ ! -d "$dir/android/build" ]]; then
  # O modelo é um zip que o próprio Godot instala; aqui ele é aberto direto para poder trocar o espelho antes de compilar.
  v="$(godot --version | cut -d. -f1-4)"; m="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$v/android_source.zip"
  mkdir -p "$dir/android/build"; unzip -q "$m" -d "$dir/android/build"; echo "$v" > "$dir/android/.build_version"; touch "$dir/android/build/.gdignore"
fi
if [[ -n "${MAVEN_ESPELHO:-}" ]]; then
  { grep -rl 'mavenCentral()' "$dir/android/build" --include='*.gradle' || true; } | xargs -r sed -i "s|mavenCentral()|maven { url '$MAVEN_ESPELHO' }|"
fi
mkdir -p "$dir/build/android"; rm -f "$dir/build/android/Filmdom.aab"
godot --headless --path "$dir" --export-release Android build/android/Filmdom.aab
[[ -s "$dir/build/android/Filmdom.aab" ]] || { echo "O AAB não saiu." >&2; exit 1; }
ls -l "$dir/build/android/Filmdom.aab"
