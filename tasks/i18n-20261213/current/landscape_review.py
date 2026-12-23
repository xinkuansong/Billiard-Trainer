"""Offline G1 review. Only approved detail fields can acquire a second table orientation."""
from hashlib import sha256
import csv
import json
from pathlib import Path
import re

from content import INDEX, SOURCES, unique, validate
from orientation_review import audit

HERE = Path(__file__).resolve().parent
LANGS = ("en", "zh-Hant")
# Pairs name locations on the table, not sides of the ball. Match all locations
# in one pass so a second corner cannot overwrite the first one (c072).
LOCATIONS = {
    "左下角袋": ("bottom left corner pocket", "左下角袋"),
    "右下角袋": ("bottom right corner pocket", "右下角袋"),
    "左上角袋": ("top left corner pocket", "左上角袋"),
    "右上角袋": ("top right corner pocket", "右上角袋"),
    "左侧中袋": ("left side pocket", "左側中袋"),
    "右侧中袋": ("right side pocket", "右側中袋"),
    "上中袋": ("top side pocket", "上中袋"),
    "下中袋": ("bottom side pocket", "下中袋"),
}
POCKET = re.compile("|".join(LOCATIONS))
# Exactly these clauses change besides named pockets. A change to either
# reviewed text invalidates its approval before constructing a display value.
LOWER_START = (("farther right you start", "lower your starting position"),
               ("起點越靠右", "起點越靠下"))
