# Registre des règles éditoriales — plan de construction (socle 1.24.0)

> **Pour l'agent qui exécute :** sous-skill requis : superpowers:subagent-driven-development
> (recommandé) ou superpowers:executing-plans, tâche par tâche. Cases `- [ ]` pour le suivi.

**But :** chaque règle éditoriale du socle vit en base avec son code, sa force, ses sources datées,
son application et ses versions ; chaque manque avant publication cite le code de sa règle.

**Architecture :** trois tables (`regles_editoriales`, `regles_editoriales_sources`,
`regles_editoriales_versions`), des déclencheurs pour les garde-fous et les versions, une fonction
`regles_manquantes()` qui relie le registre aux manques et réglages existants, un onglet « Règles »
du poste `/editorial`. Les contrôles existants ne lisent pas le registre : ils gagnent le code de
règle dans leur message.

**Fait le 29/11/2026.** Écarts assumés par rapport au texte ci-dessous :

- règle de texte ou de pratique sans source : signalée par `regles_sans_source()` (test et bloc de
  contrôle), pas refusée par un déclencheur différé, un bloc de l'éditeur n'étant pas garanti dans une
  seule transaction ;
- `manques_contenu()` enveloppe l'ancienne fonction, renommée `manques_contenu_sans_regle()` ;
- règles pures dans `src/lib/regles-editoriales-regles.ts`, accès base dans `src/lib/regles-editoriales.ts`,
  écran dans `src/components/editorial/OngletRegles.tsx` ;
- une règle de projet ajoutée par l'écran part « sans source », avec sa justification ;
- version montée dès la tâche 3 (la suite unitaire refuse un dossier de blocs sans version).

**Pile :** PostgreSQL (Supabase, éditeur SQL de Lovable), TanStack Start, React, TypeScript,
`node --test` pour les tests unitaires, `tests/db/run.sh` pour la base.

**Conception :** `docs/plans/REGLES_EDITORIALES.md` (approuvée le 29/11/2026). Sources des données
de départ : `docs/plans/annexes/regles-editoriales-sources.md`.

## Contraintes globales

- Version **1.24.0**, niveau `brique`, publiée le **2026-11-29**.
- Migration : `supabase/migrations/20261127120000_v1_24_0_regles_editoriales.sql`.
- Blocs : `supabase/seed/v1_24_0/` (`LISEZMOI.md`, `1_registre.sql`, `2_regles.sql`,
  `3_manques.sql`, `4_version.sql`, `5_inscription.sql`, `6_controle.sql`), même contenu que la
  migration sans commentaires ; `5_inscription.sql` réservé aux installations.
- SQL pour l'éditeur de Lovable : ni antislash, ni point d'interrogation, aucune ligne vide dans une
  instruction, rejouable (`IF NOT EXISTS`, `CREATE OR REPLACE`, `ON CONFLICT`).
- Test de base : `tests/db/test_53_regles_editoriales.sql` (gabarit `test_52`, `_helpers.sql`).
- Valeurs exactes : forces `texte`, `pratique`, `sans_source` ; applications `bloque`, `alerte`,
  `rappel`, `aucune` ; statuts `en_vigueur`, `assouplie`, `retiree` ; libellés « En vigueur »,
  « Assouplie », « Retirée », « À revoir » (validés le 29/11/2026) ; portées `socle`, `projet`.
- Codes : `ED-001` à `ED-999` (socle), `ED-P-001` à `ED-P-999` (projet). Motif `^ED-(P-)?[0-9]{3}$`.
- Refus d'action : « Réservé aux administrateurs. » ; lecture : « Réservé aux rédacteurs et aux
  administrateurs. »
- Charte : aucune couleur en dur, pastilles par `src/components/charte/`, aucun `dark:`.
- Aucun nom de projet, de niche, de marque ou de source de terrain dans les données de départ.

## Points d'attention (non couverts par un test de tâche, puis couverts)

1. Installation dont `exiger_sources` est déjà à faux : la migration passe, la règle part
   « Assouplie ». → test en tâche 3.
