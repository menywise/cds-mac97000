# Socle 1.24.0 — blocs pour l'éditeur SQL de Lovable

Même contenu que la migration `supabase/migrations/20261127120000_v1_24_0_regles_editoriales.sql`,
sans commentaires. Chaque bloc se passe seul, dans l'ordre, après ceux de la 1.23.1. Tous sont
rejouables.

| Bloc               | Effet                                                                 | Socle | Installation |
| ------------------ | --------------------------------------------------------------------- | ----- | ------------ |
| `1_registre.sql`   | Tables du registre des règles éditoriales, garde-fous, `changer_regle`. | oui   | oui          |
| `2_regles.sql`     | 55 règles génériques du socle et leurs sources ; rejouable sans toucher aux choix locaux. | oui   | oui          |
| `3_manques.sql`    | Les manques citent leur règle ; un réglage ne se désactive qu'après assouplissement ; alignement des réglages déjà à faux. | oui   | oui          |
