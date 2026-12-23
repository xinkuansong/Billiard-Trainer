"""G1. Inventory only. Match the app's table-space transformations without editing prose."""
from collections import Counter
from hashlib import sha256
import json

from check_content_map import check_board, BOARDS
from content import ROOT, SOURCES, fields, fingerprint, tutorial_groups, unique
from directions import production_mapping

# ID, portrait and landscape names from the table convention. Do not derive either
# from a translation. Names describe the selected pocket, not the observed outcome.
POCKETS = {
    "topLeft": ("左下角袋", "左上角袋"), "topRight": ("左上角袋", "右上角袋"),
    "bottomLeft": ("右下角袋", "左下角袋"), "bottomRight": ("右上角袋", "右下角袋"),
    "topCenter": ("左中袋", "上中袋"), "bottomCenter": ("右中袋", "下中袋"),
    "": ("—", "—"),
}


def inventory():
    for identifier, (file, _) in SOURCES.items():
        if not identifier.startswith("drill_"):
            continue
        raw = file.read_bytes()
        source, table = json.loads(raw, object_pairs_hook=unique), fields(identifier, raw)
        keys = {"description": "description", "standardCriteria": "standardCriteria"}
        for index, point in enumerate(source["coachingPoints"]):
            keys[f"coachingPoints[{index}]"] = "coaching/" + fingerprint(point) + "/text"
        for field, key in keys.items():
            if key in table:
                yield dict(drill=identifier, id="", title="", field=field, path=key,
                           description=table[key], spinX=0, spinY=0)
        for token, group in tutorial_groups(identifier, source):
            if token == "rules":
                continue
            record = check_board(identifier, token, group)
            sequence = (ROOT/"content/position_play/sequences"/record["file"]).read_bytes()
            if sha256(sequence).hexdigest() != record["sha256"]:
                raise ValueError(record["file"])
            steps = json.loads(sequence, object_pairs_hook=unique)["steps"]
            sections = [s for s in group["sections"] if s.get("params") is not None]
            for section, step in zip(sections, steps, strict=True):
                shot = step["shot"]
                yield dict(drill=identifier, id=shot["pocket"], token=token, image=section["image"],
                           boardSHA=record["sha256"], title=section["title"], description="",
                           spinX=shot["spinX"], spinY=shot["spinY"])


def inspect_case(case, result):
    portrait, landscape = result
    if "image" not in case:
        if portrait[2] != case["description"]:
            raise ValueError(case["path"] + ": portrait changed")
        if portrait[2] == landscape[2]:
            return None
        return dict(drill=case["drill"], path=case["path"], field=case["field"],
                    portrait=portrait[2], landscape=landscape[2])
    if case["id"] not in POCKETS or (portrait[0], landscape[0]) != POCKETS[case["id"]]:
        raise ValueError(case["image"] + ": invalid selected pocket mapping")
    # Spin belongs to the stroke, regardless of the table orientation.
    if portrait[3] != landscape[3] or portrait[1] != case["title"]:
        raise ValueError(case["image"] + ": reading or source mismatch")
    return dict(image=case["image"], boardSHA=case["boardSHA"], selected=case["id"] or None,
                portrait=portrait[0], landscape=landscape[0], spin=portrait[3])


def audit():
    cases = list(inventory())
    shots, differences = [], []
    for case, result in zip(cases, production_mapping(cases), strict=True):
        value = inspect_case(case, result)
        if value is not None:
            (shots if "image" in value else differences).append(value)
    if len(shots) != 612 or len({s["image"] for s in shots}) != len(shots):
        raise ValueError("expected 612 distinct illustrated shots")
    return dict(totalFields=len(cases)-len(shots), changedFields=len(differences),
                changedDrills=len({f["drill"] for f in differences}),
                selected=Counter(s["selected"] or "none" for s in shots),
                fields=differences, shots=shots)


if __name__ == "__main__":
    print(json.dumps(audit(), ensure_ascii=False, indent=2))
