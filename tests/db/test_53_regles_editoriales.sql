-- Socle 1.24.0 : registre des règles éditoriales. Preuves, chacune avec sa contre-épreuve :
--   1. la règle se protège elle-même : code, énoncé, force, justification, assouplissement, sources ;
--      elle change par changer_regle(), avec motif, et chaque changement écrit une version ;
--      une règle du socle ne se réécrit pas, elle s'assouplit ou se retire ; le rédacteur lit, l'admin
--      seul agit ; membre et visiteur ne lisent rien.
\set ON_ERROR_STOP 1
\i tests/db/_helpers.sql
BEGIN;
SET client_min_messages = warning;
-- a1 : admin · a2 : rédacteur · a3 : membre
INSERT INTO auth.users (id, email) VALUES
  ('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr'),
  ('00000000-0000-0000-0000-0000000000a2', 'redacteur@test.fr'),
  ('00000000-0000-0000-0000-0000000000a3', 'membre@test.fr');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.bootstrap_current_user('Administrateur');
SELECT public.admin_set_editor('00000000-0000-0000-0000-0000000000a2', true);
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a3', 'membre@test.fr');
SELECT public.bootstrap_current_user('Membre');
RESET ROLE;

-- 2. Règles de départ du socle -----------------------------------------------------------------------
DO $$ BEGIN
  IF (SELECT count(*) FROM public.regles_editoriales) <> 55 THEN
    RAISE EXCEPTION '55 règles de départ attendues, % trouvées', (SELECT count(*) FROM public.regles_editoriales); END IF;
  IF EXISTS (SELECT 1 FROM public.regles_editoriales WHERE portee <> 'socle') THEN RAISE EXCEPTION 'règle de départ hors socle'; END IF;
  IF EXISTS (SELECT 1 FROM public.regles_sans_source()) THEN
    RAISE EXCEPTION 'règles sans source : %', (SELECT string_agg(code, ', ') FROM public.regles_sans_source()); END IF;
  IF (SELECT count(*) FROM public.regles_editoriales WHERE force = 'texte'
      AND code IN ('ED-005', 'ED-015', 'ED-017', 'ED-018', 'ED-021', 'ED-032', 'ED-055')) <> 7 THEN
    RAISE EXCEPTION 'forces texte attendues'; END IF;
  IF EXISTS (SELECT 1 FROM public.regles_editoriales WHERE a_revoir_le <> '2027-11-29') THEN RAISE EXCEPTION 'date à revoir'; END IF;
  IF (SELECT count(*) FROM public.regles_editoriales_versions WHERE version = 1) <> 55 THEN RAISE EXCEPTION 'versions de création'; END IF;
END $$;
-- Rejeu : un choix local reste.
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.changer_regle('ED-019', '{"statut": "assouplie", "assouplissement": "Site sans temps fort saisonnier."}', 'Choix de l''installation');
RESET ROLE;
\i supabase/seed/v1_24_0/2_regles.sql
DO $$ BEGIN
  IF (SELECT statut || version FROM public.regles_editoriales WHERE code = 'ED-019') <> 'assouplie2' THEN
    RAISE EXCEPTION 'rejeu : le choix local doit rester'; END IF;
END $$;

-- 3. Liens avec les manques et les réglages ----------------------------------------------------------
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM public.regles_manquantes()) THEN
    RAISE EXCEPTION 'manques ou réglages sans règle : %', (SELECT string_agg(nature || ':' || valeur, ', ') FROM public.regles_manquantes()); END IF;
  IF public.regle_du_code('sources') <> 'ED-003' OR public.regle_du_code('titre') <> 'ED-044' THEN RAISE EXCEPTION 'regle_du_code'; END IF;
  -- Réglage à faux par défaut : la règle part assouplie.
  IF (SELECT statut FROM public.regles_editoriales WHERE code = 'ED-048') <> 'assouplie' THEN RAISE EXCEPTION 'ED-048 assouplie par défaut'; END IF;