2. Rejouer les blocs sur une base où un admin a assoupli ou retiré une règle du socle : le statut
   local reste. → test en tâche 2.
3. Un rédacteur tente d'assouplir par l'API : refus. → test en tâche 1.
4. Un nouveau code de manque ajouté plus tard sans règle : `regles_manquantes()` le signale. → test
   en tâche 3.
5. Une règle « sans source » sans justification, ou une source sans date de consultation : refus. →
   test en tâche 1.

---

### Tâche 1 : les trois tables et leurs garde-fous

**Fichiers :**

- Créer : `supabase/migrations/20261127120000_v1_24_0_regles_editoriales.sql` (section 1)
- Créer : `supabase/seed/v1_24_0/1_registre.sql`
- Créer : `tests/db/test_53_regles_editoriales.sql` (section 1)

**Interfaces :**

- Produit : tables `public.regles_editoriales (code text PK, famille, enonce, force, application,
codes_manque text[] DEFAULT '{}', reglage text, portee, version int DEFAULT 1, a_revoir_le date,
statut DEFAULT 'en_vigueur', assouplissement text DEFAULT '', justification text DEFAULT '',
created_at, updated_at, updated_by uuid DEFAULT auth.uid())` ;
  `public.regles_editoriales_sources (id uuid PK, regle_code FK ON DELETE CASCADE, intitule,
adresse, nature, edition, consultee_le date NOT NULL, lue_en_entier boolean NOT NULL)` ;
  `public.regles_editoriales_versions (id, regle_code, version, copie jsonb, motif text NOT NULL,
par uuid, created_at)` ; fonction `public.changer_regle(_code text, _champs jsonb, _motif text)
RETURNS integer` (nouvelle version) ; `public.regle_libelle_statut(_statut text, _a_revoir_le date)
RETURNS text`.
- Familles : `sources`, `transparence`, `redaction`, `publication`, `cycle_de_vie`, `veille`,
  `calendrier`, `referencement`, `mesure`, `gouvernance`. Natures : `loi`, `reglement`, `norme`,
  `referentiel_public`, `ouvrage`, `etude`, `documentation_editeur`.

- [ ] **Étape 1 : écrire le test qui échoue** (`test_53`, section 1), avec `pg_temp.expect_error` :
  - `sans_source` sans `justification` → refus ;
  - `statut = 'assouplie'` sans `assouplissement` → refus ; `force = 'texte'` assouplie → refus ;
  - `enonce` hors 20 à 400 caractères → refus ; `code = 'X-1'` → refus ;
  - source sans `consultee_le` → refus ; `adresse = 'http://…'` → refus ;
  - `changer_regle('ED-003', '{"enonce": "…"}', '')` → refus (motif vide) ;
  - `changer_regle` avec motif : `version` passe de 1 à 2, une ligne dans `regles_editoriales_versions` ;
  - règle `portee = 'socle'` : `changer_regle` qui touche `enonce` ou `force` → refus hors opération
    serveur (rôle de session ni `authenticated` ni `anon`, comme le circuit éditorial) ;
  - rédacteur (`as_editor`) : `SELECT` permis, `UPDATE` et `changer_regle` → refus ;
  - membre et visiteur : `SELECT` → 0 ligne ;
  - `regle_libelle_statut('en_vigueur', current_date - 1)` = « À revoir » ;
    `regle_libelle_statut('assouplie', current_date + 30)` = « Assouplie ».
