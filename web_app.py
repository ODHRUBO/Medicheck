"""
MEDCHECK 2.0 Web UI Backend Bridge
Connects a modern clinical FastAPI + HTML/CSS/JS frontend directly to
the compiled Borland Turbo Prolog 2.0 engine (MEDCHECK.EXE via DOSBox).
"""
from __future__ import annotations

import os
import re
import subprocess
import threading
from typing import Dict, List, Literal, Optional

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import FileResponse, PlainTextResponse, Response, StreamingResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

ROOT_DIR = os.path.dirname(os.path.abspath(__file__))
WEB_DIR = os.path.join(ROOT_DIR, "web")
PRESENTATION_DIR = os.path.join(ROOT_DIR, "presentation")
DEMO_VIDEO_FILE = os.path.join(PRESENTATION_DIR, "demo_30s.mp4")
DOSBOX_EXE = r"C:\Program Files (x86)\DOSBox-0.74-3\DOSBox.exe"
MEDCHECK_EXE = os.path.join(ROOT_DIR, "MEDCHECK.EXE")
KB_CACHE_FILE = os.path.join(ROOT_DIR, "KBEXP.TXT")
PATDB_FILE = os.path.join(ROOT_DIR, "MEDPAT.DBA")
KBDBA_FILE = os.path.join(ROOT_DIR, "MEDKB.DBA")

_DOSBOX_LOCK = threading.Lock()
_KB_CACHE: Optional[dict] = None

RED_FLAG_ROLE_HINTS = {
    "chest_pain": "Red-Flag Role: Primary gate for Cardiac Emergency triage.",
    "breath_short": "Red-Flag Role: Key acuity marker for ACS, Pneumonia & Asthma.",
    "stiff_neck": "Red-Flag Role: Primary meningitis emergency indicator.",
    "confusion": "Red-Flag Role: Indicates severe CNS/sepsis/hypoxia emergency.",
    "bleeding": "Red-Flag Role: Signals Severe Dengue or coagulopathy warning.",
    "jaundice": "Red-Flag Role: Triggers Urgent 24h liver/hepatitis evaluation.",
    "hemoptysis": "Red-Flag Role: Urgent pulmonary alert for TB/severe pneumonia.",
}

SAFETY_FLOOR = [
    "fever", "cough", "breath_short", "chest_pain", "headache",
    "abdominal_pain", "vomiting", "diarrhea", "rash", "urine_burning",
    "jaundice", "fatigue", "dizziness", "thirst",
]

FOCUS_META = [
    {"id": "focus_general", "code": "0", "title": "General Check", "desc": "Broad multi-system triage screening"},
    {"id": "focus_fever",   "code": "1", "title": "Fever & Infection", "desc": "Flu, Dengue, Malaria, Typhoid, Chikungunya"},
    {"id": "focus_resp",    "code": "2", "title": "Cough & Throat", "desc": "Cold, COVID-19, Pneumonia, TB, Asthma, Sinusitis"},
    {"id": "focus_cardiac", "code": "3", "title": "Chest & Heart", "desc": "Chest pain, shortness of breath, palpitations"},
    {"id": "focus_gi",      "code": "4", "title": "Stomach & Liver", "desc": "Abdominal pain, vomiting, diarrhea, jaundice"},
    {"id": "focus_neuro",   "code": "5", "title": "Headache & Eyes", "desc": "Migraine, meningitis red flags, conjunctivitis"},
    {"id": "focus_urinary", "code": "6", "title": "Urinary & Thirst", "desc": "UTI, kidney infection, diabetes screening"},
    {"id": "focus_skin",    "code": "7", "title": "Skin & Bleeding", "desc": "Rash, blisters, measles, dengue warning signs"},
]


