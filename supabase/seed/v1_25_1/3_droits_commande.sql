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
