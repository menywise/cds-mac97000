-- Socle 1.24.0 — registre des règles éditoriales (plan docs/plans/REGLES_EDITORIALES.md).
-- 1. Tables : la règle (code, famille, énoncé, force, application, codes de manque, réglage, portée,
--    version, date à revoir, statut, assouplissement, justification), ses sources datées, ses versions.
--    Garde-fous en base : force « sans source » justifiée, assouplissement motivé, règle imposée par un
--    texte jamais assouplie, source datée et en https. Écriture par changer_regle() (admins), motif
--    obligatoire ; une règle du socle s'assouplit ou se retire, elle ne se réécrit pas dans une
--    installation. Lecture : rédacteurs et admins. regles_sans_source() signale une règle de texte ou
--    de pratique sans source.
-- 2. Règles de départ : 55 règles génériques du socle (ED-001 à ED-055) et leurs sources datées.
-- 3. Liens : les manques citent leur règle, un réglage ne se désactive qu'après assouplissement.
-- 4. Version 1.24.0.
-- Rejouable sans danger. Écrit pour l'éditeur SQL de Lovable : ni antislash ni point d'interrogation,
-- aucune ligne vide dans une instruction.

-- 1. Tables et garde-fous --------------------------------------------------------------------------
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

-- 2. Règles de départ du socle ---------------------------------------------------------------------
-- 55 règles génériques, portée socle, à revoir le 29/11/2027 ; sources de l'annexe
-- docs/plans/annexes/regles-editoriales-sources.md, consultées le 29/11/2026, extraits seulement.
-- Rejouable : une règle ou une source déjà présente n'est pas touchée (le choix local reste).
INSERT INTO public.regles_editoriales (code, famille, enonce, force, application, codes_manque, reglage,
  justification, portee, a_revoir_le)
SELECT v.code, v.famille, v.enonce, v.force, v.application, v.codes_manque::text[], v.reglage,
  v.justification, 'socle', DATE '2027-11-29'
