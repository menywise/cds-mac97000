# Plan : contenu réservé aux membres (socle 1.25.0 et 1.25.1)

Statut : **approuvé** le 29/11/2026 ; découpe et direction validées par le propriétaire le 29/11/2026
(« ça me va jusqu'à la 1.25.1 en incluant les fins de droit ») ; à approuver avant le plan de
construction.

## 1. Intention

Une installation publie des contenus que seuls certains comptes lisent : tout membre approuvé, ou
les comptes qui ont un droit sur une offre (un pack de contenus). Le droit vient d'un admin
(1.25.0) ou d'un achat dans la boutique (1.25.1) ; l'abonnement récurrent viendra en 1.26.0. Les
admins lisent toujours (décision du propriétaire, 29/11/2026). Un droit a une fin : date d'échéance,
remboursement, retrait par un admin, compte supprimé.

Le plan des contenus éditoriaux avait reporté ce chantier avec sa consigne : texte protégé, lu par
une fonction qui vérifie le droit du lecteur, sans fuite par la recherche, les extraits, le
maillage ni les données structurées (`CONTENUS_EDITORIAUX.md`, « Reste à faire après le lot 7 »).

## 2. Buts, hors champ, anti-buts

**Buts**

- Un article a un niveau d'accès : `public`, `membres` (compte approuvé), `offre` (droit sur une
  offre de lecture).
- Le texte d'un contenu réservé ne sort jamais vers qui n'a pas le droit : page, recherche du site,
  recherche d'articles et ses extraits, flux RSS, plan du site, « À lire ensuite », adresse des
  agents, outils MCP, export.
- Un seul point de vérité : `peut_lire(contenu_id)` ; les admins y répondent toujours oui.
- Toute fin de droit coupe l'accès aussitôt, et l'historique (qui a eu quel droit, d'où, jusqu'à
  quand, pourquoi il a pris fin) reste.
- La règle ED-042 (contenu gratuit ou réservé) passe d'« Pas encore outillée » à « Rappel » : chaque
  installation dit par écrit qui lit quoi.

**Hors champ**

- Abonnement récurrent Stripe (1.26.0).
- Paiement par contenu à l'unité hors boutique ; codes promotionnels ; essai gratuit.
- Contenus réservés dans les pages libres (`pages`) et les formations : le texte de ces modules a
  déjà ses propres règles d'accès.

**Anti-buts**

- Un texte réservé lisible par un visiteur, par une requête directe à l'interface de données.
- Un droit perdu (remboursement, échéance) qui laisse l'accès ouvert.
- Un historique effacé à la fin d'un droit.
- Un moteur de recherche qui voit autre chose que le visiteur sans le balisage qui le dit (risque de
  pénalité pour contenu masqué).

## 3. Modèle

### 3.1 Niveau d'accès d'un contenu

- `contenus_publics.acces` : `public` (défaut), `membres`, `offre` ;
  `contenus_publics.offre_id` : obligatoire si `acces = 'offre'`, vide sinon.
- Le titre, la description, le chapô, l'image, les étiquettes et la rubrique d'un contenu réservé
  restent publics : ils servent de vitrine. Un **extrait public** facultatif (`extrait_public`, 600
  caractères au plus) s'affiche sous le chapô.

### 3.2 Le texte réservé, rangé à part

- Table `contenus_reserves (contenu_id PK, corps, sources, references_texte)` : le texte et ce qui en
  dérive. Lecture par la seule fonction `texte_reserve(contenu_id)`, qui appelle `peut_lire()`.
  Aucune politique de lecture directe pour `anon` ni `authenticated`.
- Un contenu passé en `membres` ou `offre` voit son `corps` déplacé dans `contenus_reserves` par la
  base (déclencheur) ; `contenus_publics.corps` reste vide. Repassé en `public`, le texte revient.
  Ainsi la recherche, le flux, le plan du site et le maillage, qui lisent `contenus_publics.corps`,
  ne voient rien : la fuite est fermée par construction, pas par vigilance.
- Ce qui lit le texte pour un contrôle (manques avant publication : texte vide, liens internes,
  appels de références ; termes interdits ; versions du texte) lit `corps` ou le texte réservé : une
  fonction `texte_de(contenu)` le rend, côté serveur seulement.

### 3.3 Offres et droits

- `offres_lecture (id, slug, nom, description, active)` : un pack. Un contenu `offre` appartient à
  une offre (relation simple ; plusieurs offres par contenu : hors champ).
- `droits_lecture (id, user_id, offre_id NULL = tous les contenus « membres » et « offre »,
origine, debut, fin NULL = sans fin, motif_fin, fini_le, accorde_par, commande_id NULL)` :
  - origine : `admin` (1.25.0), `achat` (1.25.1), `abonnement` (1.26.0, réservé) ;
  - un droit ne s'efface pas : il **se termine** (`fini_le`, `motif_fin` : `echeance`,
    `remboursement`, `retrait_admin`, `compte_supprime`).
- `peut_lire(_contenu uuid) RETURNS boolean` :
  - contenu `public` et en ligne : oui ;
  - admin : oui, toujours ;
  - `membres` : compte approuvé (rôle membre ou au-dessus), **ou** un droit en cours ;
  - `offre` : un droit en cours sur cette offre, ou sur toutes (`offre_id` vide) ;
  - droit en cours : `debut <= now()`, `fin` vide ou future, `fini_le` vide.
- `mes_droits()` : les droits du compte, en cours et terminés, pour l'écran « Mon compte ».

### 3.4 Fins de droit

