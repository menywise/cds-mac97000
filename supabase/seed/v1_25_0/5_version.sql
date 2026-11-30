INSERT INTO public.socle_versions (version, niveau, publie_le, resume, detail, migration_reference)
VALUES ('1.25.0', 'brique', '2026-11-29',
  'Contenu réservé aux membres : niveaux d''accès, texte protégé, offres et droits de lecture.',
  'Un article est public, réservé aux membres ou réservé à une offre de lecture. Le texte réservé est rangé dans contenus_reserves et lu par texte_reserve() seulement : la recherche, le flux, le plan du site et le maillage ne le voient pas. peut_lire() : admin toujours, membre approuvé pour « membres », droit en cours pour une offre. Droits accordés et terminés par un admin, motif obligatoire ; fin à l''échéance et à la suppression du compte ; historique gardé.',
  '20261129120000_v1_25_0_contenu_reserve')
ON CONFLICT (version) DO NOTHING;
INSERT INTO public.site_settings (key, value)
VALUES ('socle', jsonb_build_object('version', '1.25.0', 'publie_le', '2026-11-29',
  'migration_reference', '20261129120000_v1_25_0_contenu_reserve'))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
WHERE string_to_array(coalesce(public.site_settings.value ->> 'version', '0.0.0'), '.')::int[]
      < string_to_array('1.25.0', '.')::int[];