LEFT_RAIL = (("the bottom rail", "the short rail on the left"), ("下方短庫", "左側短庫"))
CURVE_UP = (("curve to the left", "curve toward the top of the diagram"), ("往左彎", "往上彎"))
TARGET_ROW = (("horizontal row", "vertical column"), ("橫排", "縱排"))
SHORT_RAIL = (("bottom short rail", "left short rail"), ("下方短庫", "左側短庫"))
LONG_RAILS = [
    (("right long rail", "bottom long rail"), ("右長庫", "下方長庫")),
    (("left long rail", "top long rail"), ("左長庫", "上方長庫")),
]
THREE_BALL_SIDES = [
    (("left of the 2", "above the 2"), ("2 號球左側", "2 號球上方")),
    (("right of the 3", "below the 3"), ("3 號球右側", "3 號球下方")),
]
SNAKE_RAIL = (SHORT_RAIL[0], ("底庫", "左側短庫"))
EXTRA = {
    ("drill_c064", "standardCriteria"): THREE_BALL_SIDES,
    ("drill_c064", "coaching/d4c99cf83b57c2c1/text"): [*LONG_RAILS, *THREE_BALL_SIDES],
    ("drill_c071", "description"): [SNAKE_RAIL],
    ("drill_c071", "standardCriteria"): [SNAKE_RAIL],
    ("drill_c071", "coaching/d2162e5a0ac2763f/text"): [SNAKE_RAIL],
    ("drill_c058", "description"): [
        (LONG_RAILS[0][0], ("右側長庫", "下側長庫")),
    ],
    ("drill_c054", "description"): [
        LONG_RAILS[0],
        (("from above and below", "from the right and left"),
         ("左上方逐步移到左下方", "右上方逐步移到左上方")),
    ],
    ("drill_c054", "coaching/db62c42e0936817a/text"): [LONG_RAILS[0]],
    ("drill_c055", "description"): [LONG_RAILS[0]],
    ("drill_c055", "coaching/9979895ca05a4ccf/text"): [LONG_RAILS[0]],
    ("drill_c057", "coaching/e7decd9b04112159/text"): [
        LONG_RAILS[1], SHORT_RAIL,
        (("follow to that rail", "follow to the same rail"), LONG_RAILS[1][1]),
    ],
    ("drill_c082", "description"): [(("ends of the row", "ends of the column"), ("橫排", "縱排"))],
    ("drill_c082", "coaching/fc886b4198d430d6/text"): [
        (("From the row", "From the column"), ("橫排", "縱排")),
        (("end of the row", "end of the column"), ("球列另一端", "縱列另一端")),
    ],
    ("drill_c082", "coaching/fc8b863500dc2051/text"): [
        (("on the way down to the 8", "on the way left to the 8"), ("往下接", "往左接")),
        (("route back up", "route back to the right"), ("往上接", "往右接")),
    ],
    ("drill_c045", "coaching/d852fbdb9432997e/text"): [
        (("near the bottom", "near the left end"), ("停在下方", "停在左端")),
    ],
    ("drill_c046", "description"): [
        (("the two bottom corners", "the two corners on the left"), ("左右下角袋", "左側上下角袋")),
        (("switch sides", "move between the upper and lower halves"), ("左右來回", "上下來回")),
    ],
    ("drill_c046", "coaching/f0f43928f9810788/text"): [
        (("the bottom corner", "the corner on the left"), ("下方哪個角袋", "左側哪個角袋")),
    ],
    ("drill_c050", "description"): [
        (("at the bottom end", "at the left end"), ("球檯下端", "球檯左端")),
    ],
    ("drill_c041", "description"): [
        (("near the bottom of the table", "near the left end of the table"), ("下方的 1 號球", "左端的 1 號球")),
    ],
    ("drill_c079", "description"): [
        (("bottom left and bottom right corners", "top left and bottom left corners"),
         ("左下和右下角袋", "左上和左下角袋")),
    ],
    ("drill_c080", "description"): [
        (("top and bottom halves", "right and left halves"), ("上下半檯", "左右半檯")),
    ],
    ("drill_c081", "description"): [
        (("vertical row", "horizontal row"), ("縱列", "橫列")),
    ],
    ("drill_c081", "coaching/6b79d6e807a8bb45/text"): [
        (("above and to its right", "below and to its right"), ("右上方", "右下方")),
    ],
    ("drill_c083", "description"): [
        SHORT_RAIL, TARGET_ROW,
        (("on the left or right", "at the top or bottom"), ("在左側還是右側", "在上側還是下側")),
    ],
    ("drill_c083", "coaching/010243eac2d11b90/text"): [SHORT_RAIL],
    ("drill_c084", "description"): [TARGET_ROW],
    ("drill_c084", "coaching/833e533a9dc70f61/text"): [TARGET_ROW],
    ("drill_c084", "coaching/3f9677925fdb9692/text"): [
        (("targets on the right", "targets at the bottom"), ("右側的球", "下側的球")),
        (("move left", "move up the column"), ("往左移", "往上移")),
    ],
    ("drill_c037", "description"): LONG_RAILS,
    ("drill_c037", "coaching/3ec338a32545ba16/text"): LONG_RAILS,
    ("drill_c037", "coaching/da7d18e09c3935b8/text"): [
        (("left and right rails", "top and bottom rails"), ("左右兩側", "上下兩側")),
    ],
    ("drill_c027", "coaching/48cabb60cfd04588/text"): [
        (("right long rail", "bottom long rail"), ("右長庫", "下方長庫")),
        (("bottom short rail", "left short rail"), ("下方短庫", "左側短庫"))],
    ("drill_c028", "description"): [CURVE_UP],
    ("drill_c028", "coaching/ca39db6a3c67ab70/text"): [CURVE_UP],
    ("drill_c029", "coaching/8f9bcdd91c680786/text"): [
        (("up or down the table", "to the right or left"), ("往上還是往下走", "往右還是往左走"))],
    ("drill_c030", "description"): [
        (("a bottom corner pocket", "one of the two corner pockets on the left"), ("下方角袋", "左側角袋"))],
    ("drill_c030", "coaching/d12dbe760a99669b/text"): [
        (("bottom left or bottom right corner", "top left or bottom left corner"),
         ("左下角袋還是右下角袋", "左上角袋還是左下角袋"))],
    ("drill_c030", "coaching/d5c1a64e70e17503/text"): [
        (("on the left or right", "along the top or bottom of the diagram"), ("從左側或右側", "從上側或下側"))],
    ("drill_c031", "description"): [
        (("on the right, at the bottom or on the left", "at the bottom, on the left or at the top"),
         ("右側、下方還是左側", "下方、左側還是上方"))],
    ("drill_c031", "coaching/05c351bb97589d14/text"): [
        (("targets on the right", "targets at the bottom"), ("目標在右側時", "目標在下方時")),
        (("move to the bottom and the left", "move to the left and the top"), ("目標移到下方和左側", "目標移到左側和上方"))],
    ("drill_c009", "description"): [
        (("from left to right", "from top to bottom"), ("從左到右", "從上到下")), LOWER_START],
    ("drill_c009", "coaching/9e79a63791b64b42/text"): [LOWER_START],
    ("drill_c032", "coaching/676a3475a23a5bb0/text"): [
        (("move the cue ball to the right", "move the cue ball down the diagram"), ("往右移", "往下移"))],
    ("drill_c063", "description"): [
        (("the bottom rail", "the short rail on the left"), ("底庫", "左側短庫"))],
    ("drill_c024", "coaching/0a9d57e56ed948f9/text"): [LEFT_RAIL],
    ("drill_c026", "coaching/ce001b0b2cd16562/text"): [
        (("up or down the table", "to the right or left"), ("往上還是往下走", "往右還是往左走"))],
    ("drill_c018", "description"): [LEFT_RAIL],
    ("drill_c018", "standardCriteria"): [
        (("leaves the cue ball farther left", "leaves the cue ball higher up the diagram"),
         ("停點在左右方向上", "停點在上下方向上"))],
    ("drill_c018", "coaching/dff5359c0ec33de2/text"): [LEFT_RAIL],
}


