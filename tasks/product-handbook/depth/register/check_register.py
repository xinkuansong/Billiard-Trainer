"""Verify the fixed edition's historical locators and local market register."""
import csv
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "scripts"))
from handbook.chronicle import scan

BASE = ROOT / "docs/handbook/editions/ae24019eecf6b5304a76/handbook.json"
MARKETS = "tasks/launch-20261110/international-privacy-20261219/markets.tsv"
POLICY = "tasks/launch-20261110/international-privacy-20261219/CURRENT.md"
OUTPUT = ROOT / "docs/handbook/assessments/register.json"
LOCATOR = re.compile(r"(.+)#L(\d+)(?:-L(\d+))?$")


def assessment(result, scope, finding, evidence, gap="", owner=""):
    assert bool(gap) == bool(owner) == (result == "pending")
    return dict(result=result, scope=scope, finding=finding,
                evidence=list(dict.fromkeys(evidence)), gap=gap, owner=owner)


def raw_lines(ref, cache):
    path, first, last = LOCATOR.fullmatch(ref).groups()
    if path not in cache:
        cache[path] = (ROOT / path).read_text(encoding="utf-8").splitlines()
    start, end = int(first), int(last or first)
    assert 1 <= start <= end <= len(cache[path]), ref
    return cache[path][start - 1:end]


def check_history(item, indexed_rows, cache):
    types = Counter()
    titles = []
    mentions = []
    evidence = []
    ids = []
    for claim in item["claims"]:
        ref, = claim["sources"]
        codes, label, kind, title = indexed_rows[ref]
        expected = f"{label} · {kind} · {title}"
        if kind == "归档提及" or any(code not in title for code in codes):
            expected += "（" + "、".join(codes) + "）"
        assert expected == claim["value"], (item["id"], ref)
        assert codes[0] == claim["key"].split(".")[0], (item["id"], ref)
        original = "\n".join(raw_lines(ref, cache))
        assert all(re.search(r"(?<![A-Za-z0-9_])" + code + r"(?![0-9])", original)
                   for code in codes), (item["id"], ref)
        assert claim["conditions"] == "仅供定位原件，生效范围、责任人与构建另核"
        ids.extend(codes)
        evidence.append(ref)
        types[kind] += 1
        if kind == "归档提及":
            context = " ".join(raw_lines(ref, cache)[0].strip().split())
            context = context.replace("**", "").replace("`", "").lstrip("- >")
            context = context[:100] + ("…" if len(context) > 100 else "")
            mentions.append((codes, ref, context))
        elif kind in ("标题", "归档题名", "变更记载", "编号补记"):
            if title not in titles:
                titles.append(title)
    assert evidence == item["sources"]
    assert set(ids) == {alias.removeprefix("编号 ") for alias in item["aliases"]}
    assert item["summary"].startswith(f"本页有 {len(evidence)} 处历史记录。")
    names = "、".join(dict.fromkeys(ids))
    composition = "、".join(f"{kind}{count}处" for kind, count in types.items())
    sample = "；".join(title[:82] + ("…" if len(title) > 82 else "") for title in titles[:3])
    finding = f"原件逐行核得{names}，共{len(evidence)}处（{composition}）。"
    if sample:
        finding += f"可由本页定位到「{sample}」。"
    finding += "证据支持编号与记录位置，记录中原有完成状态、后继版本及适用范围须按对应专项证据判断。"
    if mentions:
        unresolved = "；".join("、".join(codes) + "（" + ref + "）"
                             for codes, ref, _ in mentions)
        finding += f"其中{len(mentions)}处为归档正文提及，关系仍待明确。归档语境："
        finding += "；".join("、".join(codes) + "对应「" + context + "」"
                             for codes, _, context in mentions) + "。"
        return assessment("pending", "历史定位", finding, evidence,
                          f"逐处查明归档正文提及的具体关系及后继状态：{unresolved}。"
                          "必要时补相应实施／失败原件、后继决定与适用版本证据。", "Orchestrator / QA Reviewer")
    return assessment("checked", "历史定位", finding, evidence)


