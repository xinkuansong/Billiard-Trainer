"""Review old and UUID-based AX archives, including failures. Never imply a current pass."""
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
import re
import sys

from english_labels import candidates, is_english_frame
from traditional_labels import is_traditional_frame


def pairs(review):
    frames = json.loads((review / 'frames.json').read_bytes())
    trees = {(f.get('method'), f['name']): f for f in frames if f.get('fn', '').endswith('.txt')}
    for f in frames:
        if 'file' in f:
            name = f['file']
            yield name, review/(Path(name).stem + '-tree.txt'), f.get('treeHash'), review/name, f['sha256']
        elif f['fn'].endswith('.png'):
            tree = (trees.get((f['method'], f['name'] + '-tree'))
                    or trees.get((f['method'], f['name'] + '-accessibility'), {}))
            yield f['name'] + '.png', review/'all'/tree.get('fn', ''), tree.get('sha'), review/'all'/f['fn'], f['sha']


def review_archive(root, output):
    counts = Counter()
    with output.open('w') as stream:
        for manifest in sorted(root.glob('wave*/review-*/frames.json')):
            counts['archives'] += 1
            for name, tree, digest, image, image_hash in pairs(manifest.parent):
                lang = 'en' if is_english_frame(name) else 'zh-Hant' if is_traditional_frame(name) else None
                if not lang:
                    counts['other'] += 1
                    continue
                counts[lang] += 1
                if not digest or not tree.is_file():
                    counts['no tree'] += 1
                    continue
                data = tree.read_bytes()
                if sha256(data).hexdigest() != digest:
                    counts['changed tree'] += 1
                    continue
                counts[lang+' checked'] += 1
                hits = [(n, key, text, node) for n, key, text, node, area in candidates(data.decode())
                        if area == '与窗口相交']
                if not hits:
                    continue
                counts[lang+' with Han'] += 1
                print(json.dumps(dict(name=name, lang=lang, tree=str(tree), image=str(image),
                                      image_hash=image_hash, hits=hits), ensure_ascii=False), file=stream)
    return dict(counts)


if __name__ == '__main__':
    print(review_archive(Path(sys.argv[1]), Path(sys.argv[2])))
