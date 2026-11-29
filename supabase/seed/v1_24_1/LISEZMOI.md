# Socle 1.24.1 — blocs pour l'éditeur SQL de Lovable

Blocs 1 et 2 : même contenu que la migration
`supabase/migrations/20261128120000_v1_24_1_regles_texte_fermees.sql`, sans commentaires. Bloc 3 :
propre à une installation. Chaque bloc se passe seul, dans l'ordre, après ceux de la 1.24.0. Tous
sont rejouables.

Ordre avec le code : indifférent. Une règle imposée par un texte ne se retire plus ; l'écran 1.24.1
ne propose plus de la retirer, et la base refuse si un écran plus ancien le demande.

| Bloc                 | Effet                                                                   | Socle | Installation |
| -------------------- | ----------------------------------------------------------------------- | ----- | ------------ |
| `1_regles_texte.sql` | Une règle de texte retirée repasse en vigueur ; elle ne se retire plus. | oui   | oui          |
| `2_version.sql`      | Version 1.24.1 publiée (correctif), réglage « socle » à 1.24.1.         | oui   | oui          |
| `3_inscription.sql`  | Inscrit la mise à niveau 1.24.1 dans `socle_installation`.              | non   | oui          |
| `4_controle.sql`     | Contrôle : 3 lignes.                                                    | oui   | oui          |

## Résultat attendu du bloc 4

| Contrôle                     | Valeur |
| ---------------------------- | ------ |
| version du socle             | 1.24.1 |
| regles de texte hors vigueur | 0      |
| version 1.24.1 publiee       | 1      |
