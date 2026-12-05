/*****************************************************************
  MEDKB.PRO - Clinical Knowledge Base (42 Symptoms, 32 Diseases)
  Includes: Weighted Symptom Profiles, Workups, Safety Alerts,
            KB Persistence (MEDKB.DBA), and Shared Utilities
  Compiler : Borland Turbo Prolog 2.0
*****************************************************************/

project "medcheck"
check_determ
code = 2500

include "meddoms.pro"

PREDICATES
  /* Module-local KB predicates */
  str_contains_ci(string, string)
  substr_at(string, string)
  kb_has_data
  kb_load_err(integer)
  kb_save_err(integer)
  seed_symptoms
  seed_diseases_a
  seed_diseases_b
  find_sym_in_ids(intlist, string, sym, string)

CLAUSES

/* -------------------- SHARED UTILITIES ------------------------- */

  sym_member(X, [X|_]) :- !.
  sym_member(X, [_|T]) :- sym_member(X, T).

  str_member(X, [X|_]) :- !.
  str_member(X, [_|T]) :- str_member(X, T).

  sw_has_sym(S, [req(S, _)|_]) :- !.
  sw_has_sym(S, [maj(S, _)|_]) :- !.
  sw_has_sym(S, [sup(S, _)|_]) :- !.
  sw_has_sym(S, [_|T]) :- sw_has_sym(S, T).

  join_str_list([], _, "") :- !.
  join_str_list([H], _, H) :- !.
  join_str_list([H|T], Sep, Out) :-
      join_str_list(T, Sep, Rest),
      concat(H, Sep, H1),
      concat(H1, Rest, Out).

  join_sym_list([], _, "") :- !.
  join_sym_list([H], _, S) :- !, format(S, "%", H).
  join_sym_list([H|T], Sep, Out) :-
      format(HS, "%", H),
      join_sym_list(T, Sep, Rest),
      concat(HS, Sep, H1),
      concat(H1, Rest, Out).

  upper_char(C, U) :-
      C >= 'a', C <= 'z', !,
      char_int(C, N), N1 = N - 32, char_int(U, N1).
  upper_char(C, C).

  pad2(N, S) :-
      N < 10, N >= 0, !,
      str_int(NS, N),
      concat("0", NS, S).
  pad2(N, S) :-
      str_int(S, N).

  today_str(S) :-
      date(Y, M, D),
      str_int(YS, Y),
      pad2(M, MS),
      pad2(D, DS),
      concat(YS, "-", T1),
      concat(T1, MS, T2),
      concat(T2, "-", T3),
      concat(T3, DS, S).

  now_str(S) :-
      time(H, M, _, _),
      pad2(H, HS),
      pad2(M, MS),
      format(S, "%:%", HS, MS).

  clamp_int(X, Lo, _, Lo) :- X < Lo, !.
  clamp_int(X, _, Hi, Hi) :- X > Hi, !.
  clamp_int(X, _, _, X).

  min_int(A, B, A) :- A <= B, !.
  min_int(_, B, B).

  max_int(A, B, A) :- A >= B, !.
  max_int(_, B, B).

  str_contains_ci(Hay, Needle) :-
      upper_lower(Hay, HLow),
      upper_lower(Needle, NLow),
      substr_at(HLow, NLow).

  substr_at(_, "") :- !.
  substr_at(Hay, Needle) :-
      concat(Needle, _, Hay), !.
  substr_at(Hay, Needle) :-
      frontchar(Hay, _, Rest),
      substr_at(Rest, Needle).

