"""Shared visibility check for offline answers. Never normalize what the reader wrote."""
import json
import unicodedata

# Some blank characters count as letters or symbols under Unicode.
BLANK_GLYPHS = "\u2800\u115f\u1160\u3164\uffa0"
ANSWER_CHECK = r"""const blanks = __BLANK_GLYPHS__;
const hasAnswer = field => [...field.value].some(c => !blanks.includes(c) && /[\p{L}\p{N}\p{P}\p{S}]/u.test(c));""".replace("__BLANK_GLYPHS__", json.dumps(BLANK_GLYPHS))


def require_answer(value, key):
    if not isinstance(value, str) or not any(
            c not in BLANK_GLYPHS and unicodedata.category(c)[0] in "LNPS" for c in value):
        raise ValueError(f"Missing response for {key}")
    try:
        value.encode("utf-8")
    except UnicodeEncodeError:
        raise ValueError(f"Invalid Unicode in response for {key}") from None
