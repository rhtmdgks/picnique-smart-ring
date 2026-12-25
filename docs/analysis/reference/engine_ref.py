"""
참조 구현(Reference Implementation) — 스마트링 종합의견·행동 가이드 엔진.
목적: SPEC.md의 규칙이 모호하지 않음을 증명하고, tests/testcases.json의 기대값을 산출한다.
AI가 실제 앱 스택(TypeScript/Kotlin/Swift 등)으로 이식할 때 이 파일과 '동일한 출력'을 내야 한다.
의존성 없음(표준 라이브러리만). 설정은 ../config/*.json 에서 읽는다.
"""
import json, statistics, re
from pathlib import Path

CFG = Path(__file__).resolve().parent.parent / "config"
def _load(n): return json.loads((CFG / n).read_text(encoding="utf-8"))
TH, PAT, MSG, ACT, BAN = (_load(n) for n in ("thresholds.json", "patterns.json", "messages.json", "actions.json", "banned_words.json"))

def clamp(x, lo=0.0, hi=100.0): return max(lo, min(hi, x))
def med(xs): return statistics.median(xs) if xs else None
def rnd(x): return int(x + 0.5) if x >= 0 else -int(-x + 0.5)       # 사사오입(0.5는 올림)
def f1(x): return f"{x:.1f}"
def fint(x): return f"{rnd(x):,}"
def bed_rel(s):                                                    # "HH:mm" -> 18:00 기준 상대 분(0~1439)
    h, m = map(int, s.split(":")); return ((h * 60 + m) - 18 * 60) % 1440
def rel_to_hhmm(r):
    t = int(round(r + 18 * 60)) % 1440; return f"{t // 60:02d}:{t % 60:02d}"

# ---------- 1. 유효성 ----------
def valid_flags(r):
    V = TH["valid"]; g = lambda k: r.get(k) or {}
    s, h, o, t, a = g("sleep"), g("hr"), g("spo2"), g("stress"), g("activity")
    return {
        "sleep": s.get("detected_h", 0) >= V["sleep_detected_h_min"] and s.get("tst_h") is not None,
        "hr": h.get("valid_ratio", 0) >= V["hr_ratio_min"] and h.get("rhr_bpm") is not None,
        "spo2": o.get("valid_ratio", 0) >= V["spo2_ratio_min"] and o.get("worn_sleep_h", 0) >= V["spo2_worn_h_min"] and o.get("mean_pct") is not None,
        "stress": t.get("wear_h", 0) >= V["stress_wear_h_min"] and t.get("mean") is not None,
        "act": a.get("wear_h", 0) >= V["activity_wear_h_min"] and a.get("steps") is not None,
    }

