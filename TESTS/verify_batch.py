r"""
Automated Clinical Regression Suite for MEDCHECK.EXE (Turbo Prolog 2.0)
Executes MEDCHECK.EXE -batch TESTS\CASES.IN TESTS\CASES.OUT inside DOSBox
and verifies clinical triage, top differentials, red flags, and safety alerts.
"""
import os
import re
import subprocess
import sys

TESTS_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(TESTS_DIR)
DOSBOX = r"C:\Program Files (x86)\DOSBox-0.74-3\DOSBox.exe"
CASES_IN = os.path.join(TESTS_DIR, "CASES.IN")
CASES_OUT = os.path.join(TESTS_DIR, "CASES.OUT")


def run_medcheck_batch():
    conf_path = os.path.join(TESTS_DIR, "_BATCH.CONF")
    conf = (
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
        "MEDCHECK.EXE -batch TESTS\\CASES.IN TESTS\\CASES.OUT\n"
        "exit\n"
    )
    with open(conf_path, "w", encoding="ascii") as f:
        f.write(conf)

    if os.path.exists(CASES_OUT):
        os.remove(CASES_OUT)

    try:
        proc = subprocess.run(
            [DOSBOX, "-noconsole", "-conf", conf_path],
            cwd=TESTS_DIR,
            timeout=25,
        )
    finally:
        for fn in ["_BATCH.CONF", "stdout.txt", "stderr.txt"]:
            p = os.path.join(TESTS_DIR, fn)
            if os.path.exists(p):
                os.remove(p)

    if proc.returncode != 0 or not os.path.exists(CASES_OUT):
        raise RuntimeError(f"DOSBox batch run failed (rc={proc.returncode})")

    with open(CASES_OUT, "r", encoding="ascii", errors="replace") as f:
        return f.read()


def parse_cases(text):
    blocks = text.split("==========================================================================\n  MEDCHECK CLINICAL TRIAGE & DIFFERENTIAL ASSESSMENT REPORT")
    cases = {}
    for blk in blocks[1:]:
        m = re.search(r"Case Ref\s*:\s*(\S+)", blk)
        if m:
            cases[m.group(1)] = blk
    return cases


def main():
    text = run_medcheck_batch()
    cases = parse_cases(text)

    expectations = [
        ("T01", "TRIAGE LEVEL 1", "1. Possible Heart Emergency (ACS) [ACS]", "CALL ER NOW", "CARDIAC/BP ALERT"),
        ("T02", "TRIAGE LEVEL 1", "1. Meningitis (Medical Emergency) [MEN]", "Possible meningitis", None),
        ("T03", "TRIAGE LEVEL 1", "1. Severe Dengue (Warning Signs) [DNGW]", "Severe dengue/bleeding", "NSAID WARNING"),
        ("T04", "TRIAGE LEVEL 2", "1. Pulmonary Tuberculosis (TB) [TB]", "Urgent TB sputum", None),
        ("T05", "TRIAGE LEVEL 2", "1. Malaria [MAL]", "Malaria test", None),
        ("T06", "TRIAGE LEVEL 3", "1. COVID-19 [COV]", None, None),
        ("T07", "TRIAGE LEVEL 2", "1. Pyelonephritis (Kidney Infection) [PYEL]", "Possible pyelonephritis", None),
        ("T08", "TRIAGE LEVEL 4", "1. Allergic Rhinitis [ARHN]", None, None),
        ("T09a", "TRIAGE LEVEL 1", "1. Urinary Tract Infection (UTI) [UTI]", "PREGNANCY EMERGENCY", "PREGNANCY ALERT"),
        ("T09b", "TRIAGE LEVEL 3", "1. Tonsillitis / Pharyngitis [TONS]", None, "PEDIATRIC ALERT"),
        ("T10", "TRIAGE LEVEL 3", "1. Influenza (Seasonal Flu) [FLU]", None, None),
        ("T11", "TRIAGE LEVEL 1", "1. Cholera / Severe Dehydration [CHOL]", "Severe dehydration risk", "GASTRIC SAFETY"),
        ("T12", "TRIAGE LEVEL 3", "1. Diabetes Mellitus Screening [DIAB]", None, None),
    ]

    failures = []
    for cid, triage, top1, flag, alert in expectations:
        if cid not in cases:
            failures.append(f"{cid}: missing from output")
            continue
        blk = cases[cid]
        for label, needle in [("triage", triage), ("top1", top1), ("flag", flag), ("alert", alert)]:
            if needle and needle not in blk:
                failures.append(f"{cid}: expected {label} '{needle}' not found")
        # Regression check on T10: Chickenpox & Tonsillitis must stay excluded
        if cid == "T10":
            for bad in ["Chickenpox", "Tonsillitis", "Typhoid"]:
                if bad in blk:
                    failures.append(f"T10: unexpected spurious differential '{bad}'")

    print(f"Verified {len(expectations)} clinical cases in MEDCHECK.EXE:")
    for cid, triage, top1, _, _ in expectations:
        status = "FAIL" if any(f.startswith(cid + ":") for f in failures) else "PASS"
        print(f"  [{status}] {cid:4s} -> {triage} | {top1}")

    if failures:
        print("\nFAILURES:")
        for f in failures:
            print(" -", f)
        sys.exit(1)
    print("\nALL 13 CLINICAL REGRESSION ASSERTIONS PASSED.")


if __name__ == "__main__":
    main()
