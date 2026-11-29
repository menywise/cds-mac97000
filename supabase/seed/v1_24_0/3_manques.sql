CREATE OR REPLACE FUNCTION public.regle_du_code(_code text)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT r.code FROM public.regles_editoriales r
  WHERE _code = ANY (r.codes_manque)
  ORDER BY (r.statut = 'retiree'), r.code
  LIMIT 1
$$;
REVOKE ALL ON FUNCTION public.regle_du_code(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regle_du_code(text) TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.regles_manquantes()
RETURNS TABLE (nature text, valeur text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT 'code_manque'::text, c FROM unnest(ARRAY['auteur', 'corps', 'description', 'evenement', 'liens',
    'liens_interets', 'niveau_preuve', 'pilier', 'references', 'relecture', 'sources', 'termes', 'titre']) AS c
  WHERE NOT EXISTS (SELECT 1 FROM public.regles_editoriales r WHERE c = ANY (r.codes_manque))
  UNION ALL
  SELECT 'reglage'::text, g FROM unnest(ARRAY['delai_relecture_mois', 'exiger_auteur', 'exiger_liens_interets',
    'exiger_relecture', 'exiger_sources', 'longueurs_seo']) AS g
  WHERE NOT EXISTS (SELECT 1 FROM public.regles_editoriales r WHERE r.reglage = g)
  ORDER BY 1, 2
$$;
REVOKE ALL ON FUNCTION public.regles_manquantes() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regles_manquantes() TO authenticated, service_role;
DO $$
BEGIN
  IF to_regprocedure('public.manques_contenu_sans_regle(public.contenus_publics)') IS NULL THEN
    ALTER FUNCTION public.manques_contenu(public.contenus_publics) RENAME TO manques_contenu_sans_regle;
  END IF;
END;
$$;
CREATE OR REPLACE FUNCTION public.manques_contenu(_c public.contenus_publics)
RETURNS TABLE (code text, message text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT m.code, CASE WHEN x.regle IS NULL THEN m.message ELSE m.message || ' Règle ' || x.regle || '.' END
  FROM public.manques_contenu_sans_regle(_c) AS m
  LEFT JOIN LATERAL (SELECT public.regle_du_code(m.code) AS regle) AS x ON true
$$;
REVOKE ALL ON FUNCTION public.manques_contenu_sans_regle(public.contenus_publics) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.manques_contenu(public.contenus_publics) FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE FUNCTION public.garde_reglages_regles()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  serveur boolean := auth.uid() IS NULL OR coalesce(current_setting('role', true), 'none') NOT IN ('authenticated', 'anon');
  avant jsonb;
  apres jsonb;
  cle text;
  r public.regles_editoriales;
BEGIN
  IF new.key <> 'editorial' OR serveur THEN
    RETURN new;
  END IF;
  avant := public.editorial_defaults() || CASE WHEN tg_op = 'UPDATE' THEN coalesce(old.value, '{}'::jsonb) ELSE '{}'::jsonb END;
  apres := public.editorial_defaults() || coalesce(new.value, '{}'::jsonb);
  FOREACH cle IN ARRAY ARRAY['exiger_sources', 'exiger_relecture', 'exiger_auteur', 'exiger_liens_interets', 'longueurs_seo'] LOOP
    IF coalesce((avant ->> cle)::boolean, true) AND NOT coalesce((apres ->> cle)::boolean, true) THEN
      SELECT * INTO r FROM public.regles_editoriales WHERE reglage = cle AND statut <> 'retiree' ORDER BY code LIMIT 1;
      IF FOUND AND r.force = 'texte' THEN
        RAISE EXCEPTION 'Règle % imposée par un texte : ce réglage reste actif.', r.code USING ERRCODE = '23514';
      ELSIF FOUND AND r.statut <> 'assouplie' THEN
        RAISE EXCEPTION 'Assouplir d''abord la règle % (onglet Règles), avec son motif.', r.code USING ERRCODE = '23514';
      END IF;
    END IF;
  END LOOP;
  RETURN new;
END;
$$;
REVOKE ALL ON FUNCTION public.garde_reglages_regles() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS site_settings_reglages_regles ON public.site_settings;
CREATE TRIGGER site_settings_reglages_regles BEFORE INSERT OR UPDATE ON public.site_settings
  FOR EACH ROW EXECUTE FUNCTION public.garde_reglages_regles();
CREATE OR REPLACE FUNCTION public.aligner_regles_reglages()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v jsonb := public.editorial_reglages();
  d jsonb := public.editorial_defaults();
  cle text;
  motif text;
  n integer := 0;
  k integer;
BEGIN
  FOREACH cle IN ARRAY ARRAY['exiger_sources', 'exiger_relecture', 'exiger_auteur', 'exiger_liens_interets', 'longueurs_seo'] LOOP
    IF NOT coalesce((v ->> cle)::boolean, true) THEN
      motif := CASE WHEN NOT coalesce((d ->> cle)::boolean, true) THEN 'Désactivée par défaut dans le socle'
                    ELSE 'Réglage antérieur à la version 1.24.0' END;
      PERFORM set_config('cds.regle_motif', motif, true);
      UPDATE public.regles_editoriales SET statut = 'assouplie', assouplissement = motif
      WHERE reglage = cle AND statut = 'en_vigueur' AND force <> 'texte';
      GET DIAGNOSTICS k = ROW_COUNT;
      n := n + k;
    END IF;
  END LOOP;
  PERFORM set_config('cds.regle_motif', '', true);
  RETURN n;
END;
$$;
REVOKE ALL ON FUNCTION public.aligner_regles_reglages() FROM PUBLIC, anon, authenticated;
SELECT public.aligner_regles_reglages();
