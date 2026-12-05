/*****************************************************************
  MEDUI.PRO - Multi-Window TUI, KB Browser & Batch CLI Runner
  Features:
    - Borland Turbo Prolog 2.0 4-window clinical workstation TUI
    - Arrow-key / hotkey menu navigation (no external deps)
    - Interactive patient intake + adaptive Q&A with '?' WHY popup
    - Immediate emergency popup + sound alert
    - Paginated differential + HOW explanation + RPTxxxx.TXT export
    - Patient registry viewer, KB browser, symptom search & rule add
    - Non-interactive "-batch <in> <out>" regression test mode
  Compiler : Borland Turbo Prolog 2.0
*****************************************************************/

project "medcheck"
check_determ
code = 2500

include "meddoms.pro"

PREDICATES
  /* Top-level local dispatch */
  dispatch_cli(strlist)
  split_ws_tokens(string, strlist)
  skip_ws(string, string)
  split_ws_go(string, strlist)
  take_non_ws(string, string, string)
  is_ws(char)

  /* Interactive TUI framework */
  ui_start
  safe_remove_win(integer)
  refresh_header
  set_status(string)
  ui_pause
  ui_menu_loop
  nondeterm ui_repeat
  draw_main_menu(integer)
  draw_menu_items(strlist, integer, integer, integer)
  ui_menu_select(strlist, integer, integer)
  handle_menu_key(key, strlist, integer, integer)
  read_menu_key(key)
  read_menu_key1(key, char, integer)
  read_key2(key, integer)
  handle_main_choice(integer)
  do_reset_kb(char)

  /* Clinical assessment flow */
  run_assessment_tui
  ask_patient_intake
  ask_preg_if_needed(char, integer, char)
  ask_str_default(string, string, string)
  pick_str_or_default(string, string, string, string)
  ask_age_val(integer)
  ask_sex_val(char)
  valid_sex(char)
  ask_yn_char(string, char)
  valid_yn(char)
  ask_duration_sym(symbol)
  dur_code_map(char, symbol)
  ask_onset_sym(symbol)
  onset_code_map(char, symbol)
  ask_risk_factors
  apply_risk_tokens(strlist)
  apply_one_risk(string)
  ask_focus_areas
  apply_focus_tokens(strlist)
  apply_focus_list(strlist)
  apply_one_focus(string)
  interview_loop(integer)
  ask_symptom_loop(integer, sym, string, string, string)
  handle_sym_key(char, integer, sym, string, string, string)
  after_yes_sym(integer)
  after_emerg_choice(integer, integer)
  show_why_popup(sym)
  show_emergency_popup(string, integer)
  map_emerg_stop(char, integer)
  show_results_tui(integer)
  triage_banner_attr(integer, integer)
  show_cands_tui(ranklist, integer)
  show_cands_tui_paged(ranklist, integer)
  maybe_next_cand_page(integer, ranklist)
  results_action_loop(integer, ranklist)
  handle_results_key(char, integer, ranklist)
  do_export_current(string)
  show_how_tui(ranklist)
  write_how_lines(ranklist, integer)
  show_ruled_out_tui
  print_ruled_lines(strlist, integer)
  maybe_pause_page(integer, integer)

  /* Patient records & KB screens */
  manage_records_tui
  show_records_page(intlist, integer)
  handle_rec_action(char)
  view_rec_by_str(string)
  export_rec_by_str(string)
  delete_rec_by_str(string)
  kb_browser_tui
  show_kb_page(strlist, integer)
  search_by_symptom_tui
  run_sym_search(string)
  find_codes_for_sym(strlist, sym, strlist)
  show_matching_codes(strlist)
  add_rule_tui
  finish_add_rule(string, string, string, string, swlist)
  parse_sw_tokens(strlist, swlist)
  about_tui

  /* Batch CLI mode */
  run_batch(string, string, integer)
  batch_err(integer)
  batch_read_lines(string, string, integer)
  batch_process_line(string, string, string, integer, string, string)
  batch_exec_toks(strlist, string, string, integer, string, string)
  batch_maybe_save(integer)
  run_del_rec(string)
  batch_map_dur(string, symbol)
  batch_map_onset(string, symbol)
  batch_apply_risks(strlist)
  batch_apply_syms(strlist, ans_state)
  join_tail_words(strlist, string)

CLAUSES

/* -------------------- ENTRY & CLI DISPATCH --------------------- */

  medcheck_main :-
      init_kb,
      init_patdb,
      comline(Cmd),
      split_ws_tokens(Cmd, Args),
      dispatch_cli(Args).

  dispatch_cli(["-batch", InFile, OutFile|_]) :- !,
      run_batch(InFile, OutFile, 0).
  dispatch_cli(["/batch", InFile, OutFile|_]) :- !,
      run_batch(InFile, OutFile, 0).
  dispatch_cli(["-batchlog", InFile, OutFile|_]) :- !,
      run_batch(InFile, OutFile, 1).
  dispatch_cli(["-exportkb", OutFile|_]) :- !,
      export_kb_to_file(OutFile).
  dispatch_cli(["-delrec", IdStr|_]) :- !,
      run_del_rec(IdStr).
  dispatch_cli(_) :-
      ui_start.

  split_ws_tokens(S, Tokens) :-
      skip_ws(S, S1),
      split_ws_go(S1, Tokens).

  skip_ws("", "") :- !.
  skip_ws(S, Out) :-
      frontchar(S, C, Rest),
      is_ws(C), !,
      skip_ws(Rest, Out).
  skip_ws(S, S).

  is_ws(' ') :- !.
  is_ws('\t') :- !.
  is_ws('\n') :- !.
  is_ws(C) :- char_int(C, 13).

  split_ws_go("", []) :- !.
  split_ws_go(S, [Tok|RestToks]) :-
      take_non_ws(S, Tok, Rem),
      split_ws_tokens(Rem, RestToks).

  take_non_ws("", "", "") :- !.
  take_non_ws(S, "", S) :-
      frontchar(S, C, _),
      is_ws(C), !.
  take_non_ws(S, Tok, Rem) :-
      frontchar(S, C, Rest),
      take_non_ws(Rest, Sub, Rem),
      frontchar(Tok, C, Sub).

