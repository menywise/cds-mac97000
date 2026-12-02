INSERT INTO public.socle_installation (version, niveau, installe_le, resume, detail, migration_reference)
VALUES ('1.26.0', 'mise_a_niveau', CURRENT_DATE,
  'Mise à niveau vers le socle 1.26.0.',
  'Mise à niveau en quelques lots : un script rassemble les blocs SQL d''une plage de versions.',
  '20261201120000_v1_26_0_mise_a_niveau_sql')
ON CONFLICT (version) DO NOTHING;