def _run_dosbox_command(dos_cmd: str, timeout: int = 25) -> int:
    """Run a single non-interactive DOS command inside DOSBox mounted at ROOT_DIR."""
    if not os.path.exists(DOSBOX_EXE):
        raise RuntimeError(f"DOSBox not found at {DOSBOX_EXE}")
    if not os.path.exists(MEDCHECK_EXE):
        raise RuntimeError(f"MEDCHECK.EXE not found at {MEDCHECK_EXE}")

    conf_path = os.path.join(ROOT_DIR, "_WEBDB.CONF")
    conf_text = (
        "[sdl]\n"
        "fullscreen=false\n"
        "output=surface\n"
        "autolock=false\n\n"
        "[dosbox]\n"
        "memsize=16\n\n"
        "[cpu]\n"
        "cycles=max\n\n"
        "[autoexec]\n"
        "@echo off\n"
        f"mount d {ROOT_DIR}\n"
        "d:\n"
        f"{dos_cmd}\n"
        "exit\n"
    )
    with open(conf_path, "w", encoding="ascii") as f:
        f.write(conf_text)

    try:
        proc = subprocess.run(
            [DOSBOX_EXE, "-noconsole", "-conf", conf_path],
            cwd=ROOT_DIR,
            timeout=timeout,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return proc.returncode
    finally:
        for fn in ["_WEBDB.CONF", "stdout.txt", "stderr.txt"]:
            p = os.path.join(ROOT_DIR, fn)
            if os.path.exists(p):
                try:
                    os.remove(p)
                except OSError:
                    pass


def _parse_kb_file(path: str) -> dict:
    symptoms = []
    sym_by_name = {}
    diseases = []
    focuses = {}

    with open(path, "r", encoding="ascii", errors="replace") as f:
        for raw in f:
            line = raw.strip()
            if not line:
                continue
            parts = line.split("|")
            kind = parts[0]
            if kind == "SYM" and len(parts) >= 7:
                item = {
                    "id": int(parts[1]),
                    "sym": parts[2],
                    "system": parts[3],
                    "prompt": parts[4],
                    "hint": parts[5],
                    "phase": int(parts[6]),
                }
                symptoms.append(item)
                sym_by_name[item["sym"]] = item
            elif kind == "DIS" and len(parts) >= 10:
                sw_items = []
                for tok in parts[6].split(","):
                    if not tok:
                        continue
                    role, sname, wt = tok.split(":")
                    sw_items.append({"role": role, "sym": sname, "weight": int(wt)})
                diseases.append({
                    "code": parts[1],
                    "name": parts[2],
                    "category": parts[3],
                    "acuity": parts[4],
                    "min_pct": int(parts[5]),
                    "symptoms": sw_items,
                    "workup": parts[7],
                    "advice": parts[8],
                    "contra": parts[9],
                })
            elif kind == "FOC" and len(parts) >= 3:
                focuses[parts[1]] = [s for s in parts[2].split(",") if s]

    return {
        "symptoms": symptoms,
        "sym_by_name": sym_by_name,
        "diseases": diseases,
        "focuses": focuses,
        "focus_meta": FOCUS_META,
    }


def get_kb(force_refresh: bool = False) -> dict:
    global _KB_CACHE
    with _DOSBOX_LOCK:
        needs_export = force_refresh or not os.path.exists(KB_CACHE_FILE)
        if not needs_export and os.path.exists(MEDCHECK_EXE):
            exe_mtime = os.path.getmtime(MEDCHECK_EXE)
            kb_mtime = os.path.getmtime(KB_CACHE_FILE)
            dba_mtime = os.path.getmtime(KBDBA_FILE) if os.path.exists(KBDBA_FILE) else 0
            if max(exe_mtime, dba_mtime) > kb_mtime:
                needs_export = True

        if needs_export:
            rc = _run_dosbox_command("MEDCHECK.EXE -exportkb KBEXP.TXT")
            if rc != 0 or not os.path.exists(KB_CACHE_FILE):
                raise RuntimeError("Failed to export knowledge base via MEDCHECK.EXE -exportkb")
            _KB_CACHE = _parse_kb_file(KB_CACHE_FILE)
        elif _KB_CACHE is None:
            _KB_CACHE = _parse_kb_file(KB_CACHE_FILE)

        return _KB_CACHE


def _sanitize_name(s: str) -> str:
    cleaned = re.sub(r"[^A-Za-z0-9 ._-]", " ", s).strip()
    return re.sub(r"\s+", " ", cleaned)[:40] or "Patient"


def _effective_answers(raw_answers: Dict[str, str]) -> Dict[str, str]:
    ans = dict(raw_answers)
    if ans.get("fever") == "no" and "high_fever" not in ans:
        ans["high_fever"] = "no"
    if ans.get("cough") == "no":
        ans.setdefault("phlegm", "no")
        ans.setdefault("hemoptysis", "no")
    if ans.get("headache") == "no":
        ans.setdefault("severe_headache", "no")
    return ans


def _has_sym(ans: Dict[str, str], sym: str) -> bool:
    if sym == "fever":
        return ans.get("fever") == "yes" or (ans.get("high_fever") == "yes" and ans.get("fever") != "no")
    if sym == "headache":
        return ans.get("headache") == "yes" or (ans.get("severe_headache") == "yes" and ans.get("headache") != "no")
    return ans.get(sym) == "yes"


def _sym_is_askable(ans: Dict[str, str], sym: str) -> bool:
    if sym in ans:
        return False
    if sym == "high_fever":
        return _has_sym(ans, "fever")
    if sym in ("phlegm", "hemoptysis"):
        return _has_sym(ans, "cough")
    if sym == "severe_headache":
        return _has_sym(ans, "headache")
    if sym == "stiff_neck":
        return _has_sym(ans, "fever") or _has_sym(ans, "headache")
    if sym == "confusion":
        return any(_has_sym(ans, s) for s in ["high_fever", "fever", "severe_headache", "chest_pain", "breath_short", "jaundice", "dizziness"])
    if sym == "bleeding":
        return any(_has_sym(ans, s) for s in ["high_fever", "fever", "rash", "jaundice"])
    if sym == "dark_urine":
        return any(_has_sym(ans, s) for s in ["jaundice", "abdominal_pain", "urine_burning", "urine_frequent"])
    return True


def _check_early_emergency(ans: Dict[str, str], shown: List[str]) -> Optional[dict]:
    rules = [
        (
            "early_acs",
            _has_sym(ans, "chest_pain") and (_has_sym(ans, "breath_short") or _has_sym(ans, "sweating")),
            "CARDIAC RED FLAG: Chest pain with breathlessness or cold sweats. Seek Emergency ER NOW!",
        ),
        (
            "early_men",
            _has_sym(ans, "stiff_neck") and (_has_sym(ans, "fever") or _has_sym(ans, "high_fever")),
            "MENINGITIS RED FLAG: Fever with stiff neck! Seek Emergency Hospital care IMMEDIATELY!",
        ),
        (
            "early_neuro",
            _has_sym(ans, "confusion") and (_has_sym(ans, "high_fever") or _has_sym(ans, "chest_pain") or _has_sym(ans, "breath_short")),
            "CRITICAL NEURO ALERT: Confusion with fever/cardiorespiratory signs. Go to ER NOW!",
        ),
        (
            "early_bleed",
            _has_sym(ans, "bleeding") and (_has_sym(ans, "high_fever") or _has_sym(ans, "jaundice")),
            "HEMORRHAGIC WARNING: Bleeding with high fever or jaundice. Seek urgent hospital care!",
        ),
        (
            "early_dehyd",
            _has_sym(ans, "diarrhea") and _has_sym(ans, "vomiting") and _has_sym(ans, "thirst"),
            "DEHYDRATION ALERT: Diarrhea + vomiting + extreme thirst. Start ORS and seek ER!",
        ),
    ]
    for key, cond, msg in rules:
        if key not in shown and cond:
            return {"key": key, "message": msg}
    return None


def _why_info(kb: dict, sym: str) -> dict:
    s_meta = kb["sym_by_name"].get(sym, {})
    conds = []
    for dis in kb["diseases"]:
        if any(item["sym"] == sym for item in dis["symptoms"]):
            conds.append(dis["name"])
    return {
        "hint": s_meta.get("hint", "Refines differential weighting and triage safety."),
        "conditions": conds[:8],
        "red_flag_role": RED_FLAG_ROLE_HINTS.get(sym, "Red-Flag Role: Supports severity weighting and safe exclusion."),
    }


def _select_next_question(kb: dict, focuses: List[str], raw_answers: Dict[str, str], asked_count: int) -> Optional[tuple]:
    if asked_count >= 15:
        return None
    ans = _effective_answers(raw_answers)
    focus_list = focuses or ["focus_general"]
    has_specific_focus = any(f != "focus_general" for f in focus_list)

    criteria_ready = (
        (has_specific_focus and asked_count >= 3)
        or asked_count >= 7
        or any(_has_sym(ans, s) for s in ["chest_pain", "urine_burning", "jaundice", "rash", "stiff_neck"])
    )

    best_sc = 0
    best_dis = None
    best_sym = None
    for dis in kb["diseases"]:
        sws = dis["symptoms"]
        if any(w["role"] == "req" and ans.get(w["sym"]) == "no" for w in sws):
            continue
        sc = 0
        major_hit = False
        for w in sws:
            if _has_sym(ans, w["sym"]):
                sc += w["weight"]
                if w["role"] in ("req", "maj"):
                    major_hit = True
        if not major_hit or sc <= best_sc:
            continue
        cand_sym = None
        for role_target in ("req", "maj"):
            for w in sws:
                if w["role"] == role_target and _sym_is_askable(ans, w["sym"]):
                    cand_sym = w["sym"]
                    break
            if cand_sym:
                break
        if cand_sym:
            best_sc = sc
            best_dis = dis
            best_sym = cand_sym

    if criteria_ready and best_sc > 0 and best_sym and best_dis:
        return best_sym, f"CRITERIA: {best_dis['name']}"

    should_continue_focus = asked_count < 12 or best_sc < 4
    if should_continue_focus:
        for f_id in focus_list:
            for s in kb["focuses"].get(f_id, []):
                if _sym_is_askable(ans, s):
                    return s, "FOCUSED SCREENER"

    if asked_count < 10:
        for s in SAFETY_FLOOR:
            if _sym_is_askable(ans, s):
                return s, "GENERAL CHECK"

    return None


def _parse_batch_report(text: str) -> dict:
    rec_match = re.search(r"Saved Record\s*:\s*#(\d+)", text)
    rec_id = int(rec_match.group(1)) if rec_match else None

    tri_match = re.search(r"TRIAGE LEVEL\s+(\d+)\s*->\s*(.+)", text)
    tri_level = int(tri_match.group(1)) if tri_match else 4
    tri_label = tri_match.group(2).strip() if tri_match else "LEVEL 4: SELF-CARE & MONITORING"
    act_match = re.search(r"ACTION\s*->\s*(.+)", text)
    tri_action = act_match.group(1).strip() if act_match else ""

    def _extract_bullets(start_hdr: str, end_hdr: str, prefix: str) -> List[str]:
        m = re.search(re.escape(start_hdr) + r"(.*?)" + re.escape(end_hdr), text, re.S)
        if not m:
            return []
        items = []
        for line in m.group(1).splitlines():
            s = line.strip()
            if s.startswith(prefix):
                items.append(s[len(prefix):].strip())
        return items

    red_flags = _extract_bullets("RED-FLAG CLINICAL ALERTS:", "PATIENT SAFETY & MEDICATION PRECAUTIONS:", "[!]")
    safety_alerts = _extract_bullets("PATIENT SAFETY & MEDICATION PRECAUTIONS:", "TOP DIFFERENTIAL CONSIDERATIONS", "[*]")

    diff_sec = ""
    m_diff = re.search(
        r"TOP DIFFERENTIAL CONSIDERATIONS.*?:\s*(.*?)\s*Excluded differentials",
        text,
        re.S,
    )
    if m_diff:
        diff_sec = m_diff.group(1)

    differentials = []
    entry_pat = re.compile(
        r"^\s*(\d+)\.\s+(.+?)\s+\[([A-Z0-9_]+)\]\s*-\s*Score:\s*(\d+)%\s*\((\w+)\)\s*\n"
        r"\s*Category\s*:\s*(.*?)\s*\|\s*Base Acuity:\s*(.*?)\s*\n"
        r"\s*Matched\s*:\s*(.*?)\n"
        r"\s*Missing\s*:\s*(.*?)\n"
        r"\s*Modifiers:\s*(.*?)\n"
        r"\s*Workup\s*:\s*(.*?)\n"
        r"\s*Guidance\s*:\s*(.*?)\n"
        r"\s*Caution\s*:\s*(.*?)(?:\n|$)",
        re.M,
    )
    for m in entry_pat.finditer(diff_sec):
        matched_list = [x.strip() for x in m.group(8).split(",") if x.strip()]
        missing_list = [x.strip() for x in m.group(9).split(",") if x.strip()]
        differentials.append({
            "rank": int(m.group(1)),
            "name": m.group(2).strip(),
            "code": m.group(3).strip(),
            "score": int(m.group(4)),
            "confidence": m.group(5).strip(),
            "category": m.group(6).strip(),
            "acuity": m.group(7).strip(),
            "matched": matched_list,
            "missing": missing_list,
            "modifiers": m.group(10).strip(),
            "workup": m.group(11).strip(),
            "guidance": m.group(12).strip(),
            "caution": m.group(13).strip(),
        })

    excl_m = re.search(r"Excluded differentials \(gate/threshold not met\):\s*(\d+)", text)
    excl_cnt = int(excl_m.group(1)) if excl_m else 0

    pos_m = re.search(r"Positives\s*:\s*(.*)", text)
    positives = [x.strip() for x in pos_m.group(1).split(",") if x.strip()] if pos_m else []

    ts_m = re.search(r"Timestamp\s*:\s*(.*)", text)
    timestamp = ts_m.group(1).strip() if ts_m else ""

    return {
        "record_id": rec_id,
        "timestamp": timestamp,
        "positives": positives,
        "triage": {
            "level": tri_level,
            "label": tri_label,
            "action": tri_action,
        },
        "red_flags": red_flags,
        "safety_alerts": safety_alerts,
        "differentials": differentials,
        "excluded_count": excl_cnt,
        "raw_report": text,
    }


def _parse_medpat_dba() -> List[dict]:
    if not os.path.exists(PATDB_FILE):
        return []
    records = []
    pat = re.compile(
        r'^consult_rec\((\d+),"([^"]*)","([^"]*)","([^"]*)",(\d+),\'([^\']*)\',"([^"]*)","([^"]*)","([^"]*)",(\d+),"([^"]*)","([^"]*)","([^"]*)"\)'
    )
    with open(PATDB_FILE, "r", encoding="ascii", errors="replace") as f:
        for raw in f:
            line = raw.strip()
            m = pat.match(line)
            if m:
                records.append({
                    "id": int(m.group(1)),
                    "date": m.group(2),
                    "time": m.group(3),
                    "name": m.group(4),
                    "age": int(m.group(5)),
                    "sex": m.group(6),
                    "duration": m.group(7),
                    "triage": m.group(8),
                    "top_condition": m.group(9),
                    "top_score": int(m.group(10)),
                    "positives": [x.strip() for x in m.group(11).split(",") if x.strip()],
                    "risks": [x.strip() for x in m.group(12).split(",") if x.strip()],
                    "alert_summary": m.group(13),
                })
    records.sort(key=lambda r: r["id"], reverse=True)
    return records


class NextQuestionRequest(BaseModel):
    focuses: List[str] = Field(default_factory=lambda: ["focus_general"])
    answers: Dict[str, Literal["yes", "no", "unk"]] = Field(default_factory=dict)
    asked_count: int = 0
    shown_alerts: List[str] = Field(default_factory=list)


class EvaluateRequest(BaseModel):
    name: str = "Patient"
    age: int = Field(default=30, ge=0, le=120)
    sex: Literal["M", "F"] = "M"
    pregnant: Literal["Y", "N"] = "N"
    duration: Literal["lt24h", "d1_3", "d4_14", "gt14d"] = "d1_3"
    onset: Literal["sudden", "gradual"] = "gradual"
    risks: List[str] = Field(default_factory=list)
    answers: Dict[str, Literal["yes", "no", "unk"]] = Field(default_factory=dict)
    save_record: bool = True


app = FastAPI(title="MEDCHECK 2.0 Clinical Triage Web UI", version="2.0")
if os.path.isdir(WEB_DIR):
    app.mount("/static", StaticFiles(directory=WEB_DIR), name="static")
if os.path.isdir(PRESENTATION_DIR):
    app.mount("/pres-static", StaticFiles(directory=PRESENTATION_DIR), name="pres-static")


@app.get("/")
def index():
    idx = os.path.join(WEB_DIR, "index.html")
    if not os.path.exists(idx):
        raise HTTPException(status_code=404, detail="Web UI index.html missing")
    return FileResponse(idx)


@app.get("/presentation")
def presentation_index():
    idx = os.path.join(PRESENTATION_DIR, "index.html")
    if not os.path.exists(idx):
        raise HTTPException(status_code=404, detail="Presentation index.html missing")
    return FileResponse(idx)


@app.get("/api/health")
def health():
    kb = get_kb()
    return {
        "status": "ok",
        "engine": "Borland Turbo Prolog 2.0 (MEDCHECK.EXE via DOSBox)",
        "exe_ready": os.path.exists(MEDCHECK_EXE),
        "dosbox_ready": os.path.exists(DOSBOX_EXE),
        "symptom_count": len(kb["symptoms"]),
        "disease_count": len(kb["diseases"]),
        "saved_records": len(_parse_medpat_dba()),
    }


@app.get("/api/kb")
def api_kb(refresh: bool = False):
    kb = get_kb(force_refresh=refresh)
    return {
        "symptoms": kb["symptoms"],
        "diseases": kb["diseases"],
        "focuses": kb["focuses"],
        "focus_meta": kb["focus_meta"],
    }


@app.post("/api/interview/next")
def api_next_question(req: NextQuestionRequest):
    kb = get_kb()
    eff_ans = _effective_answers(req.answers)
    early = _check_early_emergency(eff_ans, req.shown_alerts)
    sel = _select_next_question(kb, req.focuses, req.answers, req.asked_count)
    if sel is None:
        return {
            "done": True,
            "asked_count": req.asked_count,
            "max_questions": 15,
            "question": None,
            "early_alert": early,
            "positive_syms": [k for k, v in eff_ans.items() if v == "yes"],
        }

    sym, phase_tag = sel
    s_meta = kb["sym_by_name"][sym]
    return {
        "done": False,
        "asked_count": req.asked_count,
        "max_questions": 15,
        "question": {
            "id": s_meta["id"],
            "sym": sym,
            "system": s_meta["system"],
            "prompt": s_meta["prompt"],
            "phase_tag": phase_tag,
            "why": _why_info(kb, sym),
        },
        "early_alert": early,
        "positive_syms": [k for k, v in eff_ans.items() if v == "yes"],
    }


@app.post("/api/evaluate")
def api_evaluate(req: EvaluateRequest):
    kb = get_kb()
    valid_syms = set(kb["sym_by_name"].keys())
    valid_risks = {
        "asthma", "cardiac", "hypertension", "diabetes",
        "smoker", "travel_endemic", "immunocomp", "pregnant",
    }

    safe_name = _sanitize_name(req.name)
    preg = req.pregnant if req.sex == "F" else "N"
    risks = [r for r in req.risks if r in valid_risks]

    yes_syms = [s for s, v in req.answers.items() if v == "yes" and s in valid_syms]
    no_syms = [s for s, v in req.answers.items() if v == "no" and s in valid_syms]
    unk_syms = [s for s, v in req.answers.items() if v == "unk" and s in valid_syms]

    lines = [
        "CASE WEB01 Live_Web_Assessment",
        f"NAME {safe_name}",
        f"AGE {req.age}",
        f"SEX {req.sex}",
        f"PREGNANT {preg}",
        f"DURATION {req.duration}",
        f"ONSET {req.onset}",
    ]
    if risks:
        lines.append("RISK " + " ".join(risks))
    if yes_syms:
        lines.append("YES " + " ".join(yes_syms))
    if no_syms:
        lines.append("NO " + " ".join(no_syms))
    if unk_syms:
        lines.append("UNK " + " ".join(unk_syms))
    lines.append("ENDCASE")

    in_path = os.path.join(ROOT_DIR, "_WEBTMP.IN")
    out_path = os.path.join(ROOT_DIR, "_WEBTMP.OUT")
    flag = "-batchlog" if req.save_record else "-batch"

    with _DOSBOX_LOCK:
        with open(in_path, "w", encoding="ascii") as f:
            f.write("\n".join(lines) + "\n")
        if os.path.exists(out_path):
            os.remove(out_path)
        try:
            rc = _run_dosbox_command(f"MEDCHECK.EXE {flag} _WEBTMP.IN _WEBTMP.OUT")
            if rc != 0 or not os.path.exists(out_path):
                raise HTTPException(status_code=500, detail="Turbo Prolog evaluation failed")
            with open(out_path, "r", encoding="ascii", errors="replace") as f:
                report_text = f.read()
        finally:
            for p in [in_path, out_path]:
                if os.path.exists(p):
                    try:
                        os.remove(p)
                    except OSError:
                        pass

    parsed = _parse_batch_report(report_text)
    parsed["patient"] = {
        "name": safe_name,
        "age": req.age,
        "sex": req.sex,
        "pregnant": preg,
        "duration": req.duration,
        "onset": req.onset,
        "risks": risks,
    }
    return parsed


@app.get("/api/records")
def api_records():
    return {"records": _parse_medpat_dba()}


@app.delete("/api/records/{rec_id}")
def api_delete_record(rec_id: int):
    with _DOSBOX_LOCK:
        rc = _run_dosbox_command(f"MEDCHECK.EXE -delrec {rec_id}")
        if rc != 0:
            raise HTTPException(status_code=500, detail="Failed to delete record via MEDCHECK.EXE")
    return {"deleted": rec_id}


@app.get("/api/records/{rec_id}/report", response_class=PlainTextResponse)
def api_record_report(rec_id: int):
    records = _parse_medpat_dba()
    match = next((r for r in records if r["id"] == rec_id), None)
    if not match:
        raise HTTPException(status_code=404, detail="Record not found")
    lines = [
        "==========================================================================",
        "  MEDCHECK 2.0 ARCHIVED CONSULTATION REPORT",
        "==========================================================================",
        f"Record ID : #{match['id']}",
        f"Date/Time : {match['date']} {match['time']}",
        f"Patient   : {match['name']} | Age: {match['age']} | Sex: {match['sex']}",
        f"Duration  : {match['duration']}",
        f"Risk Hx   : {', '.join(match['risks']) or '(None)'}",
        f"Positives : {', '.join(match['positives']) or '(None)'}",
        f"Triage    : {match['triage']}",
        f"Primary   : {match['top_condition']} ({match['top_score']}%)",
        f"Key Alert : {match['alert_summary']}",
        "==========================================================================",
    ]
    return "\n".join(lines)


def _iter_file_range(path: str, start: int, length: int, chunk_size: int = 65536):
    """Yield exact byte slices from disk for HTTP 206 partial video streaming."""
    with open(path, "rb") as f:
        f.seek(start)
        remaining = length
        while remaining > 0:
            chunk = f.read(min(chunk_size, remaining))
            if not chunk:
                break
            remaining -= len(chunk)
            yield chunk


@app.get("/api/video/demo.mp4")
def api_video_demo(request: Request):
    """Stream the 30-second HD demo walkthrough with HTTP 206 byte-range support."""
    if not os.path.exists(DEMO_VIDEO_FILE):
        raise HTTPException(status_code=404, detail="Demo video demo_30s.mp4 not built yet")

    file_size = os.path.getsize(DEMO_VIDEO_FILE)
    range_header = request.headers.get("range")
    base_headers = {
        "Accept-Ranges": "bytes",
        "Cache-Control": "no-store",
    }

    if not range_header:
        headers = {**base_headers, "Content-Length": str(file_size)}
        return StreamingResponse(
            _iter_file_range(DEMO_VIDEO_FILE, 0, file_size),
            status_code=200,
            media_type="video/mp4",
            headers=headers,
        )

    m = re.match(r"bytes=(\d*)-(\d*)", range_header.strip())
    if not m:
        return Response(status_code=416, headers={"Content-Range": f"bytes */{file_size}"})

    start_s, end_s = m.group(1), m.group(2)
    if start_s == "" and end_s == "":
        return Response(status_code=416, headers={"Content-Range": f"bytes */{file_size}"})

    if start_s == "":
        suffix = int(end_s)
        start = max(0, file_size - suffix)
        end = file_size - 1
    else:
        start = int(start_s)
        end = int(end_s) if end_s else file_size - 1
        if end >= file_size:
            end = file_size - 1

    if start < 0 or start > end or start >= file_size:
        return Response(status_code=416, headers={"Content-Range": f"bytes */{file_size}"})

    length = end - start + 1
    headers = {
        **base_headers,
        "Content-Range": f"bytes {start}-{end}/{file_size}",
        "Content-Length": str(length),
    }
    return StreamingResponse(
        _iter_file_range(DEMO_VIDEO_FILE, start, length),
        status_code=206,
        media_type="video/mp4",
        headers=headers,
    )
