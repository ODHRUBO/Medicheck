/*****************************************************************
  MEDENG.PRO - Clinical Inference, Adaptive Interview & Triage Engine
  Features:
    - Phase 1 Core Screening + Phase 2 Conditional Follow-ups
    - Early Emergency Red-Flag Interrupt
    - Dynamic '?' WHY Explanation Facility
    - Weighted Hallmark/Major/Supporting Scoring + Clinical Gates
    - Age, Sex, Pregnancy, Duration, Onset & Risk-Factor Modifiers
    - 4-Level Acuity Triage + 8 Patient Safety / Drug Alerts
  Compiler : Borland Turbo Prolog 2.0
*****************************************************************/

project "medcheck"
check_determ
code = 2500

include "meddoms.pro"

PREDICATES
  /* Module-local inference helpers */
  apply_auto_skip(sym, ans_state)
  has_sym(sym)
  no_sym(sym)
  unk_sym(sym)
  is_answered(sym)
  has_risk(sym)
  has_any_risk(symlist)
  has_any_sym(symlist)
  count_yes(symlist, integer)
  age_ge(integer)
  age_le(integer)
  age_lt(integer)
  is_pregnant
  has_duration(symbol)
  has_onset(symbol)

  find_best_criteria(strlist, integer, string, sym, integer, string, sym)
  eval_disease_criteria(string, integer, sym)
  criteria_hits(swlist, integer, integer)
  has_denied_req(swlist)
  pick_unasked_req_maj(swlist, sym)
  pick_unasked_req(swlist, sym)
  pick_unasked_maj(swlist, sym)
  pick_focus_question(sym, string)
  get_focus_list(symlist)
  find_focus_in_list(symlist, sym)
  focus_sym_list(sym, symlist)
  pick_first_askable(symlist, sym)
  sym_is_askable(sym)
  sym_parent_ok(sym)
  has_specific_focus
  criteria_ready(integer)
  should_continue_focus(integer)
  has_any_active_disease
  safety_floor_list(symlist)
  collect_diseases_for_sym(strlist, sym, strlist)
  why_red_flag_hint(sym, string)

  score_all_diseases(strlist, ranklist)
  score_one_disease(string, integer, string)
  note_ruled_out(string)
  calc_sw(swlist, integer, integer, integer, integer, integer, strlist, strlist)
  calc_req_neg_pen(swlist, integer)
  calc_modifier(string, integer, string)
  nondeterm mod_note(string, integer, string, string)
  sum_ints(intlist, integer)
  disease_gate(string)
  conf_band(integer, integer, integer, string)
  sort_ranks(ranklist, ranklist)
  insert_rank(rank_item, ranklist, ranklist)
  acuity_to_num(string, integer)
  num_to_acuity(integer, string, string)

  evaluate_red_flags
  rf_cardiac_sym
  rf_cardiac_risk
  rf_meningitis
  rf_neuro
  rf_dehydration
  rf_bleeding
  rf_respiratory
  rf_pregnancy
  rf_jaundice
  rf_high_fever_sys
  rf_pyelo
  rf_tb
  rf_breath_short
  rf_vulnerable_fever
  add_flag(integer, string)
  evaluate_overall_triage(ranklist)
  min_flag_level(intlist, integer, integer)
  top_cand_acuity_num(ranklist, integer)
  evaluate_safety_alerts(ranklist)
  sa_dengue(ranklist)
  sa_gastric(ranklist)
  sa_pregnancy
  sa_pediatric
  sa_cardiac_bp
  sa_asthma
  sa_diabetes
  sa_liver(ranklist)
  add_alert(string)
  has_code_in_top(string, ranklist, integer)

  nondeterm cand_rank_entry(rank_item)

CLAUSES

/* -------------------- CASE STATE MANAGEMENT -------------------- */

  clear_case :-
      retractall(_, patcase),
      retractall(_, work).

  set_patient(Name, Age, Sex, Preg, Dur, Onset) :-
      retractall(pat_info(_, _, _, _, _, _), patcase),
      assertz(pat_info(Name, Age, Sex, Preg, Dur, Onset)).

  add_risk(R) :-
      pat_risk(R), !.
  add_risk(R) :-
      assertz(pat_risk(R)).

  add_focus(F) :-
      pat_focus(F), !.
  add_focus(F) :-
      assertz(pat_focus(F)).

  record_answer(Sym, State) :-
      retractall(ans(Sym, _), patcase),
      retractall(auto_skipped(Sym), patcase),
      assertz(ans(Sym, State)),
      apply_auto_skip(Sym, State).

  apply_auto_skip(fever, no) :- !,
      retractall(ans(high_fever, _), patcase),
      assertz(ans(high_fever, no)),
      assertz(auto_skipped(high_fever)).
  apply_auto_skip(fever, yes) :-
      auto_skipped(high_fever), !,
      retractall(ans(high_fever, _), patcase),
      retractall(auto_skipped(high_fever), patcase).
  apply_auto_skip(cough, no) :- !,
      retractall(ans(phlegm, _), patcase),
      retractall(ans(hemoptysis, _), patcase),
      assertz(ans(phlegm, no)),
      assertz(ans(hemoptysis, no)),
      assertz(auto_skipped(phlegm)),
      assertz(auto_skipped(hemoptysis)).
  apply_auto_skip(cough, yes) :-
      auto_skipped(phlegm), !,
      retractall(ans(phlegm, _), patcase),
      retractall(ans(hemoptysis, _), patcase),
      retractall(auto_skipped(phlegm), patcase),
      retractall(auto_skipped(hemoptysis), patcase).
  apply_auto_skip(headache, no) :- !,
      retractall(ans(severe_headache, _), patcase),
      assertz(ans(severe_headache, no)),
      assertz(auto_skipped(severe_headache)).
  apply_auto_skip(headache, yes) :-
      auto_skipped(severe_headache), !,
      retractall(ans(severe_headache, _), patcase),
      retractall(auto_skipped(severe_headache), patcase).
  apply_auto_skip(_, _).

  /* Clinical implication: high_fever => fever unless fever explicitly denied */
  has_sym(fever) :-
      ans(fever, yes), !.
  has_sym(fever) :-
      ans(high_fever, yes),
      not(ans(fever, no)), !.
  has_sym(headache) :-
      ans(headache, yes), !.
  has_sym(headache) :-
      ans(severe_headache, yes),
      not(ans(headache, no)), !.
  has_sym(S) :-
      ans(S, yes), !.

  no_sym(S) :-
      ans(S, no), !.

  unk_sym(S) :-
      ans(S, unk), !.

  is_answered(S) :-
      ans(S, _), !.

  has_risk(R) :-
      pat_risk(R), !.

  has_any_risk([R|_]) :-
      has_risk(R), !.
  has_any_risk([_|T]) :-
      has_any_risk(T).

  has_any_sym([S|_]) :-
      has_sym(S), !.
  has_any_sym([_|T]) :-
      has_any_sym(T).

  count_yes([], 0) :- !.
  count_yes([S|T], N) :-
      has_sym(S), !,
      count_yes(T, N1),
      N = N1 + 1.
  count_yes([_|T], N) :-
      count_yes(T, N).

  age_ge(Min) :-
      pat_info(_, Age, _, _, _, _), !,
      Age >= Min.

  age_le(Max) :-
      pat_info(_, Age, _, _, _, _), !,
      Age <= Max.

  age_lt(Lim) :-
      pat_info(_, Age, _, _, _, _), !,
      Age < Lim.

  is_pregnant :-
      pat_info(_, _, 'F', 'Y', _, _), !.
  is_pregnant :-
      pat_risk(pregnant), !.

  has_duration(Dur) :-
      pat_info(_, _, _, _, Dur, _), !.

  has_onset(Onset) :-
      pat_info(_, _, _, _, _, Onset), !.

