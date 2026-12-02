SELECT 'version du socle' AS controle, (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') AS valeur
UNION ALL SELECT 'script de mise a niveau au registre', (SELECT count(*) FROM public.registre WHERE type = 'script' AND identifiant = 'scripts/mise-a-niveau-sql.mjs')::text
UNION ALL SELECT 'elements hors registre', (SELECT count(*) FROM public.registre_manquants())::text
UNION ALL SELECT 'version 1.26.0 publiee', (SELECT count(*) FROM public.socle_versions WHERE version = '1.26.0' AND niveau = 'brique')::text;
