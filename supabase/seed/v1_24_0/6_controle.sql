SELECT 'version du socle' AS controle, (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') AS valeur
UNION ALL SELECT 'regles du socle', (SELECT count(*) FROM public.regles_editoriales WHERE portee = 'socle')::text
UNION ALL SELECT 'regles sans source', (SELECT count(*) FROM public.regles_sans_source())::text
UNION ALL SELECT 'manques ou reglages sans regle', (SELECT count(*) FROM public.regles_manquantes())::text
UNION ALL SELECT 'fonction changer_regle', (to_regprocedure('public.changer_regle(text, jsonb, text)') IS NOT NULL)::text
UNION ALL SELECT 'version 1.24.0 publiee', (SELECT count(*) FROM public.socle_versions WHERE version = '1.24.0' AND niveau = 'brique')::text;
