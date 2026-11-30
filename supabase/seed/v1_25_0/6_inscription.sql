INSERT INTO public.socle_installation (version, niveau, installe_le, resume, detail, migration_reference)
VALUES ('1.25.0', 'mise_a_niveau', CURRENT_DATE,
  'Mise à niveau vers le socle 1.25.0.',
  'Contenu réservé aux membres : niveaux d''accès, texte protégé, offres et droits de lecture.',
  '20261129120000_v1_25_0_contenu_reserve')
ON CONFLICT (version) DO NOTHING;
