# Mettre une installation à niveau du socle

Une installation est un projet né d'un Remix du socle CDS. Ce document dit comment l'amener à la
version courante du socle. Les exemples sont fictifs : « le premier clone » désigne n'importe quelle
installation.

## Ce qu'il faut savoir avant

- **La référence d'une version est une migration du dépôt du socle**, jamais le journal de
  migrations de la plateforme. Version courante : **1.26.0**, migration
  `20261201120000_v1_26_0_mise_a_niveau_sql`.
- **Charte de style 2.0 (27/10/2026, code seul, aucune migration).** Fond de page `#eaeff5`, couleurs
  d'état en quatre usages, police du système (Inter retirée de `public/fonts/`), champs blancs. Une
  greffe qui pose `bg-warning` ou `bg-info` en fond pâle passe à `bg-warning-soft` ou
  `bg-info-soft` : ces deux jetons deviennent des fonds pleins sous texte blanc. Après la fusion :
  `npm run verifier`, puis activer les hooks une fois par poste (`git config core.hooksPath .githooks`).
- **Verrous A et B de la charte (28/10/2026, code seul).** Les couleurs viennent de
  `tokens/cds.tokens.json` ; les couleurs propres à l'installation vont dans
  `tokens/<projet>.tokens.json`, puis `npm run jetons`. `charte-plafonds.json` est propre à chaque
  installation : en cas de conflit à la fusion, prendre l'une ou l'autre version, puis
  `node scripts/cliquet-charte.mjs --mettre-a-jour` (les fichiers de greffe reçoivent leur budget).
