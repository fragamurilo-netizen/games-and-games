#!/usr/bin/env bash
# Gera o App Bundle (AAB) da Play Store a partir da pasta montada por tools/edicao_loja.sh.
# Uso: bash tools/edicao_loja_aab.sh PASTA_DA_LOJA [PACOTE]
# Precisa do Godot com os modelos Android (TEMPLATES=1 tools/setup_godot.sh), Java 17 ou mais novo, o Android SDK 36
# configurado no editor e a chave de envio em GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER e _PASSWORD.
# Só altera a cópia: o projeto original continua com o pacote e o APK de sempre.
set -euo pipefail
dir="${1:?informe a pasta da edição da loja}"; pkg="${2:-com.cagepulse.mma}"
[[ -f "$dir/data/edicao_loja.json" ]] || { echo "$dir não é uma edição da loja." >&2; exit 1; }
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?falta a chave de envio}"
python3 -I - "$dir/export_presets.cfg" "$pkg" <<'P'
import re, sys
path, pkg = sys.argv[1:]
head, sep, rest = open(path, encoding="utf-8").read().partition("[preset.1]")
for key, val in {"gradle_build/use_gradle_build": "true", "gradle_build/export_format": "1",
                 "package/unique_name": f'"{pkg}"', "export_path": '"build/CagePulse-MMA.aab"'}.items():
    head, n = re.subn(rf"(?m)^{re.escape(key)}=.*$", lambda m: f"{key}={val}", head)
    if n != 1:
        sys.exit(f"Não achei {key} no preset Android.")
open(path, "w", encoding="utf-8").write(head + sep + rest)
# O plugin de compras só é ligado aqui: o APK da versão pessoal não usa a Google Play.
proj = sys.argv[1].removesuffix("export_presets.cfg") + "project.godot"
text = open(proj, encoding="utf-8").read()
if "GodotGooglePlayBilling" not in text:
    open(proj, "a", encoding="utf-8").write('\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/GodotGooglePlayBilling/plugin.cfg")\n')
P
mkdir -p "$dir/build"; rm -f "$dir/build/CagePulse-MMA.aab"
[[ -d "$dir/.godot/imported" ]] || godot --headless --path "$dir" --import
# Os elencos prontos da Luta rápida, montados com os dados desta cópia (25 s). Sem eles a primeira luta espera a montagem.
perfil="$(mktemp -d)"; trap 'rm -rf "$perfil"' EXIT
XDG_DATA_HOME="$perfil" godot --headless --path "$dir" --script res://tools/elencos.gd -- --gravar
# MAVEN_ESPELHO: endereço consultado antes do Maven Central, que na nuvem responde "429" às vezes. Ex.:
# https://maven-central.storage-download.googleapis.com/maven2/ (espelho do Google). Vale com o modelo já instalado:
# se a primeira tentativa falhar com 429, rode de novo com a variável.
if [[ -n "${MAVEN_ESPELHO:-}" && -d "$dir/android/build" ]] && ! grep -qF "$MAVEN_ESPELHO" "$dir/android/build/build.gradle"; then
  sed -i "s#mavenCentral()#maven { url \"$MAVEN_ESPELHO\" }; mavenCentral()#" "$dir/android/build/build.gradle" "$dir/android/build/settings.gradle"
fi
[[ -d "$dir/android/build" ]] && tpl=() || tpl=(--install-android-build-template)
godot --headless --path "$dir" "${tpl[@]}" --export-release Android build/CagePulse-MMA.aab
[[ -s "$dir/build/CagePulse-MMA.aab" ]] || { echo "O AAB não saiu." >&2; exit 1; }
ls -l "$dir/build/CagePulse-MMA.aab"