/* ------------------ KNOWLEDGE BASE LIFECYCLE ------------------- */

  init_kb :-
      existfile("MEDKB.DBA"),
      retractall(_, kb),
      trap(consult("MEDKB.DBA", kb), Err, kb_load_err(Err)),
      kb_has_data, !.
  init_kb :-
      seed_kb.

  kb_has_data :-
      kb_meta("2.0"),
      kb_disease(_, _, _, _, _, _, _, _, _),
      kb_symptom(_, _, _, _, _, _), !.

  kb_load_err(_) :-
      retractall(_, kb),
      fail.

  reset_kb :-
      seed_kb,
      save_kb.

  save_kb :-
      trap(save("MEDKB.DBA", kb), Err, kb_save_err(Err)).

  kb_save_err(_).

  kb_disease_count(N) :-
      findall(C, kb_disease(C, _, _, _, _, _, _, _, _), L),
      str_list_len(L, N).

  kb_symptom_count(N) :-
      findall(Id, kb_symptom(Id, _, _, _, _, _), L),
      int_list_len(L, N).

  all_disease_codes(Codes) :-
      findall(C, kb_disease(C, _, _, _, _, _, _, _, _), Codes).

  all_symptom_ids(Ids) :-
      findall(Id, kb_symptom(Id, _, _, _, _, _), Ids).

  get_symptom_by_id(Id, Sym, Sys, Prompt, Hint, Phase) :-
      kb_symptom(Id, Sym, Sys, Prompt, Hint, Phase), !.

  get_symptom_by_sym(Sym, Id, Sys, Prompt, Hint, Phase) :-
      kb_symptom(Id, Sym, Sys, Prompt, Hint, Phase), !.

  find_sym_by_name(SLow, Sym, Prompt) :-
      all_symptom_ids(Ids),
      find_sym_in_ids(Ids, SLow, Sym, Prompt).

  find_sym_in_ids([Id|_], SLow, Sym, Prompt) :-
      get_symptom_by_id(Id, Sym, _, Prompt, _, _),
      format(SN, "%", Sym),
      SN = SLow, !.
  find_sym_in_ids([_|T], SLow, Sym, Prompt) :-
      find_sym_in_ids(T, SLow, Sym, Prompt).

  get_disease(Code, Name, Cat, Acuity, MinPct, SwList, Workup, Advice, Contra) :-
      kb_disease(Code, Name, Cat, Acuity, MinPct, SwList, Workup, Advice, Contra), !.

  get_disease_name(Code, Name) :-
      kb_disease(Code, Name, _, _, _, _, _, _, _), !.
  get_disease_name(Code, Code).

