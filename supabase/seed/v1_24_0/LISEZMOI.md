# Socle 1.24.0 — blocs pour l'éditeur SQL de Lovable

Blocs 1 à 4 : même contenu que la migration
`supabase/migrations/20261127120000_v1_24_0_regles_editoriales.sql`, sans commentaires. Bloc 5 :
propre à une installation, à ne pas passer dans le socle. Chaque bloc se passe seul, dans l'ordre,
après ceux de la 1.23.1. Tous sont rejouables : un choix local sur une règle (assouplie, retirée)
reste.

**Ordre avec le code : la base d'abord.** Le code 1.24.0 lit le registre dans l'onglet Règles du
poste éditorial ; sans la base 1.24.0, l'onglet affiche « Registre absent » et rien d'autre ne
change. L'inverse est sûr : un code 1.23 sur une base 1.24.0 affiche les manques avec leur code de
règle en fin de message.

**Avant de passer le bloc 3** : un réglage éditorial déjà désactivé (`exiger_sources`,
`exiger_relecture`, `exiger_auteur`, `exiger_liens_interets`, `longueurs_seo`) fait passer sa règle à
« Assouplie », motif « Réglage antérieur à la version 1.24.0 ». Rien n'échoue. Ensuite, désactiver un
réglage demande d'assouplir sa règle d'abord, dans l'onglet Règles.

| Bloc                | Effet                                                                                             | Socle | Installation |
| ------------------- | ------------------------------------------------------------------------------------------------- | ----- | ------------ |
| `1_registre.sql`    | Tables du registre des règles éditoriales, garde-fous, `changer_regle`.                           | oui   | oui          |
| `2_regles.sql`      | 55 règles génériques du socle et leurs sources ; rejouable sans toucher aux choix locaux.         | oui   | oui          |
| `3_manques.sql`     | Les manques citent leur règle ; un réglage ne se désactive qu'après assouplissement ; alignement. | oui   | oui          |
| `4_version.sql`     | Version 1.24.0 publiée (brique), réglage « socle » à 1.24.0.                                      | oui   | oui          |
| `5_inscription.sql` | Inscrit la mise à niveau 1.24.0 dans `socle_installation`.                                        | non   | oui          |
| `6_controle.sql`    | Contrôle : 6 lignes.                                                                              | oui   | oui          |

## Résultat attendu du bloc 6

| Contrôle                       | Valeur |
| ------------------------------ | ------ |
| version du socle               | 1.24.0 |
| regles du socle                | 55     |
| regles sans source             | 0      |
| manques ou reglages sans regle | 0      |
| fonction changer_regle         | true   |
| version 1.24.0 publiee         | 1      |
