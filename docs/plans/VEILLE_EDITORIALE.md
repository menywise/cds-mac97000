# Plan : veille éditoriale (thématiques, mots-clés, concurrents, sources, pistes)

Statut : **reporté** le 29/11/2026 : la version 1.24.0 est le registre des règles éditoriales (`REGLES_EDITORIALES.md`, §10). Ce plan sera refondu sur le modèle d'une application de veille existante.
Date : 29/11/2026. Version visée : après 1.24.0, à refondre.

## 1. Intention

Le socle sait écrire, relire, publier et mailler un article (plan `CONTENUS_EDITORIAUX.md`, lots 1
à 7). Il ne sait pas **d'où vient le sujet** : quelles thématiques un projet aborde, ce que les
lecteurs cherchent, qui se place déjà sur ces recherches, quelles sources suivre.

Cette version donne à toute installation la structure de départ pour **partir de l'inconnu** :
un projet dont on ne connaît ni la niche, ni les concurrents, ni les mots-clés. Elle ne dépend
d'aucune thématique : un site de bien-être, un auteur auto-édité ou un cabinet l'utilisent pareil.

Méthode visée, dans l'ordre :

1. nommer les thématiques du projet ;
2. relever ce que les lecteurs cherchent sur chacune (mots-clés, avec la mesure et sa source) ;
3. relever les sites qui se placent sur ces recherches, puis leur structure ;
4. recenser les sources à suivre, avec une date de passage ;
5. tirer de tout cela des **pistes** d'articles, que l'humain retient ou abandonne ;
6. une piste retenue devient une idée dans le circuit éditorial existant.

Le classement du blog (rubriques, étiquettes, séries, guides piliers) se décide **après**, quand
les regroupements se voient. Ce plan ne le fixe pas.

## 2. Ce qui fonde ce plan : le premier essai (base44, sous-projet auteur auto-édité)

Un premier atelier éditorial a été construit hors du socle, sur base44. Bilan relevé dans son
outil le 29/11/2026, en chiffres :

| Constat                                | Mesure                                                  | Ce que le socle en retient                                                     |
| -------------------------------------- | ------------------------------------------------------- | ------------------------------------------------------------------------------ |
| Idées produites sans tri humain        | 160 idées, 158 restées « idée », 0 texte, 0 publication | Une **porte humaine** : une piste n'entre au circuit que retenue               |
| Aucun statut de sortie                 | les idées mortes restent ouvertes                       | Statut **abandonnée**, avec motif ; jamais d'effacement                        |
| Chiffres SEO estimés par une IA        | 372 mots-clés, volume et difficulté sans source         | **Provenance obligatoire** : chaque mesure dit son outil et sa date            |
| Note de qualité jamais réglée          | seuil 25, 0 rejet sur 372                               | **Aucune note calculée** dans cette version                                    |
| Classement en texte libre              | 75 articles sans catégorie, 7 libellés hors liste       | Listes fermées par clé étrangère (déjà la règle des rubriques et étiquettes)   |
| Veille déclarée, jamais tenue          | 15 sources, 0 date de passage                           | **Date « à revoir »** calculée, sources en retard en tête (modèle du registre) |
| Concurrents sortis d'une IA            | 4 noms, aucune trace de méthode                         | Un site concurrent naît **d'une recherche tracée**                             |
| Rien de journalisé                     | moitié des questions du bilan sans réponse              | Chaque relevé est une ligne de `recherches`                                    |
| Champs manquants dans les retours d'IA | valeurs par défaut posées en silence                    | Contraintes SQL : la base **refuse**, elle ne devine pas                       |

Ce qui est gardé de cet essai : aucune IA dans l'application ; la recherche se fait dehors, par
l'humain ou un co-intervenant IA, et revient en base sous un format imposé. Ce qui change : pas de
JSON, des tables SQL et leurs contraintes ; import par Admin → Tables (CSV) ou par une action
d'agent déclarée.

## 3. Buts, hors champ, anti-buts

**Buts**

