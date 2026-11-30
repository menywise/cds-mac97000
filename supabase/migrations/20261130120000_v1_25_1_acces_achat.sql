-- Socle 1.25.1 — achat d'un accès dans la boutique, fin par remboursement (plan
-- docs/plans/CONTENU_RESERVE.md, §3.5).
-- 1. Genre de produit « acces » : il ouvre une offre de lecture, pour une durée facultative.
-- 2. Passage en caisse : un accès n'exige pas de fichier ; un accès déjà ouvert sans fin ne se
--    rachète pas.
-- 3. Commande payée : un droit de lecture naît pour chaque accès acheté. Commande remboursée : les
--    droits nés de la commande se terminent, l'historique reste.
-- 4. Version 1.25.1.
-- Rejouable sans danger. Écrit pour l'éditeur SQL de Lovable : ni antislash ni point d'interrogation,
-- aucune ligne vide dans une instruction.

-- 1. Produits d'accès -------------------------------------------------------------------------------
ALTER TABLE public.shop_products ADD COLUMN IF NOT EXISTS offre_id uuid
  REFERENCES public.offres_lecture (id) ON DELETE RESTRICT;
ALTER TABLE public.shop_products ADD COLUMN IF NOT EXISTS duree_jours integer;
ALTER TABLE public.shop_products DROP CONSTRAINT IF EXISTS shop_products_kind_check;
ALTER TABLE public.shop_products ADD CONSTRAINT shop_products_kind_check
  CHECK (kind IN ('physique', 'pdf', 'ebook', 'acces'));
ALTER TABLE public.shop_products DROP CONSTRAINT IF EXISTS shop_products_acces_check;
ALTER TABLE public.shop_products ADD CONSTRAINT shop_products_acces_check
  CHECK ((kind = 'acces') = (offre_id IS NOT NULL)
    AND (duree_jours IS NULL OR (kind = 'acces' AND duree_jours BETWEEN 1 AND 3650)));
ALTER TABLE public.shop_order_items DROP CONSTRAINT IF EXISTS shop_order_items_check;
ALTER TABLE public.shop_order_items ADD CONSTRAINT shop_order_items_check
  CHECK (kind IN ('physique', 'pdf', 'ebook', 'acces') AND unit_price_cents > 0 AND quantity BETWEEN 1 AND 10
         AND (kind = 'physique' OR quantity = 1));

-- 2. Passage en caisse ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.shop_start_checkout(_user_id uuid, _items jsonb, _waiver boolean)
RETURNS TABLE (order_id uuid, order_number bigint, payment_id uuid, lines jsonb,
               shipping_cents integer, total_cents integer, currency text,
               countries text[], superseded_sessions text[])
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  _settings jsonb;
  _item jsonb;
  _p record;
  _qty integer;
  _lines jsonb := '[]'::jsonb;
  _rows jsonb := '[]'::jsonb;
  _subtotal integer := 0;
  _shipping integer := 0;
  _physical boolean := false;
  _digital boolean := false;
  _free_from integer;
  _countries text[];
  _order uuid;
  _number bigint;
  _payment uuid;
  _old text[];
  _seen uuid[] := '{}';
