-- Socle 1.25.0 — contenu réservé aux membres (plan docs/plans/CONTENU_RESERVE.md).
-- 1. Offres de lecture (packs) et droits de lecture (origine admin ; achat en 1.25.1 ; abonnement
--    réservé à la 1.26.0). Un droit ne s'efface pas, il se termine : échéance, remboursement,
--    retrait par un admin, compte supprimé.
-- 2. Niveau d'accès d'un contenu (public, membres, offre) et extrait public. Le texte d'un contenu
--    réservé est rangé dans contenus_reserves, que seule texte_reserve() lit : recherche, flux, plan
--    du site et maillage ne le voient pas. Les contrôles avant publication le lisent.
-- 3. peut_lire() : admin toujours ; contenu public en ligne ; « membres » : compte qui a un rôle
--    (accroche greffe_est_membre) ou un droit en cours ; « offre » : droit en cours sur l'offre.
-- 4. Fin des droits à la suppression d'un compte. Règle ED-042 outillée (rappel).
-- 5. Version 1.25.0.
-- Rejouable sans danger. Écrit pour l'éditeur SQL de Lovable : ni antislash ni point d'interrogation,
-- aucune ligne vide dans une instruction.

-- 1. Offres et droits ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.offres_lecture (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug text NOT NULL UNIQUE CHECK (char_length(slug) <= 80 AND slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  nom text NOT NULL CHECK (char_length(btrim(nom)) BETWEEN 2 AND 120),
  description text NOT NULL DEFAULT '' CHECK (char_length(description) <= 600),
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.offres_lecture ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.offres_lecture FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.offres_lecture TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.offres_lecture TO authenticated;
GRANT ALL ON public.offres_lecture TO service_role;
DROP POLICY IF EXISTS "Offres actives visibles" ON public.offres_lecture;
CREATE POLICY "Offres actives visibles" ON public.offres_lecture FOR SELECT TO anon, authenticated
  USING (active OR public.has_role(auth.uid(), 'admin'));
DROP POLICY IF EXISTS "Admins gerent les offres" ON public.offres_lecture;
CREATE POLICY "Admins gerent les offres" ON public.offres_lecture FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'admin')) WITH CHECK (public.has_role(auth.uid(), 'admin'));
CREATE TABLE IF NOT EXISTS public.droits_lecture (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  offre_id uuid REFERENCES public.offres_lecture (id) ON DELETE RESTRICT,
  origine text NOT NULL CHECK (origine IN ('admin', 'achat', 'abonnement')),
  debut timestamptz NOT NULL DEFAULT now(),
  fin timestamptz,
  fini_le timestamptz,
  motif_fin text CHECK (motif_fin IS NULL OR motif_fin IN ('echeance', 'remboursement', 'retrait_admin', 'compte_supprime')),
  motif text NOT NULL DEFAULT '' CHECK (char_length(motif) <= 300),
  accorde_par uuid,
  commande_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT droits_lecture_fin_motivee CHECK ((fini_le IS NULL) = (motif_fin IS NULL))
);
CREATE INDEX IF NOT EXISTS droits_lecture_user_idx ON public.droits_lecture (user_id);
ALTER TABLE public.droits_lecture ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.droits_lecture FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.droits_lecture TO authenticated;
GRANT ALL ON public.droits_lecture TO service_role;
DROP POLICY IF EXISTS "Titulaire et admins lisent les droits" ON public.droits_lecture;
CREATE POLICY "Titulaire et admins lisent les droits" ON public.droits_lecture FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.has_role(auth.uid(), 'admin'));

-- 2. Niveau d'accès et texte réservé ---------------------------------------------------------------
ALTER TABLE public.contenus_publics ADD COLUMN IF NOT EXISTS acces text NOT NULL DEFAULT 'public';
ALTER TABLE public.contenus_publics ADD COLUMN IF NOT EXISTS offre_id uuid
  REFERENCES public.offres_lecture (id) ON DELETE RESTRICT;
ALTER TABLE public.contenus_publics ADD COLUMN IF NOT EXISTS extrait_public text NOT NULL DEFAULT '';
ALTER TABLE public.contenus_publics DROP CONSTRAINT IF EXISTS contenus_publics_acces_check;
ALTER TABLE public.contenus_publics ADD CONSTRAINT contenus_publics_acces_check
  CHECK (acces IN ('public', 'membres', 'offre') AND (acces = 'offre') = (offre_id IS NOT NULL)
    AND char_length(extrait_public) <= 600);