/* ------------ ADAPTIVE 10-15 DISEASE-DRIVEN QUESTIONING -------- */

  next_question(Asked, Id, Sym, Prompt, Hint, Tag) :-
      Asked < 15,
      criteria_ready(Asked),
      all_disease_codes(Codes),
      find_best_criteria(Codes, 0, "", none, BestSc, BestCode, Sym),
      BestSc > 0,
      not(Sym = none), !,
      get_symptom_by_sym(Sym, Id, _, Prompt, Hint, _),
      get_disease_name(BestCode, DName),
      format(Tag, "CRITERIA: %", DName).
  next_question(Asked, Id, Sym, Prompt, Hint, "FOCUSED SCREENER") :-
      Asked < 15,
      should_continue_focus(Asked),
      pick_focus_question(Sym, _), !,
      get_symptom_by_sym(Sym, Id, _, Prompt, Hint, _).
  next_question(Asked, Id, Sym, Prompt, Hint, "GENERAL CHECK") :-
      Asked < 10,
      safety_floor_list(Floor),
      pick_first_askable(Floor, Sym), !,
      get_symptom_by_sym(Sym, Id, _, Prompt, Hint, _).

  should_continue_focus(Asked) :-
      Asked < 12, !.
  should_continue_focus(_) :-
      not(has_any_active_disease).

  has_any_active_disease :-
      all_disease_codes(Codes),
      find_best_criteria(Codes, 0, "", none, BestSc, _, _),
      BestSc >= 4, !.

  has_specific_focus :-
      pat_focus(F),
      not(F = focus_general), !.

  criteria_ready(Asked) :-
      has_specific_focus,
      Asked >= 3, !.
  criteria_ready(Asked) :-
      Asked >= 7, !.
  criteria_ready(_) :-
      has_any_sym([chest_pain, urine_burning, jaundice, rash, stiff_neck]).

  find_best_criteria([], BestSc, BestCd, BestSym, BestSc, BestCd, BestSym) :- !.
  find_best_criteria([Code|T], CurSc, _, _, BestSc, BestCd, BestSym) :-
      eval_disease_criteria(Code, Sc, CandSym),
      Sc > CurSc, !,
      find_best_criteria(T, Sc, Code, CandSym, BestSc, BestCd, BestSym).
  find_best_criteria([_|T], CurSc, CurCd, CurSym, BestSc, BestCd, BestSym) :-
      find_best_criteria(T, CurSc, CurCd, CurSym, BestSc, BestCd, BestSym).

  eval_disease_criteria(Code, Sc, Sym) :-
      get_disease(Code, _, _, _, _, SwList, _, _, _),
      not(has_denied_req(SwList)),
      criteria_hits(SwList, Sc, MajorHit),
      MajorHit = 1,
      pick_unasked_req_maj(SwList, Sym), !.

  has_denied_req([req(S, _)|_]) :-
      no_sym(S), !.
  has_denied_req([_|T]) :-
      has_denied_req(T).

  criteria_hits([], 0, 0) :- !.
  criteria_hits([req(S, W)|T], Sc, 1) :-
      has_sym(S), !,
      criteria_hits(T, Sc1, _),
      Sc = Sc1 + W.
  criteria_hits([maj(S, W)|T], Sc, 1) :-
      has_sym(S), !,
      criteria_hits(T, Sc1, _),
      Sc = Sc1 + W.
  criteria_hits([sup(S, W)|T], Sc, MH) :-
      has_sym(S), !,
      criteria_hits(T, Sc1, MH),
      Sc = Sc1 + W.
  criteria_hits([_|T], Sc, MH) :-
      criteria_hits(T, Sc, MH).

  pick_unasked_req_maj(SwList, Sym) :-
      pick_unasked_req(SwList, Sym), !.
  pick_unasked_req_maj(SwList, Sym) :-
      pick_unasked_maj(SwList, Sym).

  pick_unasked_req([req(S, _)|_], S) :-
      sym_is_askable(S), !.
  pick_unasked_req([_|T], S) :-
      pick_unasked_req(T, S).

  pick_unasked_maj([maj(S, _)|_], S) :-
      sym_is_askable(S), !.
  pick_unasked_maj([_|T], S) :-
      pick_unasked_maj(T, S).

  pick_focus_question(Sym, "FOCUSED SCREENER") :-
      get_focus_list(FList),
      find_focus_in_list(FList, Sym).

  get_focus_list(FList) :-
      findall(F, pat_focus(F), Raw),
      Raw = [_|_], !,
      FList = Raw.
  get_focus_list([focus_general]).

  find_focus_in_list([F|_], Sym) :-
      focus_sym_list(F, Syms),
      pick_first_askable(Syms, Sym), !.
  find_focus_in_list([_|T], Sym) :-
      find_focus_in_list(T, Sym).

  focus_sym_list(focus_fever,
      [fever, high_fever, chills, headache, body_ache, joint_pain, eye_pain,
       rash, abdominal_pain, vomiting, bleeding, stiff_neck, fatigue]) :- !.
  focus_sym_list(focus_resp,
      [cough, fever, sore_throat, runny_nose, sneezing, phlegm, breath_short,
       wheezing, smell_loss, high_fever, chest_pain, body_ache, ear_pain, hemoptysis]) :- !.
  focus_sym_list(focus_cardiac,
      [chest_pain, breath_short, sweating, dizziness, palpitations, nausea,
       heartburn, wheezing, cough, fever, fatigue]) :- !.
  focus_sym_list(focus_gi,
      [abdominal_pain, nausea, vomiting, diarrhea, heartburn, appetite_loss,
       fever, thirst, jaundice, dark_urine, dizziness, fatigue]) :- !.
  focus_sym_list(focus_neuro,
      [headache, severe_headache, stiff_neck, fever, high_fever, eye_pain,
       red_eyes, nausea, vomiting, confusion, dizziness, runny_nose]) :- !.
  focus_sym_list(focus_urinary,
      [urine_burning, urine_frequent, flank_pain, fever, high_fever, chills,
       thirst, weight_loss, abdominal_pain, dark_urine, nausea, fatigue]) :- !.
  focus_sym_list(focus_skin,
      [rash, fever, high_fever, bleeding, joint_pain, red_eyes, cough,
       runny_nose, appetite_loss, body_ache, headache, fatigue]) :- !.
  focus_sym_list(_,
      [fever, cough, breath_short, chest_pain, headache, abdominal_pain,
       nausea, diarrhea, rash, urine_burning, joint_pain, fatigue, jaundice, dizziness]).

  get_focus_sym_list(F, Syms) :-
      focus_sym_list(F, Syms).

  safety_floor_list([fever, cough, breath_short, chest_pain, headache,
      abdominal_pain, vomiting, diarrhea, rash, urine_burning, jaundice,
      fatigue, dizziness, thirst]).

  pick_first_askable([S|_], S) :-
      sym_is_askable(S), !.
  pick_first_askable([_|T], S) :-
      pick_first_askable(T, S).

  sym_is_askable(S) :-
      not(is_answered(S)),
      sym_parent_ok(S).

  sym_parent_ok(high_fever) :- !, has_sym(fever).
  sym_parent_ok(phlegm) :- !, has_sym(cough).
  sym_parent_ok(hemoptysis) :- !, has_sym(cough).
  sym_parent_ok(severe_headache) :- !, has_sym(headache).
  sym_parent_ok(stiff_neck) :- !, has_any_sym([fever, headache]).
  sym_parent_ok(confusion) :- !,
      has_any_sym([high_fever, fever, severe_headache, chest_pain, breath_short, jaundice, dizziness]).
  sym_parent_ok(bleeding) :- !, has_any_sym([high_fever, fever, rash, jaundice]).
  sym_parent_ok(dark_urine) :- !, has_any_sym([jaundice, abdominal_pain, urine_burning, urine_frequent]).
  sym_parent_ok(_).