END $$;
-- Un manque cite sa règle.
INSERT INTO public.contenus_publics (id, slug, titre, description, chapo, corps, sources, auteur_fonction) VALUES
  ('00000000-0000-0000-0000-0000000000c1', 'article-sans-source', 'Un article qui n''a pas de source',
   'Un article d''essai pour vérifier que le manque de source cite le code de sa règle éditoriale.',
   'Chapô', 'Texte.', '', 'Rédactrice');
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.manques_contenu((SELECT c FROM public.contenus_publics c WHERE id = '00000000-0000-0000-0000-0000000000c1'))
                 WHERE code = 'sources' AND message LIKE '% Règle ED-003.') THEN
    RAISE EXCEPTION 'le manque sources ne cite pas ED-003'; END IF;
END $$;
-- Un réglage ne se désactive qu'après l'assouplissement de sa règle.
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT pg_temp.expect_error($$UPDATE public.site_settings SET value = value || '{"exiger_sources": false}' WHERE key = 'editorial'$$, 'réglage désactivé sans assouplir la règle');
SELECT public.changer_regle('ED-003', '{"statut": "assouplie", "assouplissement": "Site de recettes sans sources externes."}', 'Choix de l''installation');
UPDATE public.site_settings SET value = value || '{"exiger_sources": false}' WHERE key = 'editorial';
RESET ROLE;
-- Un code de manque sans règle est signalé (contre-épreuve).
UPDATE public.regles_editoriales SET codes_manque = '{}' WHERE code = 'ED-045';
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.regles_manquantes() WHERE nature = 'code_manque' AND valeur = 'corps') THEN
    RAISE EXCEPTION 'code corps sans règle non signalé'; END IF;
END $$;
UPDATE public.regles_editoriales SET codes_manque = '{corps}' WHERE code = 'ED-045';
-- Installation dont un réglage était déjà à faux avant la 1.24.0 : la migration passe, la règle part assouplie.
UPDATE public.site_settings SET value = value || '{"exiger_relecture": false}' WHERE key = 'editorial';
SELECT public.aligner_regles_reglages();
DO $$ BEGIN
  IF (SELECT statut FROM public.regles_editoriales WHERE code = 'ED-043') <> 'assouplie' THEN RAISE EXCEPTION 'ED-043 assouplie par alignement'; END IF;
  IF (SELECT motif FROM public.regles_editoriales_versions WHERE regle_code = 'ED-043' ORDER BY version DESC LIMIT 1)
     <> 'Réglage antérieur à la version 1.24.0' THEN RAISE EXCEPTION 'motif de l''alignement'; END IF;
END $$;

-- 3 bis. Corrections de la relecture --------------------------------------------------------------
-- (R1) Un vrai nouveau code de manque, ajouté plus tard sans règle, est signalé.
CREATE OR REPLACE FUNCTION public.manques_contenu_sans_regle(_c public.contenus_publics)
RETURNS TABLE (code text, message text) LANGUAGE plpgsql STABLE AS $f$
BEGIN
  code := 'image'; message := 'Image manquante.'; RETURN NEXT;
END;
$f$;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.regles_manquantes() WHERE nature = 'code_manque' AND valeur = 'image') THEN
    RAISE EXCEPTION 'nouveau code de manque sans règle non signalé'; END IF;
END $$;
-- (R2) Une règle ne repasse pas « En vigueur » tant que son réglage est désactivé ; un enregistrement
-- des réglages qui ne touche pas à ce réglage passe (upsert).
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-003', '{"statut": "en_vigueur", "assouplissement": ""}', 'motif')$$, 'en vigueur avec réglage éteint');
INSERT INTO public.site_settings (key, value)
VALUES ('editorial', (SELECT value FROM public.site_settings WHERE key = 'editorial') || '{"avertissement": "Texte modifié."}')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
-- (R3) Un contrôle de base sans réglage ne s'assouplit ni ne se retire ; une règle retirée n'est plus citée.
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-046', '{"statut": "retiree"}', 'motif')$$, 'contrôle de base retiré');
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-046', '{"statut": "assouplie", "assouplissement": "x"}', 'motif')$$, 'contrôle de base assoupli');
SELECT public.changer_regle('ED-019', '{"statut": "retiree"}', 'Essai');
RESET ROLE;
UPDATE public.regles_editoriales SET codes_manque = '{essai_retire}' WHERE code = 'ED-019';
DO $$ BEGIN
  IF public.regle_du_code('essai_retire') IS NOT NULL THEN RAISE EXCEPTION 'règle retirée encore citée'; END IF;
