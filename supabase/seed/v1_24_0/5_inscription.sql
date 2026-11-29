INSERT INTO public.socle_installation (version, niveau, installe_le, resume, detail, migration_reference)
VALUES ('1.24.0', 'mise_a_niveau', CURRENT_DATE,
  'Mise à niveau vers le socle 1.24.0.',
  'Registre des règles éditoriales : force, sources, application et versions de chaque règle ; les manques citent leur règle.',
  '20261127120000_v1_24_0_regles_editoriales')
ON CONFLICT (version) DO NOTHING;