def render(field, language, value):
    key = field["drill"], field["path"]
    lang = LANGS.index(language)
    before, after = (POCKET.findall(field[axis]) for axis in ("portrait", "landscape"))
    if key not in EXTRA and POCKET.sub("#", field["portrait"]) != POCKET.sub("#", field["landscape"]):
        raise ValueError(f"review non-pocket directions {key}")
    if key in {("drill_c079", "description"), ("drill_c046", "description")}:
        # Chinese shares the corner suffix across two pockets. Review the pair as one phrase.
        before, after = [], []
    pairs = [(LOCATIONS[a][lang], LOCATIONS[b][lang]) for a, b in zip(before, after, strict=True)]
    if key == ("drill_c009", "standardCriteria") and language == "en":
        pairs = [("bottom right corner", "bottom left corner")]
    if field["drill"][-3:] in {"083", "084", "037", "039", "041", "042", "081",
                                "047", "048", "050", "051", "054", "056", "057", "058",
                                "069", "071"} and language == "en":
        pairs = [(a.removesuffix(" pocket"), b.removesuffix(" pocket")) if "corner" in a else (a, b)
                 for a, b in pairs]
    if key == ("drill_c030", "coaching/d12dbe760a99669b/text"):
        # The second pocket shares its noun with the first. Check the complete phrase.
        pairs = []
    pairs.extend(pair[lang] for pair in EXTRA.get(key, ()))
    if not pairs:
        raise ValueError(f"unreviewed field {key}")
    replacements = dict(pairs)
    pattern = re.compile("|".join(re.escape(term) for term in replacements))
    if sorted(pattern.findall(value)) != sorted(start for start, _ in pairs):
        raise ValueError(f"wrong direction count {key}")
    return pattern.sub(lambda match: replacements[match[0]], value)


def digest(field, texts):
    return sha256(json.dumps([field, texts], sort_keys=True, ensure_ascii=False).encode()).hexdigest()


def review(fields, approvals):
    seen, result, cache = set(), [], {}
    for field in fields:
        drill, path = field["drill"], field["path"]
        name = drill + "/" + path
        if name not in approvals:
            continue
        if name in seen:
            raise ValueError(f"duplicate {name}")
        seen.add(name)
        if drill not in cache:
            cache[drill] = {lang: validate(drill, lang, (HERE/"drafts"/lang/(drill+".json")).read_bytes())
                            for lang in LANGS}
        texts = {lang: cache[drill][lang][path] for lang in LANGS}
        if digest(field, texts) != approvals[name]:
            raise ValueError(f"review expired {name}")
        result.append(dict(**field, sourceSHA256=SOURCES[drill][1], texts={
            lang: dict(portrait=value, landscape=render(field, lang, value))
            for lang, value in texts.items()}))
    if seen != approvals.keys():
        raise ValueError(f"missing directional fields {approvals.keys() - seen}")
    return result


if __name__ == "__main__":
    with INDEX.open(encoding="utf-8-sig") as stream:
        approved = {r[2] for r in csv.reader(stream) if "C00" <= r[0] <= "C43"}
    fields = [row for row in audit()["fields"] if row["drill"] in approved]
    revisions = json.loads((HERE/"landscape-fields.json").read_bytes(), object_pairs_hook=unique)
    if {row["drill"] + "/" + row["path"] for row in fields} != revisions.keys():
        raise ValueError("review the changed set of directional fields")
    print(json.dumps(review(fields, revisions), ensure_ascii=False, indent=2))