END $$;

-- 1. La règle se protège ----------------------------------------------------------------------------
-- Opération serveur (comme une migration) : règles d'essai du socle et d'un projet.
INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le)
VALUES ('ED-901', 'sources', 'Une règle d''essai de pratique, avec sa source nommée.', 'pratique', 'aucune', 'socle', current_date + 365);
INSERT INTO public.regles_editoriales_sources (regle_code, intitule, nature, consultee_le, lue_en_entier)
VALUES ('ED-901', 'Ouvrage de méthode d''essai', 'ouvrage', current_date, false);
INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le)
VALUES ('ED-902', 'transparence', 'Une règle d''essai imposée par un texte de loi.', 'texte', 'aucune', 'socle', current_date + 365);
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le)
  VALUES ('ED-903', 'gouvernance', 'Une règle sans source et sans justification écrite.', 'sans_source', 'aucune', 'socle', current_date)$$, 'sans source sans justification');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le)
  VALUES ('X-1', 'gouvernance', 'Une règle au code hors du format attendu.', 'pratique', 'aucune', 'socle', current_date)$$, 'code hors format');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le)
  VALUES ('ED-904', 'gouvernance', 'Trop court', 'pratique', 'aucune', 'socle', current_date)$$, 'énoncé trop court');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le, statut)
  VALUES ('ED-905', 'gouvernance', 'Une règle assouplie sans dire pourquoi elle l''est.', 'pratique', 'aucune', 'socle', current_date, 'assouplie')$$, 'assouplie sans assouplissement');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le, statut, assouplissement)
  VALUES ('ED-906', 'transparence', 'Une règle imposée par un texte et pourtant assouplie.', 'texte', 'aucune', 'socle', current_date, 'assouplie', 'essai')$$, 'texte assouplie');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales_sources (regle_code, intitule, nature, lue_en_entier)
  VALUES ('ED-901', 'Source sans date', 'ouvrage', true)$$, 'source sans date de consultation');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales_sources (regle_code, intitule, nature, adresse, consultee_le, lue_en_entier)
  VALUES ('ED-901', 'Source en clair', 'ouvrage', 'http://exemple.fr', current_date, true)$$, 'source non https');
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.regles_sans_source() WHERE code = 'ED-902') THEN RAISE EXCEPTION 'ED-902 sans source non signalée'; END IF;
  IF EXISTS (SELECT 1 FROM public.regles_sans_source() WHERE code = 'ED-901') THEN RAISE EXCEPTION 'ED-901 a sa source'; END IF;
  IF (SELECT count(*) FROM public.regles_editoriales_versions WHERE regle_code = 'ED-901') <> 1 THEN RAISE EXCEPTION 'version de création'; END IF;
END $$;
INSERT INTO public.regles_editoriales_sources (regle_code, intitule, nature, consultee_le, lue_en_entier)
VALUES ('ED-902', 'Loi d''essai, article 1', 'loi', current_date, false);

-- Rédacteur : lit, n'agit pas.
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a2', 'redacteur@test.fr');
DO $$ BEGIN
  IF (SELECT count(*) FROM public.regles_editoriales WHERE code IN ('ED-901', 'ED-902')) <> 2 THEN RAISE EXCEPTION 'rédacteur ne lit pas'; END IF;
  IF (SELECT count(*) FROM public.regles_editoriales_sources WHERE regle_code = 'ED-901') <> 1 THEN RAISE EXCEPTION 'rédacteur ne lit pas les sources'; END IF;
