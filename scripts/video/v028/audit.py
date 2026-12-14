"""Independently remeasure the V028 W1 XCTAttachment and generate its Markdown table."""
import argparse
import hashlib
import json
import math
from pathlib import Path

LABELS = {
    "straight": ("直球", 0, 2, 0, 0), "half": ("半球", 30, 2, 0, 0),
    "slow": ("慢杆", 30, 1.2, 0, 0), "fast": ("快杆", 30, 3, 0, 0),
    "follow": ("高杆", 30, 2, 0, .3), "draw": ("低杆", 30, 2, 0, -.3),
    "left": ("左塞", 30, 2, .3, 0), "right": ("右塞", 30, 2, -.3, 0)
}
OUTCOMES = {"missed": "未进", "wrongPocket": "错袋", "scratch": "母球落袋",
            "success": "进袋", "indirect": "间接进袋"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def vector(a, b):
    return b[0] - a[0], b[1] - a[1]


def angle(a, b):
    require(math.hypot(*a) > 0 and math.hypot(*b) > 0, "zero direction")
    return math.atan2(a[0]*b[1] - a[1]*b[0], a[0]*b[0] + a[1]*b[1])


def signed(value, digits):
    return f"{value:+.{digits}f}" if round(value, digits) else f"{0:.{digits}f}"


def inspect(rows):
    require(len(rows) == len(LABELS) and {row["id"] for row in rows} == set(LABELS), "sample IDs")
    table = []
    main = next(row for row in rows if row["id"] == "half")
    for row in rows:
        key = row["id"]
        name, cut, speed, sx, sy = LABELS[key]
        require(row["replayMatched"] is True, key + " replay")
        require((row["speed"], row["spinX"], row["spinY"]) == (speed, sx, sy), key + " input")
        for field in ["pocket", "targetXZ", "surfaceY", "ghostXZ", "aimPointXZ"] + (["cueXZ"] if cut else []):
            require(row[field] == main[field], key + " changed " + field)
        c, g, t = row["cueXZ"], row["ghostXZ"], row["targetXZ"]
        cg, tp = vector(c, g), vector(t, row["aimPointXZ"])
        require(abs(math.dist(g, t) - .05715) < 1e-6 and abs(math.dist(c, g) - .42) < 1e-6, key + " distances")
        require(abs(angle(vector(g, t), tp)) < 2e-6, key + " ghost")
        measured = abs(math.degrees(angle(cg, tp)))
        require(abs(measured - cut) < .001 and abs(measured - row["cutDegrees"]) < .03, key + " angle")
        a, b = row["fixed"], row["automatic"]
        require(a["offsetRadians"] == 0, key + " fixed")
        results, departures = [], []
        for shot in (a, b):
            require(shot["termination"] == "settled", key + " incomplete")
            require(abs(angle(cg, shot["shaftXZ"]) - shot["offsetRadians"]) < 2e-6, key + " shaft")
            events = shot["events"]
            times = [ev["seconds"] for ev in events]
            require(times == sorted(times) and 0 <= times[0] <= times[-1] <= shot["durationSeconds"]+1e-5, key + " time")
            hits = [ev for ev in events if ev["kind"] == "ball"]
            require(len(hits) == shot["targetContacts"] and hits[0]["seconds"] == shot["impactSeconds"], key + " contacts")
            require({hits[0]["ball"], hits[0]["other"]} == {"cueBall", "object"}, key + " first contact")
            gap = math.dist(shot["impactXZ"], shot["targetAtImpactXZ"]) - .05715
            require(min(abs(gap - s) for s in (1e-5, 3e-5)) < 1e-7, key + " clearance")
            pockets = {ev["ball"]: ev["other"] for ev in events if ev["kind"] == "pocket"}
            require(shot["scratch"] == ("cueBall" in pockets), key + " scratch")
            require(shot["directPot"] == (shot["outcome"] == "success" and len(hits) == 1), key + " direct")
            if shot["directPot"]:
                require(not shot["scratch"] and pockets.get("object") == f'pocket_{row["pocket"]}', key + " pot")
                require(events[0]["kind"] == "ball", key + " cue rail before contact")
            if shot["outcome"] == "missed":
                require("object" not in pockets, key + " hidden pot")
            results.append("直进" if shot["directPot"] else OUTCOMES[shot["outcome"]])
            departures.append(math.degrees(angle(tp, shot["departureXZ"])))
        delta = angle(a["shaftXZ"], b["shaftXZ"])
        lateral = math.hypot(*cg) * math.tan(delta) * 1000
        table.append(f'| {name} | {speed:g} | {sx:g} / {sy:g} | {results[0]} | {results[1]} | '
                     f'{signed(math.degrees(delta), 3)} | {signed(lateral, 2)} | {signed(departures[0], 3)} | {signed(departures[1], 3)} |')
    require(any(r["automatic"]["directPot"] and abs(r["automatic"]["offsetRadians"]) > 1e-5 for r in rows), "no correction")
    return table


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("attachment", type=Path)
    args = parser.parse_args()
    data = args.attachment.read_bytes()
    rows = json.loads(data)
    table = inspect(rows)
    print("# V028 · W1 原生击球对照表\n")
    print("同一组内仅改变出杆方向。A 沿几何方向，B 用自动修正。直球为控制组，其余均为 30°，母球到假想球心均为 42 cm。\n")
    print("| 例 | 杆速 m/s | 横塞 / 高低 | A | B | 杆向差 ° | 截面横移 mm | A 离线角 ° | B 离线角 ° |")
    print("|---|---:|---:|---|---|---:|---:|---:|---:|")
    print(*table, sep="\n")
    print("\n横塞正为左，高低正为高，单位为球半径。杆向差从 A 到 B，角度正向为世界 +X 转向 +Z。横移在距母球起点 42 cm、垂直于 A 的截面上量取。离线角从预定进球方向量到目标球碰后初始方向，含厚薄改变及碰撞影响。小数四舍五入。\n")
    print("所有数值限于本组模拟。直进含指定袋、无母球落袋与路线核验。重放核对记录的方向、初速、首碰、离开方向、时长、事件和结果，未逐帧比较。\n")
    print("输入附件 SHA-256 为 `" + hashlib.sha256(data).hexdigest() + "`。")


if __name__ == "__main__":
    main()