FROM (VALUES
  ('ED-001', 'sources', 'Chaque source a sa fiche : émetteur, type, auteur, dates de publication, de mise à jour et de consultation, adresse, liens d''intérêts.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-002', 'sources', 'Une source reçoit deux notes séparées : la fiabilité de la source, de A à F, et la crédibilité de l''affirmation, de 1 à 6.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-003', 'sources', 'Aucun article n''est publié sans au moins une source d''origine, citée avec son adresse.', 'pratique', 'bloque', '{sources}', 'exiger_sources', ''),
  ('ED-004', 'redaction', 'Le texte distingue le fait, l''analyse et l''opinion. Le lecteur sait toujours ce qu''il lit.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-005', 'transparence', 'Une allégation nutritionnelle ou de santé sur un aliment n''est publiée que si elle figure au registre de l''Union européenne.', 'texte', 'aucune', '{}', NULL, ''),
  ('ED-006', 'transparence', 'Chaque article affiche son auteur et sa fonction, ses dates, ses sources, et l''usage d''une IA s''il y en a eu un.', 'pratique', 'bloque', '{auteur}', 'exiger_auteur', ''),
  ('ED-007', 'veille', 'Chaque chiffre de veille porte sa provenance : outil, rapport, date, période, zone, langue et auteur de l''extraction.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-008', 'mesure', 'Des chiffres de nature différente ne s''additionnent jamais : clics, moyennes mensuelles, indices relatifs et fourchettes restent séparés.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-009', 'mesure', 'Les données des outils de mesure sont exportées avant la fin de leur durée de conservation.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-010', 'veille', 'Le cycle de veille est écrit et réglable. Le site ne se dit jamais conforme à une norme annulée.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-011', 'publication', 'Chaque sujet part d''un besoin écrit. Le volume publié suit la capacité de relecture humaine.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-012', 'gouvernance', 'La politique éditoriale tient en trois horizons liés : une stratégie pluriannuelle, un plan annuel et un bilan.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-013', 'cycle_de_vie', 'Chaque contenu a un propriétaire, un suppléant et une date de revue, avec un rappel.', 'pratique', 'rappel', '{}', 'delai_relecture_mois', ''),
  ('ED-014', 'cycle_de_vie', 'Un contenu en fin de vie connaît trois issues : mise à jour, retrait visible avec un bandeau, ou dépublication.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-015', 'transparence', 'Un contenu payé, sponsorisé ou affilié porte une mention claire et le nom de l''annonceur avant sa publication.', 'texte', 'aucune', '{}', NULL, ''),
  ('ED-016', 'publication', 'Une correction est datée et visible sur la page. Le lecteur dispose d''un moyen de se plaindre.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-017', 'calendrier', 'Chaque temps fort du calendrier porte son statut, légal, officiel, associatif ou commercial, et sa règle de calcul.', 'texte', 'aucune', '{}', NULL, ''),
  ('ED-018', 'calendrier', 'Les dates propres aux zones sont prises en compte : Alsace-Moselle, outre-mer, départements frontaliers pour les soldes.', 'texte', 'aucune', '{}', NULL, ''),
  ('ED-019', 'referencement', 'Chaque temps fort a une page permanente, à l''adresse sans année, gardée en ligne hors saison.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-020', 'calendrier', 'Une entorse à la ligne éditoriale passe par une fiche de justification, validée par un humain.', 'sans_source', 'aucune', '{}', NULL, 'Aucune doctrine reconnue trouvée lors de la recherche du 29/11/2026 : le choix reste humain, écrit et daté.'),
  ('ED-021', 'transparence', 'Une baisse de prix annoncée porte un prix de référence vérifiable : le plus bas des trente jours précédents.', 'texte', 'aucune', '{}', NULL, ''),
  ('ED-022', 'calendrier', 'Chaque temps fort a son rétroplanning, réglable par projet : bilan après l''événement, choix à six mois, publication à trois mois.', 'sans_source', 'aucune', '{}', NULL, 'Aucun délai officiel : recoupement de constats sur l''exploration des pages, leur classement et la préparation commerciale.'),
  ('ED-023', 'gouvernance', 'Chaque règle éditoriale affiche sa force et sa source, pour qu''un projet sache ce qu''il peut assouplir.', 'sans_source', 'bloque', '{}', NULL, 'Décision du propriétaire du socle, 29/11/2026.'),
  ('ED-024', 'gouvernance', 'La ligne éditoriale est écrite : objectifs, publics, sujets traités et refusés, rythme, formats et ton.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-025', 'gouvernance', 'Les publics visés sont décrits, trois à cinq au plus. Chaque contenu dit à qui il s''adresse en priorité.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-026', 'mesure', 'Des indicateurs et un tableau de bord suivent chaque étape du parcours du lecteur.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-027', 'redaction', 'Une charte de rédaction fixe le langage clair, les phrases courtes et une écriture non discriminante.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-028', 'referencement', 'Le portefeuille de mots-clés reste équilibré entre les intentions : s''informer, décider, acheter, trouver une marque.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-029', 'referencement', 'L''arborescence du site est décidée avant le contenu et écrite comme règle de l''installation.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-030', 'referencement', 'Les contenus restent lisibles par les moteurs de réponse par intelligence artificielle.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-031', 'publication', 'La sobriété éditoriale prime : publier moins, retirer ce qui ne sert plus.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-032', 'redaction', 'Un organisme soumis à l''obligation d''accessibilité publie des contenus accessibles et le déclare.', 'texte', 'aucune', '{}', NULL, ''),
  ('ED-033', 'publication', 'Un catalogue des formats existe, avec un gabarit par format : article, fiche, FAQ, glossaire, dossier, lettre.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-034', 'veille', 'Les types de veille sont nommés : marché, prix, référencement, réseaux sociaux, réglementation et médias.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-035', 'gouvernance', 'L''installation prévoit sa réponse à un avis négatif, à une rumeur et à une crise de réputation.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-036', 'redaction', 'Chaque contenu passe un contrôle des coquilles avant sa publication.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-037', 'gouvernance', 'Les lecteurs contribuent : leurs retours et leurs questions nourrissent les contenus.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-038', 'referencement', 'La popularité vient de liens donnés par d''autres sites de confiance. Aucun lien n''est acheté.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-039', 'publication', 'Chaque contenu est rattaché à une étape du parcours du lecteur.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-040', 'referencement', 'La longue traîne et les types de pages sont pensés. Deux contenus ne visent pas la même requête.', 'pratique', 'alerte', '{}', NULL, ''),
  ('ED-041', 'transparence', 'L''installation écrit sa règle sur la rédaction par une IA : permise, interdite, ou permise avec relecture humaine.', 'sans_source', 'aucune', '{}', NULL, 'Choix propre à chaque installation : aucune règle générale ne s''impose.'),
  ('ED-042', 'publication', 'L''installation écrit sa règle sur le contenu gratuit et le contenu réservé : qui lit quoi, et à quel titre.', 'sans_source', 'aucune', '{}', NULL, 'Choix propre à chaque installation : aucune règle générale ne s''impose.'),
  ('ED-043', 'publication', 'Un article n''est publié qu''après une relecture validée, datée et signée.', 'pratique', 'bloque', '{relecture}', 'exiger_relecture', ''),
  ('ED-044', 'referencement', 'Le titre compte de 10 à 70 caractères et la description de 70 à 160.', 'pratique', 'bloque', '{titre,description}', 'longueurs_seo', ''),
  ('ED-045', 'publication', 'Un contenu sans texte ne se publie pas.', 'sans_source', 'bloque', '{corps}', NULL, 'Contrôle de base du socle : un contenu vide n''a rien à publier.'),
  ('ED-046', 'referencement', 'Un lien interne pointe vers un contenu existant et en ligne.', 'pratique', 'bloque', '{liens}', NULL, ''),
  ('ED-047', 'referencement', 'Un article rattaché à un guide pilier contient un lien vers ce guide.', 'pratique', 'bloque', '{pilier}', NULL, ''),
  ('ED-048', 'transparence', 'Un article déclare ses liens d''intérêts, ou écrit « Aucun » s''il n''en a pas.', 'pratique', 'bloque', '{liens_interets}', 'exiger_liens_interets', ''),
  ('ED-049', 'publication', 'Un compte rendu nomme l''événement dont il rend compte et sa date.', 'sans_source', 'bloque', '{evenement}', NULL, 'Exigence du genre « compte rendu » du socle.'),
  ('ED-050', 'sources', 'Le niveau de preuve d''un article est choisi dans la liste de l''installation.', 'sans_source', 'bloque', '{niveau_preuve}', NULL, 'Échelle propre à chaque installation (réglage niveaux_preuve).'),
  ('ED-051', 'sources', 'Chaque appel de référence du texte renvoie à une référence de la bibliographie.', 'pratique', 'bloque', '{references}', NULL, ''),
  ('ED-052', 'publication', 'Un contenu qui contient un terme interdit de l''installation ne se publie pas.', 'sans_source', 'bloque', '{termes}', NULL, 'Liste tenue par chaque installation (termes interdits publics).'),
  ('ED-053', 'sources', 'Un sujet sensible, santé, argent ou sécurité, s''appuie sur des sources de la plus haute autorité.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-054', 'redaction', 'Quand le public l''exige, une version facile à lire et à comprendre accompagne le contenu.', 'pratique', 'aucune', '{}', NULL, ''),
  ('ED-055', 'gouvernance', 'Une personne nommée ou désignée dans un contenu en ligne peut exercer son droit de réponse.', 'texte', 'aucune', '{}', NULL, '')
) AS v (code, famille, enonce, force, application, codes_manque, reglage, justification)
ON CONFLICT (code) DO NOTHING;
INSERT INTO public.regles_editoriales_sources (regle_code, intitule, nature, edition, adresse, consultee_le, lue_en_entier)
SELECT v.regle_code, v.intitule, v.nature, v.edition, v.adresse, DATE '2026-11-29', false
FROM (VALUES
  ('ED-001', 'ISO 690:2021, références bibliographiques et citations', 'norme', '4e édition, 2021', NULL),
  ('ED-001', 'Grille CRAAP d''évaluation des sources (bibliothèques universitaires)', 'referentiel_public', '', NULL),
  ('ED-001', 'OMS et NAM : principes d''une source crédible d''information de santé', 'referentiel_public', '2021, phase II 2023', NULL),
  ('ED-002', 'Code d''évaluation des sources et des informations (doctrine OTAN AJP-2.1, cotes A à F et 1 à 6)', 'referentiel_public', '', NULL),
  ('ED-003', 'Charte de Munich : déclaration des devoirs et des droits des journalistes', 'referentiel_public', '1971', NULL),
  ('ED-003', 'Charte d''éthique professionnelle des journalistes (SNJ)', 'referentiel_public', 'version 2011', NULL),
  ('ED-004', 'Charte de Munich : déclaration des devoirs et des droits des journalistes', 'referentiel_public', '1971', NULL),
  ('ED-004', 'Charte d''éthique professionnelle des journalistes (SNJ)', 'referentiel_public', 'version 2011', NULL),
  ('ED-005', 'Règlement (CE) n° 1924/2006 concernant les allégations nutritionnelles et de santé', 'reglement', '', NULL),
  ('ED-006', 'Google Search Central : créer des contenus utiles, fiables et people-first', 'documentation_editeur', '', NULL),
  ('ED-006', 'OMS et NAM : principes d''une source crédible d''information de santé', 'referentiel_public', '2021, phase II 2023', NULL),
  ('ED-007', 'W3C PROV-O : ontologie de la provenance', 'norme', 'recommandation du 30/04/2013', 'https://www.w3.org/TR/prov-o/'),
  ('ED-007', 'Aide de Google Search Console : rapports de performances et conservation des données', 'documentation_editeur', '', NULL),
  ('ED-008', 'Aide de Google Search Console : rapports de performances et conservation des données', 'documentation_editeur', '', NULL),
  ('ED-009', 'Aide de Google Search Console : rapports de performances et conservation des données', 'documentation_editeur', '', NULL),
  ('ED-010', 'ISO 56006:2021, management de l''innovation, gestion de l''intelligence stratégique', 'norme', '2021 (NF ISO 56006, 2022)', NULL),
  ('ED-011', 'Google : règles contre le spam, abus de contenu à grande échelle', 'documentation_editeur', 'mars 2024, revue le 21/01/2025', NULL),
  ('ED-012', 'RGAA : schéma pluriannuel et plan annuel de mise en accessibilité', 'referentiel_public', '', NULL),
  ('ED-012', 'K. Halvorson, M. Rach, Content Strategy for the Web', 'ouvrage', '2e édition, 2012', NULL),
  ('ED-013', 'GOV.UK : conception des contenus et cycle de vie (publication, revue, retrait)', 'referentiel_public', '', NULL),
  ('ED-013', 'Digital.gov : stratégie de contenu et revue des contenus', 'referentiel_public', '', NULL),
  ('ED-014', 'GOV.UK : conception des contenus et cycle de vie (publication, revue, retrait)', 'referentiel_public', '', NULL),
  ('ED-015', 'Loi n° 2004-575 pour la confiance dans l''économie numérique, article 20', 'loi', '', NULL),
  ('ED-015', 'Code de la consommation, article L. 121-4, 11°', 'loi', '', NULL),
  ('ED-015', 'Loi n° 2023-451 du 9 juin 2023 visant à encadrer l''influence commerciale', 'loi', '', NULL),
  ('ED-016', 'COPE : pratiques fondamentales (Core Practices)', 'referentiel_public', '2017', NULL),
  ('ED-017', 'Code de commerce, article L310-3, et arrêté du 27/05/2019 fixant les dates des soldes', 'loi', '', NULL),
  ('ED-017', 'Code de l''action sociale et des familles, article R215-1 (fête des mères)', 'reglement', '', NULL),
  ('ED-017', 'Code du travail, article L3133-1 (jours fériés)', 'loi', '', NULL),
  ('ED-018', 'Code du travail, article L3133-1 (jours fériés)', 'loi', '', NULL),
  ('ED-018', 'Décret n° 83-1003 du 23/11/1983 (commémoration de l''abolition de l''esclavage)', 'reglement', '', NULL),
  ('ED-018', 'Code de commerce, article L310-3, et arrêté du 27/05/2019 fixant les dates des soldes', 'loi', '', NULL),
  ('ED-019', 'Google Search Central : pages des événements récurrents', 'documentation_editeur', '26/10/2020', NULL),
  ('ED-021', 'Code de la consommation, article L112-1-1 (annonce de réduction de prix)', 'loi', '', NULL),
  ('ED-024', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-024', 'K. Halvorson, M. Rach, Content Strategy for the Web', 'ouvrage', '2e édition, 2012', NULL),
  ('ED-025', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-025', 'S. Truphème, La boîte à outils de l''inbound marketing et du growth hacking (Dunod)', 'ouvrage', '2018', NULL),
  ('ED-026', 'S. Truphème, La boîte à outils de l''inbound marketing et du growth hacking (Dunod)', 'ouvrage', '2018', NULL),
  ('ED-026', 'C. Delabre, La boîte à outils du e-commerce (Dunod)', 'ouvrage', '2e édition, 2023', NULL),
  ('ED-027', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-028', 'B. Thiers, La boîte à outils du SEO (Dunod)', 'ouvrage', '2021', NULL),
  ('ED-029', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-029', 'B. Thiers, La boîte à outils du SEO (Dunod)', 'ouvrage', '2021', NULL),
  ('ED-030', 'P. Gastaud, S. Truphème, La boîte à outils du marketing digital (Dunod)', 'ouvrage', '2023', NULL),
  ('ED-031', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-032', 'Loi n° 2005-102 du 11/02/2005, article 47 (accessibilité des services de communication au public en ligne)', 'loi', '', NULL),
  ('ED-032', 'RGAA : schéma pluriannuel et plan annuel de mise en accessibilité', 'referentiel_public', '', NULL),
  ('ED-033', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-034', 'C. Delabre, La boîte à outils du e-commerce (Dunod)', 'ouvrage', '2e édition, 2023', NULL),
  ('ED-035', 'La boîte à outils du responsable de communication (Dunod)', 'ouvrage', '2016', NULL),
  ('ED-036', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-037', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-038', 'B. Thiers, La boîte à outils du SEO (Dunod)', 'ouvrage', '2021', NULL),
  ('ED-039', 'S. Truphème, La boîte à outils de l''inbound marketing et du growth hacking (Dunod)', 'ouvrage', '2018', NULL),
  ('ED-040', 'B. Thiers, La boîte à outils du SEO (Dunod)', 'ouvrage', '2021', NULL),
  ('ED-043', 'COPE : pratiques fondamentales (Core Practices)', 'referentiel_public', '2017', NULL),
  ('ED-043', 'Google Search Central : créer des contenus utiles, fiables et people-first', 'documentation_editeur', '', NULL),
  ('ED-044', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-044', 'B. Thiers, La boîte à outils du SEO (Dunod)', 'ouvrage', '2021', NULL),
  ('ED-046', 'B. Thiers, La boîte à outils du SEO (Dunod)', 'ouvrage', '2021', NULL),
  ('ED-046', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-047', 'S. Truphème, La boîte à outils de l''inbound marketing et du growth hacking (Dunod)', 'ouvrage', '2018', NULL),
  ('ED-048', 'COPE : pratiques fondamentales (Core Practices)', 'referentiel_public', '2017', NULL),
  ('ED-051', 'ISO 690:2021, références bibliographiques et citations', 'norme', '4e édition, 2021', NULL),
  ('ED-053', 'Google : consignes d''évaluation de la qualité de la recherche (E-E-A-T, YMYL)', 'documentation_editeur', 'révision du 11/09/2025', NULL),
  ('ED-053', 'OMS et NAM : principes d''une source crédible d''information de santé', 'referentiel_public', '2021, phase II 2023', NULL),
  ('ED-054', 'M. Gani, La boîte à outils écrire pour le Web (Dunod)', 'ouvrage', '2e édition, 2022', NULL),
  ('ED-055', 'Loi n° 2004-575 pour la confiance dans l''économie numérique, article 6, IV (droit de réponse en ligne)', 'loi', '', NULL)
) AS v (regle_code, intitule, nature, edition, adresse)
ON CONFLICT (regle_code, intitule) DO NOTHING;

-- 3. Liens avec les manques et les réglages --------------------------------------------------------
-- Chaque message de manques_contenu() finit par le code de sa règle (fonction renommée
-- manques_contenu_sans_regle, enveloppée). Un réglage exiger_* ne passe à faux qu'après
-- l'assouplissement de sa règle ; jamais pour une règle imposée par un texte. Les réglages déjà à faux
-- assouplissent leur règle (aligner_regles_reglages). regles_manquantes() signale un oubli.
DO $$
BEGIN
  IF to_regprocedure('public.manques_contenu_sans_regle(public.contenus_publics)') IS NULL THEN
    ALTER FUNCTION public.manques_contenu(public.contenus_publics) RENAME TO manques_contenu_sans_regle;
  END IF;
END;
$$;
CREATE OR REPLACE FUNCTION public.regle_du_code(_code text)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT r.code FROM public.regles_editoriales r
  WHERE _code = ANY (r.codes_manque) AND r.statut <> 'retiree'
  ORDER BY r.code
  LIMIT 1
$$;
REVOKE ALL ON FUNCTION public.regle_du_code(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regle_du_code(text) TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.regles_manquantes()
RETURNS TABLE (nature text, valeur text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  WITH codes AS (
    SELECT DISTINCT m[1] AS c
    FROM regexp_matches(pg_get_functiondef('public.manques_contenu_sans_regle(public.contenus_publics)'::regprocedure),
                        $re$code := '([a-z_]+)'$re$, 'g') AS m
  ), reglages AS (
    SELECT unnest(public.reglages_regles()) AS g
    UNION SELECT 'delai_relecture_mois'
  )
  SELECT 'code_manque'::text, c FROM codes
  WHERE NOT EXISTS (SELECT 1 FROM public.regles_editoriales r WHERE c = ANY (r.codes_manque))
  UNION ALL
  SELECT 'reglage'::text, g FROM reglages
  WHERE NOT EXISTS (SELECT 1 FROM public.regles_editoriales r WHERE r.reglage = g)
  ORDER BY 1, 2
$$;
REVOKE ALL ON FUNCTION public.regles_manquantes() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regles_manquantes() TO authenticated, service_role;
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
  avant := public.editorial_defaults() || CASE WHEN tg_op = 'UPDATE' THEN coalesce(old.value, '{}'::jsonb)
    ELSE coalesce((SELECT value FROM public.site_settings WHERE key = new.key), '{}'::jsonb) END;
  apres := public.editorial_defaults() || coalesce(new.value, '{}'::jsonb);
  FOREACH cle IN ARRAY public.reglages_regles() LOOP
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
  FOREACH cle IN ARRAY public.reglages_regles() LOOP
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

-- 4. Version -------------------------------------------------------------------------------------
INSERT INTO public.socle_versions (version, niveau, publie_le, resume, detail, migration_reference)
VALUES ('1.24.0', 'brique', '2026-11-29',
  'Registre des règles éditoriales : chaque règle dit sa force, sa source, son application et ses versions.',
  'Tables regles_editoriales, regles_editoriales_sources et regles_editoriales_versions ; 55 règles génériques du socle (ED-001 à ED-055) avec leurs sources datées. Une règle change par changer_regle(), motif obligatoire ; une règle imposée par un texte ne s''assouplit pas ; une règle du socle ne se réécrit pas dans une installation. Chaque manque avant publication cite sa règle ; un réglage exiger ne se désactive qu''après assouplissement de sa règle. Onglet Règles du poste éditorial.',
  '20261127120000_v1_24_0_regles_editoriales')
ON CONFLICT (version) DO NOTHING;
INSERT INTO public.site_settings (key, value)
VALUES ('socle', jsonb_build_object('version', '1.24.0', 'publie_le', '2026-11-29',
  'migration_reference', '20261127120000_v1_24_0_regles_editoriales'))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
WHERE string_to_array(coalesce(public.site_settings.value ->> 'version', '0.0.0'), '.')::int[]
      < string_to_array('1.24.0', '.')::int[];