/* ------------------ INTERACTIVE TUI FRAMEWORK ------------------ */

  ui_repeat.
  ui_repeat :- ui_repeat.

  ui_start :-
      makewindow(1, 23, 0, "", 0, 0, 25, 80),
      makewindow(2, 31, 30, " MEDCHECK 2.0 - CLINICAL TRIAGE EXPERT SYSTEM ", 0, 0, 4, 80),
      makewindow(3, 7, 11, " CLINICAL WORKSTATION ", 4, 0, 20, 80),
      makewindow(4, 112, 0, "", 24, 0, 1, 80),
      refresh_header,
      ui_menu_loop,
      safe_remove_win(4),
      safe_remove_win(3),
      safe_remove_win(2),
      safe_remove_win(1).

  safe_remove_win(Wno) :-
      existwindow(Wno), !,
      shiftwindow(Wno),
      removewindow.
  safe_remove_win(_).

  refresh_header :-
      shiftwindow(2),
      clearwindow,
      today_str(Dt),
      now_str(Tm),
      kb_disease_count(DCnt),
      kb_symptom_count(SCnt),
      get_all_rec_ids(Recs),
      int_list_len(Recs, RCnt),
      write("  Decision-Support Clinical Triage  |  Date: ", Dt, " ", Tm), nl,
      write("  KB: ", DCnt, " Conditions / ", SCnt, " Symptoms  |  Saved Consults: ", RCnt),
      shiftwindow(3).

  set_status(Msg) :-
      shiftwindow(4),
      clearwindow,
      write(" ", Msg),
      shiftwindow(3).

  ui_pause :-
      set_status("Press any key to continue..."),
      readchar(_), !.

  ui_menu_loop :-
      ui_repeat,
      refresh_header,
      set_status("Arrows/1-8: Select  |  Enter: Open  |  Esc: Exit"),
      shiftwindow(3),
      clearwindow,
      ui_menu_select([
          "1. Start Clinical Triage Assessment",
          "2. Patient History & Saved Records",
          "3. Knowledge Base Browser (Conditions)",
          "4. Search Conditions by Symptom",
          "5. Add Custom Clinical Rule to KB",
          "6. Reset Knowledge Base to Default",
          "7. About MEDCHECK & Clinical Notice",
          "8. Exit MEDCHECK"
      ], 1, Choice),
      handle_main_choice(Choice),
      Choice = 8, !.

  ui_menu_select(Items, Cur, Choice) :-
      draw_main_menu(Cur),
      draw_menu_items(Items, 1, 5, Cur),
      read_menu_key(Key),
      handle_menu_key(Key, Items, Cur, Choice).

  handle_menu_key(up, Items, Cur, Choice) :-
      Cur > 1, !,
      Cur1 = Cur - 1,
      ui_menu_select(Items, Cur1, Choice).
  handle_menu_key(up, Items, _, Choice) :- !,
      str_list_len(Items, Max),
      ui_menu_select(Items, Max, Choice).
  handle_menu_key(down, Items, Cur, Choice) :-
      str_list_len(Items, Max),
      Cur < Max, !,
      Cur1 = Cur + 1,
      ui_menu_select(Items, Cur1, Choice).
  handle_menu_key(down, Items, _, Choice) :- !,
      ui_menu_select(Items, 1, Choice).
  handle_menu_key(cr, _, Cur, Cur) :- !.
  handle_menu_key(esc, _, _, 8) :- !.
  handle_menu_key(char(C), _, _, N) :-
      C >= '1', C <= '8', !,
      char_int(C, CI),
      N = CI - 48.
  handle_menu_key(_, Items, Cur, Choice) :-
      ui_menu_select(Items, Cur, Choice).

  draw_main_menu(_) :-
      cursor(1, 2),
      write("=========================================================================="),
      cursor(2, 2),
      write("   MAIN MENU - Select Clinical Module (Up/Down + Enter or press 1-8)     "),
      cursor(3, 2),
      write("==========================================================================").

  draw_menu_items([], _, _, _) :- !.
  draw_menu_items([Item|T], Idx, Row, Cur) :-
      Idx = Cur, !,
      cursor(Row, 6),
      write("                                                               "),
      cursor(Row, 6),
      write(" >> ", Item),
      field_attr(Row, 6, 62, 112),
      R1 = Row + 1,
      I1 = Idx + 1,
      draw_menu_items(T, I1, R1, Cur).
  draw_menu_items([Item|T], Idx, Row, Cur) :-
      cursor(Row, 6),
      write("                                                               "),
      cursor(Row, 6),
      write("    ", Item),
      field_attr(Row, 6, 62, 7),
      R1 = Row + 1,
      I1 = Idx + 1,
      draw_menu_items(T, I1, R1, Cur).

  read_menu_key(Key) :-
      readchar(T),
      char_int(T, V),
      read_menu_key1(Key, T, V).

  read_menu_key1(Key, _, 0) :- !,
      readchar(T),
      char_int(T, V),
      read_key2(Key, V).
  read_menu_key1(cr, _, 13) :- !.
  read_menu_key1(esc, _, 27) :- !.
  read_menu_key1(char(T), T, _).

  read_key2(up, 72) :- !.
  read_key2(down, 80) :- !.
  read_key2(left, 75) :- !.
  read_key2(right, 77) :- !.
  read_key2(otherspec, _).

  handle_main_choice(1) :- !, run_assessment_tui.
  handle_main_choice(2) :- !, manage_records_tui.
  handle_main_choice(3) :- !, kb_browser_tui.
  handle_main_choice(4) :- !, search_by_symptom_tui.
  handle_main_choice(5) :- !, add_rule_tui.
  handle_main_choice(6) :- !,
      shiftwindow(3), clearwindow,
      write("Reset Knowledge Base to built-in 32 conditions & 42 symptoms? (y/n): "),
      ask_yn_char("", Ans),
      do_reset_kb(Ans),
      nl, ui_pause.
  handle_main_choice(7) :- !, about_tui.
  handle_main_choice(8) :- !.
  handle_main_choice(_).

  do_reset_kb('Y') :- !,
      reset_kb, nl,
      write("Knowledge Base restored and saved to MEDKB.DBA.").
  do_reset_kb(_) :-
      nl, write("Cancelled.").

