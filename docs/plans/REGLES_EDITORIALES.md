# Plan : registre des règles éditoriales (socle 1.24.0)

Statut : **fait** le 29/11/2026 (socle 1.24.0). Plan de construction et écarts assumés :
`docs/plans/REGLES_EDITORIALES_CONSTRUCTION.md`.
Date : 29/11/2026. Remplace, pour la version 1.24.0, le plan `VEILLE_EDITORIALE.md` (reporté, §10).

## 1. Intention

Une politique éditoriale tient en règles : signaler un contenu payé, citer sa source, relire, revoir
un contenu à date, respecter une date légale. Aujourd'hui, le socle en applique une partie (manques
avant publication, réglages éditoriaux), mais ces règles ne sont écrites nulle part en un seul lieu :
ni leur force, ni leur source, ni leur histoire.

Cette version crée **le registre des règles éditoriales** : chaque règle a un code stable, un énoncé,
sa **force** (imposée par un texte, pratique professionnelle, ou sans source), ses sources datées, la
façon dont l'application la fait respecter, et ses versions. Trois exigences du propriétaire
(29/11/2026) : une règle est **documentée**, **retrouvée**, **évolutive**.

## 2. Ce qui fonde ce plan

- **Recherche documentée du 29/11/2026** (rapport « Politique éditoriale référentiels reconnus »,
  hors dépôt) : peu de règles sont imposées par un texte (publicité signalée, dates légales, prix de
  référence, allégations de santé) ; le reste est pratique professionnelle ou choix sans source. Le
  rapport conclut sur 23 exigences ; le propriétaire les garde toutes et place en tête la n° 23 :
  **chaque règle affiche son statut et sa source**.
- **Contrôle croisé avec les boîtes à outils de l'éditeur Dunod** (sommaires et extraits lus le
  29/11/2026 : « Écrire pour le web », « SEO », « Inbound marketing », « Marketing de soi »,
  « Réseaux sociaux ») : 18 manques ajoutés aux 23 (ligne éditoriale, publics, mesure, charte de
  rédaction, arborescence, sobriété, formats, parcours du lecteur…). Liste au §7.
- **Deux essais antérieurs hors socle** : des structures construites puis laissées vides (160 idées
  jamais publiées ; tables de mots-clés et de calendrier jamais remplies). Leçon retenue : une règle
  ou une structure sans rappel visible n'est pas tenue.

## 3. Principe de partage (décision du propriétaire, 29/11/2026)

- **Le socle porte les principes généraux** : le registre, ses règles génériques, leur force, leurs
  sources de portée générale (textes de loi, normes, référentiels publics, ouvrages de méthode).
- **Chaque projet porte ses données** : ses sources éditoriales, ses mots-clés, ses concurrents, sa
  ligne éditoriale, et les règles propres à sa niche. Aucune donnée de départ du socle ne nomme une
  niche, un concurrent, une marque ou une source de terrain d'un projet.
- Garde-fou : un test refuse une règle de départ du socle dont la portée n'est pas `socle`.

## 4. Buts, hors champ, anti-buts

**Buts**

- Toute règle éditoriale en vigueur dans une installation se lit en un lieu, avec sa force et sa source.
- Chaque refus ou alerte de l'application cite le code de la règle qui le fonde.
- Une règle change par une nouvelle version, motif obligatoire ; l'ancienne reste lisible.
- Une installation peut assouplir une règle de **pratique** ou **sans source**, motif écrit ; jamais
  une règle **imposée par un texte**.
- Une règle porte une date « à revoir » ; les règles en retard s'affichent en tête.

**Hors champ de cette version**

- Réécrire les contrôles existants pour qu'ils lisent le registre en direct : ils restent tels quels,
  le registre les **décrit** et les **relie** (§6.3). Une version suivante pourra les brancher.
- La veille (thématiques, mots-clés, concurrents, sources) : version suivante (§10).
- Un écran public : le registre est un outil d'administration.

**Anti-buts**

- Une règle affichée comme obligatoire alors qu'aucun texte ne l'impose.
- Une règle dont personne ne sait plus pourquoi elle existe.
- Un registre rempli une fois puis jamais revu.
- Un nom de projet, de niche ou de source de terrain dans les données du socle.

## 5. Contraintes du socle

- Méthode de version habituelle : migration `AAAAMMJJ120000_v1_24_0_regles_editoriales.sql`, blocs
  rejouables `supabase/seed/v1_24_0/` (`LISEZMOI.md`, bloc de contrôle), test
  `tests/db/test_53_regles_editoriales.sql`, ligne dans `docs/MISE_A_NIVEAU.md`, `SOCLE_VERSION`.
