"""Build a local reader's copy, binding each reviewed locale to the Swift reader log."""
import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
from urllib.parse import quote

from content import ROOT, FIGURES, INDEX, SOURCES, fields, tutorial_groups, validate, unique
from crossrefs import audit as references
from landscape_review import HERE, LANGS, audit, review


def product_question(item):
    if item == "drill_c065":
        return "单人练习的每组局数和组数"
    if item in {"drill_c042", "drill_c069", "drill_c071"}:
        return "手动追加后改换球形时如何保留组和已录成绩"
    if item.startswith("plan_"):
        extra = "、计划简介与实际热身不一致" if item == "plan_fullskill" else ""
        return "课卡和开场估时的展示口径" + extra
    return ""


def receipt(path):
    verified = {}
    for line in path.read_text().splitlines():
        item, locale, count, sections, rotated, digest = line.split()
        pair = item, locale
        if pair in verified:
            raise ValueError(f"Duplicate result {pair}")
        verified[pair] = int(count), int(sections), int(rotated), digest
    return verified


def structure_count(item, obj):
    if item.startswith("plan_"):
        return sum(len(stage["lessons"]) for stage in obj["stages"])
    return sum(len(group["sections"]) for _, group in tutorial_groups(item, obj))


def check_receipts(verified, inventory):
    ids = [row["ID"] for row in inventory]
    if len(set(ids)) != len(ids) or set(ids) != SOURCES.keys():
        raise ValueError("Incomplete or duplicated source inventory")
    if verified.keys() != {(item, lang) for item in ids for lang in LANGS}:
        raise ValueError("Incomplete or unexpected Swift results")
    for record in inventory:
        item = record["ID"]
        obj = json.loads(SOURCES[item][0].read_bytes(), object_pairs_hook=unique)
        count = structure_count(item, obj)
        column = "计划课次" if item.startswith("plan_") else "节"
        if count != int(record[column]):
            raise ValueError(f"{item}: inventory {column} mismatch")
        for lang in LANGS:
            if verified[item, lang][1] != count:
                raise ValueError(f"{item} {lang}: Swift {column} mismatch")


def collect(results, folder):
    verified = results.copy()
    with INDEX.open(encoding="utf-8-sig", newline="") as f:
        inventory = list(csv.DictReader(f))
    check_receipts(verified, inventory)
    rules = json.loads((HERE / "landscape-fields.json").read_bytes(), object_pairs_hook=unique)
    orientation = {(r["drill"], r["path"]): [r["landscape"]] +
                   [r["texts"][lang]["landscape"] for lang in LANGS]
                   for r in review(audit()["fields"], rules)}
    links = references()
    if links["blocked"] or links["deferred"]:
        raise ValueError("Unresolved references")
    flags = {}
    for row in links["review"]:
        flags.setdefault((row["identifier"], row["field"]), []).append(row["locale"] + " · " + row["code"])
    records, catalog = [], []
    def url(path):
        return quote(os.path.relpath(path, folder))
    for record in inventory:
        item, pack = record["ID"], record["内容包"]
        path, source_digest = SOURCES[item]
        original = fields(item, path.read_bytes())
        group = []
        targets = []
        for lang in LANGS:
            draft = HERE / "drafts" / lang / (item + ".json")
            raw = draft.read_bytes()
            text = validate(item, lang, raw)
            digest = hashlib.sha256(raw).hexdigest()
            rotated = sum((item, key) in orientation for key in original)
            count, _, rotations, fingerprint = verified.pop((item, lang))
            if ((count, rotations, fingerprint) != (len(text), rotated, digest)
                    or links["candidateSHA256"].get(lang + "/" + item) != digest):
                raise ValueError(f"Rerun check_projection.py for {item} {lang}")
            targets.append(text)
            records.append([pack, lang, item, record["简中"], len(text), rotated, source_digest, digest,
                            "Swift 对读通过", "AI 自审", product_question(item)])
        for key, text in original.items():
            tokens = key.split("/")
            image = FIGURES / (tokens[2] + ".heic") if key.startswith("tutorial/") and len(tokens) > 3 else None
            group.append(dict(key=key, values=[text] + [target[key] for target in targets],
                              wide=orientation.get((item, key)), flags=flags.get((item, key), []),
                              image=url(image) if image and image.is_file() and tokens[-1] == "title" else None))
        catalog.append(dict(id=item, name=record["简中"], pack=pack, fields=group, source=url(path)))
    if verified or {row[0] for row in records} != {f"C{i:02}" for i in range(49)}:
        raise ValueError("Unexpected review set")
    return records, catalog, len(orientation)


def build(log, folder):
    write_catalog(folder, *collect(receipt(log), folder))


def write_catalog(folder, records, catalog, rotated):
    folder.mkdir(parents=True, exist_ok=True)
    with (folder / "coverage.csv").open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["包", "语种", "ID", "原名", "显示项", "横桌另审", "源SHA256", "译稿SHA256", "离线检查", "审读方式", "产品待定"])
        writer.writerows(records)
    template = (HERE / "review_catalog.html").read_text()
    data = json.dumps(catalog, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    evidence = ROOT / 'output/i18n-20261213/evidence.html'
    template = template.replace('__EVIDENCE__', quote(os.path.relpath(evidence, folder)))
    (folder / "index.html").write_text(template.replace("__DATA__", data))
    print(len(records), "locale records,", rotated, "rotated fields,",
          sum(len(r["fields"]) for r in catalog), "fields per language")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("swift_log", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    build(args.swift_log, args.out)