- [ ] **Étape 2 : lancer et voir l'échec** — `PGHOST=/var/tmp PGPORT=54329 PGUSER=postgres
tests/db/run.sh` → `ÉCHEC tests/db/test_53_regles_editoriales.sql`.
- [ ] **Étape 3 : écrire la section 1** de la migration et `1_registre.sql` : tables, contraintes
      `CHECK`, sécurité par ligne (lecture `can_write_content`, écriture `has_role(…, 'admin')`),
      déclencheur `BEFORE UPDATE` qui refuse une écriture directe de `enonce`, `force`, `application`,
      `statut`, `assouplissement` hors `changer_regle()` (réglage de session `cds.regle_motif` posé par la
      fonction, même mécanique que `cds.motif_statut`), déclencheur `AFTER INSERT OR UPDATE` qui écrit la
      version. Contrainte différée : règle `texte` ou `pratique` sans source refusée à la fin de la
      transaction (`CONSTRAINT TRIGGER … DEFERRABLE INITIALLY DEFERRED`).
- [ ] **Étape 4 : relancer** → `OK tests/db/test_53_regles_editoriales.sql`, et `blocs_egalite.sh`
      sans écart.
- [ ] **Étape 5 : commit** — `git commit -m "Socle 1.24.0 : tables du registre des règles éditoriales"`

### Tâche 2 : les règles de départ

**Fichiers :**

- Modifier : migration (section 2)
- Créer : `supabase/seed/v1_24_0/2_regles.sql`
- Modifier : `test_53` (section 2)

**Interfaces :**

- Consomme : tables de la tâche 1.
- Produit : 55 règles `portee = 'socle'`, `a_revoir_le = '2027-11-29'`, chacune avec ses sources :
  - ED-001 à ED-042 : tableau du §7 de la conception, forces et applications telles quelles ;
  - coupes des forces mixtes : ED-005 `texte` (allégations, règlement CE 1924/2006) et ED-053
    `pratique` (sources de haute autorité en domaine sensible) ; ED-032 `texte` (accessibilité des
    organismes soumis) et ED-054 `pratique` (texte facile à lire) ; ED-035 `pratique`
    (e-réputation et crise) et ED-055 `texte` (droit de réponse) ;
  - contrôles déjà en place : ED-043 relecture (`{relecture}`, `exiger_relecture`, `bloque`),
    ED-044 longueurs du titre et de la description (`{titre,description}`, `longueurs_seo`,
    `bloque`), ED-045 texte non vide (`{corps}`, `bloque`), ED-046 liens internes (`{liens}`,
    `bloque`), ED-047 lien vers le pilier (`{pilier}`, `bloque`), ED-048 liens d'intérêts
    (`{liens_interets}`, `exiger_liens_interets`, `bloque`), ED-049 compte rendu d'événement
    (`{evenement}`, `bloque`), ED-050 niveau de preuve (`{niveau_preuve}`, `bloque`), ED-051 appels de
    références (`{references}`, `bloque`), ED-052 termes interdits (`{termes}`, `bloque`) ;
  - rattachements : ED-003 ← `{sources}`, `exiger_sources` ; ED-006 ← `{auteur}`, `exiger_auteur` ;
    ED-013 ← réglage `delai_relecture_mois`, `rappel` ; ED-040 ← `alerte` (doublon de requête).
  - Sources : intitulés, natures, éditions et `lue_en_entier` repris de l'annexe ;
    `consultee_le = '2026-11-29'`. Une règle dont l'annexe ne donne aucune source nommée passe
    `sans_source` avec sa justification : rien n'est inventé.

- [ ] **Étape 1 : test qui échoue** :
  - 55 règles, toutes `portee = 'socle'` ;
  - aucune règle `texte` ou `pratique` sans source ;
  - ED-015, ED-017, ED-018, ED-021, ED-005, ED-032, ED-055 de force `texte` ;
  - rejeu : assouplir ED-019 (`changer_regle`), rejouer `2_regles.sql`, ED-019 reste `assouplie`
    et sa version ne bouge pas.
- [ ] **Étape 2 : lancer et voir l'échec.**
- [ ] **Étape 3 : écrire `2_regles.sql`** : `INSERT … ON CONFLICT (code) DO NOTHING` pour les
      règles, puis les sources (`ON CONFLICT` sur `(regle_code, intitule)`, contrainte unique à ajouter
      en tâche 1 si absente). Énoncés selon la charte de rédaction du socle (20 mots par phrase au plus).
- [ ] **Étape 4 : relancer** → `OK`.
- [ ] **Étape 5 : commit** — `"Socle 1.24.0 : 55 règles éditoriales de départ, avec leurs sources"`

### Tâche 3 : liens avec les manques et les réglages

**Fichiers :**

- Modifier : migration (section 3)
- Créer : `supabase/seed/v1_24_0/3_manques.sql`
- Modifier : `src/lib/editorial-regles.ts` (messages de `manquesSaisie`)
- Modifier : `tests/unit/editorial-regles.test.ts`
- Modifier : `test_53` (section 3)

**Interfaces :**

- Consomme : règles de la tâche 2.
- Produit : `public.regles_manquantes() RETURNS TABLE (nature text, valeur text)` (natures
  `code_manque`, `reglage`) ; `public.regle_du_code(_code text) RETURNS text` (premier code de règle
  en vigueur qui porte ce code de manque) ; `manques_contenu()` réécrite à l'identique, chaque
  `message` suivi de « Règle ED-xxx. » ; déclencheur `garde_reglages_regles` sur `site_settings`.
- Liste figée des codes de manque connus (constante SQL dans `regles_manquantes`) : `auteur`,
  `corps`, `description`, `evenement`, `liens`, `liens_interets`, `niveau_preuve`, `pilier`,
  `references`, `relecture`, `sources`, `termes`, `titre`. Réglages : `exiger_sources`,
  `exiger_relecture`, `exiger_auteur`, `exiger_liens_interets`, `longueurs_seo`,
  `delai_relecture_mois`.

- [ ] **Étape 1 : tests qui échouent** :
  - base : `regles_manquantes()` vide ; après retrait de `sources` de ED-003 (opération serveur),
    elle rend `('code_manque', 'sources')` ;
  - un article sans source : son manque `sources` se termine par « Règle ED-003. » ;
  - passer `exiger_sources` à faux alors que ED-003 est `en_vigueur` → refus « Assouplir d'abord
    la règle ED-003. » ; après `changer_regle('ED-003', '{"statut":"assouplie","assouplissement":"…"}', 'motif')`
    → permis ;
  - point d'attention 1 : base où `exiger_sources` était déjà faux avant la section 3 → la migration
    passe, ED-003 devient `assouplie`, motif « réglage antérieur à la version 1.24.0 » ;
    `exiger_liens_interets` faux par défaut → ED-048 `assouplie`, motif « désactivée par défaut dans
    le socle » ;
  - unitaire : `manquesSaisie({ …sans source })` rend un message qui finit par « Règle ED-003. ».
- [ ] **Étape 2 : lancer** les deux suites et voir l'échec (`node --test tests/unit/*.test.ts`).
- [ ] **Étape 3 : écrire la section 3 et `3_manques.sql`**, puis aligner les messages de
      `manquesSaisie` (mêmes chaînes que la base).
- [ ] **Étape 4 : relancer** → tout vert, `npm run verifier` vert.
- [ ] **Étape 5 : commit** — `"Socle 1.24.0 : manques et réglages reliés au registre"`

### Tâche 4 : l'onglet « Règles » du poste éditorial

**Fichiers :**

- Créer : `src/lib/regles-editoriales.ts` (lecture, `changerRegle`, libellés ; sans dépendance pour
  les règles pures)
- Créer : `src/components/editorial/OngletRegles.tsx`
- Modifier : `src/routes/_authenticated/editorial.tsx` (onglet entre « Taxonomie » et « Réglages »)
- Modifier : onglet Pilotage (deux compteurs)
- Créer : `tests/unit/regles-editoriales.test.ts`

**Interfaces :**

- Consomme : tables et `changer_regle` (tâche 1), `regle_libelle_statut`.
- Produit : `type Regle = { code; famille; enonce; force; application; statut; a_revoir_le;
assouplissement; justification; portee; version; sources: Source[] }` ;
  `fetchRegles(): Promise<Regle[]>` ; `changerRegle(code: string, champs: Partial<Regle>, motif:
string): Promise<string>` (message d'erreur ou vide) ; `libelleForce(f)`, `libelleApplication(a)`,
  `libelleStatut(s, aRevoirLe, aujourdhui)` purs ; `trierRegles(r: Regle[], aujourdhui: string)` (à
  revoir en tête, puis code).
- Libellés : forces « Imposée par un texte », « Pratique », « Sans source » ; applications
  « La base bloque », « L'écran alerte », « Rappel », « Pas encore outillée ».

- [ ] **Étape 1 : test unitaire qui échoue** : `libelleStatut('en_vigueur', '2026-01-01',
'2026-11-29')` = « À revoir » ; `trierRegles` met une règle à revoir avant `ED-001` ;
      `libelleForce('texte')` = « Imposée par un texte ».
- [ ] **Étape 2 : lancer et voir l'échec.**
- [ ] **Étape 3 : écrire `src/lib/regles-editoriales.ts`**, puis l'onglet : liste filtrable (famille,
      force, application), fiche dépliable (énoncé, pastille de force, sources avec date et « extrait
      seulement » si `lue_en_entier` est faux, versions, assouplissement) ; actions des admins seuls
      (modifier, assouplir, retirer, ajouter une règle de projet `ED-P-xxx`), chacune avec motif ;
      rédacteur : lecture seule, aucun bouton. Pilotage : « Règles à revoir » et « Règles pas encore
      outillées », avec lien vers l'onglet.
- [ ] **Étape 4 : relancer** `node --test tests/unit/*.test.ts`, `npm run verifier` (couleurs,
      contrastes, cliquet de la charte, lint, types) → vert.
- [ ] **Étape 5 : commit** — `"Socle 1.24.0 : onglet Règles du poste éditorial"`

### Tâche 5 : version, mise à niveau, recette

**Fichiers :**

- Créer : `supabase/seed/v1_24_0/4_version.sql`, `5_inscription.sql`, `6_controle.sql`, `LISEZMOI.md`
- Modifier : `src/config/socle.ts` (`SOCLE_VERSION = "1.24.0"`), `docs/MISE_A_NIVEAU.md` (version
  courante et ligne 1.24.0), `docs/plans/REGLES_EDITORIALES.md` (statut « fait », écarts assumés),
  `AGENTS.md` (section « Registre des règles éditoriales (socle 1.24.0) », 5 lignes au plus)
- Modifier : `test_53` (section version)

**Interfaces :**

- Consomme : tout ce qui précède.
- Produit : `socle_versions ('1.24.0', 'brique', '2026-11-29', …,
'20261127120000_v1_24_0_regles_editoriales')`, réglage `socle` à 1.24.0 (même garde de version que
  `v1_23_0/2_version.sql`).

- [ ] **Étape 1 : test qui échoue** : version 1.24.0 publiée ; `tests/unit/socle-version.test.ts`
      échoue tant que `SOCLE_VERSION` n'est pas monté.
- [ ] **Étape 2 : écrire les blocs 4 à 6** (contrôle : version, nombre de règles, règles sans source
      à 0, `regles_manquantes` à 0, fonction `changer_regle` présente) et le `LISEZMOI.md` : ordre « la
      base d'abord » ; un code 1.24.0 sur une base 1.23 affiche l'onglet Règles vide avec le message
      « Registre absent : passer les blocs 1.24.0. », sans erreur.
- [ ] **Étape 3 : relancer** `tests/db/run.sh` (dont `blocs_egalite.sh`), `npm run verifier`,
      `npm run build` → vert.
- [ ] **Étape 4 : commit, push, demande de fusion en brouillon** —
      `"Socle 1.24.0 : registre des règles éditoriales"` ; la description reprend la ligne de
      `docs/MISE_A_NIVEAU.md`.

---

## Version suivante, hors de ce plan : contenu réservé aux membres (1.25.0)

Demande du propriétaire (29/11/2026) : mettre du contenu payant, lisible par les seuls membres
autorisés du site. Déjà noté par le socle comme reporté (lot 6 des contenus éditoriaux) : texte
protégé lu par une fonction qui vérifie le droit du lecteur, sans fuite par la recherche, les
extraits, le maillage, le flux RSS ni les données structurées. La règle ED-042 (contenu gratuit ou
réservé) en sera la règle écrite. Réponse du propriétaire (29/11/2026) : **plusieurs cas** donnent le
droit de lire (abonnement en cours, achat du contenu ou d'un pack, accès donné par un admin), et
**les admins lisent toujours**, par définition. Conception à faire avant tout code.
