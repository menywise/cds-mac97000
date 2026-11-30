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
