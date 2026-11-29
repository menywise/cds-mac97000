-- Socle 1.24.1 — une règle éditoriale imposée par un texte ne se retire pas (décision du
-- propriétaire, 29/11/2026). Elle ne s'assouplissait déjà pas (1.24.0).
-- 1. Une règle de texte déjà retirée repasse en vigueur ; la contrainte exige qu'une règle de texte
--    reste en vigueur.
-- 2. Version 1.24.1 (correctif).
-- Rejouable sans danger. Écrit pour l'éditeur SQL de Lovable : ni antislash ni point d'interrogation,
-- aucune ligne vide dans une instruction.

-- 1. Règles de texte fermées ---------------------------------------------------------------------
UPDATE public.regles_editoriales SET statut = 'en_vigueur', assouplissement = ''
WHERE force = 'texte' AND statut = 'retiree';
ALTER TABLE public.regles_editoriales DROP CONSTRAINT IF EXISTS regles_editoriales_texte_ferme;
ALTER TABLE public.regles_editoriales ADD CONSTRAINT regles_editoriales_texte_ferme
  CHECK (force <> 'texte' OR statut = 'en_vigueur');

-- 2. Version -------------------------------------------------------------------------------------
INSERT INTO public.socle_versions (version, niveau, publie_le, resume, detail, migration_reference)
VALUES ('1.24.1', 'correctif', '2026-11-29',
  'Une règle éditoriale imposée par un texte ne se retire pas.',
  'Une règle de force texte reste en vigueur : elle ne s''assouplit pas (1.24.0) et ne se retire plus. Une règle de texte déjà retirée repasse en vigueur. Décision du propriétaire du 29/11/2026.',
  '20261128120000_v1_24_1_regles_texte_fermees')
ON CONFLICT (version) DO NOTHING;
INSERT INTO public.site_settings (key, value)
VALUES ('socle', jsonb_build_object('version', '1.24.1', 'publie_le', '2026-11-29',
  'migration_reference', '20261128120000_v1_24_1_regles_texte_fermees'))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
WHERE string_to_array(coalesce(public.site_settings.value ->> 'version', '0.0.0'), '.')::int[]
      < string_to_array('1.24.1', '.')::int[];