- SQL pour l'éditeur de Lovable (ni antislash, ni point d'interrogation, aucune ligne vide dans une
  instruction), rejouable.
- Registre de l'application : rien à inscrire (le registre y inscrit modules, tâches, scripts, adresses, comptes ; une table n'y figure pas). Le radar tire ses témoins des migrations, sans action.
- Droits : lecture par les rédacteurs et les admins (ils doivent connaître les règles) ; écriture,
  version et assouplissement par les admins seuls (les rédacteurs suivent les directives des admins,
  décision du propriétaire du 29/11/2026). Aucune lecture par un membre ni un visiteur.
- Règles pures éventuelles dans `src/lib/regles-editoriales.ts`, copie exacte pour les installations.

## 6. Modèle

### 6.1 `regles_editoriales` — la règle en vigueur

- `code` : unique, stable, jamais réutilisé (`ED-001` à `ED-999` pour le socle ; une installation
  numérote ses règles propres à partir de `ED-P-001`) ;
- `famille` : `sources`, `transparence`, `redaction`, `publication`, `cycle_de_vie`, `veille`,
  `calendrier`, `referencement`, `mesure`, `gouvernance` ;
- `enonce` : la règle en une ou deux phrases (obligatoire, 20 à 400 caractères) ;
- `force` : `texte` (imposée par une loi, un règlement, une norme rendue obligatoire), `pratique`
  (référentiel professionnel reconnu, sans force de loi), `sans_source` (choix de conception) ;
- `application` : `bloque` (la base refuse), `alerte` (l'écran signale), `rappel` (une date ou une
  liste à revoir), `aucune` (écrite, pas encore outillée) ;
- `codes_manque` (liste, souvent un seul) : facultatif, les codes renvoyés par `manques_contenu()` qui l'applique (`sources`,
  `relecture`, `auteur`, `liens`, `pilier`, `titre`, `description`, `liens_interets`…) ;
- `reglage` : facultatif, la clé de `editorial_reglages()` qui la règle (`exiger_sources`,
  `exiger_relecture`, `exiger_auteur`, `longueurs_seo`, `delai_relecture_mois`…) ;
- `portee` : `socle` ou `projet`. Règle `socle` (choix de la session) : un admin d'installation peut
  l'assouplir ou la retirer, jamais réécrire son énoncé ni sa force ; il ajoute une règle `projet`
  s'il veut dire autre chose. Une nouvelle version du socle met à jour l'énoncé, la force et les
  sources d'une règle `socle` par une version (motif « socle x.y.z ») et garde son statut local
  (assouplie ou retirée) ;
- `version` (entier, part de 1), `a_revoir_le` (date, obligatoire), `statut` : `en_vigueur`,
  `assouplie`, `retiree` ;
- `assouplissement` : texte, obligatoire si `assouplie` ; refusé si `force = 'texte'`.

### 6.2 `regles_editoriales_sources` et `regles_editoriales_versions`

`regles_editoriales_sources` (une règle a une ou plusieurs sources) :

- `regle_code`, `intitule` (« Code de la consommation, article L112-1-1 »), `adresse` (https,
  facultative), `nature` : `loi`, `reglement`, `norme`, `referentiel_public`, `ouvrage`, `etude`,
  `documentation_editeur` ;
- `consultee_le` (date, obligatoire), `lue_en_entier` (booléen : faux si seul un extrait ou un
  résumé a été lu ; affiché tel quel) ;
- `edition` ou `version` du texte (facultative, recommandée : une source périmée se repère).

Une règle `texte` ou `pratique` sans aucune source est refusée par la base. Une règle `sans_source`
porte à la place une `justification` (champ de la règle, obligatoire pour cette force).

`regles_editoriales_versions` : copie de la règle à chaque changement de `enonce`, `force`,
`application`, `statut` ou `assouplissement`, avec `motif` (obligatoire), `par`, date. Rempli par un
déclencheur ; personne n'écrit dedans à la main.

### 6.3 Liens avec ce qui existe

- **Manques avant publication** : chaque code de `manques_contenu()` doit avoir sa règle
  (`codes_manque`). Fonction `regles_manquantes()` : codes de manques sans règle, réglages éditoriaux
  sans règle ; exigée vide par le test (même mécanique que `registre_manquants()`).
