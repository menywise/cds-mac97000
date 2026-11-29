CREATE OR REPLACE FUNCTION public.est_membre(_uid uuid)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  r boolean;
BEGIN
  IF _uid IS NULL THEN
    RETURN false;
  END IF;
  IF to_regprocedure('public.greffe_est_membre(uuid)') IS NOT NULL THEN
    EXECUTE 'SELECT public.greffe_est_membre($1)' INTO r USING _uid;
    RETURN coalesce(r, false);
  END IF;
  RETURN EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _uid);
END;
$$;
REVOKE ALL ON FUNCTION public.est_membre(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.est_membre(uuid) TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.droit_en_cours(_uid uuid, _offre uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT _uid IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.droits_lecture d
    WHERE d.user_id = _uid AND d.fini_le IS NULL AND d.debut <= now()
      AND (d.fin IS NULL OR d.fin > now())
      AND (_offre IS NULL OR d.offre_id IS NULL OR d.offre_id = _offre))
$$;
REVOKE ALL ON FUNCTION public.droit_en_cours(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.droit_en_cours(uuid, uuid) TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.peut_lire(_id uuid)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  c record;
  uid uuid := auth.uid();
BEGIN
  SELECT acces, offre_id, publie, publie_le INTO c FROM public.contenus_publics WHERE id = _id;
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  IF uid IS NOT NULL AND public.has_role(uid, 'admin') THEN
    RETURN true;
  END IF;
  IF NOT (c.publie AND (c.publie_le IS NULL OR c.publie_le <= now())) THEN
    RETURN public.can_write_content(uid);
  END IF;
  IF c.acces = 'public' THEN
    RETURN true;
  END IF;
  IF c.acces = 'membres' THEN
    RETURN public.est_membre(uid) OR public.droit_en_cours(uid, NULL);
  END IF;
  RETURN public.droit_en_cours(uid, c.offre_id);
END;
$$;
GRANT EXECUTE ON FUNCTION public.peut_lire(uuid) TO anon, authenticated, service_role;
CREATE OR REPLACE FUNCTION public.texte_reserve(_id uuid)
RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT (public.can_write_content(auth.uid()) OR public.peut_lire(_id)) THEN
    RETURN NULL;
  END IF;
  RETURN coalesce((SELECT r.corps FROM public.contenus_reserves r WHERE r.contenu_id = _id),
                  (SELECT c.corps FROM public.contenus_publics c WHERE c.id = _id));
END;
$$;
GRANT EXECUTE ON FUNCTION public.texte_reserve(uuid) TO anon, authenticated, service_role;
CREATE OR REPLACE FUNCTION public.accorder_droit(_user uuid, _offre uuid, _fin timestamptz)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  n uuid;
BEGIN
  IF NOT public.has_role(auth.uid(), 'admin') THEN
    RAISE EXCEPTION 'Réservé aux administrateurs.' USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.droits_lecture (user_id, offre_id, origine, fin, accorde_par)
  VALUES (_user, _offre, 'admin', _fin, auth.uid())
  RETURNING id INTO n;
  RETURN n;
END;
$$;
REVOKE ALL ON FUNCTION public.accorder_droit(uuid, uuid, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accorder_droit(uuid, uuid, timestamptz) TO authenticated;
CREATE OR REPLACE FUNCTION public.terminer_droit(_id uuid, _motif text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.has_role(auth.uid(), 'admin') THEN
    RAISE EXCEPTION 'Réservé aux administrateurs.' USING ERRCODE = '42501';
  END IF;
  IF btrim(coalesce(_motif, '')) = '' THEN
    RAISE EXCEPTION 'Motif obligatoire.' USING ERRCODE = '23514';
  END IF;
  UPDATE public.droits_lecture SET fini_le = now(), motif_fin = 'retrait_admin', motif = left(btrim(_motif), 300)
  WHERE id = _id AND fini_le IS NULL;
END;
$$;
REVOKE ALL ON FUNCTION public.terminer_droit(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.terminer_droit(uuid, text) TO authenticated;
CREATE OR REPLACE FUNCTION public.mes_droits()
RETURNS TABLE (id uuid, offre_id uuid, offre_nom text, origine text, debut timestamptz, fin timestamptz,
               fini_le timestamptz, motif_fin text, en_cours boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT d.id, d.offre_id, coalesce(o.nom, 'Tous les contenus réservés'), d.origine, d.debut, d.fin,
         coalesce(d.fini_le, CASE WHEN d.fin <= now() THEN d.fin END),
         coalesce(d.motif_fin, CASE WHEN d.fin <= now() THEN 'echeance' END),
         d.fini_le IS NULL AND d.debut <= now() AND (d.fin IS NULL OR d.fin > now())
  FROM public.droits_lecture d
  LEFT JOIN public.offres_lecture o ON o.id = d.offre_id
  WHERE d.user_id = auth.uid()
  ORDER BY d.debut DESC
$$;
REVOKE ALL ON FUNCTION public.mes_droits() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mes_droits() TO authenticated;
