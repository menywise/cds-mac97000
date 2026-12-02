INSERT INTO public.socle_versions (version, niveau, publie_le, resume, detail, migration_reference)
VALUES ('1.26.0', 'brique', '2026-12-02',
  'Mise à niveau en quelques lots : un script rassemble les blocs SQL d''une plage de versions.',
  'Code seul : scripts/mise-a-niveau-sql.mjs. Les blocs de supabase/seed d''une plage de versions, dans l''ordre, en lots de 40 Ko au plus (un bloc ALTER TYPE ... ADD VALUE passe seul), pour le socle ou pour une installation ; puis une ou deux requêtes de contrôle qui comparent chaque valeur mesurée à la valeur attendue du LISEZMOI de sa version. Le script écrit des fichiers et n''ouvre aucune base. Méthode : docs/MISE_A_NIVEAU.md.',
  '20261201120000_v1_26_0_mise_a_niveau_sql')
ON CONFLICT (version) DO NOTHING;
INSERT INTO public.site_settings (key, value)
VALUES ('socle', jsonb_build_object('version', '1.26.0', 'publie_le', '2026-12-02',
  'migration_reference', '20261201120000_v1_26_0_mise_a_niveau_sql'))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
WHERE string_to_array(coalesce(public.site_settings.value ->> 'version', '0.0.0'), '.')::int[]
      < string_to_array('1.26.0', '.')::int[];