def check_market(item, rows_by_code, cache):
    code = item["id"].split(".")[-1].upper()
    line, row = rows_by_code[code]
    ref = f"{MARKETS}#L{line}"
    claim, = item["claims"]
    country = row["国家或地区"]
    group = row["主要分组"]
    status = row["当前流程评估"]
    decision = row["发行决定"]
    expected = f"{country}：原分组{group}；当前流程评估{status}；发行决定{decision}。"
    assert item["summary"] == claim["value"] == expected
    assert item["title"] == f"{country}发行评估"
    assert item["aliases"] == [code, country, group]
    assert claim["sources"] == item["sources"] == [ref]
    assert raw_lines(ref, cache)[0].split("\t")[0] == code
    assert row["开放前条件"].strip()
    finding = (f"{code}（{country}）：原表归入{group}，当前流程评估为{status}，"
               f"发行决定为{decision}。原表列出的开放前条件：{row['开放前条件']}"
               "本次核实的是2026-12-19登记事实，法律适用、交易及正式发行审批仍待专项取证。")
    return assessment("checked", "登记事实", finding, [ref])


def check_policy(item, rows_by_code, cache):
    counts = Counter(row["当前流程评估"] for _, row in rows_by_code.values())
    decisions = Counter(row["发行决定"] for _, row in rows_by_code.values())
    assert counts == {"上海单区建议暂缓": 6, "现行依据不足": 21, "逐项待核": 148}
    assert decisions == {"未确认": 175}
    assert len(rows_by_code) == 175
    assert item["claims"][0]["value"] == item["summary"]
    evidence = [f"{POLICY}#L9-L13", f"{POLICY}#L19-L26",
                f"{POLICY}#L32-L34", f"{POLICY}#L46", f"{MARKETS}#L1-L176"]
    for ref in evidence:
        raw_lines(ref, cache)
    policy = "\n".join(raw_lines(evidence[0], cache))
    assert all(word in policy for word in ("6 个市场", "21 个市场", "148 个",
                                          "没有已完成正式批准的市场", "4、9、39"))
    assert {code for code, (_, row) in rows_by_code.items()
            if row["当前流程评估"] == "上海单区建议暂缓"} == {"RU", "KZ", "TM", "TJ", "ZM", "RW"}
    return assessment("checked", "登记事实",
                      "2026-12-19上海单区工作底稿与175个地区逐行汇总一致：RU、KZ、TM、TJ、ZM、RW共6个建议暂缓，"
                      "21个现行依据不足，148个逐项待核；175个发行决定均未确认。"
                      "旧4、9、39仅供历史对照，当前统计属于发行前初筛，正式批准须另核。", evidence)


def main():
    items = json.loads(BASE.read_text(encoding="utf-8"))["items"]
    selected = [item for item in items if item["state"] == "待核"
                and item["id"].startswith(("archive.", "inventory.market."))]
    assert len(selected) == 508
    indexed_rows = {ref: (codes, label, kind, title)
                    for codes, label, kind, title, ref in scan(ROOT)}
    with (ROOT / MARKETS).open(encoding="utf-8", newline="") as source:
        reader = csv.DictReader(source, delimiter="\t")
        rows_by_code = {}
        for row in reader:
            code = row["地区代码"]
            assert code not in rows_by_code and re.fullmatch("[A-Z]{2}", code)
            rows_by_code[code] = (reader.line_num, row)
    result = {}
    cache = {}
    for item in selected:
        key = item["id"]
        assert key not in result
        if key.startswith("archive."):
            result[key] = check_history(item, indexed_rows, cache)
        elif key == "inventory.market.policy":
            result[key] = check_policy(item, rows_by_code, cache)
        else:
            result[key] = check_market(item, rows_by_code, cache)
    assert len(result) == len(selected)
    for item in result.values():
        assert set(item) == {"result", "scope", "finding", "evidence", "gap", "owner"}
        assert item["finding"] and item["evidence"]
        for ref in item["evidence"]:
            raw_lines(ref, cache)
    OUTPUT.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    reread = json.loads(OUTPUT.read_text(encoding="utf-8"))
    assert reread == result
    print("selected", len(selected))
    print("historical occurrences", sum(len(i["claims"]) for i in selected if i["id"].startswith("archive.")))
    print("markets", len(rows_by_code))
    print("results", dict(Counter((key.split(".")[0], item["result"]) for key, item in result.items())))
    print("distinct evidence refs", len({ref for item in result.values() for ref in item["evidence"]}))
    print("result readback equal")


if __name__ == "__main__":
    main()
