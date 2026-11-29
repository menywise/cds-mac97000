SELECT 'version du socle' AS controle, (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') AS valeur
UNION ALL SELECT 'fonction peut_lire', (to_regprocedure('public.peut_lire(uuid)') IS NOT NULL)::text
UNION ALL SELECT 'fonction texte_reserve', (to_regprocedure('public.texte_reserve(uuid)') IS NOT NULL)::text
UNION ALL SELECT 'texte reserve encore public', (SELECT count(*) FROM public.contenus_publics WHERE acces <> 'public' AND btrim(corps) <> '')::text
UNION ALL SELECT 'version 1.25.0 publiee', (SELECT count(*) FROM public.socle_versions WHERE version = '1.25.0' AND niveau = 'brique')::text;