# ---------- 2. 하루 파생값 ----------
def derive(rec, prior):
    B, S, W = TH["baseline"], TH["steps"], TH["sleep"]
    win = prior[-B["window_days"]:]
    vf = [valid_flags(r) for r in win]
    def base(flag, getter):
        vals = [getter(r) for r, f in zip(win, vf) if f[flag]]
        return (med(vals), len(vals)) if len(vals) >= B["min_valid_days"] else (None, len(vals))
    f = valid_flags(rec); d = {"date": rec.get("date"), "v": f}
    g = lambda k: rec.get(k) or {}
    # 심박
    d["rhr"] = g("hr").get("rhr_bpm") if f["hr"] else None
    d["b_rhr"], d["n_rhr"] = base("hr", lambda r: r["hr"]["rhr_bpm"])
    d["d_rhr"] = d["rhr"] - d["b_rhr"] if d["rhr"] is not None and d["b_rhr"] is not None else None
    # SpO2
    d["spo2"] = g("spo2").get("mean_pct") if f["spo2"] else None
    d["b_spo2"], _ = base("spo2", lambda r: r["spo2"]["mean_pct"])
    d["d_spo2"] = d["spo2"] - d["b_spo2"] if d["spo2"] is not None and d["b_spo2"] is not None else None
    # 스트레스
    d["stress"] = g("stress").get("mean") if f["stress"] else None
    d["stress_high_h"] = (g("stress").get("high_min", 0) / 60) if f["stress"] else None
    d["b_stress"], _ = base("stress", lambda r: r["stress"]["mean"])
    d["d_stress"] = d["stress"] - d["b_stress"] if d["stress"] is not None and d["b_stress"] is not None else None
    # 활동
    d["steps"] = g("activity").get("steps") if f["act"] else None
    d["sedentary"] = g("activity").get("sedentary_bouts", 0) if f["act"] else 0
    d["b_steps"], n_steps = base("act", lambda r: r["activity"]["steps"])
    if d["b_steps"] is not None and n_steps >= S["goal_personalize_after_days"]:
        goal = clamp(d["b_steps"] * S["goal_factor"], S["goal_min"], S["goal_max"])
        d["goal"] = int(round(goal / S["goal_round"]) * S["goal_round"])
    else:
        d["goal"] = S["default_goal"]
    d["pct"] = d["steps"] / d["goal"] * 100 if d["steps"] is not None else None
    d["surge"] = bool(d["steps"] is not None and d["b_steps"] is not None and d["steps"] >= S["surge_factor"] * d["b_steps"])
    # 수면
    d["tst"] = g("sleep").get("tst_h") if f["sleep"] else None
    d["se"] = g("sleep").get("se_pct") if f["sleep"] else None
    d["tst_b"], _ = base("sleep", lambda r: r["sleep"]["tst_h"])
    beds = [bed_rel(r["sleep"]["bedtime"]) for r, ff in zip(win[-B["bedtime_window_days"]:], vf[-B["bedtime_window_days"]:]) if ff["sleep"] and r["sleep"].get("bedtime")]
    d["bed_median"] = med(beds) if len(beds) >= B["min_valid_days"] else None
    d["bed_dev"] = abs(bed_rel(g("sleep")["bedtime"]) - d["bed_median"]) if f["sleep"] and g("sleep").get("bedtime") and d["bed_median"] is not None else None
    d["learning"] = d["b_rhr"] is None
    d["learning_days_left"] = max(0, B["min_valid_days"] - d["n_rhr"])
    # 하위 점수
    sub = {"sleep": None, "recovery": None, "activity": None, "spo2": None}
    if d["tst"] is not None and d["se"] is not None:
        tp = clamp(d["tst"] / W["index_target_h"] * 100); sp = clamp((d["se"] - 60) / 30 * 100)
        if d["bed_dev"] is not None:
            rp = clamp(100 - (d["bed_dev"] - 15) * 4 / 3); sub["sleep"] = 0.5 * tp + 0.25 * sp + 0.25 * rp
        else:
            sub["sleep"] = (0.5 * tp + 0.25 * sp) / 0.75
    parts = []
    if d["d_rhr"] is not None: parts.append((0.6, clamp(100 - max(0, d["d_rhr"]) * 10)))
    if d["d_stress"] is not None: parts.append((0.4, clamp(100 - max(0, d["d_stress"]) * 3)))
    if parts: sub["recovery"] = sum(w * s for w, s in parts) / sum(w for w, _ in parts)
    if d["pct"] is not None:
        a = clamp(d["pct"])
        if d["surge"] and sub["recovery"] is not None and sub["recovery"] < 60: a = min(a, 80)
        sub["activity"] = a
    if d["spo2"] is not None:
        m = d["spo2"]
        sub["spo2"] = 100 if m >= 95 else (60 + (m - 93) / 2 * 40 if m >= 93 else (20 + (m - 90) / 3 * 40 if m >= 90 else 0))
    d["sub"] = sub
    IW = TH["index"]["weights"]; av = {k: v for k, v in sub.items() if v is not None}
    wsum = sum(IW[k] for k in av)
    d["index"] = rnd(sum(IW[k] * av[k] for k in av) / wsum) if "sleep" in av and wsum >= TH["index"]["min_weight_sum"] else None
    # 상태 라벨
    R, O, T = TH["rhr"], TH["spo2"], TH["stress"]
    if d["d_rhr"] is not None:
        d["hr_state"] = "HR-3" if d["d_rhr"] >= R["high_min"] else "HR-2" if d["d_rhr"] >= R["slightly_high_min"] else "HR-4" if d["d_rhr"] <= R["low_max"] else "HR-1"
    else: d["hr_state"] = None
    if d["spo2"] is not None:
        m = d["spo2"]
        d["spo2_state"] = "OX-3" if m < O["caution_mean_min"] else "OX-2" if (m < O["stable_mean_min"] or (d["d_spo2"] is not None and d["d_spo2"] <= TH["spo2"]["p07_delta_le"])) else "OX-1"
    else: d["spo2_state"] = None
    if d["stress"] is not None:
        d["stress_state"] = "ST-3" if (d["stress"] >= T["high_mean_min"] or d["stress_high_h"] * 60 >= T["high_minutes_min"]) else "ST-2" if ((d["d_stress"] is not None and d["d_stress"] >= T["delta_min"]) or d["stress"] >= T["slightly_high_mean_min"]) else "ST-1"
    else: d["stress_state"] = None
    if d["steps"] is not None:
        P = TH["steps"]
        d["act_state"] = "AC-4" if d["surge"] else "AC-1" if d["pct"] >= P["pct_goal"] else "AC-2" if d["pct"] >= P["pct_near"] else "AC-3"
    else: d["act_state"] = None
    d["sleep_state"] = None if d["tst"] is None else "SL-1" if d["tst"] >= W["tst_enough"] else "SL-2" if d["tst"] >= W["tst_slight"] else "SL-3"
    # 패턴 일 단위 플래그
    d["fl"] = {
        "P01": bool(d["tst"] is not None and d["tst"] < W["p01_tst_lt"] and ((d["d_rhr"] is not None and d["d_rhr"] >= R["p01_min"]) or (d["d_stress"] is not None and d["d_stress"] >= T["delta_min"]))),
        "P07": bool(d["spo2"] is not None and (d["spo2"] < O["p07_mean_lt"] or (d["d_spo2"] is not None and d["d_spo2"] <= O["p07_delta_le"]))),
        "P07_90": bool(d["spo2"] is not None and d["spo2"] < O["danger_mean_lt"]),
        "P08": bool(d["d_rhr"] is not None and d["d_rhr"] >= R["p08_min"]),
        "P06": d["stress_state"] == "ST-3",
        "P05": bool(d["pct"] is not None and d["pct"] < TH["steps"]["pct_low"]),
        "P03": bool(d["bed_dev"] is not None and d["bed_dev"] > W["bed_dev_bad"]),
        "P04": bool(d["surge"] and sub["recovery"] is not None and sub["recovery"] < 60),
    }
    return d

