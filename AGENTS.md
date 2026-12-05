<!-- LOVABLE:BEGIN -->

> [!IMPORTANT]
> This project is connected to [Lovable](https://lovable.dev). Avoid rewriting
> published git history — force pushing, or rebasing/amending/squashing commits
> that are already pushed — as it rewrites history on Lovable's side and the
> user will likely lose their project history.
>
> Commits you push to the connected branch sync back to Lovable and show up in
> the editor, so keep the branch in a working state.

<!-- LOVABLE:END -->

## Règles CDS pour tout agent

Ce dépôt est soit le **socle** CDS, soit un **projet cloné** du socle. Le socle se reconnaît à sa
prise de greffe vide : `export const GREFFE: GreffeDeclaration = {};` dans `src/greffe/index.ts`.

Dans un projet cloné (prise remplie, ou dossier `src/routes/(greffe)/` présent) :

- Ne jamais modifier un fichier du socle ni une table du socle (colonne, contrainte, politique).
- Ajouter uniquement dans `src/greffe/`, `src/routes/(greffe)/`, `supabase/greffe/`, `tests/greffe/`,
  `docs/greffe/` (documents du projet).
- Lire d'abord `docs/greffe/CLAUDE.md` s'il existe : consignes propres au projet.
- Nommer tout objet SQL `greffe_<nom>` ; déclarer modules, menus et pages dans `src/greffe/index.ts`.
- Étendre une fiche du socle par une table liée par id (voir `docs/CLONER.md`, « Écrire une greffe »).
- Ne jamais importer depuis `src/design-system/` : c'est une copie figée, pas le code du socle.

## Charte de style (socle et clones)

Référence : `docs/CHARTE_STYLE_CDS.md` et `CDS_TOKENS.md` (version 2.0.0).
Remontées de terrain des installations : `docs/REMONTEES.md` (quand un constat devient une règle,
journal, fichiers copiés tels quels par une installation).
Audits de la charte : `docs/audits/` (méthode, mesures, suites). Garde-fous éprouvés par
`bash scripts/mutations-charte.sh` : une faute plantée à la fois, chacune doit être refusée.

- Thème clair seul : aucune variante `dark:`. Police du système : aucune police téléchargée.
- Aucune couleur de la palette Tailwind en dur (`emerald-600`, `amber-100`…). Couleurs d'état
  nommées : `success`, `warning`, `danger`, `info`, `violet`, `neutral`, en fond plein, `-soft`,
  `-text` et `-border`.
- Contraste AA partout : 4,5:1 pour le texte, 3:1 pour un trait. Une couleur ajoutée à
  `src/styles.css` entre dans les paires de `scripts/verifier-contrastes.mjs`.
- Couleurs, rayons, ombres : dans `tokens/cds.tokens.json` (surcharges d'un projet :
  `tokens/<projet>.tokens.json`), puis `npm run jetons`. Ne jamais modifier à la main le bloc
  `:root` ni les couleurs `--color-*` de `src/styles.css` : ils sont fabriqués.
- Pas de gris sur un intitulé (`h1`-`h6`, `label`, `legend`, `dt`, `th`) : règle ESLint.
- Cliquet (`charte-plafonds.json`) : texte gris, opacité (classe ou modificateur `/50`), listes sans
  carte, couleurs écrites en dur et couleurs en style en ligne ne montent dans aucun fichier. Une
  couleur de données (saisie en base) passe par `couleurLisible()` (`src/lib/couleurs.ts`).
- Contrôles : hook `pre-commit` (actif au démarrage de chaque session Claude Code par
  `.claude/settings.json`), `npm run verifier`, test `tests/unit/charte.test.ts`.

## Registre de l'application (socle 1.16.0)

Chaque élément construit a sa ligne dans la table `registre` : à quoi il sert, qui s'en sert, son
état, la date à laquelle le revoir, la décision qui le justifie. Écran : Admin → Registre, éléments à
revoir en tête.

- Un module, une tâche planifiée, un script de `scripts/`, un automatisme (hook, action GitHub), une
  adresse publique ou un compte technique ajoutés : leur ligne part dans le même commit, par
  `public.registre_inscrire(...)` dans le SQL versionné.
- Usage inconnu : état « à confirmer », date du jour. Ne rien inventer.
- Garde-fous : `registre_manquants()` (modules, tâches planifiées, éléments d'une installation par
  `greffe_registre_attendus()`), exigé vide par le test de base ; `tests/unit/registre.test.ts`
  refuse un script sans ligne.

## Version du socle

`src/config/socle.ts`, affichée dans le pied de page, montée à chaque version
(`tests/unit/socle-version.test.ts`). Pages plein écran sans en-tête : `PiedDePageReduit`.

## Règles par module

Chaque module du socle a ses règles dans `.claude/rules/`. Claude Code les charge quand il lit
un fichier du module (champ `paths`). Un autre agent les lit avant de toucher au module.

- Co-intervenant IA (socle 1.17.0) : `.claude/rules/co-intervenant-ia.md`
- Tables (socle 1.18.0) : `.claude/rules/tables.md`
- Signalements : capture d'écran (socle 1.19.0) : `.claude/rules/signalements-captures.md`
- Page hors index (socle 1.22.0) : `.claude/rules/pages-hors-index.md`
- Redirection de toute adresse (socle 1.23.0) : `.claude/rules/redirections.md`
- Radar des installations (socle 1.20.0) : `.claude/rules/radar-installations.md`
- Registre des règles éditoriales (socle 1.24.0) : `.claude/rules/regles-editoriales.md`
- Contenu réservé aux membres (socle 1.25.0) : `.claude/rules/contenu-reserve.md`
- Mise à niveau en quelques lots (socle 1.26.0) : `.claude/rules/mise-a-niveau.md`

Règle commune à tous : une clé d'agent (`agent_cles`) ne s'écrit jamais dans le dépôt et ne se partage pas.
