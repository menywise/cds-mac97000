INSERT INTO public.socle_installation (version, niveau, installe_le, resume, detail, migration_reference)
VALUES ('1.25.1', 'mise_a_niveau', CURRENT_DATE,
  'Mise à niveau vers le socle 1.25.1.',
  'Contenu réservé : achat d''un accès dans la boutique, fin du droit au remboursement.',
  '20261130120000_v1_25_1_acces_achat')
ON CONFLICT (version) DO NOTHING;