- **Messages** : les messages de manques gagnent leur code de règle en fin de phrase
  (« Source manquante (adresse https://). Règle ED-003. »). Le texte reste lisible sans le code.
- **Réglages éditoriaux** (choix de la session) : le motif vit dans le registre, pas dans le réglage.
  L'admin assouplit d'abord la règle (motif écrit) ; un déclencheur sur `site_settings` (clé
  `editorial`) refuse ensuite de passer un `exiger_*` à faux si sa règle n'est pas `assouplie`, et le
  refuse toujours pour une règle `texte`. L'écran Réglages de `/editorial` le dit en clair et renvoie
  vers la règle. **Migration** : une installation dont un réglage est déjà à faux voit sa règle passer
  `assouplie`, motif « réglage antérieur à la version 1.24.0 » ; la migration n'échoue jamais pour
  cela. `exiger_liens_interets`, à faux par défaut, part `assouplie`, motif « désactivée par défaut
  dans le socle ».
- **Journal des statuts, registre de l'application, décisions** : inchangés ; une règle peut citer la
  décision d'installation qui l'assouplit.

### 6.4 Écran

Onglet **Règles** du poste `/editorial` (choix de la session : les rédacteurs y travaillent déjà ;
l'administration reste réservée aux admins). Rédacteurs et admins lisent ; les admins seuls agissent :

- liste filtrable par famille, force, application ; règles « à revoir » en tête ;
- fiche d'une règle : énoncé, force (pastille : « Imposée par un texte », « Pratique », « Sans
  source »), sources avec date de consultation et mention « extrait seulement » si `lue_en_entier`
  est faux, versions, assouplissement ;
- admins : modifier (motif demandé), assouplir, retirer, ajouter une règle de projet ;
- compteur dans l'onglet Pilotage : règles à revoir, règles `aucune` (écrites, non outillées).

Mots de l'écran : voir §12 (validés).

## 7. Données de départ : les règles génériques du socle

Toutes de portée `socle`, sources générales seulement. **Une ligne à force mixte est coupée en
deux règles** (choix de la session : une règle `texte` ne s'assouplit pas, une pratique si) :
ED-005, ED-032 et ED-035 deviennent chacune une règle `texte` (la part imposée : allégations,
accessibilité des organismes soumis, droit de réponse) et une règle `pratique` (le reste) ; le
constructeur leur donne des codes à la suite. ED-010 n'est pas coupée : le guide ISO 56006 n'est pas
certifiable et « ne pas se dire conforme à une norme annulée » relève de la loyauté de
l'information ; elle reste `pratique`. Date « à revoir » : 12 mois. Les sources
issues d'extraits portent `lue_en_entier = faux`. Force et application initiales :

| Code   | Famille       | Règle                                                                                                                              | Force                                                  | Application                               |
| ------ | ------------- | ---------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------ | ----------------------------------------- |
| ED-001 | sources       | Une fiche par source : émetteur, type, auteur, dates de publication, de mise à jour et de consultation, adresse, liens d'intérêts  | pratique                                               | aucune                                    |
| ED-002 | sources       | Deux notes séparées : fiabilité de la source (A à F) et crédibilité de l'affirmation (1 à 6)                                       | pratique                                               | aucune                                    |
| ED-003 | sources       | Pas d'article publié sans source d'origine                                                                                         | pratique                                               | bloque (`sources`)                        |
| ED-004 | redaction     | Distinguer fait, analyse et opinion                                                                                                | pratique                                               | aucune                                    |
| ED-005 | sources       | Domaine sensible (santé, argent, sécurité) : sources de plus haute autorité ; allégation alimentaire vérifiée au registre européen | texte (allégations)                                    | aucune                                    |
| ED-006 | transparence  | Sur chaque article : auteur et fonction, dates, sources, usage d'une IA                                                            | pratique                                               | bloque (`auteur`) en partie               |
| ED-007 | veille        | Chaque chiffre de veille porte sa provenance : outil, date, période, zone, langue, auteur                                          | pratique                                               | aucune                                    |
| ED-008 | mesure        | Ne jamais additionner des chiffres de nature différente                                                                            | pratique                                               | aucune                                    |
| ED-009 | mesure        | Exporter les données des outils de mesure avant leur durée de conservation                                                         | pratique                                               | aucune                                    |
| ED-010 | veille        | Cycle de veille écrit et réglable ; ne jamais se dire conforme à une norme annulée                                                 | pratique (guide ISO en vigueur, non certifiable)       | aucune                                    |
| ED-011 | publication   | Chaque sujet part d'un besoin écrit ; le volume publié suit la capacité de relecture humaine                                       | pratique                                               | aucune                                    |
| ED-012 | gouvernance   | Trois horizons liés : stratégie pluriannuelle, plan annuel, bilan                                                                  | pratique (modèle emprunté au schéma d'accessibilité)   | aucune                                    |
| ED-013 | cycle_de_vie  | Propriétaire, suppléant et date de revue par contenu, avec rappel                                                                  | pratique                                               | rappel (`delai_relecture_mois`) en partie |
| ED-014 | cycle_de_vie  | Fin de vie en trois issues : mise à jour, retrait visible, dépublication                                                           | pratique                                               | aucune                                    |
| ED-015 | transparence  | Contenu payé ou affilié : mention et annonceur obligatoires avant publication                                                      | texte                                                  | aucune                                    |
| ED-016 | publication   | Correction datée et visible ; un moyen de se plaindre                                                                              | pratique                                               | aucune                                    |
| ED-017 | calendrier    | Chaque temps fort porte son statut (légal, officiel, commercial) et sa règle de calcul                                             | texte (dates légales)                                  | aucune                                    |
| ED-018 | calendrier    | Dates propres aux zones (Alsace-Moselle, outre-mer, départements frontaliers)                                                      | texte                                                  | aucune                                    |
| ED-019 | referencement | Une page permanente par temps fort, adresse sans l'année, gardée hors saison                                                       | pratique                                               | aucune                                    |
| ED-020 | calendrier    | Entorse à la ligne éditoriale : fiche de justification validée par un humain                                                       | sans_source                                            | aucune                                    |
| ED-021 | transparence  | Toute baisse de prix annoncée porte le prix le plus bas des 30 jours précédents                                                    | texte                                                  | aucune                                    |
| ED-022 | calendrier    | Rétroplanning par temps fort, réglable par projet                                                                                  | sans_source                                            | aucune                                    |
| ED-023 | gouvernance   | Chaque règle affiche sa force et sa source                                                                                         | sans_source (décision du propriétaire)                 | bloque (ce registre)                      |
| ED-024 | gouvernance   | Une ligne éditoriale écrite : objectifs, publics, sujets traités et refusés, rythme, formats, ton                                  | pratique                                               | aucune                                    |
| ED-025 | gouvernance   | Publics visés décrits (3 à 5 au plus) ; chaque contenu dit à qui il s'adresse en priorité                                          | pratique                                               | aucune                                    |
| ED-026 | mesure        | Indicateurs et tableau de bord par étape du parcours du lecteur                                                                    | pratique                                               | aucune                                    |
| ED-027 | redaction     | Charte de rédaction : langage clair, phrases courtes, écriture non discriminante                                                   | pratique                                               | aucune                                    |
| ED-028 | referencement | Portefeuille de mots-clés équilibré entre les intentions de recherche                                                              | pratique                                               | aucune                                    |
| ED-029 | referencement | Arborescence décidée avant le contenu, écrite comme règle de l'installation                                                        | pratique                                               | aucune                                    |
| ED-030 | referencement | Lisibilité par les moteurs de réponse par IA                                                                                       | pratique                                               | aucune                                    |
| ED-031 | publication   | Sobriété éditoriale : publier moins, retirer l'inutile                                                                             | pratique                                               | aucune                                    |
| ED-032 | redaction     | Accessibilité du texte et version facile à lire et à comprendre quand le public l'exige                                            | texte (organismes soumis à l'accessibilité) / pratique | aucune                                    |
| ED-033 | publication   | Catalogue des formats avec un gabarit par format                                                                                   | pratique                                               | aucune                                    |
| ED-034 | veille        | Types de veille nommés (marché, prix, référencement, réseaux sociaux, réglementation, médias)                                      | pratique                                               | aucune                                    |
| ED-035 | gouvernance   | E-réputation et crise : réponse, droit de réponse, avis négatif                                                                    | pratique (droit de réponse : texte)                    | aucune                                    |
| ED-036 | redaction     | Contrôle des coquilles avant publication                                                                                           | pratique                                               | aucune                                    |
| ED-037 | gouvernance   | Écriture avec les lecteurs : retours, questions, coconception                                                                      | pratique                                               | aucune                                    |
| ED-038 | referencement | Popularité par des liens venus d'autres sites de confiance ; jamais d'achat de liens                                               | pratique                                               | aucune                                    |
| ED-039 | publication   | Chaque contenu rattaché à une étape du parcours du lecteur                                                                         | pratique                                               | aucune                                    |
| ED-040 | referencement | Longue traîne et types de pages pensés ; pas de doublon interne                                                                    | pratique                                               | alerte (`requete_en_double`) en partie    |
| ED-041 | transparence  | Rédaction confiée à une IA : règle écrite de l'installation (permis, interdit, relu)                                               | sans_source                                            | aucune                                    |
| ED-042 | publication   | Contenu gratuit ou réservé : règle écrite de l'installation                                                                        | sans_source                                            | aucune                                    |

Règles déjà appliquées par la base et à relier au registre, avec leur code de manque : longueur du
titre et de la description (`titre`, `description`), texte non vide (`corps`), relecture
(`relecture`), liens internes (`liens`), lien vers le pilier (`pilier`), liens d'intérêts
(`liens_interets`), termes interdits. Elles prennent les codes suivants (`ED-043` et au-delà) si
aucune règle du tableau ne les couvre déjà ; `regles_manquantes()` vérifie qu'aucune n'est oubliée.

Sources : chaque ligne reprend les sources du rapport et des boîtes à outils (intitulé, édition,
date de consultation, `lue_en_entier`), versionnées en annexe : `docs/plans/annexes/regles-editoriales-sources.md`.
Les textes officiels que le réseau de la session n'a pas pu ouvrir sont marqués « extrait seulement »
et à relire. Une règle dont aucune source nommée n'est retrouvée passe `sans_source` avec sa
justification : rien n'est inventé.

## 8. Garde-fous et tests

`tests/db/test_53_regles_editoriales.sql` :

- règle `texte` ou `pratique` sans source refusée ; règle `sans_source` sans justification refusée ;
- assouplir une règle `texte` refusé ; assouplir sans motif refusé ;
- changer l'énoncé sans motif refusé ; une version est écrite à chaque changement ;
- rédacteur : lit, n'écrit pas ; membre et visiteur : ne lisent rien ;
- `regles_manquantes()` vide sur une base neuve ;
- passer `exiger_sources` à faux sans motif refusé, et refusé tout court si la règle est `texte` ;
- toute règle de départ du socle a `portee = 'socle'` ;
- registre de l'application sans manque.

Tests unitaires : libellés des forces et des applications ; le message d'un manque se termine par le
code de sa règle.

## 9. Approches étudiées

| #   | Approche                                                                       | Retenue                                                         |
| --- | ------------------------------------------------------------------------------ | --------------------------------------------------------------- |
| 1   | **Registre en base dans le socle**, versionné, relié aux contrôles existants   | **Oui** (choix du propriétaire, 29/11/2026)                     |
| 2   | Un fichier par règle dans le dépôt, cité par les messages                      | Non : invisible dans l'application, pas de réglage par projet   |
| 3   | Ranger les règles dans le registre de l'application ou la grille de conformité | Non : mélange « ce qui est construit » et « ce qui fait règle » |

## 10. Après cette version : la veille

Le plan `VEILLE_EDITORIALE.md` est **reporté et sera refondu** :

- point de départ : le modèle de données d'une application de veille déjà construite dans un projet
  (sources avec score et passage, sources suggérées par citation, domaines exclus, mots-clés avec
  champs pour la console de recherche et l'outil de tendances, regroupements, parcours, calendrier),
  rendu générique : ses colonnes propres à une niche deviennent des thématiques réglables ;
- constat à corriger en premier : dans cette application, seules les sources ont été remplies ;
  mots-clés, regroupements et calendrier sont vides. Le socle ajoutera ce qui manquait : compteurs,
  rappels, porte humaine ;
- toutes les règles de veille (ED-007, ED-010, ED-034…) passeront d'`aucune` à une application réelle.

## 11. Ce qui reste au constructeur

- Noms exacts des contraintes, index, politiques, déclencheurs ; forme du code (`ED-001`).
- Rédaction finale des énoncés (charte de rédaction du socle) et des sources de chaque ligne du §7.
- Découpage en deux lots si la revue le juge plus sûr : 1.24.0 registre et liens ; 1.24.1 écran.

## 12. Décision du propriétaire

Mots des statuts d'une règle **validés le 29/11/2026** : « En vigueur », « Assouplie », « Retirée »,
et « À revoir » pour une règle dont la date est passée (calculé, pas un statut en base). Ils entrent
au vocabulaire commun du socle.