END $$;
SELECT pg_temp.expect_error($$UPDATE public.regles_editoriales SET a_revoir_le = current_date WHERE code = 'ED-901'$$, 'rédacteur écrit directement');
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-901', '{"statut": "assouplie", "assouplissement": "essai"}', 'motif')$$, 'rédacteur assouplit');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le, justification)
  VALUES ('ED-P-001', 'gouvernance', 'Une règle de projet écrite par un rédacteur.', 'sans_source', 'aucune', 'projet', current_date, 'essai')$$, 'rédacteur ajoute');

-- Membre et visiteur : rien.
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a3', 'membre@test.fr');
DO $$ BEGIN
  IF (SELECT count(*) FROM public.regles_editoriales) <> 0 THEN RAISE EXCEPTION 'membre lit les règles'; END IF;
END $$;
SELECT pg_temp.as_anon();
SELECT pg_temp.expect_error($$SELECT count(*) FROM public.regles_editoriales$$, 'visiteur lit les règles');
RESET ROLE;

-- Admin : motif obligatoire, version écrite, règle du socle non réécrite.
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-901', '{"a_revoir_le": "2030-01-01"}', '')$$, 'changement sans motif');
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-901', '{"enonce": "Un énoncé du socle réécrit par une installation."}', 'motif')$$, 'socle réécrit');
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-902', '{"statut": "assouplie", "assouplissement": "essai"}', 'motif')$$, 'texte assouplie par admin');
DO $$ BEGIN
  IF public.changer_regle('ED-901', '{"statut": "assouplie", "assouplissement": "Pas utile pour ce site."}', 'Choix de l''installation') <> 2 THEN
    RAISE EXCEPTION 'version 2 attendue'; END IF;
  IF (SELECT motif FROM public.regles_editoriales_versions WHERE regle_code = 'ED-901' AND version = 2) <> 'Choix de l''installation' THEN
    RAISE EXCEPTION 'motif de la version'; END IF;
END $$;
INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le, justification)
VALUES ('ED-P-001', 'gouvernance', 'Une règle propre au projet, écrite par l''admin.', 'sans_source', 'aucune', 'projet', current_date + 30, 'Choix du projet.');
SELECT pg_temp.expect_error($$INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, portee, a_revoir_le, justification)
  VALUES ('ED-907', 'gouvernance', 'Une règle du socle ajoutée par une installation.', 'sans_source', 'aucune', 'socle', current_date, 'essai')$$, 'admin ajoute une règle du socle');
DO $$ BEGIN
  IF public.changer_regle('ED-P-001', '{"enonce": "Une règle propre au projet, réécrite par l''admin."}', 'Précision') <> 2 THEN
    RAISE EXCEPTION 'règle de projet réécrite'; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
  IF public.regle_libelle_statut('en_vigueur', current_date - 1) <> 'À revoir' THEN RAISE EXCEPTION 'libellé à revoir'; END IF;
  IF public.regle_libelle_statut('assouplie', current_date + 30) <> 'Assouplie' THEN RAISE EXCEPTION 'libellé assouplie'; END IF;
  IF public.regle_libelle_statut('retiree', current_date - 1) <> 'Retirée' THEN RAISE EXCEPTION 'libellé retirée'; END IF;
  IF public.regle_libelle_statut('en_vigueur', current_date + 1) <> 'En vigueur' THEN RAISE EXCEPTION 'libellé en vigueur'; END IF;
END $$;
DELETE FROM public.regles_editoriales WHERE code IN ('ED-901', 'ED-902', 'ED-P-001');

-- 4. Version ------------------------------------------------------------------------------------------
DO $$ BEGIN
  IF (SELECT count(*) FROM public.socle_versions WHERE version = '1.24.0' AND niveau = 'brique') <> 1 THEN RAISE EXCEPTION 'version 1.24.0 publiée'; END IF;
  IF (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') <> '1.24.0' THEN RAISE EXCEPTION 'réglage socle 1.24.0'; END IF;
END $$;

ROLLBACK;
