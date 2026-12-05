/*****************************************************************
  MEDREC.PRO - Patient Registry, Persistence & Clinical Reports
  Features:
    - Persistent patient consultation database (MEDPAT.DBA)
    - Record lookup, search by patient name, and deletion
    - Formatted clinical triage report export (RPTxxxx.TXT)
    - Shared summary renderer for Screen, File & Batch output
  Compiler : Borland Turbo Prolog 2.0
*****************************************************************/

project "medcheck"
check_determ
code = 2500

include "meddoms.pro"

PREDICATES
  patdb_load_err(integer)
  patdb_save_err(integer)
  alloc_rec_id(integer)
  dur_label(symbol, string)
  build_alert_summary(strlist, strlist, string)
  write_str_bullets_rest(strlist, string)
  rpt_write_err(integer)
  write_kb_syms(intlist)
  write_kb_diseases(strlist)
  sw_to_strs(swlist, strlist)
  write_kb_focuses(symlist)

CLAUSES

  init_patdb :-
      existfile("MEDPAT.DBA"),
      retractall(_, patdb),
      trap(consult("MEDPAT.DBA", patdb), Err, patdb_load_err(Err)),
      pat_seq(_), !.
  init_patdb :-
      retractall(pat_seq(_), patdb),
      assertz(pat_seq(1001)).

  patdb_load_err(_) :-
      retractall(_, patdb),
      fail.

  save_patdb :-
      trap(save("MEDPAT.DBA", patdb), Err, patdb_save_err(Err)).

  patdb_save_err(_).

  alloc_rec_id(Id) :-
      retract(pat_seq(Id), patdb), !,
      Next = Id + 1,
      assertz(pat_seq(Next)).
  alloc_rec_id(1001) :-
      assertz(pat_seq(1002)).

  dur_label(lt24h, "< 24 hours") :- !.
  dur_label(d1_3,  "1-3 days") :- !.
  dur_label(d4_14, "4-14 days") :- !.
  dur_label(gt14d, "> 14 days") :- !.
  dur_label(_,     "Unspecified").

  build_alert_summary([F|_], _, F) :- !.
  build_alert_summary([], [A|_], A) :- !.
  build_alert_summary([], [], "No emergency red flags; routine care guidance.") :- !.

  save_current_consult(RecId) :-
      pat_info(Name, Age, Sex, _, DurSym, _), !,
      alloc_rec_id(RecId),
      today_str(DateStr),
      now_str(TimeStr),
      dur_label(DurSym, DurStr),
      get_case_triage(_, TriageLbl, _),
      get_ranked_cands(Sorted),
      top_disease_summary(Sorted, TopCond, TopScore),
      get_positive_syms(PosSyms),
      join_sym_list(PosSyms, ", ", PosCsv),
      get_risk_list(Risks),
      join_sym_list(Risks, ", ", RiskCsv),
      collect_flag_msgs(Flags),
      collect_alert_msgs(Alerts),
      build_alert_summary(Flags, Alerts, AlertSum),
      assertz(consult_rec(RecId, DateStr, TimeStr, Name, Age, Sex, DurStr,
          TriageLbl, TopCond, TopScore, PosCsv, RiskCsv, AlertSum)),
      save_patdb.
  save_current_consult(0).

  get_all_rec_ids(Ids) :-
      findall(Id, consult_rec(Id, _, _, _, _, _, _, _, _, _, _, _, _), Ids).

  get_consult_rec(Id, Dt, Tm, Nm, Age, Sex, Dur, Tri, Top, Sc, Pos, Rsk, Alt) :-
      consult_rec(Id, Dt, Tm, Nm, Age, Sex, Dur, Tri, Top, Sc, Pos, Rsk, Alt), !.

  delete_consult_rec(Id) :-
      retractall(consult_rec(Id, _, _, _, _, _, _, _, _, _, _, _, _), patdb),
      save_patdb.