/* ----------------- EARLY EMERGENCY INTERRUPTS ------------------ */

  check_early_emergency(early_acs,
      "CARDIAC RED FLAG: Chest pain with breathlessness/sweats. Seek Emergency ER NOW!") :-
      not(early_alert_shown(early_acs)),
      has_sym(chest_pain),
      has_any_sym([breath_short, sweating]), !,
      assertz(early_alert_shown(early_acs)).

  check_early_emergency(early_men,
      "MENINGITIS RED FLAG: Fever with stiff neck! Seek Emergency Hospital NOW!") :-
      not(early_alert_shown(early_men)),
      has_sym(stiff_neck),
      has_any_sym([fever, high_fever]), !,
      assertz(early_alert_shown(early_men)).

  check_early_emergency(early_neuro,
      "CRITICAL NEURO ALERT: Confusion with fever/cardiorespiratory signs. Go to ER NOW!") :-
      not(early_alert_shown(early_neuro)),
      has_sym(confusion),
      has_any_sym([high_fever, chest_pain, breath_short]), !,
      assertz(early_alert_shown(early_neuro)).

  check_early_emergency(early_bleed,
      "HEMORRHAGIC WARNING: Bleeding with high fever/jaundice. Seek urgent hospital care!") :-
      not(early_alert_shown(early_bleed)),
      has_sym(bleeding),
      has_any_sym([high_fever, jaundice]), !,
      assertz(early_alert_shown(early_bleed)).

  check_early_emergency(early_dehyd,
      "DEHYDRATION ALERT: Diarrhea + vomiting + extreme thirst. Start ORS and seek ER!") :-
      not(early_alert_shown(early_dehyd)),
      has_sym(diarrhea), has_sym(vomiting), has_sym(thirst), !,
      assertz(early_alert_shown(early_dehyd)).

