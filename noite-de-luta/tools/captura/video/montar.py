"""Gera o conversor offline. Os recursos do MediaPipe ficam fora do git."""
import argparse
from base64 import b64encode
from hashlib import sha256
from pathlib import Path
import tarfile
from urllib.request import urlopen

LIB = ("https://registry.npmjs.org/@mediapipe/tasks-vision/-/tasks-vision-0.10.21.tgz",
       "343736570f433c0100ffc360dbe70f09cc502a5fc573f5cd95954692edc9cfde")
POSE = ("https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_full/float16/1/pose_landmarker_full.task",
        "5134a3aad27a58b93da0088d431f366da362b44e3ccfbe3462b3827a839011b1")
HERE = Path(__file__).resolve().parent


def obtain(file, entry):
    url, digest = entry
    if not file.is_file():
        with urlopen(url, timeout=150) as data:
            content = data.read()
        if sha256(content).hexdigest() != digest:
            raise ValueError(f"Conteúdo inesperado em {url}")
        file.write_bytes(content)
    if sha256(file.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Conteúdo inesperado em {file}")
    return file


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('saida', type=Path)
    parser.add_argument('--cache', type=Path, default=Path.home()/'.cache'/'cagepulse')
    parser.add_argument('--exemplo', type=Path, help='Treino.mp4 com o atleta fictício da edição 4.0.8')
    parser.add_argument('--corpo', type=Path, help='Imagem PNG de exemplo de um lutador fictício gerado no jogo')
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    package = obtain(args.cache/'mediapipe-tasks-vision-0.10.21.tgz', LIB)
    model = obtain(args.cache/'pose.task', POSE)
    data = {'POSE': model.read_bytes()}
    data['EXAMPLE'] = b''
    data['BODY_SAMPLE'] = args.corpo.read_bytes() if args.corpo else b''
    if args.exemplo:
        clip = args.exemplo.read_bytes()
        if sha256(clip).hexdigest() != 'dc1afafde6dbfd566b186a90f9c923e6784d44905edd8d1613aaa9be6d3c01a1':
            raise ValueError('Só o treino fictício da demonstração tem o contato marcado para este botão.')
        data['EXAMPLE'] = clip
    with tarfile.open(package) as bundle:
        for key, name in [('VISION','vision_bundle.mjs'), ('LOADER','wasm/vision_wasm_internal.js'),
                          ('WASM','wasm/vision_wasm_internal.wasm')]:
            data[key] = bundle.extractfile('package/' + name).read()
    page = (HERE/'estudio.html').read_text(encoding='utf-8')
    page = page.replace('/*__APP__*/', '\n'.join((HERE/file).read_text(encoding='utf-8') for file in ['captura.js', 'corpo.js']))
    for key, blob in data.items():
        page = page.replace('__' + key + '__', b64encode(blob).decode('ascii'))
    page = page.replace('__LICENSE__', (HERE/'Apache-2.0.txt').read_text(encoding='utf-8'))
    args.saida.write_text(page, encoding='utf-8')


if __name__ == "__main__":
    main()
