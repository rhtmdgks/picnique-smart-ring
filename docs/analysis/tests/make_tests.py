import json, sys, copy
from datetime import date, timedelta
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "reference"))
import engine_ref as E

BASE = {"sleep": {"tst_h": 7.1, "se_pct": 88, "bedtime": "23:30", "detected_h": 7.5},
        "hr": {"rhr_bpm": 52, "valid_ratio": 0.9},
        "spo2": {"mean_pct": 96.0, "p5_pct": 94.0, "valid_ratio": 0.9, "worn_sleep_h": 7},
        "stress": {"mean": 48, "high_min": 60, "wear_h": 15},
        "activity": {"steps": 6364, "distance_km": 4.6, "active_kcal": 300, "sedentary_bouts": 1, "wear_h": 15}}
def mk(d, **over):
    r = copy.deepcopy(BASE); r["date"] = d.isoformat()
    for k, v in over.items():
        if v is None: r[k] = None
        else: r[k].update(v)
    return r
def history(n, end, overrides=None):
    """end 이전 n일(오래된 순). overrides: {days_before_today: {section: {...}}}"""
    overrides = overrides or {}; out = []
    for i in range(n, 0, -1):
        out.append(mk(end - timedelta(days=i), **overrides.get(i, {})))
    return out

T = date(2026, 12, 18)
cases = []
def add(cid, title, rec, hist, ctx=None, mode="morning", expect_note=""):
    rep = E.analyze(rec, hist, ctx, mode)
    cases.append({"id": cid, "title": title, "mode": mode, "context": ctx or {}, "history": hist, "record": rec, "note": expect_note,
        "expected": {"level": rep["level"], "main_pattern": rep["main_pattern"], "sub_pattern": rep["sub_pattern"], "data_limited": rep["data_limited"],
                     "index_score": rep["index"]["score"] if rep["index"] else None, "index_sub": rep["index"]["sub"] if rep["index"] else None,
                     "index_label": rep["index"]["label"] if rep["index"] else None,
                     "card_ids": [c["id"] for c in rep["cards"]], "note_ids": [n["id"] for n in rep["notes"]],
                     "action_ids": [a["id"] for a in rep["actions"]], "footer_ids": [f["id"] for f in rep["footers"]],
                     "push_send": rep["push"]["send"], "headline": rep["headline"], "evidence": rep["evidence"], "banned_hits": rep["banned_hits"]},
        "golden_text": E.render(rep)})

# A 회복 부족
add("A", "회복 부족 (P01, L1)", mk(T, sleep={"tst_h": 5.6, "se_pct": 82, "bedtime": "00:10"}, hr={"rhr_bpm": 58}, stress={"mean": 68, "high_min": 120}, activity={"steps": 4200}), history(28, T),
    expect_note="설계서 시나리오 A. 컨디션 지수 64.")
# B SpO2 L2
add("B", "산소포화도 변동 2일 연속 (P07, L2)", mk(T, spo2={"mean_pct": 93.4}), history(28, T, {1: {"spo2": {"mean_pct": 93.6}}}), expect_note="설계서 시나리오 B.")
# C 데이터 부족
add("C", "수면 데이터 부족 (판단 보류)", mk(T, sleep={"detected_h": 2.5, "tst_h": 2.5}), history(28, T), expect_note="설계서 시나리오 C. 지수 None, DQ-1.")
# D L3
add("D", "SpO2 90% 미만 2일 연속 (P07, L3)", mk(T, spo2={"mean_pct": 89.0}), history(28, T, {1: {"spo2": {"mean_pct": 89.5}}}), expect_note="L3. 푸시 1회.")
add("D2", "L3 푸시 쿨다운(12시간 전 발송)", mk(T, spo2={"mean_pct": 89.0}), history(28, T, {1: {"spo2": {"mean_pct": 89.5}}}), ctx={"last_push_l3_hours_ago": 12}, expect_note="푸시 억제, 리포트는 동일.")
# E P08
add("E", "안정 시 심박수 3일 연속 +5 (P08, L2)", mk(T, hr={"rhr_bpm": 57}), history(28, T, {1: {"hr": {"rhr_bpm": 57}}, 2: {"hr": {"rhr_bpm": 57}}}), expect_note="L2, CS-2.")
# F 학습 중
add("F", "기준선 학습 중 (유효 3일)", mk(T), history(3, T), expect_note="BS-1, 심박·스트레스 판정 없음. 목표 걸음 기본 7,000.")
# G 회복 양호
add("G", "회복 양호 (P09, L0)", mk(T, sleep={"tst_h": 7.6, "se_pct": 90}, hr={"rhr_bpm": 51}, stress={"mean": 40, "high_min": 20}, activity={"steps": 7500}), history(28, T))
# H 수면 부채 + 리듬
h = history(28, T, {i: {"sleep": {"tst_h": 6.0}} for i in range(1, 6)})
add("H", "수면 부채 누적 (P02, L1)", mk(T, sleep={"tst_h": 6.2}), h, expect_note="최근 7일 부족분 합 5h 이상.")
# I 스트레스 지속 5일 -> L2
hs = history(28, T, {i: {"stress": {"mean": 82, "high_min": 200}} for i in range(1, 5)})
add("I", "스트레스 높음 5일 연속 (P06, L2)", mk(T, stress={"mean": 82, "high_min": 200}), hs, expect_note="행동 카드는 L2 대체(T01,T02,R04).")
# J 평소
add("J", "평소 수준 (P11)", mk(T, sleep={"tst_h": 6.8, "se_pct": 86}), history(28, T))
# K 저녁 모드
add("K", "저녁 활동 요약 (mode=evening)", mk(T, activity={"steps": 5200}), history(28, T), mode="evening", expect_note="'오늘' 표현 사용.")

Path(__file__).with_name("testcases.json").write_text(json.dumps({"_readme": "각 케이스를 engine.analyze(record, history, context, mode)에 넣었을 때 expected와 동일해야 한다. golden_text는 render 결과(사람 검수용).", "cases": cases}, ensure_ascii=False, indent=1), encoding="utf-8")
for c in cases:
    e = c["expected"]; print(c["id"], c["title"], "| L%d" % e["level"], e["main_pattern"], e["sub_pattern"], "idx", e["index_score"], e["card_ids"], e["action_ids"], e["footer_ids"], "push", e["push_send"], "ban", e["banned_hits"])
