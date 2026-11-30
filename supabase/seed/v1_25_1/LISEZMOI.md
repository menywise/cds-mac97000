# Socle 1.25.1 — blocs pour l'éditeur SQL de Lovable

Blocs 1 à 4 : même contenu que la migration
`supabase/migrations/20261130120000_v1_25_1_acces_achat.sql`, sans commentaires. Bloc 5 : propre à
une installation. Chaque bloc se passe seul, dans l'ordre, après ceux de la 1.25.0. Tous sont
rejouables.

**Ordre avec le code : la base d'abord.** Le code 1.25.1 lit les colonnes `offre_id` et
`duree_jours` des produits ; sans la base 1.25.1, la boutique ne se charge plus. L'inverse est sûr :
un code 1.25.0 sur une base 1.25.1 ne propose pas le genre « Accès en ligne ».

| Bloc                    | Effet                                                                      | Socle | Installation |
| ----------------------- | -------------------------------------------------------------------------- | ----- | ------------ |
| `1_produits_acces.sql`  | Genre de produit « acces » : offre ouverte, durée facultative.             | oui   | oui          |
| `2_caisse.sql`          | Passage en caisse : accès sans fichier, rachat d'un accès sans fin refusé. | oui   | oui          |
| `3_droits_commande.sql` | Droit créé à la commande payée, terminé au remboursement.                  | oui   | oui          |
| `4_version.sql`         | Version 1.25.1 publiée (brique), réglage « socle » à 1.25.1.               | oui   | oui          |
| `5_inscription.sql`     | Inscrit la mise à niveau 1.25.1 dans `socle_installation`.                 | non   | oui          |
| `6_controle.sql`        | Contrôle : 4 lignes.                                                       | oui   | oui          |

## Résultat attendu du bloc 6

| Contrôle               | Valeur |
| ---------------------- | ------ |
| version du socle       | 1.25.1 |
| genre acces accepte    | 1      |
| declencheur des droits | 1      |
| version 1.25.1 publiee | 1      |
