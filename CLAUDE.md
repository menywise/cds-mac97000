@AGENTS.md

## Entrée et sortie de session : TDR fait foi

TDR (Tête de réseau, ex-AdPMM : base du projet Lovable `35f4f437-7b8b-45ef-946a-5ca0be89b160`)
est le registre de tête du Studio PMM : il fait foi sur tout le reste (décision
`D-TDR-2026-12-04-TDR-TETE`).

**Entrée** : une seule lecture, le point du projet, dans TDR par le connecteur Lovable
(`query_database`) : `SELECT public.point_projet('CDS');`. Le point porte les décisions en vigueur
du projet et de la direction, garde-fous compris. Rien d'autre en entrée : ni les principes de la
base SCM, ni le vault.

**Pendant** : une décision du propriétaire s'écrit dans `public.decisions` de TDR dans le tour où elle est
donnée. Avant d'écrire dans ce dépôt, récupérer le distant : un dépôt en retard écrase le travail
des autres sessions.

**Sortie** : une ligne dans `public.journal` de TDR (ce qui a été fait, ce qui reste, où c'est
écrit), puis `public.declarer_action(...)` ou `public.clore_action(...)`. Jamais effacer ce qu'une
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
