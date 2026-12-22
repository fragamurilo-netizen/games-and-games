#!/usr/bin/env python3
"""Exporta a edição Windows x64, empacota os arquivos e verifica o ZIP."""
import argparse
import re
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Executável do Godot 4.7.2")
    parser.add_argument("--destino", type=Path, default=ROOT / "build" / "windows")
    args = parser.parse_args()
    destination = args.destino.resolve()
    destination.mkdir(parents=True, exist_ok=True)
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    version = re.search(r'^config/version="([0-9.]+)"$', project, re.MULTILINE)[1]
    name = f"CagePulse-{version}-Windows-x64"
    # Uma pasta nova impede que exportações antigas ou saves entrem no ZIP.
    with TemporaryDirectory(dir=destination) as temp:
        folder = Path(temp)
        subprocess.run(
            [args.godot, "--headless", "--path", str(ROOT),
             "--export-release", "Windows Desktop", str(folder / "CagePulse.exe")],
            check=True,
        )
        for filename in ["CagePulse.exe", "CagePulse.pck"]:
            if not (folder / filename).stat().st_size:
                raise SystemExit(f"Arquivo vazio na exportação: {filename}")
        files = [p for p in folder.iterdir() if p.suffix.lower() in {".exe", ".pck", ".dll"}]
        zip_path = folder / f"{name}.zip"
        with ZipFile(zip_path, "w", compression=ZIP_DEFLATED) as archive:
            for path in sorted(files):
                archive.write(path, f"{name}/{path.name}")
            guide = (ROOT / "docs" / "LEIA-ME-PC.txt").read_text(encoding="utf-8")
            archive.writestr(f"{name}/LEIA-ME.txt", guide.replace("\n", "\r\n").encode("utf-8-sig"))
        with ZipFile(zip_path) as archive:
            bad_file = archive.testzip()
            if bad_file:
                raise SystemExit(f"Arquivo inválido no ZIP: {bad_file}")
        print(zip_path.replace(destination / zip_path.name))


if __name__ == "__main__":
    main()