/* ---------------------- '?' WHY EXPLAINER ---------------------- */

  explain_why_sym(Sym, Msg) :-
      get_symptom_by_sym(Sym, _, _, _, Hint, _),
      all_disease_codes(Codes),
      collect_diseases_for_sym(Codes, Sym, Names),
      join_str_list(Names, ", ", NameCsv),
      why_red_flag_hint(Sym, FlagHint),
      format(Msg, "%\n\nConditions evaluated: %\n%", Hint, NameCsv, FlagHint), !.
  explain_why_sym(_, "Used to refine differential probabilities and triage safety.").

  collect_diseases_for_sym([], _, []) :- !.
  collect_diseases_for_sym([C|T], Sym, [Name|Rest]) :-
      get_disease(C, Name, _, _, _, Sw, _, _, _),
      sw_has_sym(Sym, Sw), !,
      collect_diseases_for_sym(T, Sym, Rest).
  collect_diseases_for_sym([_|T], Sym, Rest) :-
      collect_diseases_for_sym(T, Sym, Rest).

  why_red_flag_hint(chest_pain, "Red-Flag Role: Primary gate for Cardiac Emergency triage.") :- !.
  why_red_flag_hint(breath_short, "Red-Flag Role: Key acuity marker for ACS, Pneumonia & Asthma.") :- !.
  why_red_flag_hint(stiff_neck, "Red-Flag Role: Primary meningitis emergency indicator.") :- !.
  why_red_flag_hint(confusion, "Red-Flag Role: Indicates severe CNS/sepsis/hypoxia emergency.") :- !.
  why_red_flag_hint(bleeding, "Red-Flag Role: Signals Severe Dengue or coagulopathy warning.") :- !.
  why_red_flag_hint(jaundice, "Red-Flag Role: Triggers Urgent 24h liver/hepatitis evaluation.") :- !.
  why_red_flag_hint(hemoptysis, "Red-Flag Role: Urgent pulmonary alert for TB/severe pneumonia.") :- !.
  why_red_flag_hint(_, "Red-Flag Role: Supports severity weighting and safe exclusion.").

/* -------------------- QUANTITATIVE SCORING --------------------- */

  evaluate_case :-
      retractall(_, work),
      retractall(case_triage(_, _, _), patcase),
      retractall(case_flag(_, _), patcase),
      retractall(case_alert(_), patcase),
      all_disease_codes(Codes),
      score_all_diseases(Codes, RawRanks),
      sort_ranks(RawRanks, Sorted),
      evaluate_red_flags,
      evaluate_overall_triage(Sorted),
      evaluate_safety_alerts(Sorted).

  score_all_diseases([], []) :- !.
  score_all_diseases([Code|T], [r_match(Score, Code)|Rest]) :-
      score_one_disease(Code, Score, _), !,
      score_all_diseases(T, Rest).
  score_all_diseases([Code|T], Rest) :-
      note_ruled_out(Code),
      score_all_diseases(T, Rest).

  score_one_disease(Code, FinalScore, Conf) :-
      get_disease(Code, Name, Cat, Acuity, MinPct, SwList, Workup, Advice, Contra),
      disease_gate(Code),
      calc_sw(SwList, MatchedW, TotalW, MatchedCnt, ReqHit, ReqTotal, HitStrs, MissStrs),
      TotalW > 0,
      MatchedCnt >= 2,
      /* Penalty if a required hallmark symptom is explicitly denied */
      calc_req_neg_pen(SwList, NegPen),
      BasePct = round((MatchedW * 100.0) / TotalW),
      calc_modifier(Code, ModDelta, ModNote),
      RawScore = BasePct + ModDelta - NegPen,
      clamp_int(RawScore, 0, 99, FinalScore),
      FinalScore >= MinPct,
      conf_band(FinalScore, ReqHit, ReqTotal, Conf),
      join_str_list(HitStrs, ", ", MatchedCsv),
      join_str_list(MissStrs, ", ", MissingCsv),
      assertz(cand_detail(Code, Name, Cat, Acuity, FinalScore, Conf,
          MatchedCsv, MissingCsv, ModNote, Workup, Advice, Contra)).

  note_ruled_out(Code) :-
      get_disease(Code, Name, _, _, _, _, _, _, _),
      not(disease_gate(Code)), !,
      assertz(ruled_out(Name, "Hallmark gate requirement not met")).
  note_ruled_out(_).

  calc_sw([], 0, 0, 0, 0, 0, [], []) :- !.
  calc_sw([req(S, W)|T], MW, TW, MC, RH, RT, [Tag|Hits], Miss) :-
      has_sym(S), !,
      calc_sw(T, MW1, TW1, MC1, RH1, RT1, Hits, Miss),
      MW = MW1 + W, TW = TW1 + W, MC = MC1 + 1,
      RH = RH1 + 1, RT = RT1 + 1,
      format(Tag, "%(req)", S).
  calc_sw([req(S, W)|T], MW, TW, MC, RH, RT, Hits, [Tag|Miss]) :- !,
      calc_sw(T, MW, TW1, MC, RH, RT1, Hits, Miss),
      TW = TW1 + W, RT = RT1 + 1,
      format(Tag, "%(req)", S).
  calc_sw([maj(S, W)|T], MW, TW, MC, RH, RT, [Tag|Hits], Miss) :-
      has_sym(S), !,
      calc_sw(T, MW1, TW1, MC1, RH, RT, Hits, Miss),
      MW = MW1 + W, TW = TW1 + W, MC = MC1 + 1,
      format(Tag, "%(maj)", S).
  calc_sw([maj(S, W)|T], MW, TW, MC, RH, RT, Hits, [Tag|Miss]) :- !,
      calc_sw(T, MW, TW1, MC, RH, RT, Hits, Miss),
      TW = TW1 + W,
      format(Tag, "%(maj)", S).
  calc_sw([sup(S, W)|T], MW, TW, MC, RH, RT, [Tag|Hits], Miss) :-
      has_sym(S), !,
      calc_sw(T, MW1, TW1, MC1, RH, RT, Hits, Miss),
      MW = MW1 + W, TW = TW1 + W, MC = MC1 + 1,
      format(Tag, "%", S).
  calc_sw([sup(_, W)|T], MW, TW, MC, RH, RT, Hits, Miss) :-
      calc_sw(T, MW, TW1, MC, RH, RT, Hits, Miss),
      TW = TW1 + W.

  conf_band(Score, ReqHit, ReqTotal, "HIGH") :-
      Score >= 75, ReqHit >= ReqTotal, !.
  conf_band(Score, _, _, "MODERATE") :-
      Score >= 52, !.
  conf_band(_, _, _, "LOW").

