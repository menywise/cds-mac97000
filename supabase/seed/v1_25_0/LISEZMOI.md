# Socle 1.25.0 — blocs pour l'éditeur SQL de Lovable

Blocs 1 à 5 : même contenu que la migration
`supabase/migrations/20261129120000_v1_25_0_contenu_reserve.sql`, sans commentaires. Bloc 6 : propre
à une installation. Chaque bloc se passe seul, dans l'ordre, après ceux de la 1.24.1. Tous sont
rejouables.

**Ordre avec le code : la base d'abord.** Le code 1.25.0 lit les colonnes `acces`, `offre_id` et
`extrait_public` des articles ; sans la base 1.25.0, la page des articles ne se charge plus. L'inverse
est sûr : un code 1.24 sur une base 1.25.0 affiche les articles publics comme avant, et un article
réservé sans son texte (vitrine seule).

Une installation qui distingue ses membres (compte en attente, compte approuvé) déclare
`public.greffe_est_membre(uuid) RETURNS boolean` : `est_membre()` l'appelle si elle existe.

| Bloc                  | Effet                                                                          | Socle | Installation |
| --------------------- | ------------------------------------------------------------------------------ | ----- | ------------ |
| `1_offres_droits.sql` | Offres de lecture et droits de lecture.                                        | oui   | oui          |
| `2_acces.sql`         | Niveau d'accès des contenus, texte réservé rangé à part, manques sur ce texte. | oui   | oui          |
| `3_lecture.sql`       | `peut_lire`, `texte_reserve`, accorder et terminer un droit, `mes_droits`.     | oui   | oui          |
| `4_fins.sql`          | Fin des droits à la suppression d'un compte ; règle ED-042 outillée.           | oui   | oui          |
| `5_version.sql`       | Version 1.25.0 publiée (brique), réglage « socle » à 1.25.0.                   | oui   | oui          |
| `6_inscription.sql`   | Inscrit la mise à niveau 1.25.0 dans `socle_installation`.                     | non   | oui          |
| `7_controle.sql`      | Contrôle : 5 lignes.                                                           | oui   | oui          |

## Résultat attendu du bloc 7

| Contrôle                    | Valeur |
| --------------------------- | ------ |
| version du socle            | 1.25.0 |
| fonction peut_lire          | true   |
| fonction texte_reserve      | true   |
| texte reserve encore public | 0      |
| version 1.25.0 publiee      | 1      |
