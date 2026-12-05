@AGENTS.md

## Entrée et sortie de session : TDR fait foi

TDR (Tête de réseau, ex-AdPMM : base du projet Lovable `35f4f437-7b8b-45ef-946a-5ca0be89b160`)
est le registre de tête du Studio PMM : il fait foi sur tout le reste (décision
`D-TDR-2026-12-04-TDR-TETE`).

**Entrée** : une seule lecture, le point du projet, dans TDR par le connecteur Lovable
(`query_database`) : `SELECT public.point_projet('CDS');`. Le point porte les décisions en vigueur
du projet et de la direction, garde-fous compris. Rien d'autre en entrée : ni les principes de la
base SCM, ni le vault.

**Ouvrir sa session avant d'écrire** (`D-TDR-2026-12-05-METHODE-UNIQUE-4-CHANTIERS`) : le point
s'ouvre sur « Sessions en cours ». Un objet qu'une session en cours touche ne se touche pas. Avant la
première écriture : `SELECT * FROM public.ouvrir_session('CDS', 'titre', ARRAY['fichier:<chemin>',
'migration:<version>'], 'claude-code', '<lien de la session>');`. Un refus nomme la session qui tient
l'objet : s'arrêter et le dire au propriétaire. Bail d'une heure (TDR v0.10.4, D-TDR-2026-12-05-VERROUS-SESSIONS-COURTS), `public.prolonger_session(id)` au
besoin. Méthode complète : document « Méthode de travail du Studio PMM » de TDR (niveau direction).

**Pendant** : une décision du propriétaire s'écrit dans `public.decisions` de TDR dans le tour où elle est
donnée. Avant d'écrire dans ce dépôt, récupérer le distant : un dépôt en retard écrase le travail
des autres sessions.

**Sortie** : une ligne dans `public.journal` de TDR (ce qui a été fait, ce qui reste, où c'est
écrit), `public.clore_session('<id>', 'cloture', 'où on en est')`, `public.prevoir_session(...)`
pour la suivante au besoin, puis `public.declarer_action(...)` ou `public.clore_action(...)`. Jamais effacer ce qu'une
autre session a écrit : ajouter une entrée datée.

Restent ailleurs, sans faire foi au-dessus de TDR : le code et la doctrine du socle dans ce dépôt ;
les données métier d'une installation dans sa propre base. La base SCM et le vault sont des
archives : on ne les lit pas pour travailler. Le vocabulaire du Studio vit dans TDR
(`public.vocabulaire`, cherché par `public.rechercher(q)`) ; la base SCM est gelée
(`D-TDR-2026-12-04-GLOSSAIRE-BASCULE`).

Le thème CDS est le thème par défaut du Studio PMM : toute application du Studio, TDR compris,
recopie les jetons de ce dépôt et n'en fixe aucun à elle (`D-TDR-2026-12-04-THEME-CDS-HERITE`).

## Poste du propriétaire (stable : ne pas redemander)

- Windows, PowerShell. git et l'outil GitHub `gh` installés et connectés.
- Comptes de recette du robot local : `~/.config/<nom du dossier du dépôt>/recette-comptes.env`,
  hors dépôt. Jamais dans `.env`, qui est versionné.

## Sobriété GitHub Actions

Ce dépôt est public : ses minutes Actions ne sont pas décomptées. Les clones privés, eux, épuisent
le quota chaque début de mois. Même discipline partout : tout ce qui peut tourner sur le poste
tourne sur le poste.

- `qualite.yml` : sur une demande de fusion en brouillon, seules les vérifications tournent
  (types, style, tests, base, build). Les recettes dans un navigateur attendent le passage en
  « prête » (Ready for review), puis tournent sur `main`.
- Recette du site public : `scripts/recette-locale.ps1` sur le poste. L'action
  `recette-publique` se lance seulement à la main.
- Pousser moins souvent : regrouper les corrections, un push validé plutôt que trois.
- Aucune nouvelle action GitHub sans l'accord du propriétaire.

## Chaîne de repli : la décrire avec le vocabulaire du Studio

Décision `D-TDR-2026-12-05-VOCABULAIRE-CHAINE-REPLI`. Une méthode, un script ou un écran qui essaie
une source, un moyen ou une étape, puis passe à un autre en cas d'échec, porte en commentaire ou
dans sa documentation une section « Chaîne de repli ». Elle nomme, avec les termes de la famille
`GLO_REPLI` de TDR (`public.rechercher('repli')`) :

1. l'ordre de priorité, et la source qui fait foi ;
2. le déclencheur de chaque repli ou escalade : un symptôme observable, pas une intention ;
3. la garde de chaque niveau : la condition sans laquelle on ne l'essaie pas ;
4. le critère d'arrêt, sortie anticipée comprise ;
5. absence ou indisponibilité : « la source a répondu rien » ouvre le repli ; « la source n'a pas
   répondu » ne l'ouvre pas, et se dit ;
6. le marquage de provenance de ce qui vient d'une source secondaire ;
7. la clause de caducité, s'il y en a une.

Un repli qui ne nomme pas ces éléments se corrige avant la fusion.