- **Ordre code / base.** En général la base passe avant le code (le nouveau code lit ce que la base
  vient de recevoir). Exception 1.4.1 : le code d'abord, car la base supprime une colonne que
  l'ancien code lit. La 1.6.1 suit la règle générale, mais le code doit suivre aussitôt : entre les
  deux, l'ancien formulaire de la lettre d'information refuse les inscriptions. La 1.7.0 aussi : son
  bouton « Signaler » appelle `report_submit`, que seule la base 1.7.0 connaît ; l'ancien code reste
  compatible avec la base 1.7.0. Pour la 1.8.0, l'ordre est indifférent : sans la base 1.8.0, la
  messagerie marche mais ne s'actualise qu'au rechargement. La 1.9.0 suit la règle générale : la
  base renomme `blog_posts` en `contenus_publics`, et la vue `blog_posts` garde l'ancien code en
  marche jusqu'à la fusion du code 1.9.0. Cette vue disparaît en 1.10.0 : fusionner le code 1.9.0
  avant. Une greffe qui lit `blog_posts` passe à `contenus_publics` (`type = 'article'`, colonnes
  `titre`, `chapo`, `corps`, `image_url`, `publie`, `publie_le`, `etiquettes`). La 1.10.0 suppose le
  code 1.9.0 fusionné (elle retire la vue) ; la base passe d'abord, le code suit aussitôt : entre les
  deux, l'ancien bouton « Publier » est refusé par le circuit. Les articles déjà en ligne y
  apparaissent « à actualiser » (aucune date de relecture avant la 1.10.0) : les relire, ou couper
  « Relecture exigée » dans Éditorial → Réglages. Une installation qui bloque aussi des noms tirés
  de ses propres tables écrit `public.greffe_termes_nominatifs(text) returns text[]` dans
  `supabase/greffe/`. La 1.11.0 suit la règle générale (base d'abord) : elle reprend les étiquettes
  existantes dans un vocabulaire contrôlé et signale les liens internes déjà cassés sans retirer
  d'article. La 1.12.0 aussi : sa base n'apporte que l'état des liens de sources ; le reste est dans
  le code. Les articles passent au moteur de texte `CorpsArticle` (intertitres `##`, sommaire,
  encadré, questions-réponses) : un article écrit avant reste lisible, ses lignes `##` deviennent des
  intertitres. La 1.13.0 suit la règle générale ; elle installe l'extension `pg_trgm` (schéma
  `extensions`). La recherche de `/blog` passe par la base : les guillemets (phrase exacte) et le
  tiret (mot exclu) sont désormais gardés dans l'adresse. La 1.14.0 suit la règle générale ; toutes
  ses exigences sont facultatives ou éteintes par défaut, sauf une : un texte entre crochets d'un à
  trois chiffres (« [1] ») est un appel de référence, et sa référence est exigée avant publication.
  La 1.15.1 (correctif) : ordre indifférent ; la suggestion de mot proche devient plus tolérante
  (seuil 0,3) et les pages introuvables du blog passent en `noindex`. La 1.15.2 (correctif) : ordre
  indifférent ; trois fonctions fixent leur `search_path`, aucun changement de comportement. La 1.15.3
  (correctif) : ordre indifférent ; le manque « references » voit les deux appels de « [1][2] ». La 1.15.4
  (correctif) : ordre indifférent ; `etiquettes.slug` prend une valeur par défaut, et les types
  régénérés d'un clone compilent ; le point DES-1 de la grille parle de la police du système. La
  1.15.5 (correctif) : ordre indifférent ; une référence modifiée renvoie l'article en relecture. La
  1.15.6 (correctif) : ordre indifférent ; les termes interdits sont aussi cherchés dans les références.
  La 1.15.7 (correctif, code seul) : ordre indifférent ; les tests `modules-sql` et `socle-neutre`
  passent dans un clone sans `supabase/migrations`, et `docs/greffe/` reçoit les documents du projet.
  La 1.16.0 (brique) : la base d'abord ; l'écran Admin → Registre lit la table `registre`. Une
  installation inscrit ses propres éléments (`registre_inscrire` dans `supabase/greffe/`) et déclare
  ceux que la base doit contrôler dans `public.greffe_registre_attendus()` ; chaque nouveau script de
  `scripts/` a sa ligne, sinon `tests/unit/registre.test.ts` refuse.
  La 1.16.1 (correctif) : ordre indifférent ; plus aucune politique de lecture « USING (true) » sur
  les seize tables signalées par le scanner de Lovable (règle LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1).
  `site_settings` : les clés `brand`, `modules`, `annuaire`, `editorial` et `shop` restent lisibles de
  tous, le reste est réservé aux administrateurs ; une installation qui range une clé publique à elle
  dans `site_settings` la déclare dans `public.greffe_site_settings_publiques() returns text[]`
  (`supabase/greffe/`). Forum, catégories de l'annuaire et des annonces, départements, voisinages :
  lisibles quand leur module est allumé. Rubriques, étiquettes, séries, redirections : module « blog »
  allumé, ou rédacteur. J'aime : chacun les siens. Synonymes : rédacteurs. `socle_versions` et
  `socle_installation` : administrateurs.
  La 1.16.2 (correctif) : ordre indifférent ; les rôles `anon` et `authenticated` perdent `TRUNCATE`,
  `REFERENCES`, `TRIGGER` (et `MAINTAIN` en PostgreSQL 17) sur toutes les tables du schéma public,
  et dans les droits par défaut. Supabase les donne à chaque table créée ; `TRUNCATE` passe par-dessus
  la sécurité par ligne. Une greffe qui crée une table après la 1.16.2 n'a rien à faire ; une greffe
  créée avant les perd au passage du bloc 1.
  La 1.16.3 (correctif) : ordre indifférent ; le rôle `anon` perd chaque droit d'écriture (ajout,
  modification, suppression) qu'aucune politique ne lui ouvre. Une greffe qui ouvre une écriture aux
  visiteurs par une politique garde son droit. Les droits par défaut ne changent pas : après une table
  nouvelle, `ecritures_visiteur_sans_politique()` liste les écarts, et le bloc 1 rejoué les retire.
  La 1.16.4 (correctif) : ordre indifférent pour le socle ; une table nouvelle ne donne plus rien au
  visiteur (droits par défaut du rôle `anon` retirés), règle reprise du premier clone. Avant de passer
  le bloc, vérifier qu'aucune table de greffe ouverte aux visiteurs ne compte sur les droits par défaut :
  une greffe créée après la 1.16.4 accorde ses droits par `GRANT` (`docs/CLONER.md`, « Tables »).
  La 1.17.0 (brique) : la base d'abord ; l'écran Admin → Co-intervenants IA lit `agent_cles` et
  `agent_journal`, l'entrée `/api/agent` appelle `agent_authentifier()` et `agent_journaliser()`.
  Une IA qui écrit dans le site a une clé avec sa fiche (usage, utilisateur, dernier jour), un
  niveau (lecture, compléter, corriger) et laisse une trace de chaque écriture ; sa ligne au
  registre suit sa fiche. Les actions qu'une clé peut appeler se déclarent dans la prise de greffe
  (`actionsAgent`, `docs/CLONER.md`, « Co-intervenant IA »). Une installation qui avait déjà ces
  deux tables les rapproche de celles du socle avant de passer le bloc.
  La 1.18.0 (brique) : la base d'abord ; l'écran Admin → Tables lit `tables_catalogue()` puis lit
  et écrit chaque table par l'interface de données, sous ses politiques de sécurité par ligne. Grille,
  fiche, ajout, modification, suppression, export CSV, import CSV en masse. Les tables d'une greffe
  apparaissent d'elles-mêmes ; ce que leurs politiques refusent reste refusé.
  La 1.19.0 (brique) : la base d'abord ; sans elle, le motif « La page s'affiche mal » est refusé
  et la capture ne part pas (le signalement, lui, arrive). La personne qui signale joint une capture
  d'écran facultative dans les 15 minutes ; le navigateur la réécrit (métadonnées retirées, 2 Mo au
  plus) ; le dossier `signalements-captures` est privé, lu des seuls administrateurs par un lien
  signé. Effacement par l'interface des fichiers, jamais par SQL : à l'ouverture d'Admin →
  Signalements, et par `/api/cron/purge-contact`. Code seul : la version du socle s'affiche dans le
  pied de page (`src/config/socle.ts`) ; les pages de connexion, de maintenance et d'erreur ont un
  pied de page réduit (`PiedDePageReduit`). Une greffe qui affiche sa propre page plein écran peut
  le reprendre.
  La 1.20.0 (brique) : ordre indifférent ; la base ne reçoit qu'une ligne au registre et la
  version. Code seul : `scripts/radar-socle.mjs`, le radar des installations (`docs/RADAR.md`). Il
  dit où chaque installation en est par rapport au socle, dans les deux sens, en lecture seule. Une
  installation le reçoit sans rien à faire ; elle peut s'en servir pour se mesurer elle-même.
  La 1.21.0 (brique) : la base d'abord. Le serveur 1.21.0 identifie une clé par
  `agent_identifier()` ; sans la base 1.21.0, `/api/agent` refuse toutes les clés. L'inverse est
  sûr : un serveur 1.20.0 sur une base 1.21.0 garde ses clés de l'échelle et refuse les clés
  d'usage. Une installation qui avait un niveau de clé à elle, hors échelle, le passe en clé d'usage
  (niveau `usage`, nom dans `usage_code`) : la clé en clair ne change pas. Ses actions réservées à
  ce niveau déclarent `usage` au lieu de `niveau` (`docs/CLONER.md`, « Co-intervenant IA »).
  La 1.22.0 (brique) : la base d'abord. Le code 1.22.0 lit la colonne `hors_index` des pages ;
  sans la base 1.22.0, les pages libres et le plan du site ne se chargent plus. L'inverse est sûr :
  un code 1.21.0 sur une base 1.22.0 ignore la colonne, et toutes les pages restent indexées.
  La 1.23.0 (brique) : la base d'abord, de préférence. Sans la base 1.23.0, le code retombe sur
  l'ancienne lecture de `redirections` : seuls les articles renommés restent suivis. Une
  installation qui remplace un ancien site importe ses anciennes adresses par Admin → Tables →
  `redirections` (CSV, colonnes `de` et `vers`).
  La 1.23.1 (correctif) : après la 1.23.0, base et code. Un visiteur ne lit plus la table
  `redirections` ; `redirection_pour()` lui suffit. Un code 1.22.0 ou plus ancien, qui lisait la
  table, ne suit plus les articles renommés sur une base 1.23.1.
  La 1.24.0 (brique) : la base d'abord. Le code 1.24.0 lit le registre des règles éditoriales
  (onglet Règles du poste éditorial) ; sans la base 1.24.0, l'onglet affiche « Registre absent ».
  Un réglage éditorial déjà désactivé fait passer sa règle à « Assouplie » au passage du bloc 3 ;
  ensuite, désactiver un réglage demande d'assouplir sa règle d'abord. Les messages de manques
  finissent par le code de leur règle (« Règle ED-003. »).
  La 1.24.1 (correctif) : base et code, dans l'ordre que l'on veut. Une règle imposée par un texte
  ne se retire plus ; une règle de texte déjà retirée repasse en vigueur.
  La 1.25.0 (brique) : la base d'abord. Le code 1.25.0 lit le niveau d'accès des articles à part :
  sans la base, tout article reste public. Un article réservé ne garde en ligne que sa vitrine ; son
  texte se lit par `texte_reserve()`. Une installation qui distingue ses membres déclare
  `greffe_est_membre(uuid)`. Admin → Offres de lecture : offres et droits.
  La 1.25.1 (brique) : la base d'abord. Le code 1.25.1 lit l'offre et la durée des produits. Un
  produit « Accès en ligne » ouvre une offre de lecture à la commande payée ; le remboursement
  termine le droit.
  La 1.26.0 (brique, code seul) : ordre indifférent. Elle apporte `scripts/mise-a-niveau-sql.mjs`
  (ci-dessous, « Méthode générale ») ; la base reçoit sa ligne au registre et la version.
  Le `LISEZMOI.md` des blocs de chaque version donne l'ordre.
