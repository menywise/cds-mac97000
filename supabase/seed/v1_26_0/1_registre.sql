SELECT public.registre_inscrire('script', 'scripts/mise-a-niveau-sql.mjs',
  'Mise à niveau en quelques lots : rassemble les blocs SQL d''une plage de versions, dans l''ordre, en lots prêts pour l''éditeur SQL, puis une requête qui compare chaque contrôle à sa valeur attendue. N''ouvre aucune base.',
  'Session d''agent ou administrateur qui met une installation à niveau (docs/MISE_A_NIVEAU.md)', 'en_service', CURRENT_DATE + 182, 'Socle 1.26.0, docs/MISE_A_NIVEAU.md');
