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