CREATE TABLE IF NOT EXISTS public.contenus_reserves (
  contenu_id uuid PRIMARY KEY REFERENCES public.contenus_publics (id) ON DELETE CASCADE
    DEFERRABLE INITIALLY DEFERRED,
  corps text NOT NULL DEFAULT '',
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.contenus_reserves IS
  'Texte des contenus réservés, lu par texte_reserve() seulement. Aucune lecture directe. Socle 1.25.0.';
ALTER TABLE public.contenus_reserves ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.contenus_reserves FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.contenus_reserves TO service_role;
CREATE OR REPLACE FUNCTION public.ranger_texte_reserve()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  t text;
BEGIN
  IF new.acces <> 'public' THEN
    IF btrim(coalesce(new.corps, '')) <> '' THEN
      INSERT INTO public.contenus_reserves (contenu_id, corps) VALUES (new.id, new.corps)
      ON CONFLICT (contenu_id) DO UPDATE SET corps = EXCLUDED.corps, updated_at = now();
      new.corps := '';
    END IF;
  ELSIF tg_op = 'UPDATE' AND old.acces <> 'public' THEN
    SELECT r.corps INTO t FROM public.contenus_reserves r WHERE r.contenu_id = new.id;
    IF btrim(coalesce(new.corps, '')) = '' AND t IS NOT NULL THEN
      new.corps := t;
    END IF;
    DELETE FROM public.contenus_reserves WHERE contenu_id = new.id;
  END IF;
  RETURN new;
END;
$$;
REVOKE ALL ON FUNCTION public.ranger_texte_reserve() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS contenus_publics_z_reserve ON public.contenus_publics;
CREATE TRIGGER contenus_publics_z_reserve BEFORE INSERT OR UPDATE ON public.contenus_publics
  FOR EACH ROW EXECUTE FUNCTION public.ranger_texte_reserve();
CREATE OR REPLACE FUNCTION public.manques_contenu(_c public.contenus_publics)
RETURNS TABLE (code text, message text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE
  c public.contenus_publics := _c;
BEGIN
  IF c.acces <> 'public' AND btrim(coalesce(c.corps, '')) = '' THEN
    c.corps := coalesce((SELECT r.corps FROM public.contenus_reserves r WHERE r.contenu_id = c.id), '');
  END IF;
  RETURN QUERY
    SELECT m.code, CASE WHEN x.regle IS NULL THEN m.message ELSE m.message || ' Règle ' || x.regle || '.' END
    FROM public.manques_contenu_sans_regle(c) AS m
    LEFT JOIN LATERAL (SELECT public.regle_du_code(m.code) AS regle) AS x ON true;
END;
$$;
REVOKE ALL ON FUNCTION public.manques_contenu(public.contenus_publics) FROM PUBLIC, anon, authenticated;

-- 3. Qui lit quoi ------------------------------------------------------------------------------------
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

-- 4. Compte supprimé, règle ED-042 ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.terminer_droits_compte()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE public.droits_lecture SET fini_le = now(), motif_fin = 'compte_supprime'
  WHERE user_id = old.id AND fini_le IS NULL;
  RETURN old;
END;
$$;
REVOKE ALL ON FUNCTION public.terminer_droits_compte() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS profiles_droits_lecture ON public.profiles;
CREATE TRIGGER profiles_droits_lecture BEFORE DELETE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.terminer_droits_compte();
SELECT set_config('cds.regle_motif', 'Socle 1.25.0 : niveau d''accès des contenus outillé', true);
UPDATE public.regles_editoriales SET application = 'rappel' WHERE code = 'ED-042' AND application = 'aucune';
SELECT set_config('cds.regle_motif', '', true);

-- 5. Version -------------------------------------------------------------------------------------
INSERT INTO public.socle_versions (version, niveau, publie_le, resume, detail, migration_reference)
VALUES ('1.25.0', 'brique', '2026-11-29',
  'Contenu réservé aux membres : niveaux d''accès, texte protégé, offres et droits de lecture.',
  'Un article est public, réservé aux membres ou réservé à une offre de lecture. Le texte réservé est rangé dans contenus_reserves et lu par texte_reserve() seulement : la recherche, le flux, le plan du site et le maillage ne le voient pas. peut_lire() : admin toujours, membre approuvé pour « membres », droit en cours pour une offre. Droits accordés et terminés par un admin, motif obligatoire ; fin à l''échéance et à la suppression du compte ; historique gardé.',
  '20261129120000_v1_25_0_contenu_reserve')
ON CONFLICT (version) DO NOTHING;
INSERT INTO public.site_settings (key, value)
VALUES ('socle', jsonb_build_object('version', '1.25.0', 'publie_le', '2026-11-29',
  'migration_reference', '20261129120000_v1_25_0_contenu_reserve'))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
WHERE string_to_array(coalesce(public.site_settings.value ->> 'version', '0.0.0'), '.')::int[]
      < string_to_array('1.25.0', '.')::int[];