/* ------------------ CLINICAL ASSESSMENT FLOW ------------------- */

  run_assessment_tui :-
      clear_case,
      ask_patient_intake,
      set_status("Y=Yes  N=No  U=Unsure  ?=Why ask this  Q=Finish & Score Now"),
      interview_loop(1),
      evaluate_case,
      save_current_consult(RecId),
      show_results_tui(RecId).

  ask_patient_intake :-
      shiftwindow(3), clearwindow,
      set_status("Enter patient demographics & risk profile (Ctrl+Break aborts)"),
      write(" --- STEP 1: PATIENT INTAKE & CLINICAL CONTEXT ---"), nl, nl,
      ask_str_default("Patient Name [Patient]: ", "Patient", Name),
      ask_age_val(Age),
      ask_sex_val(Sex),
      ask_preg_if_needed(Sex, Age, Preg),
      ask_duration_sym(Dur),
      ask_onset_sym(Onset),
      set_patient(Name, Age, Sex, Preg, Dur, Onset),
      ask_risk_factors,
      ask_focus_areas.

  ask_preg_if_needed('F', Age, Preg) :-
      Age >= 12, Age <= 55, !,
      ask_yn_char("Currently pregnant? (y/n): ", Preg).
  ask_preg_if_needed(_, _, 'N').

  ask_str_default(Prompt, Default, Out) :-
      write(Prompt),
      readln(S),
      skip_ws(S, S1),
      pick_str_or_default(S1, S, Default, Out).

  pick_str_or_default("", _, Default, Default) :- !.
  pick_str_or_default(_, S, _, S).

  ask_age_val(Age) :-
      write("Age in years (0-120): "),
      readln(S),
      str_int(S, A),
      A >= 0, A <= 120, !,
      Age = A.
  ask_age_val(Age) :-
      write("  Please enter a valid whole number between 0 and 120."), nl,
      ask_age_val(Age).

  ask_sex_val(Sex) :-
      write("Biological Sex (M/F): "),
      readchar(C), write(C), nl,
      upper_char(C, U),
      valid_sex(U), !,
      Sex = U.
  ask_sex_val(Sex) :-
      write("  Please press M or F."), nl,
      ask_sex_val(Sex).

  valid_sex('M') :- !.
  valid_sex('F').

  ask_yn_char(Prompt, Ans) :-
      write(Prompt),
      readchar(C), write(C), nl,
      upper_char(C, U),
      valid_yn(U), !,
      Ans = U.
  ask_yn_char(Prompt, Ans) :-
      write("  Please press y or n."), nl,
      ask_yn_char(Prompt, Ans).

  valid_yn('Y') :- !.
  valid_yn('N').

  ask_duration_sym(Dur) :-
      nl,
      write("Symptom duration:  1) <24 hrs   2) 1-3 days   3) 4-14 days   4) >14 days"), nl,
      write("Select (1-4): "),
      readchar(C), write(C), nl,
      dur_code_map(C, Dur), !.
  ask_duration_sym(Dur) :-
      write("  Choose 1, 2, 3, or 4."), nl,
      ask_duration_sym(Dur).

  dur_code_map('1', lt24h) :- !.
  dur_code_map('2', d1_3) :- !.
  dur_code_map('3', d4_14) :- !.
  dur_code_map('4', gt14d).

  ask_onset_sym(Onset) :-
      write("Symptom onset   :  1) Sudden (hours)   2) Gradual (days)"), nl,
      write("Select (1-2): "),
      readchar(C), write(C), nl,
      onset_code_map(C, Onset), !.
  ask_onset_sym(Onset) :-
      write("  Choose 1 or 2."), nl,
      ask_onset_sym(Onset).

  onset_code_map('1', sudden) :- !.
  onset_code_map('2', gradual).

  ask_risk_factors :-
      nl,
      write("Known Risk Factors (enter space-separated numbers, or press Enter for none):"), nl,
      write("  1=Asthma/COPD  2=Heart Disease  3=High BP  4=Diabetes"), nl,
      write("  5=Smoker       6=Endemic/Mosquito Exposure  7=Low Immunity"), nl,
      write("Risks: "),
      readln(Line),
      split_ws_tokens(Line, Toks),
      apply_risk_tokens(Toks).

  apply_risk_tokens([]) :- !.
  apply_risk_tokens([H|T]) :-
      apply_one_risk(H),
      apply_risk_tokens(T).

  apply_one_risk("1") :- !, add_risk(asthma).
  apply_one_risk("2") :- !, add_risk(cardiac).
  apply_one_risk("3") :- !, add_risk(hypertension).
  apply_one_risk("4") :- !, add_risk(diabetes).
  apply_one_risk("5") :- !, add_risk(smoker).
  apply_one_risk("6") :- !, add_risk(travel_endemic).
  apply_one_risk("7") :- !, add_risk(immunocomp).
  apply_one_risk(_).

  ask_focus_areas :-
      shiftwindow(3), clearwindow,
      write(" --- STEP 1B: PRIMARY SYMPTOM FOCUS (Target: 10-15 Questions) ---"), nl, nl,
      write(" Select main complaint area(s) so MEDCHECK asks disease-relevant questions."), nl,
      write(" Enter number(s) separated by space, or press Enter for 0 (General Check):"), nl, nl,
      write("   0 = General Multi-System Check       4 = Stomach / Digestion / Liver"), nl,
      write("   1 = Fever / Tropical / Infection     5 = Headache / Eyes / Neuro"), nl,
      write("   2 = Cough / Throat / Nose / Ear      6 = Urinary / Kidney / Thirst"), nl,
      write("   3 = Chest Pain / Heart / Breathing   7 = Skin Rash / Spots / Bleeding"), nl, nl,
      write(" Focus Area(s) [0]: "),
      readln(Line),
      split_ws_tokens(Line, Toks),
      apply_focus_tokens(Toks).

  apply_focus_tokens([]) :- !, add_focus(focus_general).
  apply_focus_tokens(Toks) :- apply_focus_list(Toks).

  apply_focus_list([]) :- !.
  apply_focus_list([H|T]) :-
      apply_one_focus(H),
      apply_focus_list(T).

  apply_one_focus("0") :- !, add_focus(focus_general).
  apply_one_focus("1") :- !, add_focus(focus_fever).
  apply_one_focus("2") :- !, add_focus(focus_resp).
  apply_one_focus("3") :- !, add_focus(focus_cardiac).
  apply_one_focus("4") :- !, add_focus(focus_gi).
  apply_one_focus("5") :- !, add_focus(focus_neuro).
  apply_one_focus("6") :- !, add_focus(focus_urinary).
  apply_one_focus("7") :- !, add_focus(focus_skin).
  apply_one_focus(_).

  interview_loop(Count) :-
      Asked = Count - 1,
      next_question(Asked, _, Sym, Prompt, Hint, PhaseTag), !,
      ask_symptom_loop(Count, Sym, Prompt, Hint, PhaseTag).
  interview_loop(_).

  ask_symptom_loop(Count, Sym, Prompt, Hint, PhaseTag) :-
      shiftwindow(3), clearwindow,
      get_positive_syms(PosL),
      join_sym_list(PosL, ", ", PosCsv),
      write(" --- STEP 2: FOCUSED INTERVIEW [", PhaseTag, "] ---"), nl, nl,
      write(" Question ", Count, " of max 15   |   Positive signs: ", PosCsv), nl,
      write(" ----------------------------------------------------------------------"), nl, nl,
      write(" ", Prompt), nl, nl,
      write(" Answer [Y] Yes  [N] No  [U] Unsure  [?] Why ask?  [Q] Finish now: "),
      readchar(C), write(C), nl,
      upper_char(C, U),
      handle_sym_key(U, Count, Sym, Prompt, Hint, PhaseTag).

  handle_sym_key('Y', Count, Sym, _, _, _) :- !,
      record_answer(Sym, yes),
      after_yes_sym(Count).
  handle_sym_key('N', Count, Sym, _, _, _) :- !,
      record_answer(Sym, no),
      C1 = Count + 1,
      interview_loop(C1).
  handle_sym_key('U', Count, Sym, _, _, _) :- !,
      record_answer(Sym, unk),
      C1 = Count + 1,
      interview_loop(C1).
  handle_sym_key('?', Count, Sym, Prompt, Hint, PhaseTag) :- !,
      show_why_popup(Sym),
      ask_symptom_loop(Count, Sym, Prompt, Hint, PhaseTag).
  handle_sym_key('Q', _, _, _, _, _) :- !.
  handle_sym_key(_, Count, Sym, Prompt, Hint, PhaseTag) :-
      write(" Invalid key. Press Y, N, U, ?, or Q."),
      readchar(_),
      ask_symptom_loop(Count, Sym, Prompt, Hint, PhaseTag).

  after_yes_sym(Count) :-
      check_early_emergency(_, AlertMsg), !,
      show_emergency_popup(AlertMsg, StopNow),
      after_emerg_choice(StopNow, Count).
  after_yes_sym(Count) :-
      C1 = Count + 1,
      interview_loop(C1).

  after_emerg_choice(1, _) :- !.
  after_emerg_choice(_, Count) :-
      C1 = Count + 1,
      interview_loop(C1).

  show_why_popup(Sym) :-
      explain_why_sym(Sym, Msg),
      makewindow(5, 31, 30, " WHY IS MEDCHECK ASKING THIS? ", 5, 5, 13, 70),
      write(Msg), nl, nl,
      write("Press any key to return to interview..."),
      readchar(_),
      removewindow,
      shiftwindow(3).

  show_emergency_popup(AlertMsg, StopNow) :-
      sound(12, 880),
      sound(12, 660),
      makewindow(5, 79, 78, " !! IMMEDIATE RED-FLAG ALERT !! ", 6, 5, 11, 70),
      nl,
      write("  ", AlertMsg), nl, nl,
      write("  [E] Jump to Triage Report NOW   |   [C] Continue full interview: "),
      readchar(C), write(C),
      upper_char(C, U),
      removewindow,
      shiftwindow(3),
      map_emerg_stop(U, StopNow).

  map_emerg_stop('E', 1) :- !.
  map_emerg_stop(_, 0).

  show_results_tui(RecId) :-
      refresh_header,
      shiftwindow(3), clearwindow,
      get_case_triage(TriLvl, TriLbl, TriAct),
      get_ranked_cands(Sorted),
      collect_flag_msgs(Flags),
      collect_alert_msgs(Alerts),
      write(" ==================== CLINICAL TRIAGE SUMMARY ====================="), nl,
      triage_banner_attr(TriLvl, BannerAttr),
      write("  ", TriLbl), nl,
      field_attr(1, 2, 74, BannerAttr),
      write("  Action : ", TriAct), nl,
      write("  Saved Record ID: #", RecId, " (persisted to MEDPAT.DBA)"), nl,
      write(" ------------------------------------------------------------------"), nl,
      write(" Red-Flag Alerts:"), nl,
      write_str_bullets(Flags, "  [!] "),
      write(" Safety / Drug Precautions:"), nl,
      write_str_bullets(Alerts, "  [*] "),
      set_status("[Enter] View Top Differentials  |  [E] Export RPTxxxx.TXT"),
      readchar(_),
      show_cands_tui(Sorted, RecId).

  triage_banner_attr(1, 79) :- !.
  triage_banner_attr(2, 110) :- !.
  triage_banner_attr(3, 31) :- !.
  triage_banner_attr(_, 47).

  show_cands_tui(Sorted, RecId) :-
      show_cands_tui_paged(Sorted, 1),
      results_action_loop(RecId, Sorted).

  show_cands_tui_paged([], _) :- !,
      shiftwindow(3), clearwindow,
      write(" --- TOP WEIGHTED DIFFERENTIAL CONSIDERATIONS ---"), nl, nl,
      write_cands_detail([], 1),
      write_ruled_out_count.
  show_cands_tui_paged(_, 4) :- !.
  show_cands_tui_paged([r_match(Sc, Code)|T], K) :- !,
      shiftwindow(3), clearwindow,
      write(" --- TOP DIFFERENTIAL CONSIDERATION (", K, " of max 3) ---"), nl, nl,
      write_cands_detail([r_match(Sc, Code)], K),
      write_ruled_out_count,
      maybe_next_cand_page(K, T).
  show_cands_tui_paged([_|T], K) :-
      show_cands_tui_paged(T, K).

  maybe_next_cand_page(K, [H|T]) :-
      K < 3, !,
      set_status("Press any key for next differential consideration..."),
      readchar(_),
      K1 = K + 1,
      show_cands_tui_paged([H|T], K1).
  maybe_next_cand_page(_, _).

  results_action_loop(RecId, Sorted) :-
      set_status("[E] Export  [H] How  [X] Excluded  [C] Cards  [M] Main Menu"),
      readchar(C),
      upper_char(C, U),
      handle_results_key(U, RecId, Sorted).

  handle_results_key('M', _, _) :- !.
  handle_results_key('C', RecId, Sorted) :- !,
      show_cands_tui(Sorted, RecId).
  handle_results_key('E', RecId, Sorted) :- !,
      make_rpt_filename(RecId, FName),
      do_export_current(FName),
      results_action_loop(RecId, Sorted).
  handle_results_key('H', RecId, Sorted) :- !,
      show_how_tui(Sorted),
      show_cands_tui_paged(Sorted, 1),
      results_action_loop(RecId, Sorted).
  handle_results_key('X', RecId, Sorted) :- !,
      show_ruled_out_tui,
      show_cands_tui_paged(Sorted, 1),
      results_action_loop(RecId, Sorted).
  handle_results_key(_, RecId, Sorted) :-
      results_action_loop(RecId, Sorted).

  do_export_current(FName) :-
      export_current_report(FName), !,
      shiftwindow(3), nl, write("Exported full report to ", FName, " !"), nl.
  do_export_current(FName) :-
      shiftwindow(3), nl, write("Failed writing ", FName), nl.

  show_how_tui(Sorted) :-
      shiftwindow(3), clearwindow,
      write(" --- TRANSPARENT SCORING & REASONING TRACE (HOW) ---"), nl, nl,
      write(" Scoring Formula: Round(MatchedWeight*100/TotalWeight) + Modifiers - NegReqPen"), nl,
      write(" - Required hallmarks (req) carry weights 4-5 & enforce gate rules."), nl,
      write(" - Confirmed NO on req() deducts 3*W pts; Unsure (U) is NOT penalized."), nl, nl,
      write_how_lines(Sorted, 1),
      ui_pause.

  write_how_lines([], _) :- !.
  write_how_lines(_, 6) :- !.
  write_how_lines([r_match(Sc, Code)|T], K) :-
      cand_detail(Code, Name, _, _, _, Conf, Matched, Missing, ModNote, _, _, _), !,
      write(" ", K, ". ", Name, " => ", Sc, "% (", Conf, ")"), nl,
      write("    + Matched : ", Matched), nl,
      write("    - Missing : ", Missing), nl,
      write("    ~ Modifiers: ", ModNote), nl,
      K1 = K + 1,
      write_how_lines(T, K1).
  write_how_lines([_|T], K) :-
      write_how_lines(T, K).

  show_ruled_out_tui :-
      shiftwindow(3), clearwindow,
      write(" --- DIFFERENTIALS EXCLUDED BY CLINICAL GATES ---"), nl, nl,
      findall(N, ruled_out(N, _), Names),
      print_ruled_lines(Names, 1),
      ui_pause.

  print_ruled_lines([], _) :- !.
  print_ruled_lines([H|T], Cnt) :-
      write("  - ", H, " (gate not satisfied)"), nl,
      maybe_pause_page(Cnt, 15),
      C1 = Cnt + 1,
      print_ruled_lines(T, C1).

  maybe_pause_page(Cnt, PageSz) :-
      0 = Cnt mod PageSz, !,
      ui_pause,
      clearwindow.
  maybe_pause_page(_, _).