- **Chaque base dit ce qu'elle embarque.** `socle_versions` liste les versions publiées du socle.
  `socle_installation` trace la vie de cette base (vide dans le socle). Le réglage « socle » de
  `site_settings` donne la version en un coup d'œil. Les trois sont réservés aux administrateurs
  depuis la 1.16.1.
- **Le Remix copie le code et la structure de la base, pas les données.** Il n'emporte donc ni les
  réglages (`site_settings`), ni l'historique des versions, ni la grille de conformité, ni la tâche
  pg_cron de purge des messages de contact. Il retire aussi `supabase/migrations` du dépôt du clone,
  en gardant l'historique git.
- **Fichiers propres à chaque installation** (à ne jamais écraser par ceux du socle) : `.env`,
  `supabase/config.toml`, `.lovable/mcp/manifest.json` et les quatre fichiers de
  `src/integrations/supabase/` (`auth-attacher.ts`, `auth-middleware.ts`, `client.server.ts`,
  `client.ts`), reformatés par Lovable.
- **Fichiers générés : `src/routeTree.gen.ts` et `src/integrations/supabase/types.ts`.** Le socle les
  tient à jour. Une installation qui a des greffes les modifie aussi (ses pages, ses tables). En cas
  de conflit à la fusion : prendre la version du socle, puis régénérer. L'arbre des pages se
  régénère au build (`npx vite build`) ; les types se régénèrent depuis la base de l'installation,
  ou à défaut on y rajoute à la main les tables `greffe_…`. Ne jamais résoudre ce conflit ligne à
  ligne.