| Cas                    | Ce que fait la base                                                                                                                                    | Trace                           |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------- |
| Échéance               | Rien à faire : `peut_lire()` compare la date. Une tâche planifiée existante pose `fini_le` et `motif_fin = 'echeance'` le lendemain, pour l'historique | ligne conservée                 |
| Remboursement (1.25.1) | La commande passe `refunded` : un déclencheur termine les droits nés de cette commande                                                                 | `motif_fin = 'remboursement'`   |
| Retrait par un admin   | `terminer_droit(id, motif)`, motif obligatoire                                                                                                         | `motif_fin = 'retrait_admin'`   |
| Compte supprimé        | Les droits du compte sont terminés avant la suppression ; la ligne garde l'identifiant, pas l'adresse                                                  | `motif_fin = 'compte_supprime'` |

Un remboursement partiel ne coupe pas l'accès (hors champ : géré à la main par un admin).

### 3.5 Achat dans la boutique (1.25.1)

- Nouveau genre de produit `acces` (`shop_products.kind`), avec `offre_id` et une durée facultative
  (`duree_jours`, vide = sans fin). Il n'exige pas de fichier, contrairement à `pdf` et `ebook`.
- Commande payée (`paid`) : un déclencheur crée le droit (`origine = 'achat'`, `commande_id`,
  `fin = debut + duree_jours`). Commande `refunded` : le droit se termine (3.4).
- Renonciation au droit de rétractation : la boutique la recueille déjà avant paiement
  (`waiver_accepted_at`) ; un produit `acces` l'exige comme un fichier numérique. Texte de la
  mention à vérifier par le propriétaire (Code de la consommation, article à citer).
- Un même compte ne rachète pas une offre dont il a un droit en cours sans fin (même garde que pour
  un fichier déjà acheté).

### 3.6 Lecture côté site

- Page d'article : texte via `texte_reserve()` si `peut_lire()`, sinon chapô, extrait public et un
  encart : « Réservé aux membres » ou « Inclus dans l'offre <nom> », avec le bouton de connexion ou
  le produit de la boutique qui ouvre l'offre.
- Données structurées : `isAccessibleForFree: false` et `hasPart` (`WebPageElement`, sélecteur de
  la zone réservée) sur un contenu réservé, selon la consigne de Google pour les contenus payants
  `[à relire sur la documentation de Google]`.
- Flux RSS et plan du site : un contenu réservé y figure avec son titre et sa description, jamais
  son texte. La recherche du site le trouve par son titre, son chapô et son extrait public.

### 3.7 Écrans

- Poste éditorial, fiche d'un article : choix du niveau d'accès et de l'offre, extrait public.
- Admin → Offres de lecture : offres, droits en cours et terminés, accorder un droit (compte,
  offre, durée), terminer un droit (motif).
- Mon compte : mes droits, en cours et terminés, avec leur origine et leur fin.

## 4. Contraintes du socle

- Deux versions : **1.25.0** (brique : accès, texte protégé, offres, droits par un admin, fins de
  droit) et **1.25.1** (brique : achat dans la boutique, fin par remboursement). Méthode habituelle
  (migration, blocs `supabase/seed/vX/`, tests `tests/db/test_55_*` et `test_56_*`, `MISE_A_NIVEAU`).
- Module : l'accès réservé dépend du module `blog` ; l'achat dépend aussi de `shop`.
- Droits : lecture des offres par tous (vitrine) ; droits lisibles par leur titulaire et les admins ;
  écriture des droits par les admins et par la base (achat) seulement.
- Registre : la tâche planifiée qui pose les fins par échéance s'inscrit par `registre_inscrire`.
- Copie exacte : règles pures dans `src/lib/acces-contenus.ts`.

## 5. Approches étudiées

| #   | Approche                                                                                  | Retenue                                                                                                                                                              |
| --- | ----------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | **Texte réservé déplacé dans une table à part**, lu par une fonction qui vérifie le droit | **Oui** : la fuite est fermée par construction ; recherche, flux et maillage n'ont rien à changer                                                                    |
| 2   | Texte gardé dans `contenus_publics`, politique de lecture par ligne qui filtre            | Non : la politique protège la ligne entière (titre et vitrine compris) ou rien ; chaque fonction de recherche, d'extrait et de maillage devrait être revue une à une |
| 3   | Masquage à l'écran seulement                                                              | Non : le texte reste lisible par l'interface de données                                                                                                              |

## 6. Garde-fous et tests

- `test_55_contenu_reserve.sql` : visiteur, membre approuvé, compte sans droit, compte avec droit
  sur l'offre, droit échu, droit terminé, admin ; requête directe sur `contenus_reserves` refusée ;
  `search_site`, `recherche_articles` et le flux ne renvoient aucun mot du texte réservé ; passage
  `public` → `offre` → `public` sans perte du texte ; manques avant publication calculés sur le texte
  réservé ; fin par retrait et par suppression de compte, historique conservé.
- `test_56_acces_achat.sql` : commande payée → droit ; remboursement → fin ; durée respectée ;
  rachat refusé tant qu'un droit sans fin est en cours ; produit `acces` sans fichier accepté.
- Recette à l'écran : page réservée vue en visiteur, en membre et en admin (`tests/e2e/plan.ts`).

## 7. Décisions du propriétaire (29/11/2026)

1. Un membre approuvé lit tous les contenus « Réservé aux membres » sans droit particulier.
2. Renonciation au droit de rétractation : le texte proposé par la session est validé. C'est celui
   que le socle affiche déjà pour un contenu numérique (`RetractionWaiver`, art. L221-28 13° du Code
   de la consommation), avec pour sujet « cet accès en ligne ».
3. Mots validés : « Réservé aux membres », « Inclus dans l'offre … ».