/* ------------------ PATIENT RECORDS & KB SCREENS --------------- */

  manage_records_tui :-
      shiftwindow(3), clearwindow,
      get_all_rec_ids(Ids),
      write(" --- PATIENT CONSULTATION REGISTRY (MEDPAT.DBA) ---"), nl, nl,
      show_records_page(Ids, 1),
      nl,
      set_status("[V] View ID   [E] Export ID to TXT   [D] Delete ID   [M] Main Menu"),
      write("Action ([V]iew / [E]xport / [D]elete / [M]enu): "),
      readchar(C), write(C), nl,
      upper_char(C, U),
      handle_rec_action(U).

  show_records_page([], 1) :- !,
      write("  (No consultations saved yet. Run an assessment first!)"), nl.
  show_records_page([], _) :- !.
  show_records_page([Id|T], Cnt) :-
      get_consult_rec(Id, Dt, Tm, Nm, Age, Sex, _, Tri, Top, Sc, _, _, _), !,
      writef("  #%-5 %-10 %-5  %-14 (%-2/%)  %-20 %",
          Id, Dt, Tm, Nm, Age, Sex, Top, Sc),
      write("%"), nl,
      write("         Triage: ", Tri), nl,
      maybe_pause_page(Cnt, 6),
      C1 = Cnt + 1,
      show_records_page(T, C1).
  show_records_page([_|T], Cnt) :-
      show_records_page(T, Cnt).

  handle_rec_action('M') :- !.
  handle_rec_action('V') :- !,
      write("Enter Record ID to view: "), readln(S),
      view_rec_by_str(S),
      manage_records_tui.
  handle_rec_action('E') :- !,
      write("Enter Record ID to export: "), readln(S),
      export_rec_by_str(S),
      manage_records_tui.
  handle_rec_action('D') :- !,
      write("Enter Record ID to delete: "), readln(S),
      delete_rec_by_str(S),
      manage_records_tui.
  handle_rec_action(_) :-
      manage_records_tui.

  view_rec_by_str(S) :-
      str_int(S, Id),
      get_consult_rec(Id, Dt, Tm, Nm, Age, Sex, Dur, Tri, Top, Sc, Pos, Rsk, Alt), !,
      clearwindow,
      write("Record #", Id, " | ", Dt, " ", Tm), nl,
      write("Patient  : ", Nm, " | Age: ", Age, " | Sex: ", Sex, " | Dur: ", Dur), nl,
      write("Triage   : ", Tri), nl,
      write("Primary  : ", Top, " (", Sc, "%)"), nl,
      write("Risks    : ", Rsk), nl,
      write("Symptoms : ", Pos), nl,
      write("Key Alert: ", Alt), nl,
      ui_pause.
  view_rec_by_str(_) :-
      write("Record ID not found."), nl, ui_pause.

  export_rec_by_str(S) :-
      str_int(S, Id),
      make_rpt_filename(Id, FName),
      export_saved_record(Id, FName), !,
      write("Exported record #", Id, " to ", FName), nl,
      ui_pause.
  export_rec_by_str(_) :-
      write("Could not export record (ID missing or disk error)."), nl,
      ui_pause.

  delete_rec_by_str(S) :-
      str_int(S, Id),
      get_consult_rec(Id, _, _, _, _, _, _, _, _, _, _, _, _), !,
      delete_consult_rec(Id),
      write("Record #", Id, " deleted."), nl,
      ui_pause.
  delete_rec_by_str(_) :-
      write("Record ID not found."), nl,
      ui_pause.

  kb_browser_tui :-
      shiftwindow(3), clearwindow,
      all_disease_codes(Codes),
      write(" --- KNOWLEDGE BASE BROWSER (Press any key to page) ---"), nl, nl,
      show_kb_page(Codes, 1),
      ui_pause.

  show_kb_page([], _) :- !.
  show_kb_page([Code|T], Cnt) :-
      get_disease(Code, Name, Cat, Acuity, MinPct, _, Workup, _, _), !,
      writef("  [%-4] %-33 (%-10 | %-9 | min %",
          Code, Name, Cat, Acuity, MinPct),
      write("%)"), nl,
      write("         Workup: ", Workup), nl,
      maybe_pause_page(Cnt, 7),
      C1 = Cnt + 1,
      show_kb_page(T, C1).
  show_kb_page([_|T], Cnt) :-
      show_kb_page(T, Cnt).

  search_by_symptom_tui :-
      shiftwindow(3), clearwindow,
      write(" --- SEARCH CONDITIONS BY SYMPTOM ---"), nl, nl,
      write("Examples: fever, high_fever, cough, chest_pain, rash, jaundice, eye_pain"), nl,
      write("Enter symptom symbol: "),
      readln(Raw),
      skip_ws(Raw, S1),
      upper_lower(S1, SLow),
      run_sym_search(SLow),
      ui_pause.

  run_sym_search(SLow) :-
      find_sym_by_name(SLow, Sym, Prompt), !,
      nl, write("Symptom: ", Sym, " - ", Prompt), nl, nl,
      all_disease_codes(Codes),
      find_codes_for_sym(Codes, Sym, Matches),
      show_matching_codes(Matches).
  run_sym_search(SLow) :-
      nl, write("Symptom '", SLow, "' not found in KB."), nl.

  find_codes_for_sym([], _, []) :- !.
  find_codes_for_sym([C|T], Sym, [C|Rest]) :-
      get_disease(C, _, _, _, _, Sw, _, _, _),
      sw_has_sym(Sym, Sw), !,
      find_codes_for_sym(T, Sym, Rest).
  find_codes_for_sym([_|T], Sym, Rest) :-
      find_codes_for_sym(T, Sym, Rest).

  show_matching_codes([]) :- !,
      write("  No conditions reference that symptom."), nl.
  show_matching_codes([C|T]) :-
      get_disease(C, Name, Cat, Acuity, _, _, _, _, _), !,
      write("  - [", C, "] ", Name, " (", Cat, ", ", Acuity, ")"), nl,
      show_matching_codes(T).
  show_matching_codes([_|T]) :-
      show_matching_codes(T).

  add_rule_tui :-
      shiftwindow(3), clearwindow,
      write(" --- ADD CUSTOM CLINICAL RULE TO KNOWLEDGE BASE ---"), nl, nl,
      ask_str_default("Short Code (e.g. STREP): ", "CUST", CodeRaw),
      upper_lower(CodeRaw, CodeLow), upper_lower(Code, CodeLow),
      ask_str_default("Condition Name: ", "Custom Condition", Name),
      ask_str_default("Category (respiratory/gi/infectious/etc): ", "general", Cat),
      ask_str_default("Acuity (emergency/urgent/clinic/selfcare): ", "clinic", Acuity),
      write("Enter space-separated symptom symbols (e.g. fever sore_throat cough): "),
      readln(SymLine),
      split_ws_tokens(SymLine, Toks),
      parse_sw_tokens(Toks, SwList),
      finish_add_rule(Code, Name, Cat, Acuity, SwList),
      ui_pause.

  finish_add_rule(_, _, _, _, []) :- !,
      nl, write("No valid symptom symbols provided. Cancelled."), nl.
  finish_add_rule(Code, Name, Cat, Acuity, SwList) :-
      ask_str_default("Recommended Workup: ", "Clinical exam by physician.", Workup),
      ask_str_default("Care Advice: ", "Consult clinician for evaluation.", Advice),
      ask_str_default("Safety Precaution: ", "Seek urgent care if symptoms worsen.", Contra),
      add_custom_kb_disease(Code, Name, Cat, Acuity, 35, SwList, Workup, Advice, Contra),
      nl, write("Saved rule [", Code, "] ", Name, " to MEDKB.DBA!"), nl.

  parse_sw_tokens([], []) :- !.
  parse_sw_tokens([H|T], [maj(Sym, 3)|Rest]) :-
      upper_lower(H, HLow),
      find_sym_by_name(HLow, Sym, _), !,
      parse_sw_tokens(T, Rest).
  parse_sw_tokens([_|T], Rest) :-
      parse_sw_tokens(T, Rest).

  about_tui :-
      shiftwindow(3), clearwindow,
      write(" --- ABOUT MEDCHECK 2.0 (TURBO PROLOG EXPERT SYSTEM) ---"), nl, nl,
      write(" Architecture : Modular Turbo Prolog 2.0 (MEDDOMS/KB/ENG/REC/UI)"), nl,
      write(" Knowledge    : 42 Clinical Symptoms across 8 Organ Systems,"), nl,
      write("                32 Conditions with Hallmark/Major/Supporting weights"), nl,
      write(" Reasoning    : Adaptive screening + early red-flag interrupts +"), nl,
      write("                risk/duration modifiers + drug safety alerts"), nl,
      write(" Persistence  : MEDPAT.DBA (consults), MEDKB.DBA (rules), RPT*.TXT"), nl,
      write(" Batch CLI    : MEDCHECK.EXE -batch <cases.in> <results.out>"), nl, nl,
      write(" DISCLAIMER   : Clinical decision-support prototype. NOT a substitute"), nl,
      write("                for licensed medical diagnosis or emergency care."), nl,
      ui_pause.

