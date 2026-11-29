INSERT INTO public.socle_versions (version, niveau, publie_le, resume, detail, migration_reference)
VALUES ('1.24.0', 'brique', '2026-11-29',
  'Registre des règles éditoriales : chaque règle dit sa force, sa source, son application et ses versions.',
  'Tables regles_editoriales, regles_editoriales_sources et regles_editoriales_versions ; 55 règles génériques du socle (ED-001 à ED-055) avec leurs sources datées. Une règle change par changer_regle(), motif obligatoire ; une règle imposée par un texte ne s''assouplit pas ; une règle du socle ne se réécrit pas dans une installation. Chaque manque avant publication cite sa règle ; un réglage exiger ne se désactive qu''après assouplissement de sa règle. Onglet Règles du poste éditorial.',
  '20261127120000_v1_24_0_regles_editoriales')
ON CONFLICT (version) DO NOTHING;
INSERT INTO public.site_settings (key, value)
VALUES ('socle', jsonb_build_object('version', '1.24.0', 'publie_le', '2026-11-29',
  'migration_reference', '20261127120000_v1_24_0_regles_editoriales'))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
WHERE string_to_array(coalesce(public.site_settings.value ->> 'version', '0.0.0'), '.')::int[]
      < string_to_array('1.24.0', '.')::int[];
