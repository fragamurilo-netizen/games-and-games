"""Baixa o conteúdo opcional da edição Estúdio e confere SHA-256. Python 3.9+."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import argparse
import json
import time
from urllib.request import Request, urlopen

BASE = Path(__file__).resolve().parent
BLOCK = 32 * 1024 * 1024


def matches(path, size, expected):
    if not path.is_file() or path.stat().st_size != size:
        return False
    digest = sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(4 * 1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest() == expected


def install(root, name, info, verify):
    url, size, digest = info
    target = (root / name).resolve()
    if root not in target.parents or target.suffix not in (".jpg", ".gguf"):
        raise ValueError(name)
    if not url.startswith(("https://dl.polyhaven.org/", "https://huggingface.co/Qwen/")):
        raise ValueError(url)
    if matches(target, size, digest):
        return
    if verify:
        raise ValueError("Arquivo ausente ou incorreto em " + name)
    target.parent.mkdir(exist_ok=True, parents=True)
    partial = target.with_suffix(target.suffix + ".part")
    while True:
        pos = partial.stat().st_size if partial.exists() else 0
        if pos >= size:
            break
        end = min(size, pos + BLOCK)
        headers = {"User-Agent": "Vigiados-Estudio/0.4"}
        if pos or end < size:
            headers["Range"] = f"bytes={pos}-{end-1}"
        for attempt in range(5):
            try:
                request = Request(url, headers=headers)
                with urlopen(request, timeout=120) as response:
                    if response.status == 206:
                        if response.headers.get("Content-Range") != f"bytes {pos}-{end-1}/{size}":
                            raise IOError("Trecho diferente do solicitado")
                    elif response.status != 200 or pos or end < size:
                        raise IOError("Servidor sem retomada de download")
                    data = response.read(end - pos + 1)
                    if len(data) != end - pos:
                        raise IOError("Download incompleto")
                break
            except OSError:
                if attempt == 4:
                    raise
                time.sleep(2 ** attempt)
        with partial.open("ab") as file:
            file.write(data)
        if size > BLOCK:
            print(name, f"{100 * end / size:.1f}%", flush=True)
    if not matches(partial, size, digest):
        partial.rename(partial.with_suffix(".invalido"))
        raise ValueError("SHA-256 incorreto em " + name)
    partial.replace(target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pasta", type=Path, default=BASE / "Estudio")
    parser.add_argument("--verificar", action="store_true")
    parser.add_argument("--parte", choices=("Casa", "Modelo", "Tudo"), default="Tudo")
    args = parser.parse_args()
    files = json.loads((BASE / "arquivos.json").read_text(encoding="utf8"))
    jobs = [(key, info) for key, info in files.items() if args.parte == "Tudo" or key.startswith(args.parte + "/")]
    print(f"{len(jobs)} arquivos, {sum(v[1] for _, v in jobs) / 1e9:.2f} GB no total.", flush=True)
    with ThreadPoolExecutor(3) as pool:
        checks = [pool.submit(install, args.pasta.resolve(), name, data, args.verificar) for name, data in jobs]
        for index, check in enumerate(checks, 1):
            check.result()
            if index % 20 == 0:
                print("Verificados", index, flush=True)
    print("Tudo conferido. O jogo pode ser aberto.")


if __name__ == "__main__":
    main()
