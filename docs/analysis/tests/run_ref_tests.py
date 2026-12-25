"""참조 구현이 testcases.json 기대값과 일치하는지 확인(설정·문구를 고친 뒤 회귀 확인용). 사용: python tests/run_ref_tests.py"""
import json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "reference"))
import engine_ref as E
data = json.loads((Path(__file__).with_name("testcases.json")).read_text(encoding="utf-8"))
bad = 0
for c in data["cases"]:
    rep = E.analyze(c["record"], c["history"], c["context"], c["mode"]); e = c["expected"]
    got = {"level": rep["level"], "main_pattern": rep["main_pattern"], "sub_pattern": rep["sub_pattern"], "data_limited": rep["data_limited"],
           "index_score": rep["index"]["score"] if rep["index"] else None, "card_ids": [x["id"] for x in rep["cards"]],
           "action_ids": [x["id"] for x in rep["actions"]], "footer_ids": [x["id"] for x in rep["footers"]], "push_send": rep["push"]["send"],
           "headline": rep["headline"], "banned_hits": rep["banned_hits"]}
    diff = {k: (e[k], v) for k, v in got.items() if e[k] != v}
    if diff or E.render(rep) != c["golden_text"]: bad += 1; print("FAIL", c["id"], diff or "golden_text 불일치")
    else: print("PASS", c["id"], c["title"])
sys.exit(1 if bad else 0)
