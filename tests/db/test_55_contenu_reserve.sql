-- Socle 1.25.0 : contenu réservé aux membres. Preuves, chacune avec sa contre-épreuve :
--   1. le texte d'un contenu réservé est rangé à part ; la ligne publique n'en garde rien ; il revient
--      quand le contenu repasse public ;
--   2. peut_lire() et texte_reserve() : visiteur, compte sans rôle, membre, droit sur l'offre, droit
--      échu, droit terminé, rédacteur, admin ;
--   3. aucune fuite : requête directe refusée, recherche du site et des articles sans le texte ;
--   4. les manques avant publication voient le texte réservé ;
--   5. fins de droit : retrait (motif obligatoire), échéance, compte supprimé ; historique gardé ;
--   6. version 1.25.0.
\set ON_ERROR_STOP 1
\i tests/db/_helpers.sql
BEGIN;
SET client_min_messages = warning;
-- a1 admin · a2 rédacteur · a3 membre · a4 abonné de l'offre · a5 compte sans rôle
INSERT INTO auth.users (id, email) VALUES
  ('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr'),
  ('00000000-0000-0000-0000-0000000000a2', 'redacteur@test.fr'),
  ('00000000-0000-0000-0000-0000000000a3', 'membre@test.fr'),
  ('00000000-0000-0000-0000-0000000000a4', 'abonne@test.fr'),
  ('00000000-0000-0000-0000-0000000000a5', 'sansrole@test.fr');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.bootstrap_current_user('Administrateur');
SELECT public.admin_set_editor('00000000-0000-0000-0000-0000000000a2', true);
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a3', 'membre@test.fr');
SELECT public.bootstrap_current_user('Membre');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a4', 'abonne@test.fr');
SELECT public.bootstrap_current_user('Abonné');
RESET ROLE;
INSERT INTO public.profiles (id, email, full_name) VALUES ('00000000-0000-0000-0000-0000000000a5', 'sansrole@test.fr', 'Sans rôle')
ON CONFLICT (id) DO NOTHING;
DELETE FROM public.user_roles WHERE user_id IN ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000a5');

-- 1. Texte rangé à part ----------------------------------------------------------------------------
INSERT INTO public.offres_lecture (id, slug, nom, description) VALUES
  ('00000000-0000-0000-0000-0000000000f1', 'guides-pratiques', 'Guides pratiques', 'Les guides complets.');
INSERT INTO public.contenus_publics (id, slug, titre, description, chapo, corps, sources, auteur_fonction, statut, relu_le) VALUES
  ('00000000-0000-0000-0000-0000000000c1', 'guide-reserve', 'Un guide réservé aux membres du site',
   'Un guide d''essai réservé aux membres : la vitrine reste publique, le texte est rangé à part.',
   'Chapô public.', 'Texte secret zanzibar du guide.', 'Source — https://exemple.fr/s', 'Rédactrice', 'redaction', current_date),
  ('00000000-0000-0000-0000-0000000000c2', 'guide-offre', 'Un guide inclus dans une offre de lecture',
   'Un guide d''essai réservé à une offre : seuls les comptes qui ont un droit sur l''offre le lisent.',
   'Chapô public.', 'Texte secret tombouctou de l''offre.', 'Source — https://exemple.fr/s', 'Rédactrice', 'redaction', current_date);
UPDATE public.contenus_publics SET acces = 'membres' WHERE id = '00000000-0000-0000-0000-0000000000c1';
UPDATE public.contenus_publics SET acces = 'offre', offre_id = '00000000-0000-0000-0000-0000000000f1' WHERE id = '00000000-0000-0000-0000-0000000000c2';
SELECT pg_temp.expect_error($$UPDATE public.contenus_publics SET acces = 'offre', offre_id = NULL WHERE id = '00000000-0000-0000-0000-0000000000c1'$$, 'offre sans offre');
DO $$ BEGIN
  IF (SELECT corps FROM public.contenus_publics WHERE id = '00000000-0000-0000-0000-0000000000c1') <> '' THEN RAISE EXCEPTION 'texte resté public'; END IF;
  IF (SELECT corps FROM public.contenus_reserves WHERE contenu_id = '00000000-0000-0000-0000-0000000000c1') <> 'Texte secret zanzibar du guide.' THEN
    RAISE EXCEPTION 'texte non rangé à part'; END IF;