BEGIN
  IF NOT public.module_enabled('shop') THEN
    RAISE EXCEPTION 'La boutique est fermée' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = _user_id) THEN
    RAISE EXCEPTION 'Compte inconnu' USING ERRCODE = '42501';
  END IF;
  IF jsonb_typeof(_items) <> 'array' OR jsonb_array_length(_items) = 0 THEN
    RAISE EXCEPTION 'Panier vide' USING ERRCODE = '22023';
  END IF;
  IF jsonb_array_length(_items) > 20 THEN
    RAISE EXCEPTION 'Vingt produits différents au plus par commande' USING ERRCODE = '22023';
  END IF;
  -- Une seule commande en préparation à la fois par membre (deux onglets = file d'attente).
  PERFORM pg_advisory_xact_lock(hashtextextended('shop:' || _user_id::text, 0));
  -- Verrou des produits du panier et de ceux de la commande en attente remplacée, en une fois et
  -- par identifiant croissant : deux commandes simultanées s'attendent au lieu de s'interbloquer.
  PERFORM 1 FROM public.shop_products p
  WHERE p.id::text IN (SELECT value ->> 'product_id' FROM jsonb_array_elements(_items)
                       WHERE jsonb_typeof(value) = 'object')
     OR p.id IN (SELECT i.product_id FROM public.shop_order_items i
                 JOIN public.shop_orders o ON o.id = i.order_id
                 WHERE o.user_id = _user_id AND o.status = 'pending' AND i.reserved_quantity > 0)
  ORDER BY p.id
  FOR UPDATE OF p;
  -- Commande en attente précédente : remplacée avant le contrôle du stock, qui lui est rendu
  -- (déclencheur shop_orders_release_stock) ; ses sessions Stripe sont à expirer.
  WITH old_orders AS (
    UPDATE public.shop_orders o SET status = 'expired'
    WHERE o.user_id = _user_id AND o.status = 'pending'
    RETURNING o.id
  ), old AS (
    UPDATE public.payments p SET status = 'expired'
    WHERE p.order_id IN (SELECT id FROM old_orders) AND p.status = 'pending'
    RETURNING p.stripe_session_id
  )
  SELECT coalesce(array_agg(stripe_session_id) FILTER (WHERE stripe_session_id IS NOT NULL), '{}')
  INTO _old FROM old;
  FOR _item IN SELECT value FROM jsonb_array_elements(_items) LOOP
    IF jsonb_typeof(_item) <> 'object' OR coalesce(_item ->> 'product_id', '')
       !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RAISE EXCEPTION 'Produit inconnu' USING ERRCODE = '22023';
    END IF;
    SELECT p.id, p.title, p.kind, p.price_cents, p.stock, p.offre_id INTO _p
    FROM public.shop_products p
    WHERE p.id = (_item ->> 'product_id')::uuid AND p.published;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Un produit du panier n''est plus en vente' USING ERRCODE = 'P0002';
    END IF;
    IF _p.id = ANY (_seen) THEN
      RAISE EXCEPTION 'Produit en double dans le panier' USING ERRCODE = '22023';
    END IF;
    _seen := _seen || _p.id;
    _qty := CASE WHEN coalesce(_item ->> 'quantity', '1') ~ '^[0-9]{1,3}$'
                 THEN (coalesce(_item ->> 'quantity', '1'))::integer ELSE 0 END;
    IF _p.kind <> 'physique' THEN
      _qty := 1;
      _digital := true;
      IF _p.kind = 'acces' THEN
        IF _p.offre_id IS NULL THEN
          RAISE EXCEPTION 'L''accès « % » n''ouvre encore aucune offre', _p.title USING ERRCODE = 'P0002';
        END IF;
        IF EXISTS (SELECT 1 FROM public.droits_lecture d
                   WHERE d.user_id = _user_id AND d.fini_le IS NULL AND d.fin IS NULL
                     AND (d.offre_id IS NULL OR d.offre_id = _p.offre_id)) THEN
          RAISE EXCEPTION 'Vous avez déjà accès à « % » : retrouvez-le dans votre profil', _p.title
            USING ERRCODE = '23505';
        END IF;
      ELSIF NOT EXISTS (SELECT 1 FROM public.shop_product_files f WHERE f.product_id = _p.id) THEN
        RAISE EXCEPTION 'Le fichier de « % » n''est pas encore disponible', _p.title USING ERRCODE = 'P0002';
      END IF;
      IF _p.kind <> 'acces' AND EXISTS (SELECT 1 FROM public.shop_order_items i JOIN public.shop_orders o ON o.id = i.order_id
                 WHERE o.user_id = _user_id AND i.product_id = _p.id
                   AND o.status IN ('paid', 'shipped', 'delivered')) THEN
        RAISE EXCEPTION 'Vous avez déjà acheté « % » : retrouvez-le dans vos achats', _p.title
          USING ERRCODE = '23505';
      END IF;
    ELSE
      _physical := true;
    END IF;
    IF _qty < 1 OR _qty > 10 THEN
      RAISE EXCEPTION 'Quantité entre 1 et 10' USING ERRCODE = '22023';
    END IF;
    IF _p.stock IS NOT NULL AND _p.stock = 0 THEN
      RAISE EXCEPTION '« % » est épuisé : retirez-le du panier pour commander.', _p.title
        USING ERRCODE = '23514';
    END IF;
    IF _p.stock IS NOT NULL AND _p.stock < _qty THEN
      RAISE EXCEPTION 'Il reste % exemplaire(s) de « % » : ajustez la quantité pour commander.',
        _p.stock, _p.title USING ERRCODE = '23514';
    END IF;
    _subtotal := _subtotal + _p.price_cents * _qty;
    _lines := _lines || jsonb_build_object('name', left(_p.title, 200), 'unit_amount', _p.price_cents,
                                           'quantity', _qty);
    _rows := _rows || jsonb_build_object('product_id', _p.id, 'title', left(_p.title, 200),
                                         'kind', _p.kind, 'unit', _p.price_cents, 'qty', _qty,
                                         'reserved', CASE WHEN _p.stock IS NULL THEN 0 ELSE _qty END);
  END LOOP;
  IF _digital AND _waiver IS NOT TRUE THEN
    RAISE EXCEPTION 'Renonciation au droit de rétractation requise pour les fichiers numériques'
      USING ERRCODE = '23514';
  END IF;
  SELECT value INTO _settings FROM public.site_settings WHERE key = 'shop';
  _settings := coalesce(_settings, '{}'::jsonb);
  IF _physical THEN
    _shipping := CASE WHEN coalesce(_settings ->> 'shipping_cents', '') ~ '^[0-9]{1,6}$'
                      THEN (_settings ->> 'shipping_cents')::integer ELSE 0 END;
    _free_from := CASE WHEN coalesce(_settings ->> 'free_shipping_from_cents', '') ~ '^[0-9]{1,8}$'
                       THEN (_settings ->> 'free_shipping_from_cents')::integer ELSE 0 END;
    IF _free_from > 0 AND _subtotal >= _free_from THEN
      _shipping := 0;
    END IF;
    SELECT coalesce(array_agg(DISTINCT upper(c)) FILTER (WHERE upper(c) ~ '^[A-Z]{2}$'), '{}')
    INTO _countries
    FROM jsonb_array_elements_text(
      CASE WHEN jsonb_typeof(_settings -> 'countries') = 'array' THEN _settings -> 'countries'
           ELSE '[]'::jsonb END) AS c;
    IF cardinality(_countries) = 0 THEN
      _countries := ARRAY['FR'];
    END IF;
  ELSE
    _countries := '{}';
  END IF;
  IF _subtotal + _shipping > 10000000 THEN
    RAISE EXCEPTION 'Montant trop élevé pour un paiement en ligne' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.shop_orders (user_id, has_physical, has_digital, subtotal_cents, shipping_cents,
                                  total_cents, waiver_accepted_at)
  VALUES (_user_id, _physical, _digital, _subtotal, _shipping, _subtotal + _shipping,
          CASE WHEN _digital THEN now() END)
  RETURNING shop_orders.id, shop_orders.number INTO _order, _number;
  INSERT INTO public.shop_order_items (order_id, product_id, title, kind, unit_price_cents, quantity,
                                       reserved_quantity)
  SELECT _order, (r ->> 'product_id')::uuid, r ->> 'title', r ->> 'kind', (r ->> 'unit')::integer,
         (r ->> 'qty')::integer, (r ->> 'reserved')::integer
  FROM jsonb_array_elements(_rows) AS r;
  -- Réservation : le stock baisse dès la commande (produits déjà verrouillés plus haut).
  UPDATE public.shop_products sp SET stock = sp.stock - i.reserved_quantity
  FROM public.shop_order_items i
  WHERE i.order_id = _order AND i.product_id = sp.id AND i.reserved_quantity > 0
    AND sp.stock IS NOT NULL;
  IF _shipping > 0 THEN
    _lines := _lines || jsonb_build_object('name', 'Livraison', 'unit_amount', _shipping, 'quantity', 1);
  END IF;
  INSERT INTO public.payments (user_id, order_id, product_label, amount_cents, currency, waiver_accepted_at)
  VALUES (_user_id, _order, 'Commande n° ' || _number, _subtotal + _shipping, 'eur',
          CASE WHEN _digital THEN now() END)
  RETURNING payments.id INTO _payment;
  RETURN QUERY SELECT _order, _number, _payment, _lines, _shipping, _subtotal + _shipping,
                      'eur'::text, _countries, _old;
END;
$$;
REVOKE ALL ON FUNCTION public.shop_start_checkout(uuid, jsonb, boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.shop_start_checkout(uuid, jsonb, boolean) TO service_role;

-- 3. Droits nés d'une commande ----------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.droits_de_commande()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF new.status = 'paid' AND old.status NOT IN ('paid', 'shipped', 'delivered') THEN
    INSERT INTO public.droits_lecture (user_id, offre_id, origine, fin, commande_id, motif)
    SELECT new.user_id, p.offre_id, 'achat',
           CASE WHEN p.duree_jours IS NOT NULL THEN now() + make_interval(days => p.duree_jours) END,
           new.id, 'Commande n° ' || new.number
    FROM public.shop_order_items i
    JOIN public.shop_products p ON p.id = i.product_id
    WHERE i.order_id = new.id AND i.kind = 'acces' AND p.offre_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM public.droits_lecture d
                      WHERE d.commande_id = new.id AND d.offre_id = p.offre_id);
  ELSIF new.status = 'refunded' AND old.status <> 'refunded' THEN
    UPDATE public.droits_lecture SET fini_le = now(), motif_fin = 'remboursement'
    WHERE commande_id = new.id AND fini_le IS NULL;
  END IF;
  RETURN new;
END;
$$;
REVOKE ALL ON FUNCTION public.droits_de_commande() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS shop_orders_droits_lecture ON public.shop_orders;
CREATE TRIGGER shop_orders_droits_lecture AFTER UPDATE OF status ON public.shop_orders
  FOR EACH ROW EXECUTE FUNCTION public.droits_de_commande();
CREATE INDEX IF NOT EXISTS droits_lecture_commande_idx ON public.droits_lecture (commande_id)
  WHERE commande_id IS NOT NULL;

-- 4. Version -------------------------------------------------------------------------------------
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
