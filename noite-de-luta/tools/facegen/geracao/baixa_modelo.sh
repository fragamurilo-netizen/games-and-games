cd /opt/m/klein
B=https://huggingface.co/black-forest-labs/FLUX.2-klein-4B/resolve/main
curl -s "https://huggingface.co/api/models/black-forest-labs/FLUX.2-klein-4B?blobs=true" | python3 -c "
import json,sys
for s in json.load(sys.stdin)['siblings']:
    n=s['rfilename']
    if n.startswith(('text_encoder/','transformer/','vae/','tokenizer/','scheduler/')) or n=='model_index.json': print(n)" > files.txt
while read f; do mkdir -p "$(dirname "$f")"; curl -sSL -C - --retry 5 -o "$f" "$B/$f" || echo FAIL $f; done < files.txt
echo done > .ok