/* ----------------------- BATCH CLI MODE ------------------------ */

  run_batch(InFile, OutFile, SaveFlag) :-
      clear_case,
      set_patient("Batch Patient", 30, 'M', 'N', d1_3, gradual),
      trap(openread(infile, InFile), E1, batch_err(E1)),
      trap(openwrite(outfile, OutFile), E2, batch_err(E2)),
      readdevice(infile),
      writedevice(outfile),
      batch_read_lines("CASE", "Default", SaveFlag),
      readdevice(keyboard),
      writedevice(screen),
      closefile(infile),
      closefile(outfile), !.
  run_batch(_, _, _) :-
      readdevice(keyboard),
      writedevice(screen),
      write("MEDCHECK batch mode failed (check input/output paths)."), nl,
      exit(1).

  run_del_rec(IdStr) :-
      str_int(IdStr, Id),
      delete_consult_rec(Id), !.
  run_del_rec(_).

  batch_err(E) :-
      readdevice(keyboard),
      writedevice(screen),
      write("Batch file I/O error code: ", E), nl,
      fail.

  batch_read_lines(CurId, CurLbl, SaveFlag) :-
      not(eof(infile)), !,
      readln(Line),
      batch_process_line(Line, CurId, CurLbl, SaveFlag, NextId, NextLbl),
      batch_read_lines(NextId, NextLbl, SaveFlag).
  batch_read_lines(_, _, _).

  batch_process_line(Line, CurId, CurLbl, SaveFlag, NextId, NextLbl) :-
      split_ws_tokens(Line, Toks),
      batch_exec_toks(Toks, CurId, CurLbl, SaveFlag, NextId, NextLbl).

  batch_exec_toks([], Id, Lbl, _, Id, Lbl) :- !.
  batch_exec_toks(["#"|_], Id, Lbl, _, Id, Lbl) :- !.
  batch_exec_toks(["CASE", Id|Rest], _, _, _, Id, Lbl) :- !,
      clear_case,
      set_patient("Batch Patient", 30, 'M', 'N', d1_3, gradual),
      join_tail_words(Rest, Lbl).
  batch_exec_toks(["NAME"|Rest], Id, Lbl, _, Id, Lbl) :- !,
      join_tail_words(Rest, Nm),
      pat_info(_, Age, Sex, Preg, Dur, Onset), !,
      set_patient(Nm, Age, Sex, Preg, Dur, Onset).
  batch_exec_toks(["AGE", AgeStr|_], Id, Lbl, _, Id, Lbl) :-
      str_int(AgeStr, Age), !,
      pat_info(Nm, _, Sex, Preg, Dur, Onset), !,
      set_patient(Nm, Age, Sex, Preg, Dur, Onset).
  batch_exec_toks(["SEX", SexStr|_], Id, Lbl, _, Id, Lbl) :-
      frontchar(SexStr, C, _), upper_char(C, U), !,
      pat_info(Nm, Age, _, Preg, Dur, Onset), !,
      set_patient(Nm, Age, U, Preg, Dur, Onset).
  batch_exec_toks(["PREGNANT", PStr|_], Id, Lbl, _, Id, Lbl) :-
      frontchar(PStr, C, _), upper_char(C, U), !,
      pat_info(Nm, Age, Sex, _, Dur, Onset), !,
      set_patient(Nm, Age, Sex, U, Dur, Onset).
  batch_exec_toks(["DURATION", DurStr|_], Id, Lbl, _, Id, Lbl) :- !,
      batch_map_dur(DurStr, Dur),
      pat_info(Nm, Age, Sex, Preg, _, Onset), !,
      set_patient(Nm, Age, Sex, Preg, Dur, Onset).
  batch_exec_toks(["ONSET", OnStr|_], Id, Lbl, _, Id, Lbl) :- !,
      batch_map_onset(OnStr, Onset),
      pat_info(Nm, Age, Sex, Preg, Dur, _), !,
      set_patient(Nm, Age, Sex, Preg, Dur, Onset).
  batch_exec_toks(["RISK"|Rest], Id, Lbl, _, Id, Lbl) :- !,
      batch_apply_risks(Rest).
  batch_exec_toks(["YES"|Rest], Id, Lbl, _, Id, Lbl) :- !,
      batch_apply_syms(Rest, yes).
  batch_exec_toks(["NO"|Rest], Id, Lbl, _, Id, Lbl) :- !,
      batch_apply_syms(Rest, no).
  batch_exec_toks(["UNK"|Rest], Id, Lbl, _, Id, Lbl) :- !,
      batch_apply_syms(Rest, unk).
  batch_exec_toks(["ENDCASE"|_], Id, Lbl, SaveFlag, Id, Lbl) :- !,
      evaluate_case,
      batch_maybe_save(SaveFlag),
      write_case_summary(Id, Lbl),
      nl.
  batch_exec_toks(_, Id, Lbl, _, Id, Lbl).

  batch_maybe_save(1) :- !,
      save_current_consult(RecId),
      write("Saved Record : #", RecId), nl.
  batch_maybe_save(_).

  batch_map_dur("lt24h", lt24h) :- !.
  batch_map_dur("d1_3", d1_3) :- !.
  batch_map_dur("d4_14", d4_14) :- !.
  batch_map_dur("gt14d", gt14d) :- !.
  batch_map_dur(_, d1_3).

  batch_map_onset("sudden", sudden) :- !.
  batch_map_onset(_, gradual).

  batch_apply_risks([]) :- !.
  batch_apply_risks([H|T]) :-
      add_risk(H),
      batch_apply_risks(T).

  batch_apply_syms([], _) :- !.
  batch_apply_syms([H|T], State) :-
      record_answer(H, State),
      batch_apply_syms(T, State).

  join_tail_words([], "") :- !.
  join_tail_words(L, Out) :-
      join_str_list(L, " ", Out).
