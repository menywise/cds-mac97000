INSERT INTO public.socle_versions (version, niveau, publie_le, resume, detail, migration_reference)
VALUES ('1.25.1', 'brique', '2026-11-29',
  'Contenu réservé : achat d''un accès dans la boutique, fin du droit au remboursement.',
  'Nouveau genre de produit « acces » : il ouvre une offre de lecture, pour une durée facultative (duree_jours). Il n''exige pas de fichier ; la renonciation au droit de rétractation est recueillie comme pour un fichier. Commande payée : un droit de lecture d''origine « achat » naît, relié à la commande. Commande remboursée : ce droit se termine (motif « remboursement »), l''historique reste. Un accès ouvert sans fin ne se rachète pas.',
  '20261130120000_v1_25_1_acces_achat')
ON CONFLICT (version) DO NOTHING;
INSERT INTO public.site_settings (key, value)
VALUES ('socle', jsonb_build_object('version', '1.25.1', 'publie_le', '2026-11-29',
  'migration_reference', '20261130120000_v1_25_1_acces_achat'))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
WHERE string_to_array(coalesce(public.site_settings.value ->> 'version', '0.0.0'), '.')::int[]
      < string_to_array('1.25.1', '.')::int[];
