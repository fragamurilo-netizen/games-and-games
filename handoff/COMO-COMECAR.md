# Como começar no CagePulse

Para quem nunca abriu este projeto. Aqui está como preparar a máquina, abrir, testar e gerar cada versão. O que está pronto e o que falta fica em `HANDOFF.md`, nesta mesma pasta.

Testado em 30/12/2026 num clone limpo, em Linux (Ubuntu 24.04), no commit `53515f96` da branch `claude/project-thread-uub0pu`. O que não deu para testar está no fim.

## 1. O que instalar

| Para | Precisa |
|---|---|
| Abrir, jogar e rodar provas | Git, **Godot 4.7.2** (versão exata, edição padrão, sem .NET), Python 3 e, no Linux, `curl` e `unzip` |
| Tirar fotos das telas no Linux | `xvfb` e os drivers Mesa |
| Gerar APK | Java 17 ou mais novo (testado com o 21), Android SDK com `platforms;android-36` e `build-tools;34.0.0`, modelos de exportação do Godot |

Reserve uns 5 GB: o clone ocupa 1,7 GB, e o resto é Godot, modelos e SDK.

No Ubuntu:

```sh
sudo apt install git curl unzip python3 python3-numpy python3-pil xvfb libgl1-mesa-dri openjdk-21-jdk-headless
```

## 2. Clonar

O repositório tem vários jogos. O CagePulse fica em `noite-de-luta/`, porque o jogo se chamava Noite de Luta.

Primeiro veja se a 4.23 já chegou à `main`:

```sh
git clone --filter=blob:none https://github.com/fragamurilo-netizen/games-and-games.git
cd games-and-games
git show origin/main:noite-de-luta/project.godot | grep config/version
```

- **Mostrou 4.23.0 ou mais:** trabalhe a partir da `main`.
- **Mostrou 3.99.0:** a junção ainda não terminou. Use a branch mais completa:

```sh
git switch claude/project-thread-uub0pu
```

Crie sempre uma branch sua antes de mudar algo: `git switch -c minha-branch`.

## 3. Preparar e abrir

Tudo daqui em diante roda dentro de `noite-de-luta/`.

**Linux.** Instala o Godot em `~/.local/bin`, baixa os modelos Android e faz a primeira importação (cerca de 1 minuto e meio):

```sh
cd noite-de-luta
TEMPLATES=1 bash tools/setup_godot.sh
export PATH="$HOME/.local/bin:$PATH"
```

