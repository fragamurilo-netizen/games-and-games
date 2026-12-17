#!/usr/bin/env python3
"""Exporta Cidades Vivas para Windows x64 e abre o pacote gerado sem janela.

Uso na pasta do jogo: python3 tools/export_windows.py
Requer Python 3.10+, Godot 4.7.2 no PATH e os modelos de exportação oficiais
dessa versão. A saída é build/CidadesVivas-Windows-x64.zip. Não usa nem
substitui o export_presets.cfg ou os dados salvos de quem está desenvolvendo.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile
import hashlib
import os
import shutil
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[1]
VERSION = "4.7.2"
PRESET = """[preset.0]
name="Windows"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.dat"
exclude_filter=""
export_path=""
script_export_mode=2

[preset.0.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
"""


def run_godot(cwd: Path, *args: str) -> str:
    # O Godot pode sair com código zero mesmo que um script não compile.
    result = subprocess.run(
        ["godot", "--headless", *args], cwd=cwd, timeout=600,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
    )
    errors = ("SCRIPT ERROR", "Parse Error", "Compile Error", "ERROR:")
    # Na primeira importação, o autoload pode pedir uma fonte antes de o editor
    # gerar o .import dela. Reabra com o cache pronto e exija uma passagem limpa.
    if args == ("--import",) and result.returncode == 0 and '.ttf" has no resource loaders' in result.stdout:
        return run_godot(cwd, "--import", "--editor")
    # Mesma ressalva de tools/ci_run.sh para a saída forçada por --quit-after.
    faults = [line for line in result.stdout.splitlines() if any(e in line for e in errors)]
    if "--quit-after" in args:
        for line in faults.copy():
            if line.startswith("ERROR: ") and " resources still in use at exit" in line:
                print("Aviso ao encerrar a partida de teste:", line, flush=True)
                faults.remove(line)
    if result.returncode or faults:
        print(result.stdout, flush=True)
        raise SystemExit(f"Falha no Godot: {' '.join(args)} (código {result.returncode}).")
    return result.stdout


def verify_exe(exe: Path) -> None:
    # Confere o cabeçalho PE x64 e o rodapé do PCK embutido pelo Godot.
    with exe.open("rb") as f:
        if f.read(2) != b"MZ":
            raise SystemExit("O arquivo gerado não é um executável Windows.")
        f.seek(0x3C)
        f.seek(int.from_bytes(f.read(4), "little"))
        if f.read(6) != b"PE\x00\x00\x64\x86":
            raise SystemExit("A arquitetura do executável não é x86_64.")
        f.seek(-12, os.SEEK_END)
        size, tag = struct.unpack("<Q4s", f.read(12))
        if tag != b"GDPC" or size <= 0 or size > exe.stat().st_size - 12:
            raise SystemExit("Rodapé do pacote embutido inválido.")
        f.seek(-12 - size, os.SEEK_END)
        if f.read(4) != b"GDPC":
            raise SystemExit("Cabeçalho do pacote embutido inválido.")


def main() -> None:
    version = subprocess.check_output(["godot", "--version"], text=True).strip()
    if not version.startswith(VERSION + ".stable"):
        raise SystemExit(f"Use Godot {VERSION} estável. Versão encontrada: {version}")
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    output = build / "CidadesVivas-Windows-x64.zip"
    with TemporaryDirectory(prefix="cv-", dir=build) as tmp:
        # Projeto independente: nenhuma configuração local ou arquivo de teste no ZIP.
        work = Path(tmp)
        project = work / "jogo"
        project.mkdir()
        for name in ("project.godot", "icon.svg"):
            shutil.copy2(ROOT / name, project / name)
        for name in ("assets", "data", "scenes", "scripts"):
            shutil.copytree(ROOT / name, project / name, ignore=shutil.ignore_patterns("*.import"))
        (project / "export_presets.cfg").write_text(PRESET, encoding="utf-8")
        print(f"Importando e exportando com Godot {version}...", flush=True)
        run_godot(project, "--import")
        dist = work / "Windows"
        dist.mkdir()
        exe = dist / "CidadesVivas.exe"
        run_godot(project, "--export-release", "Windows", str(exe))
        verify_exe(exe)

        # O motor lê o PCK do próprio EXE, fora da pasta do código. Não é
        # emulação do Windows nem validação de driver gráfico, áudio ou controle.
        print("Conferindo o menu e uma nova partida no pacote embutido...", flush=True)
        state = work / "estado"
        state.mkdir()
        for key in ("XDG_DATA_HOME", "APPDATA", "HOME"):
            os.environ[key] = str(state)
        run_godot(dist, "--main-pack", str(exe), "--quit-after", "60")
        log = run_godot(dist, "--main-pack", str(exe), "--quit-after", "180", "--", "--direto")
        expected = ("população:", "[costa_verde] dados prontos", "[carregamento] pronto")
        if not all(token in log for token in expected):
            print(log)
            raise SystemExit("A partida não concluiu o carregamento de Costa Verde.")

        # Usa o menu de verdade no pacote e um perfil novo. O script de teste
        # fica fora do ZIP. A partida livre acima não substitui essa cobertura.
        os.environ["CV_TEST_DIR"] = str(state)
        print("Abrindo Maré Alta pelo menu do pacote...", flush=True)
        result = run_godot(dist, "--main-pack", str(exe), "--script", str(ROOT / "tools/windows_smoke.gd"))
        if "PACOTE OK:" not in result:
            print(result)
            raise SystemExit("A validação do menu do pacote não terminou.")
        print(next(line for line in result.splitlines() if "PACOTE OK:" in line), flush=True)

        with ZipFile(work / output.name, "w", compression=ZIP_DEFLATED) as z:
            for f in sorted(dist.rglob("*")):
                if f.is_file():
                    z.write(f, f.relative_to(dist))
            z.write(project / "assets/fonts/OFL.txt", "Licencas/Barlow-OFL.txt")
            z.writestr("Licencas/Godot.txt", (
                "Godot Engine: https://godotengine.org/license/\n"
                f"Terceiros: https://github.com/godotengine/godot/blob/{VERSION}-stable/COPYRIGHT.txt\n"
            ))
        (work / output.name).replace(output)
    digest = hashlib.sha256()
    with output.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(chunk)
    print(f"{output}\nSHA256: {digest.hexdigest()}")


if __name__ == "__main__":
    main()
