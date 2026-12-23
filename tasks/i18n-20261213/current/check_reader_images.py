"""Bind verified X1 candidates to the real Swift reader in memory, without installing assets."""
import hashlib
import json
from pathlib import Path

from check_figure_batches import verified_inventory
from export_figures import FIGURES, RESOURCES, batches, read_json


def prepare(work: Path, folders: dict, requests: list) -> Path:
    groups = batches()
    original = RESOURCES / "LanguagePilot/CueTutorialFigures.json"
    posters = read_json(original)
    candidates = {}
    for batch, root in folders.items():
        if batch not in groups:
            raise ValueError(f"unknown candidate batch {batch}")
        directory = root / "TutorialFigures"
        manifest = verified_inventory(batch, root, groups[batch])
        for name, row in manifest["figures"].items():
            stem = Path(name).stem
            entry = dict(scene=row["sha256"], original=row["publishedSHA256"], shot=row["params"] is not None)
            if stem in candidates or posters.get(stem, entry) != entry:
                raise ValueError(f"conflicting image identity for {stem}")
            posters[stem] = entry
            candidates[stem] = str((directory / name).resolve())
    manifest = work / "review-images.json"
    manifest.write_text(json.dumps(posters, sort_keys=True))
    selected = {key for batch in folders for key in groups[batch]}
    languages = {(r["id"], r["lang"]) for r in requests if r["id"] in selected}
    if languages != {(key, lang) for key in selected for lang in ("en", "zh-Hant")}:
        raise ValueError("missing candidate language")
    config = work / "reader.json"
    config.write_text(json.dumps(dict(
        selected=sorted(selected), files=candidates, original=str(FIGURES.resolve()),
        current=str(original), manifest=str(manifest), digest=hashlib.sha256(manifest.read_bytes()).hexdigest()
    )))
    return config