/* ------------------ SHARED SUMMARY FORMATTER ------------------- */

  write_case_summary(CaseId, CaseLabel) :-
      pat_info(Name, Age, Sex, Preg, DurSym, OnsetSym), !,
      today_str(DateStr),
      now_str(TimeStr),
      dur_label(DurSym, DurStr),
      get_positive_syms(PosSyms),
      join_sym_list(PosSyms, ", ", PosCsv),
      get_risk_list(Risks),
      join_sym_list(Risks, ", ", RiskCsv),
      get_case_triage(TriLvl, TriLbl, TriAct),
      get_ranked_cands(Sorted),
      collect_flag_msgs(Flags),
      collect_alert_msgs(Alerts),
      write("=========================================================================="), nl,
      write("  MEDCHECK CLINICAL TRIAGE & DIFFERENTIAL ASSESSMENT REPORT"), nl,
      write("=========================================================================="), nl,
      write("Case Ref  : ", CaseId, "  (", CaseLabel, ")"), nl,
      write("Timestamp : ", DateStr, " ", TimeStr), nl,
      write("Patient   : ", Name, " | Age: ", Age, " | Sex: ", Sex, " | Pregnant: ", Preg), nl,
      write("Timeline  : Duration ", DurStr, " | Onset: ", OnsetSym), nl,
      write("Risk Hx   : ", RiskCsv), nl,
      write("Positives : ", PosCsv), nl,
      write("--------------------------------------------------------------------------"), nl,
      write("TRIAGE LEVEL ", TriLvl, " -> ", TriLbl), nl,
      write("ACTION       -> ", TriAct), nl,
      write("--------------------------------------------------------------------------"), nl,
      write("RED-FLAG CLINICAL ALERTS:"), nl,
      write_str_bullets(Flags, "  [!] "),
      nl,
      write("PATIENT SAFETY & MEDICATION PRECAUTIONS:"), nl,
      write_str_bullets(Alerts, "  [*] "),
      nl,
      write("TOP DIFFERENTIAL CONSIDERATIONS (Weighted + Risk-Adjusted):"), nl,
      write_cands_detail(Sorted, 1),
      write_ruled_out_count,
      write("--------------------------------------------------------------------------"), nl,
      write("CLINICAL NOTICE: Decision-support triage tool only. Confirm diagnosis"), nl,
      write("with a licensed clinician, physical exam, and laboratory testing."), nl,
      write("=========================================================================="), nl.
  write_case_summary(_, _).

  write_str_bullets([], _) :- !,
      write("  (None triggered)"), nl.
  write_str_bullets([H|T], Prefix) :-
      write(Prefix, H), nl,
      write_str_bullets_rest(T, Prefix).

  write_str_bullets_rest([], _) :- !.
  write_str_bullets_rest([H|T], Prefix) :-
      write(Prefix, H), nl,
      write_str_bullets_rest(T, Prefix).

  write_cands_detail([], 1) :- !,
      write("  No specific condition met clinical threshold."), nl,
      write("  Monitor symptoms; seek a doctor if fever, pain, or distress persists."), nl, nl.
  write_cands_detail([], _) :- !.
  write_cands_detail(_, 4) :- !.
  write_cands_detail([r_match(Sc, Code)|T], K) :-
      cand_detail(Code, Name, Cat, Acuity, _, Conf, Matched, Missing, ModNote, Workup, Advice, Contra), !,
      write("  ", K, ". ", Name, " [", Code, "] - Score: ", Sc, "% (", Conf, ")"), nl,
      write("     Category : ", Cat, " | Base Acuity: ", Acuity), nl,
      write("     Matched  : ", Matched), nl,
      write("     Missing  : ", Missing), nl,
      write("     Modifiers: ", ModNote), nl,
      write("     Workup   : ", Workup), nl,
      write("     Guidance : ", Advice), nl,
      write("     Caution  : ", Contra), nl, nl,
      K1 = K + 1,
      write_cands_detail(T, K1).
  write_cands_detail([_|T], K) :-
      write_cands_detail(T, K).

  write_ruled_out_count :-
      findall(N, ruled_out(N, _), L),
      str_list_len(L, Cnt),
      write("Excluded differentials (gate/threshold not met): ", Cnt), nl.