END $$;
-- Un enregistrement sans texte ne vide pas le texte réservé ; un nouveau texte le remplace.
UPDATE public.contenus_publics SET titre = 'Un guide réservé aux membres, retitré' WHERE id = '00000000-0000-0000-0000-0000000000c1';
DO $$ BEGIN
  IF (SELECT corps FROM public.contenus_reserves WHERE contenu_id = '00000000-0000-0000-0000-0000000000c1') <> 'Texte secret zanzibar du guide.' THEN
    RAISE EXCEPTION 'texte réservé perdu'; END IF;
END $$;
-- Les manques voient le texte réservé : publication possible.
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM public.manques_publication('00000000-0000-0000-0000-0000000000c1') WHERE code = 'corps') THEN
    RAISE EXCEPTION 'manque « texte vide » sur un contenu réservé'; END IF;
END $$;
RESET ROLE;
UPDATE public.contenus_publics SET statut = 'publie' WHERE id IN ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000c2');

-- 2. Qui lit quoi --------------------------------------------------------------------------------
SELECT pg_temp.as_anon();
DO $$ BEGIN
  IF public.peut_lire('00000000-0000-0000-0000-0000000000c1') OR public.texte_reserve('00000000-0000-0000-0000-0000000000c1') IS NOT NULL THEN
    RAISE EXCEPTION 'visiteur lit un contenu réservé'; END IF;
  IF (SELECT acces FROM public.contenus_publics WHERE id = '00000000-0000-0000-0000-0000000000c1') <> 'membres' THEN RAISE EXCEPTION 'vitrine invisible'; END IF;
END $$;
SELECT pg_temp.expect_error($$SELECT corps FROM public.contenus_reserves$$, 'visiteur lit la table réservée');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a5', 'sansrole@test.fr');
DO $$ BEGIN
  IF public.peut_lire('00000000-0000-0000-0000-0000000000c1') THEN RAISE EXCEPTION 'compte sans rôle lit « membres »'; END IF;
END $$;
SELECT pg_temp.expect_error($$SELECT corps FROM public.contenus_reserves$$, 'compte connecté lit la table réservée');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a3', 'membre@test.fr');
DO $$ BEGIN
  IF public.texte_reserve('00000000-0000-0000-0000-0000000000c1') <> 'Texte secret zanzibar du guide.' THEN RAISE EXCEPTION 'membre ne lit pas « membres »'; END IF;
  IF public.peut_lire('00000000-0000-0000-0000-0000000000c2') THEN RAISE EXCEPTION 'membre lit une offre sans droit'; END IF;
END $$;
SELECT pg_temp.expect_error($$SELECT public.accorder_droit('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000f1', NULL)$$, 'membre accorde un droit');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
DO $$ BEGIN
  IF public.texte_reserve('00000000-0000-0000-0000-0000000000c2') IS NULL THEN RAISE EXCEPTION 'admin ne lit pas'; END IF;
END $$;
SELECT public.accorder_droit('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000f1', NULL);
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a4', 'abonne@test.fr');
DO $$ BEGIN
  IF public.texte_reserve('00000000-0000-0000-0000-0000000000c2') <> 'Texte secret tombouctou de l''offre.' THEN RAISE EXCEPTION 'droit sur l''offre ignoré'; END IF;
  IF NOT public.peut_lire('00000000-0000-0000-0000-0000000000c1') THEN RAISE EXCEPTION 'un droit en cours vaut accès « membres »'; END IF;
  IF (SELECT count(*) FROM public.mes_droits()) <> 1 THEN RAISE EXCEPTION 'mes droits'; END IF;
