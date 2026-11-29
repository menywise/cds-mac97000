UPDATE public.regles_editoriales SET statut = 'en_vigueur', assouplissement = ''
WHERE force = 'texte' AND statut = 'retiree';
ALTER TABLE public.regles_editoriales DROP CONSTRAINT IF EXISTS regles_editoriales_texte_ferme;
ALTER TABLE public.regles_editoriales ADD CONSTRAINT regles_editoriales_texte_ferme
  CHECK (force <> 'texte' OR statut = 'en_vigueur');