/* --------------------- FILE REPORT EXPORT ---------------------- */

  make_rpt_filename(RecId, FilePath) :-
      format(FilePath, "RPT%.TXT", RecId).

  export_current_report(FilePath) :-
      trap(openwrite(rptfile, FilePath), Err, rpt_write_err(Err)),
      writedevice(rptfile),
      write_case_summary("LIVE", "Current Consultation"),
      writedevice(screen),
      closefile(rptfile), !.
  export_current_report(_) :-
      writedevice(screen),
      fail.

  export_saved_record(RecId, FilePath) :-
      get_consult_rec(RecId, Dt, Tm, Nm, Age, Sex, Dur, Tri, Top, Sc, Pos, Rsk, Alt),
      trap(openwrite(rptfile, FilePath), Err, rpt_write_err(Err)),
      writedevice(rptfile),
      write("=========================================================================="), nl,
      write("  MEDCHECK ARCHIVED CONSULTATION REPORT"), nl,
      write("=========================================================================="), nl,
      write("Record ID : ", RecId), nl,
      write("Date/Time : ", Dt, " ", Tm), nl,
      write("Patient   : ", Nm, " | Age: ", Age, " | Sex: ", Sex), nl,
      write("Duration  : ", Dur), nl,
      write("Risk Hx   : ", Rsk), nl,
      write("Positives : ", Pos), nl,
      write("Triage    : ", Tri), nl,
      write("Primary   : ", Top, " (", Sc, "%)"), nl,
      write("Key Alert : ", Alt), nl,
      write("=========================================================================="), nl,
      writedevice(screen),
      closefile(rptfile), !.
  export_saved_record(_, _) :-
      writedevice(screen),
      fail.

  rpt_write_err(_) :-
      writedevice(screen),
      fail.

  add_custom_kb_disease(Code, Name, Cat, Acuity, MinPct, SwList, Workup, Advice, Contra) :-
      retractall(kb_disease(Code, _, _, _, _, _, _, _, _), kb),
      assertz(kb_disease(Code, Name, Cat, Acuity, MinPct, SwList, Workup, Advice, Contra)),
      save_kb.

  export_kb_to_file(FilePath) :-
      trap(openwrite(kbfile, FilePath), Err, rpt_write_err(Err)),
      writedevice(kbfile),
      all_symptom_ids(Ids),
      write_kb_syms(Ids),
      all_disease_codes(Codes),
      write_kb_diseases(Codes),
      write_kb_focuses([focus_general, focus_fever, focus_resp, focus_cardiac,
          focus_gi, focus_neuro, focus_urinary, focus_skin]),
      writedevice(screen),
      closefile(kbfile), !.
  export_kb_to_file(_) :-
      writedevice(screen),
      fail.

  write_kb_syms([]) :- !.
  write_kb_syms([Id|T]) :-
      get_symptom_by_id(Id, Sym, Sys, Prompt, Hint, Phase), !,
      write("SYM|", Id, "|", Sym, "|", Sys, "|", Prompt, "|", Hint, "|", Phase), nl,
      write_kb_syms(T).
  write_kb_syms([_|T]) :-
      write_kb_syms(T).

  write_kb_diseases([]) :- !.
  write_kb_diseases([Code|T]) :-
      get_disease(Code, Name, Cat, Acuity, MinPct, SwList, Workup, Advice, Contra), !,
      sw_to_strs(SwList, SwStrs),
      join_str_list(SwStrs, ",", SwCsv),
      write("DIS|", Code, "|", Name, "|", Cat, "|", Acuity, "|", MinPct, "|",
          SwCsv, "|", Workup, "|", Advice, "|", Contra), nl,
      write_kb_diseases(T).
  write_kb_diseases([_|T]) :-
      write_kb_diseases(T).

  sw_to_strs([], []) :- !.
  sw_to_strs([req(S, W)|T], [Out|Rest]) :- !,
      format(Out, "req:%:%", S, W),
      sw_to_strs(T, Rest).
  sw_to_strs([maj(S, W)|T], [Out|Rest]) :- !,
      format(Out, "maj:%:%", S, W),
      sw_to_strs(T, Rest).
  sw_to_strs([sup(S, W)|T], [Out|Rest]) :- !,
      format(Out, "sup:%:%", S, W),
      sw_to_strs(T, Rest).

  write_kb_focuses([]) :- !.
  write_kb_focuses([F|T]) :-
      get_focus_sym_list(F, Syms),
      join_sym_list(Syms, ",", Csv),
      write("FOC|", F, "|", Csv), nl,
      write_kb_focuses(T).