/* --------------- NEGATIVE HALLMARK PENALTIES ------------------- */

  calc_req_neg_pen([], 0) :- !.
  calc_req_neg_pen([req(S, W)|T], Pen) :-
      no_sym(S), !,
      calc_req_neg_pen(T, P1),
      Pen = P1 + W * 3.
  calc_req_neg_pen([_|T], Pen) :-
      calc_req_neg_pen(T, Pen).

/* ------------------- CLINICAL GATE RULES ----------------------- */

  disease_gate("ACS") :-
      has_sym(chest_pain),
      has_any_sym([breath_short, sweating, dizziness, nausea, palpitations]), !.
  disease_gate("ACS") :-
      has_sym(chest_pain),
      age_ge(45), !.
  disease_gate("ACS") :-
      has_sym(chest_pain),
      has_risk(cardiac), !.
  disease_gate("ACS") :-
      has_sym(chest_pain),
      has_risk(diabetes), !.
  disease_gate("ACS") :-
      has_sym(chest_pain),
      has_risk(hypertension), !.

  disease_gate("MEN") :-
      has_sym(stiff_neck), !.
  disease_gate("MEN") :-
      has_sym(high_fever), has_sym(confusion), !.
  disease_gate("MEN") :-
      has_sym(high_fever), has_sym(severe_headache), has_sym(vomiting), !.

  disease_gate("DNGW") :-
      has_sym(fever), has_sym(bleeding), !.
  disease_gate("DNGW") :-
      has_sym(fever), has_sym(rash), has_any_sym([vomiting, abdominal_pain]), !.
  disease_gate("DNGW") :-
      has_sym(high_fever), has_sym(eye_pain), has_sym(vomiting), has_sym(abdominal_pain), !.

  disease_gate("CHOL") :-
      has_sym(diarrhea), has_any_sym([thirst, vomiting]), !.

  disease_gate("ARR") :-
      has_sym(palpitations), has_any_sym([dizziness, breath_short, chest_pain]), !.
  disease_gate("ARR") :-
      has_risk(hypertension), has_sym(severe_headache), has_sym(dizziness), !.

  disease_gate("PNEU") :-
      has_sym(cough),
      has_any_sym([high_fever, breath_short, phlegm, chest_pain]),
      has_any_sym([fever, high_fever, chills]), !.

  disease_gate("TB") :-
      has_sym(cough),
      has_any_sym([hemoptysis, night_sweats, weight_loss]), !.
  disease_gate("TB") :-
      has_sym(cough), has_duration(gt14d), !.

  disease_gate("ASTH") :-
      has_sym(wheezing), !.
  disease_gate("ASTH") :-
      has_sym(breath_short), has_risk(asthma), !.

  disease_gate("PYEL") :-
      has_sym(flank_pain), has_any_sym([fever, high_fever, urine_burning]), !.

  disease_gate("HEPA") :-
      has_sym(jaundice), !.
  disease_gate("HEPA") :-
      has_sym(dark_urine), has_sym(appetite_loss), has_sym(nausea), !.

  disease_gate("DENG") :-
      has_sym(fever),
      count_yes([eye_pain, joint_pain, rash, bleeding], C),
      C >= 2, !.

  disease_gate("MAL") :-
      has_sym(chills), has_sym(fever), !.

  disease_gate("TYPH") :-
      has_sym(fever), has_any_sym([abdominal_pain, diarrhea, appetite_loss]), !.

  disease_gate("CHIK") :-
      has_sym(joint_pain), has_sym(fever), !.

  disease_gate("COV") :-
      has_sym(smell_loss), !.
  disease_gate("COV") :-
      has_any_sym([fever, cough]),
      count_yes([cough, fever, fatigue, body_ache, sore_throat, breath_short], C),
      C >= 3, !.

  disease_gate("MEAS") :-
      has_sym(rash), has_sym(fever),
      has_any_sym([red_eyes, cough, runny_nose]), !.

  disease_gate("FLU") :-
      has_sym(fever),
      has_any_sym([body_ache, chills]),
      has_any_sym([cough, sore_throat, headache]), !.

  disease_gate("COLD") :-
      has_any_sym([runny_nose, sneezing, sore_throat]),
      count_yes([runny_nose, sneezing, sore_throat, cough], C),
      C >= 2, !.

  disease_gate("BRON") :-
      has_sym(cough), has_any_sym([phlegm, wheezing, chest_pain]), !.

  disease_gate("SINU") :-
      has_sym(runny_nose), has_any_sym([headache, eye_pain, smell_loss]), !.

  disease_gate("OTIT") :- has_sym(ear_pain), !.
  disease_gate("TONS") :- has_sym(sore_throat), !.
  disease_gate("ARHN") :- has_sym(runny_nose), has_any_sym([sneezing, red_eyes]), !.
  disease_gate("CHKP") :- has_sym(rash), !.

  disease_gate("FOOD") :-
      has_any_sym([vomiting, diarrhea]),
      has_any_sym([nausea, abdominal_pain]), !.

  disease_gate("GAST") :-
      has_sym(diarrhea), has_any_sym([nausea, vomiting, abdominal_pain]), !.

  disease_gate("GSTR") :-
      has_any_sym([abdominal_pain, heartburn]), !.

  disease_gate("GERD") :- has_sym(heartburn), !.
  disease_gate("UTI") :- has_any_sym([urine_burning, urine_frequent]), !.

  disease_gate("DIAB") :-
      count_yes([thirst, urine_frequent, weight_loss], C),
      C >= 2, !.

  disease_gate("MIGR") :-
      has_sym(headache),
      has_any_sym([severe_headache, eye_pain, nausea]), !.

  disease_gate("CONJ") :- has_sym(red_eyes), !.

  /* Custom KB diseases added by user have no hardcoded gate -> allow by default */
  disease_gate(Code) :-
      not(str_member(Code, [
          "ACS","MEN","DNGW","CHOL","ARR","PNEU","TB","ASTH","PYEL","HEPA",
          "DENG","MAL","TYPH","CHIK","COV","MEAS","FLU","COLD","BRON","SINU",
          "OTIT","TONS","ARHN","CHKP","FOOD","GAST","GSTR","GERD","UTI","DIAB","MIGR","CONJ"
      ])), !.

