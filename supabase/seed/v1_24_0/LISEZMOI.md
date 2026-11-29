# Socle 1.24.0 — blocs pour l'éditeur SQL de Lovable

Même contenu que la migration `supabase/migrations/20261127120000_v1_24_0_regles_editoriales.sql`,
sans commentaires. Chaque bloc se passe seul, dans l'ordre, après ceux de la 1.23.1. Tous sont
rejouables.

| Bloc               | Effet                                                                 | Socle | Installation |
| ------------------ | --------------------------------------------------------------------- | ----- | ------------ |
| `1_registre.sql`   | Tables du registre des règles éditoriales, garde-fous, `changer_regle`. | oui   | oui          |
