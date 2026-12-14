"""Build an offline W1 shot comparison from the same audited attachment as the table."""
import json
from pathlib import Path
import sys

from audit import LABELS, OUTCOMES, inspect

data = json.loads(Path(sys.argv[1]).read_bytes())
inspect(data)
for row in data:
    row["label"] = LABELS[row["id"]][0]
    for kind in ("fixed", "automatic"):
        s = row[kind]
        s["label"] = "直进" if s["directPot"] else OUTCOMES[s["outcome"]]
template = Path(__file__).with_name("review.template.html").read_text()
print(template.replace("/*ROWS*/", json.dumps(data, ensure_ascii=False).replace("<", r"\u003c")))
