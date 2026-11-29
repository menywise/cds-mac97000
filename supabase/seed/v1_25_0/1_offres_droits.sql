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
