"""Reprodução de um pacote Android com assinatura pública destacada. Não usa chaves privadas."""
import hashlib
import json
import struct
import sys
import zipfile
from pathlib import Path


def inicio(blob, item):
    p = item.header_offset
    return p + 30 + sum(struct.unpack_from('<HH', blob, p+26))


def digest(blob):
    return hashlib.sha256(blob).hexdigest()


def ler(nome):
    return (Path(__file__).parent / nome).read_bytes()


original = Path(sys.argv[1]).read_bytes()
destino = Path(sys.argv[2])
referencia = json.loads(ler('manifesto.json'))
dados = bytearray()
erros = []
with zipfile.ZipFile(sys.argv[1]) as pacote:
    for nome, tamanho, sha, cabecalho in referencia['entradas']:
        dados.extend(bytes.fromhex(cabecalho))
        if nome in referencia['indices']:
            parte = ler(referencia['indices'][nome])
        else:
            if nome not in pacote.namelist():
                erros.append(nome)
                continue
            item = pacote.getinfo(nome)
            pos = inicio(original, item)
            parte = original[pos:pos+item.compress_size]
        if len(parte) != tamanho or digest(parte) != sha:
            erros.append(nome)
        dados.extend(parte)
if erros:
    sys.exit(f"::error::Diferenças em {len(erros)} recursos. {erros[:8]}")
dados.extend(ler('assinatura-e-diretorio.bin'))
if digest(dados) != referencia['sha256']:
    sys.exit('::error::O pacote não corresponde ao original.')
destino.write_bytes(dados)
print('APK idêntico ao assinado offline', digest(dados))
