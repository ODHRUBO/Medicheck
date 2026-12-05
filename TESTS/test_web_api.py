r"""
End-to-end Web UI & FastAPI <-> Borland Turbo Prolog 2.0 verification.
Starts uvicorn locally, probes HTML/static routes, KB export, 10-15 question
interview flow, live MEDCHECK.EXE evaluation, MEDPAT.DBA persistence, and cleanup.
"""
import json
import os
import subprocess
import sys
import time
import urllib.request

TESTS_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(TESTS_DIR)
BASE_URL = "http://127.0.0.1:8011"


def http_req(path, method="GET", payload=None):
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(BASE_URL + path, data=data, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=25) as resp:
        raw = resp.read().decode("utf-8", errors="replace")
        ct = resp.headers.get("Content-Type", "")
        if "application/json" in ct:
            return resp.status, json.loads(raw)
        return resp.status, raw


def wait_for_server(proc):
    for _ in range(40):
        if proc.poll() is not None:
            out, err = proc.communicate(timeout=2)
            raise RuntimeError(f"uvicorn exited ({proc.returncode}): {err.decode('utf-8', 'replace')}")
        try:
            st, data = http_req("/api/health")
            if st == 200 and data.get("status") == "ok":
                return data
        except Exception:
            time.sleep(0.25)
    raise RuntimeError("uvicorn failed to start in time")


def main():
    proc = subprocess.Popen(
        [sys.executable, "-m", "uvicorn", "web_app:app", "--host", "127.0.0.1", "--port", "8011"],
        cwd=ROOT_DIR,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    created_id = None
    try:
        health = wait_for_server(proc)
        assert health["exe_ready"] is True
        assert health["symptom_count"] == 42
        assert health["disease_count"] == 32

        # 1. Static HTML/CSS/JS routes
        st, html = http_req("/")
        assert st == 200 and "MEDCHECK" in html
        st, css = http_req("/static/styles.css")
        assert st == 200 and "--teal" in css
        st, js = http_req("/static/app.js")
        assert st == 200 and "runTurboPrologEvaluation" in js

        # 2. KB endpoint
        st, kb = http_req("/api/kb")
        assert st == 200 and len(kb["diseases"]) == 32 and len(kb["symptoms"]) == 42

        # 3. Focused 10-15 question respiratory interview
        answers = {}
        asked = 0
        tags = []
        for idx in range(20):
            st, nxt = http_req("/api/interview/next", "POST", {
                "focuses": ["focus_resp"],
                "answers": answers,
                "asked_count": asked,
                "shown_alerts": [],
            })
            assert st == 200
            if nxt["done"]:
                break
            q = nxt["question"]
            tags.append(q["phase_tag"])
            answers[q["sym"]] = "yes" if q["sym"] in ("cough", "fever", "phlegm", "breath_short") else "no"
            asked += 1
        assert 10 <= asked <= 15, f"Expected 10-15 questions, got {asked}"
        assert any(t.startswith("CRITERIA:") for t in tags), f"Expected CRITERIA tag in {tags}"

        # 4. Evaluate via real MEDCHECK.EXE -batchlog in DOSBox
        st, eval_res = http_req("/api/evaluate", "POST", {
            "name": "Web Test ACS",
            "age": 58,
            "sex": "M",
            "pregnant": "N",
            "duration": "lt24h",
            "onset": "sudden",
            "risks": ["cardiac", "smoker", "hypertension"],
            "answers": {
                "chest_pain": "yes",
                "breath_short": "yes",
                "sweating": "yes",
                "nausea": "yes",
                "dizziness": "yes",
            },
            "save_record": True,
        })
        assert st == 200
        assert eval_res["triage"]["level"] == 1
        assert eval_res["differentials"][0]["code"] == "ACS"
        created_id = eval_res["record_id"]
        assert created_id is not None

        # 5. Registry + printable report + delete via MEDCHECK.EXE -delrec
        st, recs = http_req("/api/records")
        assert st == 200 and any(r["id"] == created_id for r in recs["records"])
        st, rpt = http_req(f"/api/records/{created_id}/report")
        assert st == 200 and "Web Test ACS" in rpt

        st, del_res = http_req(f"/api/records/{created_id}", method="DELETE")
        assert st == 200 and del_res["deleted"] == created_id
        created_id = None

        # 6. 12-Slide Presentation + Assets + HTTP 206 MP4 Range Streaming
        st, p_html = http_req("/presentation")
        assert st == 200 and p_html.count('<section class="slide') == 12, "Expected 12 slides in /presentation"
        st, p_css = http_req("/pres-static/styles.css")
        assert st == 200 and "--teal" in p_css
        st, p_js = http_req("/pres-static/app.js")
        assert st == 200 and "demo_30s.mp4" in p_js
        for img_name in [
            "slide_hero.jpg", "slide_problem.jpg", "slide_arch.png", "slide_kb.jpg",
            "slide_focus.png", "slide_scoring.png", "slide_triage.jpg",
            "dos_tui_main.png", "dos_tui_report.png",
            "web_intake.png", "web_wizard.png", "web_results.png", "slide_verify.png",
        ]:
            req_img = urllib.request.Request(BASE_URL + f"/pres-static/assets/{img_name}")
            with urllib.request.urlopen(req_img, timeout=10) as r_img:
                assert r_img.status == 200 and len(r_img.read()) > 1024

        # Verify MP4 byte-range 206 streaming at offset 0 and mid-stream seek offset
        req_r0 = urllib.request.Request(BASE_URL + "/api/video/demo.mp4", headers={"Range": "bytes=0-65535"})
        with urllib.request.urlopen(req_r0, timeout=15) as r0:
            body0 = r0.read()
            assert r0.status == 206, f"Expected 206, got {r0.status}"
            assert r0.headers.get("Accept-Ranges") == "bytes"
            cr0 = r0.headers.get("Content-Range", "")
            assert cr0.startswith("bytes 0-65535/"), f"Unexpected Content-Range: {cr0}"
            assert len(body0) == 65536
            assert b"ftyp" in body0[:64], "Missing MP4 ftyp header box"

        req_r1 = urllib.request.Request(BASE_URL + "/api/video/demo.mp4", headers={"Range": "bytes=262144-327679"})
        with urllib.request.urlopen(req_r1, timeout=15) as r1:
            body1 = r1.read()
            assert r1.status == 206
            assert r1.headers.get("Content-Range", "").startswith("bytes 262144-327679/")
            assert len(body1) == 65536

        print("Web UI + Presentation Streaming E2E verification PASSED:")
        print(f"  - Health: {health['disease_count']} diseases / {health['symptom_count']} symptoms")
        print(f"  - Respiratory interview asked {asked} questions (10-15 target), tags={tags[:6]}")
        print(f"  - Live Turbo Prolog evaluation: Level {eval_res['triage']['level']}, Top #1 {eval_res['differentials'][0]['name']} ({eval_res['differentials'][0]['score']}%)")
        print("  - MEDPAT.DBA save, report view, and -delrec cleanup verified.")
        print("  - 12-slide presentation + /api/video/demo.mp4 HTTP 206 Range streaming verified.")
    finally:
        if created_id is not None:
            try:
                http_req(f"/api/records/{created_id}", method="DELETE")
            except Exception:
                pass
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except Exception:
            proc.kill()


if __name__ == "__main__":
    main()
