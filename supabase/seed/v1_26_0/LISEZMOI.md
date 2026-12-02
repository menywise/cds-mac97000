# Socle 1.26.0 — blocs pour l'éditeur SQL de Lovable

Blocs 1 et 2 : même contenu que la migration
`supabase/migrations/20261201120000_v1_26_0_mise_a_niveau_sql.sql`, sans commentaires. Bloc 3 :
propre à une installation, à ne pas passer dans le socle. Chaque bloc se passe seul, dans l'ordre,
après ceux de la 1.25.1. Tous sont rejouables.

**Ordre avec le code : indifférent.** La 1.26.0 n'apporte qu'un script
(`scripts/mise-a-niveau-sql.mjs`, `docs/MISE_A_NIVEAU.md`) ; la base reçoit sa ligne au registre et
la version. Aucun écran ne change.

| Bloc                | Effet                                                        | Socle | Installation |
| ------------------- | ------------------------------------------------------------ | ----- | ------------ |
| `1_registre.sql`    | Inscrit `scripts/mise-a-niveau-sql.mjs` au registre.         | oui   | oui          |
| `2_version.sql`     | Version 1.26.0 publiée (brique), réglage « socle » à 1.26.0. | oui   | oui          |
| `3_inscription.sql` | Inscrit la mise à niveau 1.26.0 dans `socle_installation`.   | non   | oui          |
| `4_controle.sql`    | Contrôle : 4 lignes.                                         | oui   | oui          |

## Résultat attendu du bloc 4

| Contrôle                            | Valeur                                                 |
| ----------------------------------- | ------------------------------------------------------ |
| version du socle                    | 1.26.0                                                 |
| script de mise a niveau au registre | 1                                                      |
| elements hors registre              | 0 (sinon : Admin → Registre, encart « Hors registre ») |
| version 1.26.0 publiee              | 1                                                      |