# ---------- 3. 분석 ----------
def consec(D, key):
    n = 0
    for d in reversed(D):
        if d["fl"][key]: n += 1
        else: break
    return n

def analyze(rec, history, ctx=None, mode="morning"):
    ctx = ctx or {}
    recs = list(history) + [rec]; N = len(recs)
    D = [derive(recs[i], recs[:i]) for i in range(max(0, N - 14), N)]
    t = D[-1]; P = TH["patterns"]; S = TH["sleep"]
    active = {}   # pid -> {level, days}
    c = consec(D, "P07")
    if c >= P["p07_consecutive_days"]:
        c90 = consec(D, "P07_90")
        active["P07"] = {"level": 3 if c90 >= P["p07_consecutive_days"] else 2, "days": c90 if c90 >= P["p07_consecutive_days"] else c}
    c = consec(D, "P08")
    if c >= P["p08_consecutive_days"]: active["P08"] = {"level": 2, "days": c}
    c = consec(D, "P01")
    if c >= 1: active["P01"] = {"level": 2 if c >= P["p01_l2_days"] else 1, "days": c}
    if t["fl"]["P04"]: active["P04"] = {"level": 1, "days": 1}
    last7 = [d for d in D[-S["debt_window_days"]:] if d["tst"] is not None]
    debt = sum(max(0, S["target_h"] - d["tst"]) for d in last7)
    if debt >= S["debt_l1_h"]: active["P02"] = {"level": 2 if debt >= S["debt_l2_h"] else 1, "days": 1, "debt": debt}
    c = consec(D, "P06")
    if c >= P["p06_days_l1"]: active["P06"] = {"level": 2 if c >= P["p06_days_l2"] else 1, "days": c}
    w3 = D[-P["p03_window"]:]; devs = [d["bed_dev"] for d in w3 if d["bed_dev"] is not None]
    if len([x for x in devs if x > S["bed_dev_bad"]]) >= P["p03_min_days"]:
        active["P03"] = {"level": 1, "days": 1, "mad": rnd(sum(devs) / len(devs))}
    if consec(D, "P05") >= TH["patterns"]["p05_days"] or (t["v"]["act"] and t["sedentary"] >= TH["steps"]["sedentary_bouts_min"]):
        active["P05"] = {"level": 1, "days": 1}
    if not any(PAT["patterns"][x]["problem"] for x in active) and not t["fl"]["P07"] and t["index"] is not None and t["index"] >= TH["index"]["bands"][0] and t["d_rhr"] is not None and t["d_rhr"] <= TH["rhr"]["slightly_high_min"] - 1 and t["stress_state"] == "ST-1" and t["tst"] is not None and t["tst"] >= S["tst_enough"]:
        active["P09"] = {"level": 0, "days": 1}
    idxs = [d["index"] for d in D]
    if len(idxs) >= 14 and all(x is not None for x in idxs):
        gain = sum(idxs[-7:]) / 7 - sum(idxs[-14:-7]) / 7
        if gain >= P["p10_gain"]: active["P10"] = {"level": 0, "days": 1, "gain": rnd(gain)}
    problems = [p for p in active if PAT["patterns"][p]["problem"]]
    if not active and t["index"] is not None: active["P11"] = {"level": 0, "days": 1}
    order = [p for p in PAT["priority_order"] if p in active]
    main = order[0] if order else None; sub = order[1] if len(order) > 1 else None
    level = max([active[p]["level"] for p in active], default=0)
    if level == 1 and len(problems) >= P["multi_pattern_escalate_count"]: level = 2
    data_limited = t["index"] is None and main is None
    # 메시지 조립
    wk = lambda: None
    wake = {"sleep": t["sub"]["sleep"], "recovery": t["sub"]["recovery"], "activity": t["sub"]["activity"]}
    weakest = min([k for k, v in wake.items() if v is not None], key=lambda k: wake[k], default=None)
    dw = "어제" if mode == "morning" else "오늘"
    V = {"기준선": fint(t["b_rhr"]) if t["b_rhr"] is not None else "", "Δ": fint(abs(t["d_rhr"])) if t["d_rhr"] is not None else "",
         "값": "", "시간": "", "day_word": dw, "걸음수": fint(t["steps"]) if t["steps"] is not None else "", "목표": fint(t["goal"]),
         "남은걸음": fint(max(0, t["goal"] - (t["steps"] or 0)))}
    def fmt(text, **kw):
        v = dict(V); v.update(kw); out = text.format_map(v)
        return out
    cards = []
    def add(cid, **kw):
        cd = MSG["cards"][cid]; txt = cd["text_evening"] if (mode == "evening" and "text_evening" in cd) else cd["text"]
        cards.append({"id": cid, "metric": cd["metric"], "text": fmt(txt, **kw)})
    if t["tst"] is not None:
        diff = (t["tst_b"] - t["tst"]) if t["tst_b"] is not None else (S["target_h"] - t["tst"])
        add(t["sleep_state"], 시간=f1(t["tst"]), 효율=fint(t["se"]), 차이=f1(max(0, diff)))
        if "P03" in active: add("SL-4", 분=str(active["P03"]["mad"]))
        if "P02" in active: add("SL-5", 시간=f1(active["P02"]["debt"]))
    if t["hr_state"]: add(t["hr_state"])
    if t["spo2_state"]:
        add(t["spo2_state"], 값=f1(t["spo2"]))
    if t["stress_state"]: add(t["stress_state"], 값=fint(t["stress"]), 시간=f1(t["stress_high_h"]), 기준선=fint(t["b_stress"]) if t["b_stress"] is not None else "")
    if t["act_state"]: add(t["act_state"], 배수=f1(t["steps"] / t["b_steps"]) if t["b_steps"] else "", 남은걸음=fint(max(0, t["goal"] - t["steps"])))
    covers = set(PAT["patterns"][main].get("covers", [])) if main else set()
    cards = [c for c in cards if c["metric"] not in covers]
    notes = []
    if t["learning"]: notes.append({"id": "BS-1", "text": MSG["data_quality"]["BS-1"].format(남은일수=t["learning_days_left"])})
    if t["tst"] is None and not data_limited: notes.append({"id": "DQ-1", "text": MSG["data_quality"]["DQ-1"]})
    if t["spo2"] is None and (rec.get("spo2") is not None): notes.append({"id": "DQ-2", "text": MSG["data_quality"]["DQ-2"]})
    if rec.get("activity") is not None and not t["v"]["act"]: notes.append({"id": "DQ-3", "text": MSG["data_quality"]["DQ-3"]})
    # 헤드라인·본문
    headline = body = evidence = None; footers = []; actions_ids = []
    if main:
        pdef = PAT["patterns"][main]; plevel = active[main]["level"]
        var = pdef["variants"].get(str(plevel)) or pdef["variants"].get("default") or list(pdef["variants"].values())[0]
        improved = "전반적인 컨디션"
        if main == "P10":
            def avg(key, a, b):
                xs = [D[i][key] for i in range(a, b) if D[i][key] is not None]; return sum(xs) / len(xs) if xs else None
            for key, name, thr, sgn in (("tst", "수면 시간", TH["weekly"]["sleep_h"], 1), ("rhr", "안정 시 심박수", TH["weekly"]["rhr_bpm"], -1), ("stress", "스트레스", TH["weekly"]["stress"], -1), ("steps", "걸음수", None, 1)):
                a, b = avg(key, 0, 7), avg(key, 7, 14)
                if a is None or b is None: continue
                diff = (b - a) * sgn if thr is not None else ((b - a) / a * 100 if a else 0)
                if diff >= (thr if thr is not None else TH["weekly"]["steps_pct"]): improved = name; break
        name_map = PAT["area_names"]
        rec_area = name_map.get(weakest, "수면") if weakest else "수면"
        pv = active[main]
        bv = {"일수": pv.get("days", 1), "값": f1(t["spo2"]) if t["spo2"] is not None and main == "P07" else (fint(t["sub"]["recovery"]) if t["sub"]["recovery"] is not None else ""),
              "기준선": f1(t["b_spo2"]) if t["b_spo2"] is not None else "", "Δ": fint(abs(t["d_rhr"])) if t["d_rhr"] is not None else "",
              "부채": f1(pv.get("debt", 0)), "분": pv.get("mad", ""), "배수": f1(t["steps"] / t["b_steps"]) if (t["steps"] and t["b_steps"]) else "",
              "상승": pv.get("gain", ""), "개선항목": improved, "추천항목": rec_area}
        headline = fmt(var["headline"], **bv); body = fmt(var["body"], **bv)
        ev = {"tst": f1(t["tst"]) if t["tst"] is not None else "", "tst_b": f1(t["tst_b"]) if t["tst_b"] is not None else "", "rhr": fint(t["rhr"]) if t["rhr"] is not None else "",
              "d_rhr_signed": (f"{'+' if t['d_rhr'] >= 0 else '-'}{fint(abs(t['d_rhr']))}") if t["d_rhr"] is not None else "",
              "stress": fint(t["stress"]) if t["stress"] is not None else "", "stress_b": fint(t["b_stress"]) if t["b_stress"] is not None else "",
              "spo2": f1(t["spo2"]) if t["spo2"] is not None else "", "spo2_b": f1(t["b_spo2"]) if t["b_spo2"] is not None else "",
              "steps": fint(t["steps"]) if t["steps"] is not None else "", "goal": fint(t["goal"]), "recovery": fint(t["sub"]["recovery"]) if t["sub"]["recovery"] is not None else ""}
        evidence = " · ".join(MSG["evidence"][k].format_map(ev) for k in pdef["evidence"] if ev.get({"sleep": "tst", "rhr": "rhr", "stress": "stress", "spo2": "spo2", "steps": "steps", "recovery": "recovery"}[k]) not in ("", None))
        footers = list(pdef["footers"].get(str(plevel), []))
        # 행동
        ids = list(pdef["actions"])
        if plevel == 2 and "l2_actions" in pdef: ids = list(pdef["l2_actions"])
        if ids == ["__LAST_COMPLETED__"]: ids = (ctx.get("recent_completed") or pdef["fallback_actions"])[:2]
        if ids == ["__WEAKEST_AREA__"]: ids = [PAT["weakest_area_action"].get(weakest if weakest in PAT["weakest_area_action"] else "sleep")]
        PU = TH["push"]
        shown = ctx.get("shown", {}); done = ctx.get("completed", {})
        if main != "P07":
            fresh = [i for i in ids if shown.get(i, 99) > PU["recent_shown_days"] and done.get(i, 99) > PU["completed_deprioritize_days"]]
            stale = [i for i in ids if i not in fresh]
            ids = fresh + stale
        actions_ids = ids[:PU["max_actions"]]
    elif data_limited:
        headline = MSG["data_quality"]["DQ-HEADLINE"]; body = MSG["data_quality"]["DQ-1"]
    ba = {}
    if t["bed_median"] is not None: ba["시각"] = rel_to_hhmm(t["bed_median"] - 30)
    ba.update({"남은걸음": fint(t["goal"] - (t["steps"] if mode == "evening" and t["steps"] else 0)), "목표": fint(t["goal"]),
               "증가": str(int(clamp(round(max(0, t["goal"] - (t["steps"] or 0)) * 0.3 / 100) * 100, 300, 1000)) if (t["steps"] or 0) < t["goal"] else 500)})
    actions = []
    for aid in actions_ids:
        a = ACT[aid]; txt = a["text"]
        if "{시각}" in txt and "시각" not in ba: txt = a["text_fallback"]
        actions.append({"id": aid, "title": a["title"], "text": txt.format_map(ba)})
    footers = footers + ["CS-1"]
    # 지수
    index = None
    if t["index"] is not None:
        band = next(b for b in MSG["index_bands"] if t["index"] >= b["min"])
        name_map = PAT["area_names"]
        weak = name_map.get(weakest, "수면") if weakest else "수면"
        index = {"score": t["index"], "label": band["label"], "text": band["text"].format(점수=t["index"], 약한영역=weak),
                 "sub": {k: (rnd(v) if v is not None else None) for k, v in t["sub"].items()}}
    # 푸시
    push = {"send": False, "reason": None}
    if level == 3:
        h = ctx.get("last_push_l3_hours_ago")
        push = {"send": h is None or h >= TH["push"]["l3_cooldown_hours"], "reason": "L3"}
    elif level == 2 and main:
        dsince = (ctx.get("last_push_days_ago") or {}).get(main)
        push = {"send": dsince is None or dsince >= TH["push"]["l2_cooldown_days"], "reason": f"L2:{main}"}
    report = {"date": rec.get("date"), "mode": mode, "level": level, "data_limited": data_limited,
              "main_pattern": main, "sub_pattern": sub, "active_patterns": {k: v["level"] for k, v in active.items()},
              "index": index, "headline": headline, "evidence": evidence, "body": body, "cards": cards, "notes": notes,
              "actions": actions, "footers": [{"id": f, "text": MSG["footers"][f]} for f in footers], "push": push}
    if sub and main:
        sd = PAT["patterns"][sub]; sv = sd["variants"].get(str(active[sub]["level"])) or sd["variants"].get("default") or list(sd["variants"].values())[0]
        report["sub_headline"] = sv["headline"]
    report["banned_hits"] = check_banned(report)
    return report

def user_texts(rep):
    out = [rep.get("headline"), rep.get("evidence"), rep.get("body"), rep.get("sub_headline")]
    out += [c["text"] for c in rep["cards"]] + [n["text"] for n in rep["notes"]] + [a["text"] for a in rep["actions"]]
    if rep.get("index"): out.append(rep["index"]["text"])
    return [x for x in out if x]

def check_banned(rep):
    hits = []
    for tx in user_texts(rep):
        for w in BAN["words"]:
            if w in tx: hits.append(w)
        if re.search(r"\{[^}]*\}", tx): hits.append("UNRESOLVED:" + tx[:30])
    return hits

def render(rep):
    L = []
    if rep["index"]: L.append(f"[컨디션 지수 {rep['index']['score']} · {rep['index']['label']}]")
    L.append(rep["headline"] or "");
    if rep["evidence"]: L.append("근거: " + rep["evidence"])
    L.append(rep["body"] or "")
    L += ["• " + c["text"] for c in rep["cards"]] + ["※ " + n["text"] for n in rep["notes"]]
    L += ["▶ " + a["text"] for a in rep["actions"]] + [f["text"] for f in rep["footers"]]
    return "\n".join(L)