/* ------------- CONTEXTUAL RISK & DURATION MODIFIERS ------------ */

  calc_modifier(Code, Delta, Note) :-
      findall(D, mod_note(Code, D, _, _), Deltas),
      findall(N, mod_note(Code, _, N, _), Notes),
      sum_ints(Deltas, Delta),
      join_str_list(Notes, "; ", Note), !.

  /* mod_note(Code, Delta, Label, Tag) */
  sum_ints([], 0) :- !.
  sum_ints([H|T], S) :- sum_ints(T, S1), S = S1 + H.

  mod_note("ACS", 10, "Age>=45 (+10)", age45) :- age_ge(45).
  mod_note("ACS", 12, "Cardiac Hx (+12)", hx) :- has_risk(cardiac).
  mod_note("ACS", 6,  "Smoker (+6)", smk) :- has_risk(smoker).
  mod_note("ACS", 5,  "HTN/DM (+5)", htn) :- has_risk(hypertension).
  mod_note("ACS", 5,  "Diabetes (+5)", dm) :- has_risk(diabetes).
  mod_note("ACS", 6,  "Sudden onset (+6)", sud) :- has_onset(sudden).
  mod_note("ACS", -8, "Heartburn only (-8)", hb) :-
      has_sym(heartburn), not(has_sym(sweating)), not(has_sym(breath_short)).

  mod_note("PNEU", 8, "Age>=60 (+8)", age60) :- age_ge(60).
  mod_note("PNEU", 6, "Smoker (+6)", smk) :- has_risk(smoker).
  mod_note("PNEU", 6, "Asthma/COPD (+6)", ast) :- has_risk(asthma).

  mod_note("TB", 14, "Duration>14d (+14)", d14) :- has_duration(gt14d).
  mod_note("TB", 4,  "Duration 4-14d (+4)", d4) :- has_duration(d4_14).
  mod_note("TB", -20,"Acute <24h (-20)", d1) :- has_duration(lt24h).
  mod_note("TB", 8,  "Immunocomp (+8)", imm) :- has_risk(immunocomp).

  mod_note("ASTH", 12, "Asthma Hx (+12)", ast) :- has_risk(asthma).
  mod_note("ASTH", 6,  "Sudden onset (+6)", sud) :- has_onset(sudden).

  mod_note("DENG", 8, "Endemic/Travel (+8)", trv) :- has_risk(travel_endemic).
  mod_note("DNGW", 8, "Endemic/Travel (+8)", trv) :- has_risk(travel_endemic).
  mod_note("MAL", 10, "Endemic/Travel (+10)", trv) :- has_risk(travel_endemic).
  mod_note("TYPH", 8, "Duration 4-14d (+8)", d4) :- has_duration(d4_14).
  mod_note("TYPH", 6, "Endemic/Travel (+6)", trv) :- has_risk(travel_endemic).

  mod_note("FLU", 6,  "Sudden onset (+6)", sud) :- has_onset(sudden).
  mod_note("COLD", -12, "High fever (-12)", hf) :- has_sym(high_fever).
  mod_note("COLD", -12, "Duration>14d (-12)", d14) :- has_duration(gt14d).

  mod_note("ARHN", -20, "Fever present (-20)", fev) :- has_sym(fever).
  mod_note("ARHN", -15, "High fever (-15)", hf) :- has_sym(high_fever).
  mod_note("ARHN", 10,  "Chronic/recurrent (+10)", d14) :- has_duration(gt14d).

  mod_note("FOOD", 8, "Sudden onset (+8)", sud) :- has_onset(sudden).
  mod_note("FOOD", -12, "Duration>14d (-12)", d14) :- has_duration(gt14d).

  mod_note("GSTR", -12, "Diarrhea (-12)", dia) :- has_sym(diarrhea).
  mod_note("GSTR", -15, "High fever (-15)", hf) :- has_sym(high_fever).

  mod_note("MIGR", -18, "High fever (-18)", hf) :- has_sym(high_fever).
  mod_note("MIGR", -20, "Stiff neck (-20)", sn) :- has_sym(stiff_neck).

  mod_note("DIAB", 12, "Duration>14d (+12)", d14) :- has_duration(gt14d).
  mod_note("DIAB", 10, "Diabetes Hx (+10)", dm) :- has_risk(diabetes).
  mod_note("DIAB", -15,"Acute <24h (-15)", d1) :- has_duration(lt24h).

  mod_note("UTI", 6,  "Diabetes Hx (+6)", dm) :- has_risk(diabetes).
  mod_note("UTI", 6,  "Pregnancy (+6)", prg) :- is_pregnant.
  mod_note("PYEL", 6, "Pregnancy (+6)", prg) :- is_pregnant.

/* ----------------------- SORTING RANKS ------------------------- */

  sort_ranks([], []) :- !.
  sort_ranks([H|T], S) :-
      sort_ranks(T, ST),
      insert_rank(H, ST, S).

  insert_rank(X, [], [X]) :- !.
  insert_rank(r_match(S1, C1), [r_match(S2, C2)|T], [r_match(S1, C1), r_match(S2, C2)|T]) :-
      S1 >= S2, !.
  insert_rank(X, [H|T], [H|T1]) :-
      insert_rank(X, T, T1).

  acuity_to_num("emergency", 1) :- !.
  acuity_to_num("urgent", 2) :- !.
  acuity_to_num("clinic", 3) :- !.
  acuity_to_num(_, 4).

  num_to_acuity(1, "LEVEL 1: IMMEDIATE EMERGENCY",
      "Call emergency services or go to nearest Hospital ER immediately.") :- !.
  num_to_acuity(2, "LEVEL 2: URGENT CARE (WITHIN 24H)",
      "See a physician / urgent care clinic within 24 hours for exam & tests.") :- !.
  num_to_acuity(3, "LEVEL 3: ROUTINE CLINIC (2-3 DAYS)",
      "Schedule an outpatient clinic visit within 2-3 days if symptoms persist.") :- !.
  num_to_acuity(_, "LEVEL 4: SELF-CARE & MONITORING",
      "Rest, hydrate, monitor closely; seek urgent care if any red-flag sign appears.").