- **Greffes (depuis 1.3.0).** Ce qui est propre à l'installation vit dans `src/greffe/`,
  `src/routes/(greffe)/`, `supabase/greffe/`, `tests/greffe/` et `docs/greffe/` (1.15.7) : la fusion
  du socle n'y touche pas. Mode d'emploi : `docs/CLONER.md`, « Écrire une greffe ».
- **Une migration du socle qui réécrit le réglage « modules »** garde toujours les modules des
  installations : `value = nouvelles_valeurs || public.module_greffe_values(value)`.
- **Release de design system Lovable.** Si le socle est publié comme design system dans Lovable,
  une installation qui s'y relie reçoit une **copie** du code du socle dans `src/design-system/`, plus
  des consignes pour l'agent de Lovable. Une installation est déjà un clone du socle : elle ne s'y
  relie pas. Si c'est arrivé, détacher le design system puis retirer `src/design-system/` et
  `lovable.toml`. Les mises à niveau passent uniquement par la méthode ci-dessous.
- **Une ancienne migration éditée côté socle** crée un conflit « modifiée d'un côté, supprimée de
  l'autre » à la fusion. Règle du socle : une migration publiée ne se modifie plus, on en ajoute une.

## Méthode générale

1. **Mesurer.** Dans la base de l'installation : réglage « socle », lignes de `socle_installation`,
   nombre de tables, fonctions, politiques. Comparer au socle.