**Windows.** Baixe o [Godot 4.7.2](https://github.com/godotengine/godot/releases/tag/4.7.2-stable), abra `noite-de-luta/project.godot` e espere a importação. Não use o assistente `tools/preparar_windows.ps1`: ele ainda aponta para uma branch de 15/12 (3.11.0).

Na primeira importação aparecem erros de fonte e de tema, porque os arquivos ainda estão sendo criados. Na segunda não pode aparecer nenhum.

| Para | Comando |
|---|---|
| Abrir o editor (F5 joga) | `godot -e --path .` |
| Jogar como no celular | `godot --path .` |
| Jogar com a interface de PC | `godot --path . -- --pc` |

As carreiras salvas ficam em `~/.local/share/godot/app_userdata/CagePulse MMA` no Linux e em `%APPDATA%\Godot\app_userdata\CagePulse MMA` no Windows.

## 4. Rodar as provas

As provas usam a mesma pasta das suas carreiras. Separe antes, no terminal das provas:

```sh
export XDG_DATA_HOME="$(mktemp -d)"
```

As que valem em qualquer mudança, com o tempo que levaram aqui:

```sh
godot --headless --path . --script res://tools/check_scripts.gd                       # 1 min; tem de terminar em "com erro: 0"
bash tools/ci_run.sh lutas res://tools/fight_soak.gd -- --n=20 --seed=7               # 30 s
bash tools/ci_run.sh distancia-soco res://tools/distancia_soco_probe.gd               # 1 min 40 s
bash tools/ci_run.sh save res://tools/release_compat_probe.gd -- --in=res://tests/saves/2.1.0-empresario-26sem.json.gz   # 30 s
```

Use `tools/ci_run.sh` sempre que puder: o Godot sai com código 0 mesmo quando um script quebra no meio, e esse atalho pega o erro.

Fotos das telas, no Linux (cerca de 2 minutos):

```sh
GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true xvfb-run -a -s "-screen 0 1900x1900x24" \
  godot --audio-driver Dummy --path . --resolution 780x1688 \
  --script res://tools/design_shots.gd -- --runner=mods_shots_runner --out=/tmp/telas
```

A lista completa é a do GitHub, em `.github/workflows/verificar-noite-de-luta.yml`. Ela roda sozinha em todo PR que mexe no jogo e leva até 50 minutos. Um envio novo cancela a rodada anterior, então junte as mudanças antes de enviar. Outras ferramentas estão no fim de `docs/HANDOFF.md`, em "Comandos".

## 5. Gerar o APK da versão licenciada

É o jogo do próprio projeto, com o pacote `com.noitedeluta.mma`.

**Pelo GitHub, sem instalar nada:** em Actions, abra **APK do Noite de Luta**, escolha a branch em Run workflow e baixe o arquivo no fim da rodada (uns 4 minutos).

**Na sua máquina:** instale o Android SDK e ajuste os caminhos das duas primeiras linhas.

```sh
export ANDROID_HOME="$HOME/android-sdk"
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64

# Android SDK, só na primeira vez
mkdir -p "$ANDROID_HOME/cmdline-tools"
curl -fsSL -o /tmp/ct.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
unzip -q /tmp/ct.zip -d "$ANDROID_HOME/cmdline-tools" && mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
yes | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" 'platforms;android-36' 'build-tools;34.0.0' 'platform-tools'

# Chave de teste e configuração do Godot, só na primeira vez
mkdir -p "$HOME/.android" "$HOME/.config/godot"
[ -f "$HOME/.android/debug.keystore" ] || keytool -genkeypair -noprompt -keystore "$HOME/.android/debug.keystore" -storepass android -keypass android \
  -alias androiddebugkey -dname 'CN=Android Debug,O=Android,C=US' -keyalg RSA -keysize 2048 -validity 10000
```

Se você nunca abriu o editor nesta máquina, crie a configuração dele assim. Se já abriu, não rode este bloco, que apaga suas preferências: preencha os mesmos três campos em Editor > Configurações do Editor > Exportar > Android.

```sh
cat > "$HOME/.config/godot/editor_settings-4.7.tres" <<CONFIG
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/debug_keystore = "$HOME/.android/debug.keystore"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
CONFIG
```

Depois, a cada APK (cerca de 45 segundos):

```sh
unset XDG_DATA_HOME          # com ela definida, o Godot não acha os modelos de exportação
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/.android/debug.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
mkdir -p build
godot --headless --path . --export-release Android build/CagePulse-teste.apk
"$ANDROID_HOME/build-tools/34.0.0/apksigner" verify --print-certs build/CagePulse-teste.apk
```

### Assinatura: leia antes de mandar um APK ao Eduardo

Os dois caminhos acima usam **chave de teste**. O Android recusa esse APK por cima do jogo do Eduardo, e desinstalar o jogo **apaga a carreira dele**.

O APK dele precisa da chave dele. Ela existe só no PC do Eduardo, em `Downloads\cagepulse-signing.zip`, com a senha e o apelido da chave dentro. Peça a ele, por um canal seguro, ou deixe que a assinatura seja feita no PC dele. Com o zip extraído numa pasta temporária fora do repositório:

```sh
P=/pasta/temporaria/cagepulse-signing
tr -d '\r\n' < "$P/senha.txt" > "$P/s"
"$ANDROID_HOME/build-tools/34.0.0/apksigner" sign --ks "$P/CagePulse.p12" --ks-type PKCS12 \
  --ks-key-alias "$(tr -d '\r\n' < "$P/NDL_KEY_ALIAS.txt")" --ks-pass "file:$P/s" \
  --out CagePulse-assinado.apk build/CagePulse-teste.apk
"$ANDROID_HOME/build-tools/34.0.0/apksigner" verify --print-certs CagePulse-assinado.apk
```

Só entregue se o certificado SHA-256 começar com **`353de71e`**. Apague a pasta temporária no fim. Chave, senha e APK nunca entram no Git, que é público.

A chave que está em `cagepulse-chave/`, nos arquivos do projeto, é de outro aplicativo, o "CagePulse Novo" (certificado `419a5764`). Não serve para este jogo.

## 6. Gerar a edição da loja

É uma cópia do jogo feita por script, só com nomes, marcas e rostos fictícios. O projeto original não muda. Precisa de um código que já tenha `tools/edicao_loja.sh` (a branch da seção 2 tem).

```sh
bash tools/edicao_loja.sh /tmp/loja                # 40 s; tem de terminar em "0 sobras"
godot --headless --path /tmp/loja --import
godot --path /tmp/loja                             # joga a edição da loja
```

O script apaga a pasta de destino a cada vez. Nunca publique nem grave material a partir do projeto original. Os detalhes estão em `docs/EDICAO_LOJA.md`.

Para o pacote da loja (AAB) falta um segundo script, que ainda está só na branch `claude/project-thread-irr431` (PR 352). Se `tools/edicao_loja_aab.sh` já existir na sua cópia, use a sua:

```sh
git fetch origin claude/project-thread-irr431
git show FETCH_HEAD:noite-de-luta/tools/edicao_loja_aab.sh > /tmp/edicao_loja_aab.sh
bash /tmp/edicao_loja_aab.sh /tmp/loja
```

Ele usa o mesmo Java, o mesmo SDK e as mesmas variáveis de chave da seção 5. Com a chave de teste, o arquivo serve só para conferir. O AAB sai em `/tmp/loja/build/`.

Se parar em "429 Too Many Requests", o servidor de bibliotecas do Java recusou os downloads. Troque pelo espelho do Google, só na cópia gerada, e rode o segundo script de novo (cerca de 1 minuto):

```sh
sed -i 's#mavenCentral()#maven { url "https://maven-central.storage-download.googleapis.com/maven2/" }#' \
  /tmp/loja/android/build/settings.gradle /tmp/loja/android/build/build.gradle
bash /tmp/edicao_loja_aab.sh /tmp/loja
```

## 7. Onde fica cada coisa

Dentro de `noite-de-luta/`:

| Pasta | O que tem |
|---|---|
| `scripts/autoload/` | Estado do jogo e carreiras salvas, telas, som e retratos |
| `scripts/models/` | Lutador, luta, evento, equipe e mundo |
| `scripts/generation/` | Criação do mundo, dos atletas, nomes e rostos |
| `scripts/systems/` | Regras: motor da luta (`fight_engine.gd`), carreira (`career.gd`), ranking, contratos |
| `scripts/ui/screens/` e `scripts/ui/components/` | Telas e peças de tela |
| `scripts/ui/fight2d/` | A luta na tela, em 2D e em 3D. Tudo do 3D também mora aqui |
| `scripts/ui/pc/` | Interface de computador |
| `data/` | Mundo, nomes, traduções, rostos e corpos |
| `tools/` | Provas, geradores e fotos de tela |
| `tests/saves/` | Carreiras de versões antigas, que precisam continuar abrindo |
| `mods/` | Pacote oficial e catálogo da aba Mods |
| `docs/` | Documentação |

`podium/`, `work-day/` e `cidades-vivas/`, na raiz, são outros jogos. Não mexa neles.

### Documentos, na ordem de leitura

1. `AGENTS.md` na raiz: regras do repositório.
2. `noite-de-luta/AGENTS.md`: convenções do código e o que rodar em cada tipo de mudança.
3. `noite-de-luta/CLAUDE.md`: como trabalhar e entregar.
4. `noite-de-luta/docs/HANDOFF.md`: o que cada versão mudou, da mais nova para a mais antiga.
5. O documento da área: `LUTA_3D.md`, `MOVIMENTO_4_18_0.md`, `ROSTOS_4_22_0.md`, `FASES_CARREIRA.md`, `PRESIDENTE.md`, `BOXE.md`, `EDICAO_LOJA.md`, `MODS.md`.

O `CLAUDE.md` da raiz ainda manda para a versão 3.11.0 e a branch `codex/ndl-197-luz`. Está velho: ignore essa parte.

### Branches

| Branch | O que é |
|---|---|
| `main` | Base do repositório. Estava na 3.99.0 em 30/12, recebendo a 4.23 |
| `claude/project-thread-ujz6ex` | 4.22.1, o último APK entregue (PR 341) |
| `claude/project-thread-raxd2y` | 4.23.0 (PR 349) |
| `claude/project-thread-uub0pu` | 4.23.0 com a edição da loja e a aba Mods (PR 350) |
| `claude/project-thread-pk89fe` | Luta 3D mais leve (PR 347) |
| `claude/project-thread-p8thki` | Arena e transmissão (PR 346) |
| `claude/project-thread-53v9o9` | Controles e finalizações (PR 348) |
| `claude/project-thread-c30s93` | Luta rápida, Competição, Noite e Arcade (PR 351) |
| `claude/project-thread-frshpk` | Golpes, clinch e quedas, sem PR ainda |
| `claude/project-thread-irr431` | Ferramentas da loja (PR 352) |

Os PRs são empilhados: o 346, o 347, o 348, o 350 e o 351 partem do 349, que parte do 341. O 352 parte do 350. As outras branches `claude/*`, `codex/*` e `backup/*` são antigas ou de outros jogos.

## 8. Para entregar uma versão

1. Suba o número em três lugares: `config/version` em `project.godot`, `version/name` e `version/code` em `export_presets.cfg`. O código precisa ser maior que o último usado (286, da 4.23.0).
2. Escreva uma rodada nova no topo de `docs/HANDOFF.md`.
3. Criou tela ou `class_name`? Importe de novo, rode `python3 tools/gen_screen_warmup.py` e inclua os arquivos `.gd.uid` no commit.
4. Mudou o desenho do retrato? Suba `Portraits.VERSION` em `scripts/autoload/portraits.gd`.
5. Mudou o resultado da simulação de propósito? Regrave com `tools/world_fingerprint.gd -- --write`.
6. Abra o PR e espere as provas. Textos, commits e PRs são em português do Brasil.

## 9. Problemas conhecidos

- **Fotos no Linux terminam em "Aborted" (código 134).** Acontece ao fechar o Godot, depois de tudo salvo. Vale a linha "0 falhas" antes disso e as imagens na pasta. A causa não foi achada.
- **Fechar o jogo nos primeiros segundos mostra erros de recurso.** O carregamento é interrompido no meio. Em testes com `--quit-after`, use 6000 quadros.
- **Retratos não carregam com `--headless`.** Para conferir rosto, use `xvfb-run`.
- **"No export template found"** com os modelos instalados: a variável `XDG_DATA_HOME` ficou definida no terminal. Rode `unset XDG_DATA_HOME`.
- **Erro "adb: cannot connect to daemon" ao exportar.** Sem celular ligado, pode ignorar.
- **Provas do GitHub cortadas por tempo.** As máquinas variam uns 30%. Veja se alguma prova falhou de verdade antes de mexer no código.
- **`trait` é palavra reservada** no Godot 4.7.
- **"Baixar tudo" da aba Mods** lê o catálogo da `main`. Dá erro enquanto o PR 350 não estiver lá.

## 10. O que não foi conferido

- **Celular:** nenhum APK foi aberto em aparelho de verdade, e nenhum controle físico foi testado.
- **Windows:** os passos do Windows e o ZIP de PC (`docs/WINDOWS.md`) não foram refeitos.
- **Assinatura com a chave do Eduardo:** funcionou em 30/12 no PC dele, com a 4.22.1. Não foi repetida no clone limpo, porque a chave não sai de lá.
- **`apt install`:** a máquina do teste já tinha esses pacotes.
- **Lista completa de provas:** no clone limpo rodei só as da seção 4. A completa roda no GitHub.