/* -------------------- RED-FLAG TRIAGE RULES -------------------- */

  add_flag(Lvl, Msg) :-
      case_flag(Lvl, Msg), !.
  add_flag(Lvl, Msg) :-
      assertz(case_flag(Lvl, Msg)).

  evaluate_red_flags :-
      rf_cardiac_sym,
      rf_cardiac_risk,
      rf_meningitis,
      rf_neuro,
      rf_dehydration,
      rf_bleeding,
      rf_respiratory,
      rf_pregnancy,
      rf_jaundice,
      rf_high_fever_sys,
      rf_pyelo,
      rf_tb,
      rf_breath_short,
      rf_vulnerable_fever.

  rf_cardiac_sym :-
      has_sym(chest_pain), has_any_sym([breath_short, sweating, dizziness]), !,
      add_flag(1, "Chest pain with shortness of breath, cold sweats, or dizziness -> CALL ER NOW.").
  rf_cardiac_sym.

  rf_cardiac_risk :-
      has_sym(chest_pain), age_ge(45), !,
      add_flag(1, "Chest pain at age >= 45 -> Immediate ECG/Troponin evaluation in ER.").
  rf_cardiac_risk :-
      has_sym(chest_pain),
      has_any_risk([cardiac, diabetes, hypertension]), !,
      add_flag(1, "Chest pain with cardiovascular risk factor -> Immediate ER evaluation.").
  rf_cardiac_risk.

  rf_meningitis :-
      has_sym(stiff_neck), has_any_sym([fever, high_fever, severe_headache]), !,
      add_flag(1, "Fever/severe headache with stiff neck -> Possible meningitis, GO TO ER NOW.").
  rf_meningitis.

  rf_neuro :-
      has_sym(confusion), has_any_sym([high_fever, fever, breath_short, chest_pain, jaundice]), !,
      add_flag(1, "Confusion/altered alertness with acute illness -> Medical emergency, GO TO ER NOW.").
  rf_neuro.

  rf_dehydration :-
      has_sym(diarrhea), has_sym(vomiting), has_sym(thirst), !,
      add_flag(1, "Diarrhea + vomiting + extreme thirst -> Severe dehydration risk, start ORS & ER.").
  rf_dehydration.

  rf_bleeding :-
      has_sym(bleeding), has_any_sym([high_fever, fever, jaundice]), !,
      add_flag(1, "Unusual bleeding with fever/jaundice -> Severe dengue/bleeding emergency, ER NOW.").
  rf_bleeding.

  rf_respiratory :-
      has_sym(breath_short), has_sym(hemoptysis), !,
      add_flag(1, "Shortness of breath with coughing up blood -> Emergency hospital care NOW.").
  rf_respiratory :-
      has_sym(breath_short), has_sym(wheezing), has_sym(chest_pain), !,
      add_flag(1, "Severe breathing difficulty with wheezing and chest pain -> Go to ER NOW.").
  rf_respiratory.

  rf_pregnancy :-
      is_pregnant, has_any_sym([abdominal_pain, high_fever, bleeding, severe_headache]), !,
      add_flag(1, "PREGNANCY EMERGENCY: Fever, abdominal pain, severe headache, or bleeding -> Urgent OB/ER.").
  rf_pregnancy.

  rf_jaundice :-
      has_sym(jaundice), !,
      add_flag(2, "Yellow skin/eyes (jaundice) -> Urgent liver panel (LFTs/Bilirubin) within 24h.").
  rf_jaundice.

  rf_high_fever_sys :-
      has_sym(high_fever), has_any_sym([rash, eye_pain, chills, breath_short]), !,
      add_flag(2, "High fever with rash/eye pain/chills/dyspnea -> Urgent CBC/NS1/Malaria test (24h).").
  rf_high_fever_sys.

  rf_pyelo :-
      has_sym(flank_pain), has_any_sym([fever, high_fever, urine_burning]), !,
      add_flag(2, "Flank pain with fever/burning urination -> Possible pyelonephritis, urgent care (24h).").
  rf_pyelo.

  rf_tb :-
      has_sym(cough), has_sym(hemoptysis), !,
      add_flag(2, "Coughing up blood -> Urgent TB sputum test and Chest X-ray within 24h.").
  rf_tb :-
      has_sym(cough), has_duration(gt14d), has_any_sym([weight_loss, night_sweats]), !,
      add_flag(2, "Cough >= 2 wks with weight loss/night sweats -> Urgent TB sputum & Chest X-ray.").
  rf_tb.

  rf_breath_short :-
      has_sym(breath_short), has_any_sym([fever, cough, wheezing]), !,
      add_flag(2, "Shortness of breath with cough/fever/wheezing -> Urgent oxygen & lung exam (24h).").
  rf_breath_short.

  rf_vulnerable_fever :-
      has_sym(high_fever), age_le(5), !,
      add_flag(2, "High fever in young child (<= 5 yrs) -> Urgent pediatric review within 24h.").
  rf_vulnerable_fever :-
      has_sym(high_fever), age_ge(65), !,
      add_flag(2, "High fever in older adult (>= 65 yrs) -> Urgent physician review within 24h.").
  rf_vulnerable_fever :-
      has_sym(high_fever), has_risk(immunocomp), !,
      add_flag(2, "High fever in immunocompromised patient -> Urgent physician review within 24h.").
  rf_vulnerable_fever.

  evaluate_overall_triage(Sorted) :-
      findall(L, case_flag(L, _), FlagLvls),
      min_flag_level(FlagLvls, 4, MinFlag),
      top_cand_acuity_num(Sorted, CandAcuity),
      min_int(MinFlag, CandAcuity, FinalLvl),
      num_to_acuity(FinalLvl, Lbl, Act),
      assertz(case_triage(FinalLvl, Lbl, Act)).

  min_flag_level([], Cur, Cur) :- !.
  min_flag_level([H|T], Cur, Best) :-
      min_int(H, Cur, Next),
      min_flag_level(T, Next, Best).

  top_cand_acuity_num([], 4) :- !.
  top_cand_acuity_num([r_match(_, Code)|_], Lvl) :-
      cand_detail(Code, _, _, Acuity, _, _, _, _, _, _, _, _), !,
      acuity_to_num(Acuity, Lvl).
  top_cand_acuity_num(_, 4).

