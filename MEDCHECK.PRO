/*****************************************************************
  MEDCHECK - Clinical Triage & Differential Diagnosis Expert System
  Language : Borland Turbo Prolog 2.0 (Multi-Module Project)
  Project  : MEDCHECK.PRJ -> medcheck + medkb + medeng + medrec + medui
*****************************************************************/

project "medcheck"
check_determ
code = 2500

include "meddoms.pro"

goal
    medcheck_main.