- Une installation range sa recherche de niche dans sa propre base, reliée à ses articles.
- Toute mesure chiffrée porte sa provenance (outil, date, recherche d'origine).
- Rien n'entre dans le circuit éditorial sans un choix humain.
- Une idée, une piste ou une source qu'on écarte sort des listes sans être effacée.
- Les exports gratuits (Search Console, planificateur de mots-clés, tendances, suggestions de
  recherche) s'importent en CSV sans écran neuf.

**Hors champ de cette version**

- Note ou classement automatique des mots-clés (à concevoir sur des données réelles, plus tard).
- Actions d'agent (voir §8).
- Connexion à un service payant de données de recherche (la provenance le permettra sans changer
  le modèle).
- Écran dédié de veille : la saisie passe par Admin → Tables ; un écran viendra dans un lot suivant
  si l'usage le demande.
- Lecture automatique des sources (flux RSS, robots).
- Décision du classement du blog.

**Anti-buts** (échecs même si tout fonctionne)

- Un chiffre affiché sans sa source.
- Des centaines de pistes que personne ne trie : la liste « à trier » doit rester visible et
  comptée.
- Un appel à une IA depuis l'application.
- Un nom de projet, de niche ou de concurrent écrit dans le socle (code, données de départ, tests).

## 4. Contraintes du socle

- Méthode de version : migration `AAAAMMJJ120000_v1_24_0_<nom>.sql`, blocs rejouables
  `supabase/seed/v1_24_0/` (`LISEZMOI.md`, bloc de contrôle), test `tests/db/test_53_*.sql`,
  tests unitaires, ligne dans `docs/MISE_A_NIVEAU.md`, `SOCLE_VERSION` monté.
- SQL écrit pour l'éditeur de Lovable (ni antislash, ni point d'interrogation, aucune ligne vide
  dans une instruction), rejouable.
- Registre : module, tables et fonctions inscrits par `public.registre_inscrire(...)` ; témoin pour
  le radar (une table nouvelle).
- Noms français, comme `contenus_publics`.
- Droits : **admins seuls** (décision du propriétaire, 29/11/2026), en lecture comme en écriture.
  Les rédacteurs suivent les directives des admins ; ils ne prennent pas part aux décisions de
  premier plan (thématiques, recherches, pistes retenues ou abandonnées). Aucune lecture par un
  rédacteur, un membre ni un visiteur. Admin → Tables, déjà réservé aux admins, ne change pas.
- Module facultatif `veille` dans `src/config/modules.ts`, **inactif par défaut**, qui exige le
  module `blog` (choix de la session : une installation sans blog n'en a pas l'usage). Tables
  créées partout, comme les autres modules ; module coupé, ses fonctions refusent.
- Charte : aucune page publique nouvelle, donc rien à contraster dans cette version.
- Copie exacte pour les installations : les règles pures éventuelles vont dans un fichier
  `src/lib/veille.ts` sans dépendance.

## 5. Approches étudiées

| #   | Approche                                                                             | Retenue                                                                                                   |
| --- | ------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------- |
| 1   | **Dans le socle**, version 1.24.0 : tables communes, statut d'abandon, porte humaine | **Oui** (choix du propriétaire, 29/11/2026)                                                               |
| 2   | Greffe d'un clone d'abord, remontée au socle ensuite                                 | Non : le statut d'abandon touche le circuit du socle, interdit à un clone ; travail fait deux fois        |
| 3   | Base de pilotage hors des sites, chaque site reçoit ses mots-clés retenus            | Non : deux bases à synchroniser, lien mot-clé ↔ article cassé, un projet cédé partirait sans sa recherche |

Source des chiffres (choix du propriétaire, 29/11/2026) : **outils gratuits** pour démarrer.
Un service payant pourra s'ajouter : c'est une valeur d'`outil`, pas un changement de modèle.

## 6. Modèle de données

Toutes les tables : `id uuid`, `created_at`, `updated_at`, sécurité par ligne activée, droits du
§4. Les libellés courts sont bornés (2 à 120 caractères), les adresses en `https://`.

### 6.1 `thematiques`

Les sujets que le projet aborde. Deux niveaux au plus (thématique, sous-thématique), comme les
rubriques.

- `slug` unique, `libelle`, `description`, `parent_id` (deux niveaux au plus), `ordre` ;
- `rubrique_id` facultatif : la rubrique du blog qui la porte, une fois décidée ;
- `statut` : `active` ou `archivee`.

### 6.2 `recherches` — le journal, source de toute provenance

Une ligne par relevé fait dehors.

