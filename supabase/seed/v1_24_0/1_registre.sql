CREATE TABLE IF NOT EXISTS public.regles_editoriales (
  code text PRIMARY KEY CHECK (code ~ '^ED-([0-9]{3}|P-[0-9]{3})$'),
  famille text NOT NULL CHECK (famille IN ('sources', 'transparence', 'redaction', 'publication',
    'cycle_de_vie', 'veille', 'calendrier', 'referencement', 'mesure', 'gouvernance')),
  enonce text NOT NULL CHECK (char_length(btrim(enonce)) BETWEEN 20 AND 400),
  force text NOT NULL CHECK (force IN ('texte', 'pratique', 'sans_source')),
  application text NOT NULL DEFAULT 'aucune' CHECK (application IN ('bloque', 'alerte', 'rappel', 'aucune')),
  codes_manque text[] NOT NULL DEFAULT '{}',
  reglage text CHECK (reglage IS NULL OR reglage ~ '^[a-z_]{3,60}$'),
  portee text NOT NULL DEFAULT 'projet' CHECK (portee IN ('socle', 'projet')),
  version integer NOT NULL DEFAULT 1 CHECK (version >= 1),
  a_revoir_le date NOT NULL,
  statut text NOT NULL DEFAULT 'en_vigueur' CHECK (statut IN ('en_vigueur', 'assouplie', 'retiree')),
  assouplissement text NOT NULL DEFAULT '' CHECK (char_length(assouplissement) <= 600),
  justification text NOT NULL DEFAULT '' CHECK (char_length(justification) <= 600),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid DEFAULT auth.uid(),
  CONSTRAINT regles_editoriales_code_portee CHECK ((portee = 'socle') = (code !~ '^ED-P-')),
  CONSTRAINT regles_editoriales_justifiee CHECK (force <> 'sans_source' OR btrim(justification) <> ''),
  CONSTRAINT regles_editoriales_assouplie CHECK (statut <> 'assouplie' OR btrim(assouplissement) <> ''),
  CONSTRAINT regles_editoriales_texte_ferme CHECK (force <> 'texte' OR statut <> 'assouplie')
);
COMMENT ON TABLE public.regles_editoriales IS
  'Registre des règles éditoriales : code stable, force (texte, pratique, sans source), application, version, date à revoir. Socle 1.24.0.';
CREATE TABLE IF NOT EXISTS public.regles_editoriales_sources (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  regle_code text NOT NULL REFERENCES public.regles_editoriales (code) ON DELETE CASCADE ON UPDATE CASCADE,
  intitule text NOT NULL CHECK (char_length(btrim(intitule)) BETWEEN 3 AND 300),
  adresse text CHECK (adresse IS NULL OR (adresse ~ '^https://[^ ]+$' AND char_length(adresse) <= 500)),
  nature text NOT NULL CHECK (nature IN ('loi', 'reglement', 'norme', 'referentiel_public', 'ouvrage',
    'etude', 'documentation_editeur')),
  edition text NOT NULL DEFAULT '' CHECK (char_length(edition) <= 120),
  consultee_le date NOT NULL,
  lue_en_entier boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT regles_editoriales_sources_unique UNIQUE (regle_code, intitule)
);
CREATE TABLE IF NOT EXISTS public.regles_editoriales_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  regle_code text NOT NULL REFERENCES public.regles_editoriales (code) ON DELETE CASCADE ON UPDATE CASCADE,
  version integer NOT NULL,
  copie jsonb NOT NULL,
  motif text NOT NULL CHECK (btrim(motif) <> ''),
  par uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT regles_editoriales_versions_unique UNIQUE (regle_code, version)
);
ALTER TABLE public.regles_editoriales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.regles_editoriales_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.regles_editoriales_versions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.regles_editoriales, public.regles_editoriales_sources, public.regles_editoriales_versions
  FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON public.regles_editoriales, public.regles_editoriales_sources TO authenticated;
