-- Socle 1.25.1 : achat d'un accès dans la boutique. Preuves, chacune avec sa contre-épreuve :
--   1. produit « acces » : offre obligatoire, durée bornée, aucune offre pour un autre genre ;
--   2. passage en caisse : un accès sans fichier est accepté, renonciation exigée ;
--   3. commande payée : un droit d'origine « achat » naît, relié à la commande, avec sa durée ;
--      le contenu de l'offre devient lisible ; un paiement rejoué ne crée pas de second droit ;
--   4. rachat refusé tant qu'un droit sans fin est en cours ; permis pour un accès à durée ;
--   5. remboursement : le droit se termine (motif « remboursement »), l'historique reste ;
--   6. version 1.25.1.
\set ON_ERROR_STOP 1
\i tests/db/_helpers.sql
BEGIN;
SET client_min_messages = warning;
-- a1 admin · a2 acheteur sans rôle (compte en attente)
INSERT INTO auth.users (id, email) VALUES
  ('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr'),
  ('00000000-0000-0000-0000-0000000000a2', 'acheteur@test.fr');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
SELECT public.bootstrap_current_user('Administrateur');
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a2', 'acheteur@test.fr');
SELECT public.bootstrap_current_user('Acheteur');
RESET ROLE;
DELETE FROM public.user_roles WHERE user_id = '00000000-0000-0000-0000-0000000000a2';
UPDATE public.site_settings SET value = value || '{"shop": true}' WHERE key = 'modules';
INSERT INTO public.offres_lecture (id, slug, nom, description) VALUES
  ('00000000-0000-0000-0000-0000000000f1', 'guides-pratiques', 'Guides pratiques', 'Les guides complets.'),
  ('00000000-0000-0000-0000-0000000000f2', 'dossiers', 'Dossiers', 'Les dossiers du mois.');
INSERT INTO public.contenus_publics (id, slug, titre, description, chapo, corps, sources, auteur_fonction, statut, relu_le, acces, offre_id) VALUES
  ('00000000-0000-0000-0000-0000000000c1', 'guide-offre', 'Un guide inclus dans une offre de lecture',
   'Un guide d''essai réservé à une offre : seuls les comptes qui ont un droit sur l''offre le lisent.',
   'Chapô public.', 'Texte secret tombouctou de l''offre.', 'Source — https://exemple.fr/s', 'Rédactrice',
   'redaction', current_date, 'offre', '00000000-0000-0000-0000-0000000000f1');
UPDATE public.contenus_publics SET statut = 'publie' WHERE id = '00000000-0000-0000-0000-0000000000c1';

-- 1. Produits d'accès --------------------------------------------------------------------------------
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a1', 'admin@test.fr');
INSERT INTO public.shop_products (id, slug, title, kind, price_cents, published, offre_id, duree_jours) VALUES
  ('00000000-0000-0000-0000-0000000000b1', 'acces-guides', 'Accès aux guides', 'acces', 2900, true,
   '00000000-0000-0000-0000-0000000000f1', NULL),
  ('00000000-0000-0000-0000-0000000000b2', 'acces-dossiers-30', 'Dossiers, 30 jours', 'acces', 900, true,
   '00000000-0000-0000-0000-0000000000f2', 30);
SELECT pg_temp.expect_error($$INSERT INTO public.shop_products (slug, title, kind, price_cents) VALUES ('sans-offre', 'Sans offre', 'acces', 100)$$, 'accès sans offre');
SELECT pg_temp.expect_error($$INSERT INTO public.shop_products (slug, title, kind, price_cents, offre_id) VALUES ('pdf-offre', 'PDF', 'pdf', 100, '00000000-0000-0000-0000-0000000000f1')$$, 'offre sur un PDF');
SELECT pg_temp.expect_error($$INSERT INTO public.shop_products (slug, title, kind, price_cents, offre_id, duree_jours) VALUES ('trop-long', 'X', 'acces', 100, '00000000-0000-0000-0000-0000000000f1', 0)$$, 'durée nulle');
DO $$ BEGIN
  IF (SELECT stock FROM public.shop_products WHERE slug = 'acces-guides') IS NOT NULL THEN RAISE EXCEPTION 'un accès n''a pas de stock'; END IF;
END $$;
RESET ROLE;

-- 2. Passage en caisse -------------------------------------------------------------------------------
SELECT pg_temp.expect_error($$SELECT public.shop_start_checkout('00000000-0000-0000-0000-0000000000a2', '[{"product_id":"00000000-0000-0000-0000-0000000000b1","quantity":1}]', false)$$, 'accès sans renonciation');
CREATE TEMP TABLE c1 AS SELECT * FROM public.shop_start_checkout('00000000-0000-0000-0000-0000000000a2',
  '[{"product_id":"00000000-0000-0000-0000-0000000000b1","quantity":3},{"product_id":"00000000-0000-0000-0000-0000000000b2","quantity":1}]', true);