- `thematique_id` (facultatif : une recherche peut précéder les thématiques) ;
- `objet` : `mots_cles`, `concurrents`, `sources`, `pistes`, `autre` ;
- `question` : ce qu'on a cherché, en clair (obligatoire) ;
- `outil` : nom de l'outil ou de la méthode (obligatoire, texte libre borné) ;
- `faite_le` (date, obligatoire, pas dans le futur), `faite_par` (compte ou clé d'agent) ;
- `periode_debut`, `periode_fin` facultatives (fenêtre des données de l'outil) ;
- `notes`.

### 6.3 `mots_cles` et `mots_cles_mesures`

Le terme est séparé de ses mesures : un même mot-clé se mesure plusieurs fois, par plusieurs
outils, et aucune mesure n'existe sans sa recherche.

`mots_cles` :

- `terme` (unique sur sa forme normalisée : minuscules, sans accents, espaces réduits) ;
- `thematique_id` (obligatoire) ;
- `intention` : `comprendre`, `comparer`, `agir` ou vide, mêmes valeurs que
  `contenus_publics.intention` (choix de la session : une valeur que l'article refuserait ne sert
  à rien) ;
- `statut` : `a_trier`, `retenu`, `ecarte` (motif obligatoire si écarté) ;
- `recherche_id` (obligatoire) : la recherche qui l'a fait naître.

`mots_cles_mesures` :

- `mot_cle_id`, `recherche_id` (obligatoires) ;
- `volume_bas`, `volume_haut` (entiers, facultatifs ; une valeur exacte = deux bornes égales ;
  les fourchettes du planificateur de mots-clés tiennent telles quelles) ;
- `impressions`, `clics`, `position_moyenne` (facultatifs : mesures du site lui-même) ;
- `tendance` : texte court facultatif (« en hausse », « saisonnière : janvier ») ;
- au moins une valeur renseignée, sinon la base refuse.

Lecture commode : une vue `mots_cles_derniere_mesure` (dernière mesure par terme et par outil).

### 6.4 `sites_concurrents` et `concurrents_positions`

`sites_concurrents` :

- `domaine` unique (sans protocole ni chemin), `nom` ;
- `thematique_id` ; `recherche_id` (obligatoire) : la recherche qui l'a fait trouver ;
- `structure_relevee` : rubriques, formats, fréquence observés (texte) ;
- `forces`, `manques` (texte) ;
- `statut` : `a_etudier`, `etudie`, `ecarte` (motif si écarté) ; `a_revoir_le` facultatif.

`concurrents_positions` : quel site sort sur quel mot-clé, d'après quelle recherche.

- `site_id`, `mot_cle_id`, `recherche_id` (obligatoires), `rang` (1 à 100, facultatif), `adresse`
  de la page qui se place (https, facultative).

### 6.5 `sources_veille`

- `nom`, `adresse` (https, unique), `type` : `site`, `lettre`, `podcast`, `video`, `reseau`,
  `livre`, `autre` ;
- `thematique_id` ; `recherche_id` (facultatif : une source peut venir de l'expérience) ;
- `frequence_jours` (1 à 365, obligatoire), `dernier_passage` (date, facultative) ;
- `a_revoir_le` calculé : `dernier_passage + frequence_jours`, ou aujourd'hui si jamais passée ;
- `statut` : `active` ou `archivee`.

Fonction `sources_a_revoir()` : sources actives dont la date est passée, les plus en retard en tête.

### 6.6 `pistes` — la porte humaine

Un sujet d'article candidat. Les pistes peuvent être nombreuses ; elles ne touchent pas au circuit
éditorial tant qu'elles ne sont pas retenues.

- `titre`, `angle` (texte), `thematique_id` (obligatoire) ;
- `mot_cle_id` facultatif (la requête visée) ; `recherche_id` (obligatoire) ;
- `statut` : `a_trier`, `retenue`, `abandonnee` ; motif obligatoire si abandonnée ;
- `contenu_id` : l'article créé quand la piste est retenue (unique).

**Retenir une piste = passer son statut à `retenue`** (choix de la session, après relecture : Admin
→ Tables n'appelle aucune fonction, il écrit des lignes). Un déclencheur fait alors le travail :
il crée l'article dans `contenus_publics` au statut `idee`, recopie le titre, l'angle (dans le
chapô), l'intention et `mot_cle_id` (donc `requete_visee`), pose la rubrique portée par la
thématique si elle existe, relie `contenu_id`. Une piste retenue ne repasse ni à `a_trier` ni à
`retenue` une seconde fois. Article effacé par un admin : `contenu_id` revient à vide et la piste à
`a_trier`.

Compteurs `pistes_a_trier()` et `sources_a_revoir()` : affichés dans l'onglet Pilotage existant
(« santé du contenu », socle 1.15.0), deux lignes de plus, visibles des seuls admins, pour qu'aucune liste ne grossisse en
silence (anti-but du §3). C'est le seul ajout d'écran de cette version.

## 7. Changements au circuit éditorial (`contenus_publics`)

1. **Statut d'abandon** pour un article, libellé « Abandonné » (« Abandonnée » pour une piste ;
   valeurs `abandonne` et `abandonnee`, accord du mot comme `pret` et `publie`) : depuis `idee` ou
   `redaction`, vers `abandonne`, motif obligatoire (même mécanisme que le retour « à relire » :
   `cds.motif_statut`). **Admin seul**, pour abandonner comme pour reprendre :
   abandonner un sujet est une décision de premier plan. Retour vers `idee` sans motif. Un article abandonné ne compte plus dans
   la détection de cannibalisation (`requete_en_double`). Sa piste reste `retenue` : elle garde la
   trace de ce qui a été tenté. Un article abandonné n'apparaît ni dans les listes de travail du poste Éditorial
   (hors filtre), ni en ligne. `garde_statut_contenus`, `editorial-regles.ts` (`STATUTS`,
   `actionsPossibles`, `prochaineAction`) et la contrainte de statut suivent. Journal des statuts
   inchangé : l'abandon y est tracé comme tout passage.
2. **Lien vers le mot-clé** : colonne `mot_cle_id` facultative. Quand elle est posée et que
   `requete_visee` est vide, la base la remplit avec le terme. La détection de cannibalisation
   existante (même `requete_visee`) continue de fonctionner.

## 8. Import et saisie

- Admin → Tables lit les nouvelles tables d'elles-mêmes (socle 1.18.0) : grille, fiche, import CSV
  avec erreurs ligne par ligne. L'écran ne voit que les tables (pas les vues) et n'appelle aucune
  fonction : tout le modèle s'utilise donc par écriture de lignes et déclencheurs.
- Import d'un export d'outil : une **table de dépôt** `imports_mots_cles` (vraie table, donc visible
  dans l'écran) : `recherche_id`, `thematique` (slug), `terme`, mesures. Un déclencheur à
  l'insertion retrouve la thématique, crée ou retrouve le terme, ajoute la mesure, puis marque la
  ligne `traitee` ou `refusee` avec la raison. L'admin crée la recherche, copie son
  identifiant, importe le fichier de l'outil après avoir renommé les colonnes.
- Co-intervenant IA : **hors de cette version** (choix de la session). Le socle n'a pas encore de
  mécanisme pour déclarer ses propres actions d'agent (seule la greffe en déclare) ; le créer est un
  chantier de `agents.server.ts`, copie exacte. Plus tard : niveau `completer`, ajout de
  recherches, mots-clés, concurrents et pistes ; jamais retenir une piste ni abandonner un article.

## 9. Garde-fous et tests

- `tests/db/test_53_veille_editoriale.sql` : mesure sans recherche refusée ; mesure vide refusée ;
  mot-clé en double (accents, casse) refusé ; écarté sans motif refusé ; visiteur et membre ne
  lisent rien ; rédacteur ne lit ni n'écrit ; rédacteur refusé pour abandonner un article ; la piste passée à « retenue » crée une idée et refuse une
  seconde fois ; abandon sans motif refusé ; abandon depuis `pret` ou `publie` refusé ;
  `sources_a_revoir` ordonne par retard ; registre sans manque.
- Tests unitaires : statuts et passages de `editorial-regles.ts` (abandon), règles pures de
  `veille.ts` (normalisation d'un terme, d'un domaine).
- Recette : aucune page nouvelle ; `tests/e2e/plan.ts` inchangé sauf si Admin → Tables change.

## 10. Ce qui reste au constructeur

- Découper en un ou deux lots (1.24.0 tables et porte ; 1.24.1 abandon dans le circuit) si la
  revue le juge plus sûr.
- Noms exacts des contraintes, index et politiques, en suivant les blocs existants.
- Forme exacte de la normalisation du terme (fonction SQL déjà présente pour les slugs à réutiliser
  si elle convient).

## 11. Décisions et questions

Décisions du propriétaire (29/11/2026) : la méthode d'ÉditoPulse est gardée, pas son outil ; pas
de JSON, des tables SQL ; les concurrents se cherchent à partir des thématiques de chaque projet ;
outils gratuits pour démarrer ; construction dans le socle (approche 1).

Réponses du propriétaire (29/11/2026) :

- **A. Veille faite par les admins seuls.** Les rédacteurs suivent les directives des admins et ne
  prennent pas part aux décisions de premier plan. Conséquence tirée par la session : l'abandon d'un
  article est aussi réservé aux admins.
- **B. Statut de sortie : « Abandonnée »** (« Abandonné » pour un article). « Archivée » reste pour
  ce qui a été en ligne.

Questions ouvertes : aucune.
