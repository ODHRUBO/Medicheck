/*****************************************************************
  MEDDOMS.PRO - Global Domains, Databases & Cross-Module API
  Project  : MEDCHECK Clinical Triage & Differential Expert System
  Compiler : Borland Turbo Prolog 2.0 (Multi-Module .PRJ)
*****************************************************************/

GLOBAL DOMAINS
  file       = rptfile ; infile ; outfile ; kbfile
  sym        = symbol
  symlist    = sym*
  strlist    = string*
  intlist    = integer*
  row, col   = integer
  len, attr  = integer

  ans_state  = yes ; no ; unk
  sym_wt     = req(sym, integer) ; maj(sym, integer) ; sup(sym, integer)
  swlist     = sym_wt*
  rank_item  = r_match(integer, string) ; r_excl(string, string)
  ranklist   = rank_item*

  key        = cr ; esc ; break ; tab ; btab ; del ; bdel ; ctrlbdel ;
               ins ; end ; home ; fkey(integer) ; up ; down ; left ;
               right ; ctrlleft ; ctrlright ; ctrlend ; ctrlhome ;
               pgup ; pgdn ; ctrlpgup ; ctrlpgdn ; char(char) ; otherspec

GLOBAL DATABASE - kb
  kb_symptom(integer, sym, symbol, string, string, integer)
  kb_disease(string, string, string, string, integer, swlist, string, string, string)
  kb_meta(string)

GLOBAL DATABASE - patcase
  pat_info(string, integer, char, char, symbol, symbol)
  pat_risk(sym)
  pat_focus(sym)
  ans(sym, ans_state)
  auto_skipped(sym)
  case_triage(integer, string, string)
  case_flag(integer, string)
  case_alert(string)
  early_alert_shown(sym)

GLOBAL DATABASE - work
  cand_detail(string, string, string, string, integer, string, string, string, string, string, string, string)
  ruled_out(string, string)

GLOBAL DATABASE - patdb
  pat_seq(integer)
  consult_rec(integer, string, string, string, integer, char, string, string, string, integer, string, string, string)

GLOBAL PREDICATES
  /* Shared utilities & KB (MEDKB.PRO) */
  determ sym_member(sym, symlist) - (i,i)
  determ str_member(string, strlist) - (i,i)
  determ sw_has_sym(sym, swlist) - (i,i)
  determ join_str_list(strlist, string, string) - (i,i,o)
  determ join_sym_list(symlist, string, string) - (i,i,o)
  determ upper_char(char, char) - (i,o)
  determ pad2(integer, string) - (i,o)
  determ today_str(string) - (o)
  determ now_str(string) - (o)
  determ clamp_int(integer, integer, integer, integer) - (i,i,i,o)
  determ min_int(integer, integer, integer) - (i,i,o)
  determ max_int(integer, integer, integer) - (i,i,o)
  determ init_kb
  determ seed_kb
  determ save_kb
  determ reset_kb
  determ kb_disease_count(integer) - (o)
  determ kb_symptom_count(integer) - (o)
  determ str_list_len(strlist, integer) - (i,o)
  determ int_list_len(intlist, integer) - (i,o)
  determ all_disease_codes(strlist) - (o)
  determ all_symptom_ids(intlist) - (o)
  determ get_symptom_by_id(integer, sym, symbol, string, string, integer) - (i,o,o,o,o,o)
  determ get_symptom_by_sym(sym, integer, symbol, string, string, integer) - (i,o,o,o,o,o)
  determ find_sym_by_name(string, sym, string) - (i,o,o)
  determ get_disease(string, string, string, string, integer, swlist, string, string, string) - (i,o,o,o,o,o,o,o,o)
  determ get_disease_name(string, string) - (i,o)

  /* Clinical inference & triage engine (MEDENG.PRO) */
  determ clear_case
  determ set_patient(string, integer, char, char, symbol, symbol) - (i,i,i,i,i,i)
  determ add_risk(sym) - (i)
  determ add_focus(sym) - (i)
  determ record_answer(sym, ans_state) - (i,i)
  determ next_question(integer, integer, sym, string, string, string) - (i,o,o,o,o,o)
  determ check_early_emergency(sym, string) - (o,o)
  determ explain_why_sym(sym, string) - (i,o)
  determ evaluate_case
  determ get_positive_syms(symlist) - (o)
  determ get_risk_list(symlist) - (o)
  determ get_case_triage(integer, string, string) - (o,o,o)
  determ get_ranked_cands(ranklist) - (o)
  determ top_disease_summary(ranklist, string, integer) - (i,o,o)
  determ collect_flag_msgs(strlist) - (o)
  determ collect_alert_msgs(strlist) - (o)
  determ get_focus_sym_list(sym, symlist) - (i,o)

  /* Patient registry & report export (MEDREC.PRO) */
  determ init_patdb
  determ save_patdb
  determ save_current_consult(integer) - (o)
  determ get_all_rec_ids(intlist) - (o)
  determ get_consult_rec(integer, string, string, string, integer, char, string, string, string, integer, string, string, string) - (i,o,o,o,o,o,o,o,o,o,o,o,o)
  determ delete_consult_rec(integer) - (i)
  determ write_case_summary(string, string) - (i,i)
  determ write_cands_detail(ranklist, integer) - (i,i)
  determ write_str_bullets(strlist, string) - (i,i)
  determ write_ruled_out_count
  determ make_rpt_filename(integer, string) - (i,o)
  determ export_current_report(string) - (i)
  determ export_saved_record(integer, string) - (i,i)
  determ add_custom_kb_disease(string, string, string, string, integer, swlist, string, string, string) - (i,i,i,i,i,i,i,i,i)
  determ export_kb_to_file(string) - (i)

  /* Top-level UI & Batch CLI entry (MEDUI.PRO) */
  determ medcheck_main