/* ----------------- SAFETY & DRUG CONTRAINDICATIONS ------------- */

  add_alert(Msg) :-
      case_alert(Msg), !.
  add_alert(Msg) :-
      assertz(case_alert(Msg)).

  has_code_in_top(_, [], _) :- !, fail.
  has_code_in_top(_, _, 0) :- !, fail.
  has_code_in_top(Code, [r_match(_, Code)|_], _) :- !.
  has_code_in_top(Code, [_|T], K) :-
      K1 = K - 1,
      has_code_in_top(Code, T, K1).

  evaluate_safety_alerts(Sorted) :-
      sa_dengue(Sorted),
      sa_gastric(Sorted),
      sa_pregnancy,
      sa_pediatric,
      sa_cardiac_bp,
      sa_asthma,
      sa_diabetes,
      sa_liver(Sorted).

  sa_dengue(Sorted) :-
      has_code_in_top("DENG", Sorted, 3), !,
      add_alert("NSAID WARNING: Avoid Aspirin, Ibuprofen, Diclofenac until Dengue is ruled out.").
  sa_dengue(Sorted) :-
      has_code_in_top("DNGW", Sorted, 3), !,
      add_alert("NSAID WARNING: Avoid Aspirin, Ibuprofen, Diclofenac until Dengue is ruled out.").
  sa_dengue(_) :-
      has_sym(high_fever), has_sym(rash), !,
      add_alert("NSAID WARNING: Avoid Aspirin, Ibuprofen, Diclofenac until Dengue is ruled out.").
  sa_dengue(_).

  sa_gastric(Sorted) :-
      has_code_in_top("GSTR", Sorted, 3), !,
      add_alert("GASTRIC SAFETY: Avoid NSAID painkillers (ibuprofen/aspirin) that worsen GI bleeding.").
  sa_gastric(_) :-
      has_any_sym([abdominal_pain, heartburn]), !,
      add_alert("GASTRIC SAFETY: Avoid NSAID painkillers (ibuprofen/aspirin) that worsen GI bleeding.").
  sa_gastric(_).

  sa_pregnancy :-
      is_pregnant, !,
      add_alert("PREGNANCY ALERT: Consult OB/GYN before taking ANY OTC, antibiotic, or herbal medicine.").
  sa_pregnancy.

  sa_pediatric :-
      age_lt(18), has_any_sym([fever, high_fever]), !,
      add_alert("PEDIATRIC ALERT: NEVER give Aspirin to patients under 18 with fever (Reye risk).").
  sa_pediatric.

  sa_cardiac_bp :-
      has_risk(hypertension), !,
      add_alert("CARDIAC/BP ALERT: Avoid oral decongestants (pseudoephedrine/phenylephrine).").
  sa_cardiac_bp :-
      has_risk(cardiac), !,
      add_alert("CARDIAC/BP ALERT: Avoid oral decongestants (pseudoephedrine/phenylephrine).").
  sa_cardiac_bp.

  sa_asthma :-
      has_risk(asthma), !,
      add_alert("ASTHMA ALERT: Avoid aspirin/NSAIDs if sensitive and avoid non-selective beta-blockers.").
  sa_asthma.

  sa_diabetes :-
      has_risk(diabetes), has_any_sym([vomiting, thirst, confusion]), !,
      add_alert("DIABETES ALERT: Check blood glucose & ketones urgently (risk of DKA).").
  sa_diabetes.

  sa_liver(Sorted) :-
      has_code_in_top("HEPA", Sorted, 3), !,
      add_alert("LIVER ALERT: Strictly avoid alcohol and keep paracetamol dose under medical limit.").
  sa_liver(_) :-
      has_sym(jaundice), !,
      add_alert("LIVER ALERT: Strictly avoid alcohol and keep paracetamol dose under medical limit.").
  sa_liver(_).

/* --------------------- SUMMARY EXTRACTION ---------------------- */

  get_positive_syms(L) :-
      findall(S, ans(S, yes), L).

  get_risk_list(L) :-
      findall(R, pat_risk(R), L).

  get_case_triage(Lvl, Lbl, Act) :-
      case_triage(Lvl, Lbl, Act), !.
  get_case_triage(4, "LEVEL 4: SELF-CARE & MONITORING",
      "Rest, hydrate, monitor closely; seek urgent care if any red-flag sign appears.").

  cand_rank_entry(r_match(Sc, Cd)) :-
      cand_detail(Cd, _, _, _, Sc, _, _, _, _, _, _, _).

  get_ranked_cands(Sorted) :-
      findall(Entry, cand_rank_entry(Entry), Raw),
      sort_ranks(Raw, Sorted).

  top_disease_summary([], "Nonspecific / Undifferentiated Symptoms", 0) :- !.
  top_disease_summary([r_match(Sc, Code)|_], Name, Sc) :-
      cand_detail(Code, Name, _, _, _, _, _, _, _, _, _, _), !.
  top_disease_summary(_, "Nonspecific / Undifferentiated Symptoms", 0).

  collect_flag_msgs(L) :-
      findall(M, case_flag(_, M), L).

  collect_alert_msgs(L) :-
      findall(M, case_alert(M), L).
