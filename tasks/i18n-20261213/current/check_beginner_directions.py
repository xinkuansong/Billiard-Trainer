"""Check the source context of C01 and C02 before translation. No runtime changes."""
from collections import Counter
import json

from check_content_map import BOARDS, check_board
from content import SOURCES, fields, tutorial_groups, unique
from directions import production_mapping

# Names in the authored stills stay portrait. Compare with the rotating table separately.
POCKETS = {
    "drill_c009": ("右下角袋", "左下角袋"),
    "drill_c012": ("左中袋", "上中袋"),
    "drill_c023": ("左下角袋", "左上角袋"),
}


def collect():
    cases = []
    for drill in ("drill_c009", "drill_c012", "drill_c022", "drill_c023"):
        raw = SOURCES[drill][0].read_bytes()
        fields(drill, raw)  # pinned SHA and display paths
        obj = json.loads(raw, object_pairs_hook=unique)
        groups = tutorial_groups(drill, obj)
        for (token, group), dose in zip(groups, obj["sets"]["perFormation"], strict=True):
            board = check_board(drill, token, group)
            steps = json.loads((BOARDS / board["file"]).read_bytes(), object_pairs_hook=unique)["steps"]
            illustrations = [s for s in group["sections"] if s.get("params")]
            for step, section in zip(steps, illustrations, strict=True):
                shot = step["shot"]
                if drill == "drill_c023":
                    assert (shot["targetKey"], shot["pocket"]) == ("_8", "topLeft")
                else:
                    assert not shot["targetKey"] and not shot["pocket"] and shot["freeAim"]
                if drill == "drill_c022":
                    axis, rounds = {"f1": ("横台", 5), "f2": ("纵台", 2)}[group["id"]]
                    assert axis in group["title"] and axis in section["title"]
                    assert dose["defaultRounds"] == rounds and dose["ballsPerRound"] == 15
                    assert not any("袋" in section[k] for k in ("title", "caption"))
                cases.append(dict(drill=drill, token=token, group=group.get("id"), image=section["image"],
                                  id=shot["pocket"], title=section["title"], description=obj["description"],
                                  spinX=shot["spinX"], spinY=shot["spinY"]))
        if drill == "drill_c009":
            for index, value in enumerate(obj["coachingPoints"]):
                cases.append(dict(cases[-1], field=f"coachingPoints[{index}]", description=value))
            cases.append(dict(cases[-1], field="standardCriteria", description=obj["standardCriteria"]))
    return cases


def audit():
    cases = collect()
    totals = Counter()
    results = []
    for case, (portrait, landscape) in zip(cases, production_mapping(cases), strict=True):
        drill = case["drill"]
        assert portrait[3] == landscape[3], case
        if not case["id"]:
            assert portrait[0] == landscape[0] == "—"
        if drill == "drill_c022":
            assert portrait[1] == landscape[1] == case["title"]
            assert portrait[2] == landscape[2] == case["description"]
        else:
            for row, name in zip((portrait, landscape), POCKETS[drill]):
                if case["id"]:
                    assert row[0] == name
                assert name in row[1].replace("侧中袋", "中袋"), case
        if drill == "drill_c009":
            expected = case["description"].replace("右下角袋", "左下角袋")
            if case.get("field") in (None, "coachingPoints[1]"):
                expected = expected.replace("从左到右", "从上到下").replace("越靠右", "越靠下")
            assert portrait[2] == case["description"] and landscape[2] == expected
        if "field" in case:
            results.append(dict(drill=drill, field=case["field"], portrait=portrait[2], landscape=landscape[2]))
        else:
            totals[drill] += 1
            results.append(dict(drill=drill, group=case["group"], token=case["token"], image=case["image"],
                                selectedPocket=case["id"] or None, portraitTitle=portrait[1],
                                landscapeTitle=landscape[1], portraitDescription=portrait[2],
                                landscapeDescription=landscape[2], tip=portrait[3]))
    assert totals == {"drill_c009": 7, "drill_c012": 8, "drill_c022": 2, "drill_c023": 8}
    assert len(results) == 29
    return dict(shots=totals, sourceDisplayChecks=results)


if __name__ == "__main__":
    print(json.dumps(audit(), ensure_ascii=False, indent=2))
