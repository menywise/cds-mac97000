\set ON_ERROR_STOP 1
\i tests/db/_helpers.sql
BEGIN;
-- Socle 1.1.0 : registre des versions du socle et registre de l'installation (historique jusqu'à 1.26.0). Lecture réservée aux
-- administrateurs (socle 1.16.1), aucune écriture depuis un compte ; réglage « socle » jamais revu à la baisse.
INSERT INTO auth.users (id, email) VALUES
  ('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr'),
  ('00000000-0000-0000-0000-0000000000a2', 'membre@test.fr');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.bootstrap_current_user('Administrateur');
RESET ROLE;

-- 1. Historique écrit par la migration -----------------------------------------------------------------
DO $$ BEGIN
  IF (SELECT string_agg(version || ':' || niveau, ',' ORDER BY string_to_array(version, '.')::int[]) FROM public.socle_versions)
     <> '1.0.0:initial,1.1.0:brique,1.2.0:brique,1.3.0:brique,1.4.0:brique,1.4.1:correctif,1.5.0:brique,1.6.0:brique,1.6.1:correctif,1.7.0:brique,1.8.0:brique,1.9.0:brique,1.10.0:brique,1.11.0:brique,1.12.0:brique,1.13.0:brique,1.14.0:brique,1.15.0:brique,1.15.1:correctif,1.15.2:correctif,1.15.3:correctif,1.15.4:correctif,1.15.5:correctif,1.15.6:correctif,1.15.7:correctif,1.16.0:brique,1.16.1:correctif,1.16.2:correctif,1.16.3:correctif,1.16.4:correctif,1.17.0:brique,1.18.0:brique,1.19.0:brique,1.20.0:brique,1.21.0:brique,1.22.0:brique,1.23.0:brique,1.23.1:correctif,1.24.0:brique,1.24.1:correctif,1.25.0:brique,1.25.1:brique,1.26.0:brique' THEN RAISE EXCEPTION 'historique des versions'; END IF;
  IF (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') <> '1.26.0' THEN
    RAISE EXCEPTION 'réglage socle'; END IF;
  IF EXISTS (SELECT 1 FROM public.socle_installation) THEN RAISE EXCEPTION 'installation vide dans le socle'; END IF;
END $$;

-- 2. Lecture réservée aux administrateurs (1.16.1), écriture refusée ----------------------------------
SELECT pg_temp.as_anon();
SELECT pg_temp.expect_error($$SELECT count(*) FROM public.socle_versions$$, 'visiteur lit les versions');
SELECT pg_temp.expect_error($$SELECT count(*) FROM public.socle_installation$$, 'visiteur lit l''installation');
SELECT pg_temp.expect_error($$INSERT INTO public.socle_versions (version, niveau, resume, migration_reference)
  VALUES ('9.9.9', 'palier', 'x', 'x')$$, 'visiteur publie une version');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a2', 'membre@test.fr');
DO $$ BEGIN
  IF (SELECT count(*) FROM public.socle_versions) <> 0 THEN RAISE EXCEPTION 'membre lit les versions'; END IF;
  IF (SELECT count(*) FROM public.socle_installation) <> 0 THEN RAISE EXCEPTION 'membre lit l''installation'; END IF;
END $$;
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
DO $$ BEGIN
  IF (SELECT count(*) FROM public.socle_versions) <> 43 THEN RAISE EXCEPTION 'admin lit les versions'; END IF;
END $$;
SELECT pg_temp.expect_error($$INSERT INTO public.socle_installation (version, niveau, installe_le, resume)
  VALUES ('9.9.9', 'installation', CURRENT_DATE, 'x')$$, 'admin écrit dans le registre');
SELECT pg_temp.expect_error($$DELETE FROM public.socle_versions WHERE version = '1.0.0'$$, 'admin efface une version');
RESET ROLE;

-- 3. Contraintes ---------------------------------------------------------------------------------------
SELECT pg_temp.expect_error($$INSERT INTO public.socle_installation (version, niveau, installe_le, resume)
  VALUES ('1.1', 'installation', CURRENT_DATE, 'x')$$, 'version mal formée');
SELECT pg_temp.expect_error($$INSERT INTO public.socle_installation (version, niveau, installe_le, resume)
  VALUES ('1.1.0', 'autre', CURRENT_DATE, 'x')$$, 'niveau inconnu');

-- 4. Rejouable, et jamais de retour en arrière du réglage ---------------------------------------------
UPDATE public.site_settings SET value = '{"version": "1.10.0"}' WHERE key = 'socle';
\i supabase/migrations/20261003120000_v1_1_0_versions_installation.sql
DO $$ BEGIN
  IF (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') <> '1.10.0' THEN
    RAISE EXCEPTION 'réglage revu à la baisse'; END IF;
  IF (SELECT count(*) FROM public.socle_versions) <> 43 THEN RAISE EXCEPTION 'doublon de version'; END IF;
END $$;
UPDATE public.site_settings SET value = '{"version": "0.0.0", "ecart": "non mesure"}' WHERE key = 'socle';
\i supabase/migrations/20261003120000_v1_1_0_versions_installation.sql
DO $$ BEGIN
  IF (SELECT value FROM public.site_settings WHERE key = 'socle') ->> 'version' <> '1.1.0'
     OR (SELECT value FROM public.site_settings WHERE key = 'socle') ? 'ecart' THEN
    RAISE EXCEPTION 'mise à niveau du réglage'; END IF;
END $$;
ROLLBACK;