2. **Base d'abord, en quelques lots.** Depuis le dépôt du socle :

   ```bash
   node scripts/mise-a-niveau-sql.mjs --de <version suivant celle de la base> --sortie <dossier>
   ```

   Le script rassemble les blocs SQL de chaque version (dossiers `supabase/seed/vX_Y_Z/`), dans
   l'ordre, en lots de 40 Ko au plus, avec les blocs propres à une installation (`--socle` pour la
   base du socle). Un bloc `ALTER TYPE … ADD VALUE` forme un lot à lui seul : l'ajout d'une valeur
   doit être validé avant d'être lu. Passer chaque lot en une fois dans l'éditeur SQL du projet,
   dans l'ordre, et s'arrêter à la première erreur. Puis passer le ou les fichiers `…_controle.sql` :
   une ligne par contrôle de chaque version, avec la valeur attendue de son `LISEZMOI.md`. État
   « ÉCART » : à corriger avant le code. « écart, à revoir » : un contrôle d'une version antérieure,
   qu'une version suivante a pu changer (exemple : le nombre de règles d'accès d'une table) ; le
   comparer au `LISEZMOI.md` des versions suivantes. « à lire » : l'attendu est un texte. `--plan`
   montre les lots sans rien écrire ; `--taille` change la taille d'un lot. Exemple, de 1.1.0 à
   1.25.1 : 12 lots et 2 contrôles, au lieu de plus de 200 blocs passés un à un.
   Tous les blocs sont rejouables : un lot passé deux fois ne casse rien. La base passe avant le
   code, pour que le code fusionné trouve ses tables. Le passage bloc par bloc reste possible.
   Un lot qui ne passe pas par l'éditeur SQL (connecteur, recopie) se prouve fidèle par empreinte : le
   `md5` du corps de chaque fonction des lots (texte entre les `$$`) égale `md5(prosrc)` de `pg_proc`,
   et le `md5` des lignes d'une table de données de départ égale celui que donnent les mêmes lots
   passés sur une base vide du poste. Une empreinte différente : repasser le lot.

3. **Code ensuite.** Fusionner `main` du socle dans une branche de l'installation, ouvrir une PR,
   vérifier qu'aucun fichier propre à l'installation n'a bougé, fusionner. Jamais de rebase ni de
   force-push : le projet est relié à Lovable.
4. **Contrôler.** Rejouer le ou les fichiers de contrôle, ouvrir l'aperçu Lovable, vérifier `/admin/demarrage`.

## Exemple : le premier clone, de 0.0.0 à la version courante

Un clone né avant la 1.1.0 n'a ni `socle_versions`, ni historique des versions, ni réglage « modules » :
après la mise à niveau, seuls les outils d'administration sont allumés, jusqu'au choix fait dans
l'écran Démarrage. Pour le monter d'un coup à la version courante, on passe les blocs de chaque
version intermédiaire dans l'ordre (`v1_1_0`, `v1_2_0`, …), chacun suivi de son bloc de contrôle,
puis on fusionne `main` du socle.

### À savoir

- **Migrations retirées par le Remix.** Les remettre dans le dépôt du clone, à l'identique du socle,
  permet à la vérification automatique de reconstruire la base. Inconnue : la réaction de Lovable à
  des fichiers de migration plus anciens que son journal ; après la fusion, contrôler que la base n'a
  pas bougé.
- **Grille de conformité.** Le Remix ne la copie pas : la recopier dans le clone, toutes les lignes
  « à vérifier ».
- **Purge nocturne par pg_cron.** La politique de confidentialité promet l'effacement après 3 ans ; le
  bloc dédié de la 1.1.0 la replanifie dans chaque installation.
- **Réglage « brand » absent du clone.** Ce n'est pas un défaut : c'est le parcours normal d'un clone,
  qui règle sa marque dans Administration → Démarrage. Ne pas recopier celle du socle.
