INSERT INTO public.socle_installation (version, niveau, installe_le, resume, detail, migration_reference)
VALUES ('1.24.1', 'mise_a_niveau', CURRENT_DATE,
  'Mise à niveau vers le socle 1.24.1.',
  'Une règle éditoriale imposée par un texte ne se retire plus.',
  '20261128120000_v1_24_1_regles_texte_fermees')
ON CONFLICT (version) DO NOTHING;