DO $$ BEGIN
  IF (SELECT total_cents FROM c1) <> 3800 OR (SELECT shipping_cents FROM c1) <> 0 THEN RAISE EXCEPTION 'total accès : %', (SELECT total_cents FROM c1); END IF;
  IF (SELECT sum(quantity) FROM public.shop_order_items WHERE order_id = (SELECT order_id FROM c1)) <> 2 THEN RAISE EXCEPTION 'quantité d''un accès ramenée à 1'; END IF;
  IF (SELECT waiver_accepted_at FROM public.payments WHERE id = (SELECT payment_id FROM c1)) IS NULL THEN RAISE EXCEPTION 'renonciation non datée'; END IF;
  IF EXISTS (SELECT 1 FROM public.droits_lecture) THEN RAISE EXCEPTION 'droit avant paiement'; END IF;
END $$;
UPDATE public.payments SET stripe_session_id = 'cs_acces_1' WHERE id = (SELECT payment_id FROM c1);
GRANT SELECT ON c1 TO authenticated;

-- 3. Commande payée : droits nés de la commande -----------------------------------------------------
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a2', 'acheteur@test.fr');
DO $$ BEGIN
  IF public.peut_lire('00000000-0000-0000-0000-0000000000c1') THEN RAISE EXCEPTION 'lu avant l''achat'; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
  IF NOT public.payment_mark_paid('cs_acces_1', 'pi_acces_1', 3800, 'eur') THEN RAISE EXCEPTION 'paiement non enregistré'; END IF;
  IF public.payment_mark_paid('cs_acces_1', 'pi_acces_1', 3800, 'eur') THEN RAISE EXCEPTION 'paiement appliqué deux fois'; END IF;
  IF (SELECT count(*) FROM public.droits_lecture WHERE commande_id = (SELECT order_id FROM c1) AND origine = 'achat'
        AND user_id = '00000000-0000-0000-0000-0000000000a2') <> 2 THEN RAISE EXCEPTION 'deux droits attendus'; END IF;
  IF (SELECT fin FROM public.droits_lecture WHERE offre_id = '00000000-0000-0000-0000-0000000000f1') IS NOT NULL THEN
    RAISE EXCEPTION 'accès sans durée borné'; END IF;
  IF (SELECT fin::date - debut::date FROM public.droits_lecture WHERE offre_id = '00000000-0000-0000-0000-0000000000f2') <> 30 THEN
    RAISE EXCEPTION 'durée de 30 jours non respectée'; END IF;
END $$;
-- Un état « payé » réécrit ne double pas les droits.
UPDATE public.shop_orders SET status = 'paid' WHERE id = (SELECT order_id FROM c1);
DO $$ BEGIN
  IF (SELECT count(*) FROM public.droits_lecture) <> 2 THEN RAISE EXCEPTION 'droits en double'; END IF;
END $$;
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a2', 'acheteur@test.fr');
DO $$ BEGIN
  IF NOT public.peut_lire('00000000-0000-0000-0000-0000000000c1') THEN RAISE EXCEPTION 'acheteur ne lit pas'; END IF;
  IF public.texte_reserve('00000000-0000-0000-0000-0000000000c1') <> 'Texte secret tombouctou de l''offre.' THEN RAISE EXCEPTION 'texte non rendu'; END IF;
  IF (SELECT count(*) FROM public.mes_droits()) <> 2 THEN RAISE EXCEPTION 'mes droits'; END IF;
END $$;
RESET ROLE;

-- 4. Rachat ------------------------------------------------------------------------------------------
SELECT pg_temp.expect_error($$SELECT public.shop_start_checkout('00000000-0000-0000-0000-0000000000a2', '[{"product_id":"00000000-0000-0000-0000-0000000000b1","quantity":1}]', true)$$, 'accès sans fin racheté');
CREATE TEMP TABLE c2 AS SELECT * FROM public.shop_start_checkout('00000000-0000-0000-0000-0000000000a2',
  '[{"product_id":"00000000-0000-0000-0000-0000000000b2","quantity":1}]', true);
DO $$ BEGIN
  IF (SELECT total_cents FROM c2) <> 900 THEN RAISE EXCEPTION 'accès à durée non rachetable'; END IF;
END $$;

-- 5. Remboursement -----------------------------------------------------------------------------------
DO $$ BEGIN
  IF NOT public.payment_mark_refunded('pi_acces_1') THEN RAISE EXCEPTION 'remboursement'; END IF;
  IF (SELECT status FROM public.shop_orders WHERE id = (SELECT order_id FROM c1)) <> 'refunded' THEN RAISE EXCEPTION 'commande non remboursée'; END IF;
  IF (SELECT count(*) FROM public.droits_lecture WHERE commande_id = (SELECT order_id FROM c1)
        AND fini_le IS NOT NULL AND motif_fin = 'remboursement') <> 2 THEN RAISE EXCEPTION 'droits non terminés'; END IF;
END $$;
SELECT pg_temp.as_user('00000000-0000-0000-0000-0000000000a2', 'acheteur@test.fr');
DO $$ BEGIN
  IF public.peut_lire('00000000-0000-0000-0000-0000000000c1') THEN RAISE EXCEPTION 'lu après remboursement'; END IF;
  IF (SELECT count(*) FROM public.mes_droits()) <> 2 THEN RAISE EXCEPTION 'historique perdu'; END IF;
END $$;
RESET ROLE;

-- 6. Version.
DO $$ BEGIN
  IF (SELECT count(*) FROM public.socle_versions WHERE version = '1.25.1' AND niveau = 'brique') <> 1 THEN RAISE EXCEPTION 'version 1.25.1'; END IF;
END $$;
ROLLBACK;
