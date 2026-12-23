"""Build offline, single-language P2 comprehension tasks with unmodified course art."""
import argparse
from base64 import b64encode
from hashlib import sha256
import json
from pathlib import Path

from reader_input import ANSWER_CHECK
from beginner_review import DRAFTS, tables
from export_figures import MASTERS, inputs

DRILLS = ("drill_c009", "drill_c012")
TEMPLATE = Path(__file__).with_suffix(".html")


def encode(obj):
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def build(language, drafts=DRAFTS):
    if language not in ("zh-Hant", "en"):
        raise ValueError(language)
    _, art = inputs(DRILLS)
    cards = []
    images = []
    for drill in DRILLS:
        _, texts, hashes = tables(drill, drafts)
        stem = drill + "_initial"
        row = art[stem]
        image = (MASTERS / row["src"]).read_bytes()
        if sha256(image).hexdigest() != row["masterSHA256"] or row["formation"] != "manual01":
            raise ValueError(stem)
        key = f"tutorial/manual01/{drill}_s01/title"
        cards.append(dict(drill=drill, key=key, title=texts[language]["nameZh"], shot=texts[language][key],
                          source=hashes["zh-Hans"], draft=hashes[language], figure=row["masterSHA256"]))
        images.append(b64encode(image).decode("ascii"))
    template = TEMPLATE.read_text().replace("@@ANSWER_CHECK@@", ANSWER_CHECK).encode()
    proof = dict(language=language, cards=cards, template=sha256(template).hexdigest())
    proof["revision"] = sha256(encode(proof).encode()).hexdigest()
    page = template.decode().replace("@@LANG@@", language)
    page = page.replace("@@IMAGES@@", encode(images)).replace("@@PROOF@@", encode(proof).replace("<", r"\u003c"))
    return page, proof


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    dest = parser.parse_args().out
    dest.mkdir(parents=True, exist_ok=True)
    for locale in ("zh-Hant", "en"):
        html, proof = build(locale)
        file = dest / f"pockets-{locale}.html"
        file.write_text(html)
        proof["page"] = sha256(file.read_bytes()).hexdigest()
        file.with_suffix(".json").write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
        print(file.name, proof["revision"])
