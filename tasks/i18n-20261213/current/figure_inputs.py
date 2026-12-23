"""Inspect the original tutorial masters and export a build input list. Never write image files."""
import hashlib
import json
import struct
from pathlib import Path

from check_content_map import check_board
from content import ROOT, SOURCES, fields, tutorial_groups, unique

RESOURCES = ROOT / "CuePhys/Resources"


def collect(identifier, publication):
    path, digest = SOURCES[identifier]
    raw = path.read_bytes()
    fields(identifier, raw)
    groups = tutorial_groups(identifier, json.loads(raw, object_pairs_hook=unique))
    queue = {}
    for token, group in groups:
        # tutorial_groups rejects media or formations on a rules-only lesson.
        # There is no shot recording to require for these text-only sections.
        if token == "rules" and group.get("tutorialKind") == "ruleset":
            continue
        board = check_board(identifier, token, group, RESOURCES / "DrillBoards")
        reference = ROOT / "content/position_play/sequences" / board["file"]
        if hashlib.sha256(reference.read_bytes()).hexdigest() != board["sha256"]:
            raise ValueError(f"{identifier}/{token}: bundled recording differs from source")
        for section in group["sections"]:
            image = section.get("image")
            if not image:
                continue
            if image in queue:
                raise ValueError(f"{image}: repeated reference")
            queue[image] = inspect(image, token, section, digest, publication)
    return queue


def inspect(image, token, section, digest, publication):
    # tutorial_groups has already validated the exact token, initial and shot order.
    source = publication["figures"][image + ".heic"]
    if source["src"] != image + ".png" or source["quality"] != publication["quality"]:
        raise ValueError(f"{image}: source identity or quality mismatch")
    master = (RESOURCES / "DrillTutorials" / source["src"]).read_bytes()
    if master[:8] != b"\x89PNG\r\n\x1a\n" or hashlib.md5(master).hexdigest() != source["src_md5"]:
        raise ValueError(f"{image}: master mismatch")
    dimensions = struct.unpack(">II", master[16:24])
    if image.endswith("_initial"):
        if "params" in section or dimensions != (1440, 2560):
            raise ValueError(f"{image}: unexpected initial layout")
        layout = "initial"
    else:
        if dimensions != (1440, 2720):
            raise ValueError(f"{image}: unexpected shot parameters or layout")
        layout = "shot-with-footer-v1"
    return dict(layout=layout, masterSHA256=hashlib.sha256(master).hexdigest(),
                sourceSHA256=digest, sourcePixels=dimensions, scenePixels=[0, 0, 1440, 2560],
                quality=publication["quality"], formation=token, params=section.get("params"))


if __name__ == "__main__":
    manifest = json.loads((ROOT / "content/tutorial-figures-manifest.json").read_bytes())
    images = {}
    for drill in ("drill_c001", "drill_c010"):
        images.update(collect(drill, manifest))
    print(json.dumps(images, indent=2))
