SELECT 'version du socle' AS controle, (SELECT value ->> 'version' FROM public.site_settings WHERE key = 'socle') AS valeur
UNION ALL SELECT 'genre acces accepte', (SELECT count(*) FROM pg_constraint WHERE conname = 'shop_products_kind_check' AND pg_get_constraintdef(oid) LIKE '%acces%')::text
UNION ALL SELECT 'declencheur des droits', (SELECT count(*) FROM pg_trigger WHERE tgname = 'shop_orders_droits_lecture')::text
UNION ALL SELECT 'version 1.25.1 publiee', (SELECT count(*) FROM public.socle_versions WHERE version = '1.25.1' AND niveau = 'brique')::text;