END $$;
SELECT pg_temp.expect_error($$UPDATE public.droits_lecture SET fin = now() + interval '10 years'$$, 'titulaire change son droit');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a2', 'redacteur@test.fr');
DO $$ BEGIN
  IF public.texte_reserve('00000000-0000-0000-0000-0000000000c2') IS NULL THEN RAISE EXCEPTION 'rédacteur ne lit pas le texte à éditer'; END IF;
END $$;
RESET ROLE;

-- 3. Aucune fuite par la recherche -----------------------------------------------------------------
SELECT pg_temp.as_anon();
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM public.search_site('zanzibar')) OR EXISTS (SELECT 1 FROM public.search_site('tombouctou')) THEN
    RAISE EXCEPTION 'la recherche du site trouve le texte réservé'; END IF;
END $$;
RESET ROLE;

-- 5. Fins de droit -----------------------------------------------------------------------------------
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT pg_temp.expect_error($$SELECT public.terminer_droit((SELECT id FROM public.droits_lecture WHERE user_id = '00000000-0000-0000-0000-0000000000a4'), '')$$, 'retrait sans motif');
SELECT public.terminer_droit((SELECT id FROM public.droits_lecture WHERE user_id = '00000000-0000-0000-0000-0000000000a4'), 'Fin de la collaboration');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a4', 'abonne@test.fr');
DO $$ BEGIN
  IF public.peut_lire('00000000-0000-0000-0000-0000000000c2') THEN RAISE EXCEPTION 'droit retiré encore actif'; END IF;
  IF (SELECT motif_fin FROM public.mes_droits()) <> 'retrait_admin' THEN RAISE EXCEPTION 'historique du retrait'; END IF;
END $$;
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.accorder_droit('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000f1', now() - interval '1 day');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a4', 'abonne@test.fr');
DO $$ BEGIN
  IF public.peut_lire('00000000-0000-0000-0000-0000000000c2') THEN RAISE EXCEPTION 'droit échu encore actif'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.mes_droits() WHERE motif_fin = 'echeance') THEN RAISE EXCEPTION 'échéance non lue'; END IF;
END $$;
RESET ROLE;
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.accorder_droit('00000000-0000-0000-0000-0000000000a4', NULL, NULL);
RESET ROLE;
DELETE FROM public.profiles WHERE id = '00000000-0000-0000-0000-0000000000a4';
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM public.droits_lecture WHERE fini_le IS NULL AND user_id = '00000000-0000-0000-0000-0000000000a4') THEN
    RAISE EXCEPTION 'droit encore ouvert après suppression du compte'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.droits_lecture WHERE motif_fin = 'compte_supprime') THEN RAISE EXCEPTION 'trace de la suppression'; END IF;
  IF (SELECT count(*) FROM public.droits_lecture) <> 3 THEN RAISE EXCEPTION 'historique effacé'; END IF;
END $$;

-- 1 bis. Retour au public : le texte revient.
UPDATE public.contenus_publics SET acces = 'public' WHERE id = '00000000-0000-0000-0000-0000000000c1';
DO $$ BEGIN
  IF (SELECT corps FROM public.contenus_publics WHERE id = '00000000-0000-0000-0000-0000000000c1') <> 'Texte secret zanzibar du guide.' THEN
    RAISE EXCEPTION 'texte non revenu'; END IF;
  IF EXISTS (SELECT 1 FROM public.contenus_reserves WHERE contenu_id = '00000000-0000-0000-0000-0000000000c1') THEN RAISE EXCEPTION 'copie réservée restée'; END IF;
  IF (SELECT application FROM public.regles_editoriales WHERE code = 'ED-042') <> 'rappel' THEN RAISE EXCEPTION 'ED-042 outillée'; END IF;
END $$;
-- 6. Version.
DO $$ BEGIN
  IF (SELECT count(*) FROM public.socle_versions WHERE version = '1.25.0' AND niveau = 'brique') <> 1 THEN RAISE EXCEPTION 'version 1.25.0'; END IF;
END $$;
ROLLBACK;
