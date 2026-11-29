-- Socle 1.24.1 : une règle imposée par un texte ne se retire pas (décision du propriétaire,
-- 29/11/2026), pas plus qu'elle ne s'assouplit. Preuve et contre-épreuve.
\set ON_ERROR_STOP 1
\i tests/db/_helpers.sql
BEGIN;
SET client_min_messages = warning;
INSERT INTO auth.users (id, email) VALUES ('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.bootstrap_current_user('Administrateur');
SELECT pg_temp.expect_error($$SELECT public.changer_regle('ED-015', '{"statut": "retiree"}', 'motif')$$, 'règle de texte retirée');
-- Contre-épreuve : une règle de pratique se retire.
SELECT public.changer_regle('ED-019', '{"statut": "retiree"}', 'Site sans temps fort');
RESET ROLE;
SELECT pg_temp.expect_error($$UPDATE public.regles_editoriales SET statut = 'retiree' WHERE code = 'ED-015'$$, 'règle de texte retirée par le serveur');
DO $$ BEGIN
  IF (SELECT statut FROM public.regles_editoriales WHERE code = 'ED-019') <> 'retiree' THEN RAISE EXCEPTION 'pratique retirée'; END IF;
  IF (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') <> '1.24.1' THEN RAISE EXCEPTION 'réglage socle'; END IF;
  IF (SELECT count(*) FROM public.socle_versions WHERE version = '1.24.1' AND niveau = 'correctif') <> 1 THEN RAISE EXCEPTION 'version 1.24.1'; END IF;
END $$;
ROLLBACK;