/* -------------------- SEED KNOWLEDGE BASE ---------------------- */

  seed_kb :-
      retractall(_, kb),
      assertz(kb_meta("2.0")),
      seed_symptoms,
      seed_diseases_a,
      seed_diseases_b.

  /* Phase 1 = Core Screeners (23), Phase 2 = Conditional Follow-ups (19) */
  seed_symptoms :-
      assertz(kb_symptom( 1, fever,           general,
          "Do you have a fever (above 99.5 F / 37.5 C)?",
          "Distinguishes infectious/inflammatory illness from non-febrile conditions.", 1)),
      assertz(kb_symptom( 2, fatigue,         general,
          "Do you feel unusually tired, weak, or exhausted?",
          "General systemic marker seen across viral, endocrine, and chronic illnesses.", 1)),
      assertz(kb_symptom( 3, body_ache,       musculo,
          "Do you have generalized body or muscle aches?",
          "Strong marker for influenza, dengue, chikungunya, and viral syndromes.", 1)),
      assertz(kb_symptom( 4, joint_pain,      musculo,
          "Do you have noticeable joint pain or stiffness?",
          "Helps separate dengue and chikungunya from routine upper respiratory colds.", 1)),
      assertz(kb_symptom( 5, cough,           respiratory,
          "Do you have a new or persistent cough?",
          "Core respiratory screener; guides pneumonia, TB, bronchitis, and asthma checks.", 1)),
      assertz(kb_symptom( 6, sore_throat,     respiratory,
          "Do you have a sore throat or pain when swallowing?",
          "Differentiates tonsillitis, cold, influenza, and reflux irritation.", 1)),
      assertz(kb_symptom( 7, runny_nose,      respiratory,
          "Do you have a runny or blocked (congested) nose?",
          "Key feature for common cold, allergic rhinitis, sinusitis, and measles.", 1)),
      assertz(kb_symptom( 8, breath_short,    respiratory,
          "Do you have shortness of breath or trouble catching breath?",
          "CRITICAL triage symptom for cardiac, pneumonia, and severe asthma emergencies.", 1)),
      assertz(kb_symptom( 9, chest_pain,      cardiac,
          "Do you have chest pain, pressure, tightness, or heaviness?",
          "CRITICAL triage screener for acute coronary syndrome, pneumonia, and GERD.", 1)),
      assertz(kb_symptom(10, headache,        neuro_eye,
          "Do you have a headache?",
          "Screens for migraine, sinusitis, dengue, typhoid, and meningeal warning signs.", 1)),
      assertz(kb_symptom(11, dizziness,       neuro_eye,
          "Do you feel dizzy, lightheaded, or close to fainting?",
          "Indicates dehydration, arrhythmia, hypotension, or cardiac compromise.", 1)),
      assertz(kb_symptom(12, nausea,          gi,
          "Do you feel nauseous or sick to your stomach?",
          "Occurs in GI infections, hepatitis, migraine, and acute cardiac events.", 1)),
      assertz(kb_symptom(13, vomiting,        gi,
          "Have you been vomiting?",
          "Increases dehydration risk and signals severe dengue, food poisoning, or meningitis.", 1)),
      assertz(kb_symptom(14, diarrhea,        gi,
          "Do you have watery diarrhea or frequent loose stools?",
          "Key marker for gastroenteritis, food poisoning, cholera, and typhoid.", 1)),
      assertz(kb_symptom(15, abdominal_pain,  gi,
          "Do you have stomach or abdominal pain or cramps?",
          "Helps screen gastritis, typhoid, appendicitis/warning dengue, and UTI.", 1)),
      assertz(kb_symptom(16, appetite_loss,   gi,
          "Have you noticeably lost your appetite?",
          "Common in hepatitis A, typhoid fever, tuberculosis, and gastritis.", 1)),
      assertz(kb_symptom(17, rash,            skin,
          "Do you have a skin rash, red spots, or fluid blisters?",
          "Hallmark differentiator for measles, chickenpox, dengue, and chikungunya.", 1)),
      assertz(kb_symptom(18, red_eyes,        neuro_eye,
          "Are your eyes red, itchy, or unusually watery?",
          "Separates conjunctivitis, allergic rhinitis, and measles from common cold.", 1)),
      assertz(kb_symptom(19, urine_burning,   urinary,
          "Do you feel burning or pain while urinating?",
          "Primary hallmark of urinary tract infection and kidney infection.", 1)),
      assertz(kb_symptom(20, urine_frequent,  urinary,
          "Are you urinating unusually often (including at night)?",
          "Key indicator for UTI and elevated blood sugar / diabetes screening.", 1)),
      assertz(kb_symptom(21, thirst,          general,
          "Do you feel extreme thirst or persistent dry mouth?",
          "Signals acute fluid depletion (cholera/GE) or hyperglycemia (diabetes).", 1)),
      assertz(kb_symptom(22, jaundice,        gi,
          "Do your skin or the whites of your eyes look yellow?",
          "URGENT marker for hepatitis, biliary obstruction, or liver dysfunction.", 1)),
      assertz(kb_symptom(23, weight_loss,     general,
          "Have you lost noticeable weight without trying recently?",
          "Supports chronic screening for pulmonary tuberculosis and diabetes.", 1)),

      /* Phase 2: Adaptive Conditional Follow-Up Questions */
      assertz(kb_symptom(24, high_fever,      general,
          "Is your fever HIGH (above 102 F / 39 C)?",
          "High fever distinguishes flu, dengue, malaria, pneumonia, and meningitis.", 2)),
      assertz(kb_symptom(25, chills,          general,
          "Do you have strong chills, shivering, or rigors?",
          "Classic marker for malaria paroxysms, influenza, pneumonia, and pyelonephritis.", 2)),
      assertz(kb_symptom(26, night_sweats,    general,
          "Do you wake up with drenching night sweats?",
          "Important screening clue for tuberculosis and chronic systemic infection.", 2)),
      assertz(kb_symptom(27, phlegm,          respiratory,
          "Are you coughing up thick phlegm or colored mucus?",
          "Separates productive bronchitis/pneumonia/TB from dry viral cough.", 2)),
      assertz(kb_symptom(28, hemoptysis,      respiratory,
          "Have you coughed up blood or pink/rust-colored sputum?",
          "URGENT pulmonary red flag for tuberculosis, severe pneumonia, or embolism.", 2)),
      assertz(kb_symptom(29, sneezing,        respiratory,
          "Are you having frequent fits of sneezing?",
          "Strong differentiator for allergic rhinitis and early common cold.", 2)),
      assertz(kb_symptom(30, smell_loss,      respiratory,
          "Have you suddenly lost your sense of smell or taste?",
          "High-specificity indicator for COVID-19 and acute rhinosinusitis.", 2)),
      assertz(kb_symptom(31, wheezing,        respiratory,
          "Do you hear a whistling or wheezing sound when breathing?",
          "Hallmark airway-narrowing sign for asthma exacerbation and bronchitis.", 2)),
      assertz(kb_symptom(32, palpitations,    cardiac,
          "Do you feel a racing, pounding, or irregular heartbeat?",
          "Screens for cardiac arrhythmia, anemia, dehydration, or panic/thyroid issues.", 2)),
      assertz(kb_symptom(33, sweating,        cardiac,
          "Are you having sudden cold sweats or clammy skin?",
          "CRITICAL cardiac ischemia / shock warning when paired with chest pain.", 2)),
      assertz(kb_symptom(34, heartburn,       gi,
          "Do you feel burning upper chest/stomach pain after meals or lying down?",
          "Helps distinguish GERD and gastritis from cardiac chest pain.", 2)),
      assertz(kb_symptom(35, dark_urine,      gi,
          "Is your urine dark brown or tea-colored?",
          "Supports acute hepatitis / bilirubinuria or severe dehydration.", 2)),
      assertz(kb_symptom(36, severe_headache, neuro_eye,
          "Is the headache sudden, throbbing, or unusually severe?",
          "Screens for migraine and raises red-flag suspicion for meningitis.", 2)),
      assertz(kb_symptom(37, stiff_neck,      neuro_eye,
          "Is your neck stiff or painful when trying to touch chin to chest?",
          "EMERGENCY red-flag sign for meningitis when accompanied by fever.", 2)),
      assertz(kb_symptom(38, confusion,       neuro_eye,
          "Is there confusion, unusual drowsiness, or trouble staying alert?",
          "IMMEDIATE EMERGENCY sign of sepsis, CNS infection, or hypoxia.", 2)),
      assertz(kb_symptom(39, eye_pain,        neuro_eye,
          "Do you have pain behind the eyes or bright light sensitivity?",
          "Key clue for dengue (retro-orbital pain), migraine, meningitis, and sinusitis.", 2)),
      assertz(kb_symptom(40, bleeding,        skin,
          "Any unusual bleeding (gums, nosebleed, dark stool, tiny red skin dots)?",
          "EMERGENCY warning sign in dengue fever or severe liver dysfunction.", 2)),
      assertz(kb_symptom(41, flank_pain,      urinary,
          "Do you have pain in your lower back or side (just below the ribs)?",
          "Key differentiator separating kidney infection (pyelonephritis) from simple UTI.", 2)),
      assertz(kb_symptom(42, ear_pain,        respiratory,
          "Do you have ear pain, fullness, or fluid discharge from an ear?",
          "Identifies acute otitis media or referred pain from tonsillitis.", 2)).

  seed_diseases_a :-
      assertz(kb_disease("ACS", "Possible Heart Emergency (ACS)", "cardiac", "emergency", 30,
          [req(chest_pain,5), maj(breath_short,4), maj(sweating,4), maj(dizziness,3), maj(nausea,3),
           sup(palpitations,2), sup(vomiting,2), sup(fatigue,1)],
          "Call emergency services NOW. Needs immediate 12-lead ECG and serum Troponin.",
          "Stop exertion, sit upright/rest, call ER immediately. Do not drive yourself.",
          "Do not ignore chest pressure as simple indigestion when sweating or dyspnea exists.")),

      assertz(kb_disease("MEN", "Meningitis (Medical Emergency)", "neuro", "emergency", 30,
          [req(stiff_neck,5), req(high_fever,4), maj(severe_headache,4), maj(confusion,4),
           maj(eye_pain,3), maj(vomiting,3), sup(headache,2), sup(rash,2), sup(fever,1)],
          "EMERGENCY hospital evaluation: urgent blood cultures, CT/lumbar puncture.",
          "Go to emergency hospital immediately. Rapid IV antibiotics save lives.",
          "Do not delay hospital care for outpatient painkillers.")),

      assertz(kb_disease("DNGW", "Severe Dengue (Warning Signs)", "infectious", "emergency", 35,
          [req(high_fever,4), maj(bleeding,5), maj(abdominal_pain,3), maj(vomiting,3),
           maj(eye_pain,4), maj(rash,3), sup(dizziness,3), sup(joint_pain,2), sup(fever,1)],
          "Immediate CBC (platelets & hematocrit), NS1/IgM, liver panel, BP monitoring.",
          "Go to hospital immediately for IV fluid monitoring and platelet tracking.",
          "AVOID aspirin, ibuprofen, diclofenac, and all NSAIDs (severe bleeding risk).")),

      assertz(kb_disease("CHOL", "Cholera / Severe Dehydration", "gi", "emergency", 35,
          [req(diarrhea,5), req(thirst,4), maj(vomiting,4), maj(dizziness,3),
           maj(abdominal_pain,3), sup(fatigue,2), sup(body_ache,1)],
          "Immediate hydration status exam, electrolytes, renal function, stool culture.",
          "Begin Oral Rehydration Solution (ORS) sips at once and go to hospital.",
          "Do not rely on anti-diarrheal pills alone when severe thirst/dizziness occur.")),

      assertz(kb_disease("ARR", "Cardiac Rhythm / Hypertensive Alert", "cardiac", "urgent", 35,
          [req(palpitations,5), req(dizziness,4), maj(chest_pain,3), maj(breath_short,3),
           maj(severe_headache,3), sup(sweating,2), sup(fatigue,2)],
          "Urgent Blood Pressure check, 12-lead ECG, electrolytes, thyroid panel.",
          "Rest seated, check blood pressure/pulse, and get same-day urgent medical care.",
          "Avoid caffeine, energy drinks, and decongestants (pseudoephedrine).")),

      assertz(kb_disease("PNEU", "Pneumonia", "respiratory", "urgent", 32,
          [req(cough,4), maj(high_fever,4), maj(phlegm,4), maj(breath_short,4),
           maj(chest_pain,3), maj(chills,3), maj(hemoptysis,3), sup(fever,2), sup(fatigue,2)],
          "Urgent doctor visit: Chest X-ray, pulse oximetry (SpO2), CBC, sputum check.",
          "Seek care within 24 hours; rest, stay hydrated, monitor breathing rate.",
          "Do not suppress productive cough heavily without physician review.")),

      assertz(kb_disease("TB", "Pulmonary Tuberculosis (TB)", "respiratory", "urgent", 30,
          [req(cough,4), maj(hemoptysis,5), maj(weight_loss,4), maj(night_sweats,4),
           maj(phlegm,3), maj(fever,3), sup(appetite_loss,2), sup(fatigue,2), sup(chest_pain,2)],
          "Sputum AFB smear / GeneXpert MTB-RIF test and Chest X-ray.",
          "Cough >= 2 weeks needs TB testing; wear mask and follow full DOTS regimen.",
          "Never take partial short-course antibiotics; incomplete therapy causes resistance.")),

      assertz(kb_disease("ASTH", "Asthma Exacerbation", "respiratory", "urgent", 35,
          [req(wheezing,5), req(breath_short,4), maj(cough,3), maj(chest_pain,3),
           sup(fatigue,1), sup(palpitations,1)],
          "Peak expiratory flow (PEF), pulse oximetry, clinical lung exam.",
          "Use prescribed rescue bronchodilator inhaler, sit upright, avoid smoke/dust.",
          "Avoid non-selective beta-blockers and aspirin if aspirin-sensitive asthma.")),

      assertz(kb_disease("PYEL", "Pyelonephritis (Kidney Infection)", "urology", "urgent", 35,
          [req(flank_pain,5), req(fever,3), maj(high_fever,4), maj(urine_burning,4),
           maj(chills,3), maj(nausea,3), maj(vomiting,3), sup(urine_frequent,2), sup(abdominal_pain,2)],
          "Urgent urinalysis, urine culture, CBC, and renal ultrasound if severe.",
          "See a doctor within 24 hours for targeted antibiotic therapy and fluids.",
          "Avoid NSAIDs (ibuprofen) when dehydrated or kidney involvement is suspected.")),

      assertz(kb_disease("HEPA", "Hepatitis A (Acute Viral Hepatitis)", "gi", "urgent", 35,
          [req(jaundice,5), maj(dark_urine,4), maj(appetite_loss,3), maj(nausea,3),
           maj(abdominal_pain,3), sup(fever,2), sup(vomiting,2), sup(fatigue,2)],
          "Liver function tests (ALT, AST, Bilirubin), HAV IgM serology.",
          "See a doctor promptly; rest, drink safe boiled water, eat light low-fat meals.",
          "Strictly AVOID alcohol and high-dose acetaminophen/herbal liver toxins.")),

      assertz(kb_disease("DENG", "Dengue Fever (Classic)", "infectious", "urgent", 32,
          [req(high_fever,4), maj(eye_pain,4), maj(joint_pain,4), maj(rash,4),
           maj(body_ache,3), maj(headache,3), sup(nausea,2), sup(vomiting,2), sup(fever,1)],
          "Dengue NS1 antigen (days 1-5) or IgM, plus daily CBC platelet check.",
          "Hydrate aggressively with ORS/fluids and monitor for abdominal pain or bleeding.",
          "DO NOT take aspirin, ibuprofen, or NSAIDs; use paracetamol only as advised.")),

      assertz(kb_disease("MAL", "Malaria", "infectious", "urgent", 32,
          [req(chills,5), req(high_fever,4), maj(sweating,4), maj(headache,3),
           maj(body_ache,3), maj(nausea,3), sup(vomiting,2), sup(fatigue,2), sup(fever,1)],
          "Urgent peripheral blood smear (thick/thin film) and Malaria RDT.",
          "Get tested immediately; requires weight-based prescription anti-malarials.",
          "Do not self-medicate incomplete anti-malarial doses.")),

      assertz(kb_disease("TYPH", "Typhoid Fever", "infectious", "urgent", 32,
          [req(fever,4), maj(abdominal_pain,4), maj(headache,3), maj(appetite_loss,3),
           maj(high_fever,3), maj(diarrhea,3), sup(fatigue,2), sup(rash,2), sup(chills,1)],
          "Blood culture (week 1), Typhidot/Widal review, CBC.",
          "Consult a physician for culture-guided antibiotics and safe hydration.",
          "Avoid unprescribed leftover antibiotics which mask blood cultures.")),

      assertz(kb_disease("COV", "COVID-19", "respiratory", "clinic", 30,
          [maj(smell_loss,5), maj(fever,3), maj(cough,3), maj(fatigue,3),
           maj(body_ache,3), maj(sore_throat,3), maj(breath_short,3),
           sup(headache,2), sup(runny_nose,2), sup(diarrhea,1), sup(appetite_loss,1)],
          "Rapid Antigen or RT-PCR swab; check oxygen saturation (SpO2) regularly.",
          "Isolate, rest, hydrate, and seek urgent care if SpO2 drops or breathing worsens.",
          "Avoid unverified steroids in mild early illness unless doctor prescribes.")),

      assertz(kb_disease("MEAS", "Measles", "infectious", "urgent", 35,
          [req(high_fever,4), req(rash,5), maj(red_eyes,4), maj(cough,3),
           maj(runny_nose,3), sup(sore_throat,2), sup(eye_pain,2), sup(fever,1)],
          "Clinical exam, measles IgM serology, and secondary pneumonia check.",
          "Isolate strictly from infants/pregnant contacts; consult doctor (vitamin A).",
          "Avoid aspirin in children/teens due to Reye syndrome risk.")),

      assertz(kb_disease("CHIK", "Chikungunya", "infectious", "clinic", 32,
          [req(joint_pain,5), req(high_fever,4), maj(rash,3), maj(body_ache,3),
           maj(headache,3), sup(fever,1), sup(fatigue,2), sup(nausea,1)],
          "Chikungunya IgM/PCR plus dengue exclusion test (NS1/platelets).",
          "Rest, maintain fluids, and consult doctor for safe joint pain relief.",
          "Avoid NSAIDs until dengue fever is definitively ruled out.")).

  seed_diseases_b :-
      assertz(kb_disease("FLU", "Influenza (Seasonal Flu)", "respiratory", "clinic", 32,
          [req(high_fever,4), req(body_ache,4), maj(chills,3), maj(headache,3),
           maj(fatigue,3), maj(cough,3), sup(sore_throat,2), sup(fever,2), sup(appetite_loss,2)],
          "Clinical flu assessment; rapid influenza test if high-risk.",
          "Rest, fluids, paracetamol; antivirals work best within 48h for high-risk groups.",
          "Avoid aspirin in children/adolescents with viral fever.")),

      assertz(kb_disease("COLD", "Common Cold (Viral URI)", "respiratory", "selfcare", 30,
          [req(runny_nose,4), req(sneezing,4), maj(sore_throat,3), maj(cough,3),
           sup(headache,2), sup(fatigue,1), sup(fever,1)],
          "No routine lab tests needed; self-limiting viral upper respiratory illness.",
          "Rest, warm fluids, saline nasal rinse, honey/lozenges; clears in 7-10 days.",
          "Antibiotics do NOT cure viral colds; caution with decongestants in hypertension.")),

      assertz(kb_disease("BRON", "Acute Bronchitis", "respiratory", "clinic", 32,
          [req(cough,5), req(phlegm,4), maj(wheezing,3), maj(fatigue,2),
           maj(chest_pain,2), sup(sore_throat,2), sup(fever,2), sup(runny_nose,1)],
          "Lung auscultation; Chest X-ray only if high fever or hypoxia suspected.",
          "Warm fluids, steam, avoid smoke; see doctor if cough persists over 3 weeks.",
          "Most acute bronchitis is viral; avoid unnecessary antibiotics.")),

      assertz(kb_disease("SINU", "Acute Sinusitis", "respiratory", "clinic", 32,
          [req(runny_nose,4), req(headache,4), maj(eye_pain,3), maj(smell_loss,3),
           maj(fever,2), sup(cough,2), sup(fatigue,2), sup(sore_throat,1)],
          "Clinical sinus exam; reserve imaging if severe or recurrent.",
          "Saline irrigation, steam, hydration; see doctor if fever/pain worsens > 10d.",
          "Limit topical decongestant nasal sprays to <= 3 days to avoid rebound congestion.")),

      assertz(kb_disease("OTIT", "Otitis Media (Ear Infection)", "respiratory", "clinic", 35,
          [req(ear_pain,5), maj(fever,3), maj(sore_throat,3), maj(runny_nose,3),
           sup(headache,2), sup(appetite_loss,1), sup(fatigue,1)],
          "Otoscopic eardrum inspection by clinician.",
          "See clinic for ear exam and pain relief; antibiotics if bacterial or severe.",
          "Do not insert cotton swabs or unprescribed drops if eardrum may be perforated.")),

      assertz(kb_disease("TONS", "Tonsillitis / Pharyngitis", "respiratory", "clinic", 32,
          [req(sore_throat,5), maj(fever,3), maj(high_fever,3), maj(appetite_loss,3),
           sup(headache,2), sup(fatigue,2), sup(body_ache,2), sup(ear_pain,2)],
          "Throat exam and rapid strep test / throat swab if exudates or high fever.",
          "Warm salt-water gargle, soft hydration, see doctor to confirm bacterial vs viral.",
          "Complete full antibiotic course if strep positive; avoid aspirin in youths.")),

      assertz(kb_disease("ARHN", "Allergic Rhinitis", "allergic", "selfcare", 32,
          [req(sneezing,5), req(runny_nose,4), req(red_eyes,4), maj(headache,2),
           sup(cough,1), sup(fatigue,1)],
          "Clinical allergy history; allergen avoidance trial.",
          "Reduce dust/pollen exposure, saline spray; ask clinician about antihistamines.",
          "Avoid sedating antihistamines before driving or operating machinery.")),

      assertz(kb_disease("CHKP", "Chickenpox (Varicella)", "dermatologic", "clinic", 32,
          [req(rash,5), maj(fever,3), maj(appetite_loss,3), maj(body_ache,2),
           sup(headache,2), sup(fatigue,2)],
          "Clinical blister/vesicle assessment.",
          "Isolate until all blisters crust over; trim nails, soothing calamine lotion.",
          "NEVER give aspirin in chickenpox (Reye syndrome risk); keep away from newborns.")),

      assertz(kb_disease("FOOD", "Food Poisoning", "gi", "clinic", 32,
          [req(nausea,4), req(vomiting,4), req(diarrhea,4), maj(abdominal_pain,4),
           sup(fever,2), sup(appetite_loss,2), sup(fatigue,1)],
          "Clinical hydration review; stool test only if bloody or > 48 hours.",
          "Small frequent ORS sips, bland diet (banana/rice); see doctor if blood/fever > 2d.",
          "Avoid loperamide if high fever or bloody stools are present.")),

      assertz(kb_disease("GAST", "Viral Gastroenteritis", "gi", "clinic", 32,
          [req(diarrhea,4), req(abdominal_pain,4), maj(nausea,3), maj(vomiting,3),
           maj(fever,3), sup(thirst,2), sup(body_ache,2), sup(appetite_loss,2), sup(fatigue,1)],
          "Hydration check; stool electrolytes/microscopy if persistent.",
          "ORS hydration, rest, zinc/probiotics as advised; watch urine output closely.",
          "Avoid dairy, caffeine, and sugary sodas during acute diarrhea.")),

      assertz(kb_disease("GSTR", "Gastritis / Peptic Acid", "gi", "clinic", 32,
          [req(abdominal_pain,5), req(heartburn,4), maj(nausea,3), maj(appetite_loss,3),
           sup(vomiting,2), sup(fatigue,1)],
          "Clinical GI exam; H. pylori test or endoscopy if persistent > 2 weeks.",
          "Small bland meals, avoid spicy/acidic foods and late-night eating; see doctor.",
          "STOP NSAID painkillers (ibuprofen/naproxen/aspirin) which worsen stomach lining.")),

      assertz(kb_disease("GERD", "GERD / Acid Reflux", "gi", "selfcare", 35,
          [req(heartburn,5), maj(chest_pain,3), maj(nausea,2), maj(sore_throat,2),
           sup(cough,2), sup(abdominal_pain,2)],
          "Clinical symptom review; rule out cardiac chest pain first if risk factors exist.",
          "Elevate head of bed, avoid lying down for 3 hours post-meal, avoid caffeine/spice.",
          "Never assume new chest pain is reflux if accompanied by sweating or dyspnea.")),

      assertz(kb_disease("UTI", "Urinary Tract Infection (UTI)", "urology", "clinic", 32,
          [req(urine_burning,5), req(urine_frequent,4), maj(abdominal_pain,3),
           maj(dark_urine,2), sup(fever,2), sup(nausea,1), sup(fatigue,1)],
          "Urinalysis (dipstick/microscopy) and urine culture before antibiotics.",
          "Drink plenty of water and visit clinic for targeted antibiotic prescription.",
          "Urgent review needed if pregnant, male, or if fever/flank pain develops.")),

      assertz(kb_disease("DIAB", "Diabetes Mellitus Screening", "endocrine", "clinic", 35,
          [req(thirst,5), req(urine_frequent,5), req(weight_loss,4),
           maj(fatigue,3), sup(dizziness,2), sup(headache,1)],
          "Fasting Blood Glucose, HbA1c, and urinalysis for glucose/ketones.",
          "Book prompt blood sugar testing; seek ER immediately if vomiting/confusion occurs.",
          "Do not start rapid fasting or unprescribed glucose pills before testing.")),

      assertz(kb_disease("MIGR", "Migraine", "neuro", "clinic", 32,
          [req(severe_headache,5), req(headache,3), maj(eye_pain,4), maj(nausea,3),
           sup(vomiting,2), sup(dizziness,2), sup(fatigue,2)],
          "Neurological exam to confirm benign migraine and exclude secondary headache.",
          "Rest in a dark quiet room, hydrate; consult doctor for preventive/acute options.",
          "Sudden thunderclap headache or fever+stiff neck is NOT migraine; seek ER.")),

      assertz(kb_disease("CONJ", "Conjunctivitis (Pink Eye)", "neuro_eye", "selfcare", 35,
          [req(red_eyes,5), maj(eye_pain,3), maj(runny_nose,2), sup(headache,1)],
          "External eye exam; rule out corneal ulcer if severe pain or blurred vision.",
          "Do not rub eyes, wash hands often, avoid sharing towels, discard old eye makeup.",
          "NEVER use steroid eye drops without an ophthalmologist exam.")).

  str_list_len([], 0).
  str_list_len([_|T], N) :- str_list_len(T, N1), N = N1 + 1.

  int_list_len([], 0).
  int_list_len([_|T], N) :- int_list_len(T, N1), N = N1 + 1.
