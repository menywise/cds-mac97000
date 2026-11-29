SELECT 'version du socle' AS controle, (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') AS valeur
UNION ALL SELECT 'regles de texte hors vigueur', (SELECT count(*) FROM public.regles_editoriales WHERE force = 'texte' AND statut <> 'en_vigueur')::text
UNION ALL SELECT 'version 1.24.1 publiee', (SELECT count(*) FROM public.socle_versions WHERE version = '1.24.1' AND niveau = 'correctif')::text;