GRANT SELECT ON public.regles_editoriales_versions TO authenticated;
GRANT ALL ON public.regles_editoriales, public.regles_editoriales_sources, public.regles_editoriales_versions TO service_role;
DROP POLICY IF EXISTS "Redacteurs lisent les regles" ON public.regles_editoriales;
CREATE POLICY "Redacteurs lisent les regles" ON public.regles_editoriales FOR SELECT TO authenticated
  USING (public.can_write_content(auth.uid()));
DROP POLICY IF EXISTS "Admins ajoutent une regle de projet" ON public.regles_editoriales;
CREATE POLICY "Admins ajoutent une regle de projet" ON public.regles_editoriales FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(), 'admin') AND portee = 'projet');
DROP POLICY IF EXISTS "Redacteurs lisent les sources des regles" ON public.regles_editoriales_sources;
CREATE POLICY "Redacteurs lisent les sources des regles" ON public.regles_editoriales_sources FOR SELECT TO authenticated
  USING (public.can_write_content(auth.uid()));
DROP POLICY IF EXISTS "Admins sourcent une regle de projet" ON public.regles_editoriales_sources;
CREATE POLICY "Admins sourcent une regle de projet" ON public.regles_editoriales_sources FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(), 'admin') AND regle_code ~ '^ED-P-');
DROP POLICY IF EXISTS "Redacteurs lisent les versions des regles" ON public.regles_editoriales_versions;
CREATE POLICY "Redacteurs lisent les versions des regles" ON public.regles_editoriales_versions FOR SELECT TO authenticated
  USING (public.can_write_content(auth.uid()));
CREATE OR REPLACE FUNCTION public.garde_regles_editoriales()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  new.enonce := btrim(new.enonce);
  new.updated_at := now();
  new.updated_by := auth.uid();
  IF tg_op = 'UPDATE' AND (new.enonce, new.force, new.application, new.statut, new.assouplissement,
       new.justification, new.famille) IS DISTINCT FROM (old.enonce, old.force, old.application,
       old.statut, old.assouplissement, old.justification, old.famille) THEN
    new.version := old.version + 1;
  END IF;
  RETURN new;
END;
$$;
REVOKE ALL ON FUNCTION public.garde_regles_editoriales() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS regles_editoriales_garde ON public.regles_editoriales;
CREATE TRIGGER regles_editoriales_garde BEFORE INSERT OR UPDATE ON public.regles_editoriales
  FOR EACH ROW EXECUTE FUNCTION public.garde_regles_editoriales();
CREATE OR REPLACE FUNCTION public.version_regle_editoriale()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  motif text := btrim(coalesce(current_setting('cds.regle_motif', true), ''));
BEGIN
  IF tg_op = 'UPDATE' AND new.version = old.version THEN
    RETURN new;
  END IF;
  IF motif = '' THEN
    motif := CASE WHEN tg_op = 'INSERT' THEN 'Création' ELSE 'Mise à jour par le socle' END;
  END IF;
  INSERT INTO public.regles_editoriales_versions (regle_code, version, copie, motif, par)
  VALUES (new.code, new.version, to_jsonb(new) - 'created_at' - 'updated_at' - 'updated_by', motif, auth.uid())
  ON CONFLICT (regle_code, version) DO NOTHING;
  RETURN new;
END;
$$;
REVOKE ALL ON FUNCTION public.version_regle_editoriale() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS regles_editoriales_version ON public.regles_editoriales;
CREATE TRIGGER regles_editoriales_version AFTER INSERT OR UPDATE ON public.regles_editoriales
  FOR EACH ROW EXECUTE FUNCTION public.version_regle_editoriale();
CREATE OR REPLACE FUNCTION public.reglages_regles()
RETURNS text[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT coalesce(array_agg(k ORDER BY k), '{}') FROM jsonb_each(public.editorial_defaults()) AS e (k, v)
  WHERE jsonb_typeof(e.v) = 'boolean' AND (e.k LIKE 'exiger%' OR e.k = 'longueurs_seo')
$$;
REVOKE ALL ON FUNCTION public.reglages_regles() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reglages_regles() TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.changer_regle(_code text, _champs jsonb, _motif text)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  r public.regles_editoriales;
  cle text;
  v integer;
BEGIN
  IF NOT public.has_role(auth.uid(), 'admin') THEN
    RAISE EXCEPTION 'Réservé aux administrateurs.' USING ERRCODE = '42501';
  END IF;
  IF btrim(coalesce(_motif, '')) = '' THEN
    RAISE EXCEPTION 'Motif obligatoire.' USING ERRCODE = '23514';
  END IF;
  SELECT * INTO r FROM public.regles_editoriales WHERE code = _code;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Règle inconnue : %.', _code USING ERRCODE = 'P0002';
  END IF;
  FOR cle IN SELECT jsonb_object_keys(coalesce(_champs, '{}')) LOOP
    IF cle NOT IN ('enonce', 'force', 'application', 'statut', 'assouplissement', 'justification',
                   'a_revoir_le', 'famille') THEN
      RAISE EXCEPTION 'Champ non modifiable : %.', cle USING ERRCODE = '23514';
    END IF;
    IF r.portee = 'socle' AND cle IN ('enonce', 'force', 'application', 'famille') THEN
      RAISE EXCEPTION 'Règle du socle : l''assouplir ou la retirer, pas la réécrire. Ajouter une règle de projet au besoin.'
        USING ERRCODE = '23514';
    END IF;
  END LOOP;
  IF coalesce(_champs ->> 'statut', r.statut) <> r.statut THEN
    IF _champs ->> 'statut' IN ('assouplie', 'retiree') AND r.application = 'bloque' AND r.reglage IS NULL
       AND r.code <> 'ED-023' THEN
      RAISE EXCEPTION 'Règle % : contrôle de base de l''application, il reste actif et ne s''assouplit pas.', r.code
        USING ERRCODE = '23514';
    END IF;
    IF _champs ->> 'statut' = 'en_vigueur' AND r.reglage = ANY (public.reglages_regles())
       AND NOT coalesce((public.editorial_reglages() ->> r.reglage)::boolean, true) THEN
      RAISE EXCEPTION 'Réactiver d''abord le réglage % (onglet Réglages), puis remettre la règle % en vigueur.', r.reglage, r.code
        USING ERRCODE = '23514';
    END IF;
  END IF;
  PERFORM set_config('cds.regle_motif', left(btrim(_motif), 300), true);
  UPDATE public.regles_editoriales SET
    enonce = coalesce(_champs ->> 'enonce', enonce),
    force = coalesce(_champs ->> 'force', force),
    application = coalesce(_champs ->> 'application', application),
    statut = coalesce(_champs ->> 'statut', statut),
    assouplissement = coalesce(_champs ->> 'assouplissement', assouplissement),
    justification = coalesce(_champs ->> 'justification', justification),
    a_revoir_le = coalesce((_champs ->> 'a_revoir_le')::date, a_revoir_le),
    famille = coalesce(_champs ->> 'famille', famille)
  WHERE code = _code
  RETURNING version INTO v;
  PERFORM set_config('cds.regle_motif', '', true);
  RETURN v;
END;
$$;
REVOKE ALL ON FUNCTION public.changer_regle(text, jsonb, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.changer_regle(text, jsonb, text) TO authenticated;
CREATE OR REPLACE FUNCTION public.regle_libelle_statut(_statut text, _a_revoir_le date)
RETURNS text LANGUAGE sql STABLE SET search_path = public AS $$
  SELECT CASE
    WHEN _statut = 'retiree' THEN 'Retirée'
    WHEN _a_revoir_le < current_date THEN 'À revoir'
    WHEN _statut = 'assouplie' THEN 'Assouplie'
    ELSE 'En vigueur' END
$$;
GRANT EXECUTE ON FUNCTION public.regle_libelle_statut(text, date) TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.regles_sans_source()
RETURNS TABLE (code text, force text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT r.code, r.force FROM public.regles_editoriales r
  WHERE r.force IN ('texte', 'pratique') AND r.statut <> 'retiree'
    AND NOT EXISTS (SELECT 1 FROM public.regles_editoriales_sources s WHERE s.regle_code = r.code)
  ORDER BY r.code
$$;
REVOKE ALL ON FUNCTION public.regles_sans_source() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regles_sans_source() TO authenticated, service_role;
