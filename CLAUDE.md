@AGENTS.md

## Démarrage de session — règle souveraine du 29/11/2026

**Avant toute action**, lire les registres et les garde-fous dans la base SCM (projet Supabase `twqqpzqqfahkyokgmcae`) :

```sql
SELECT categorie, titre, description FROM principes
WHERE projet_code = 'SCM'
  AND categorie IN ('registre','garde_fou')
  AND statut = 'actif'
ORDER BY categorie, ref;
```

Seize lignes, environ 3 400 caractères. Elles disent où vit chaque donnée : portefeuille, avancement, décisions et vocabulaire en base ; cahiers des charges, contextes, feuilles de route et idées au vault ; code et doctrine dans ce dépôt ; données métier dans la base de l'application. **Ne rien sonder d'autre en entrée.**

**En fin de session**, déclarer en base ce qui a été fait, ce qui reste et où ça a été écrit. **Ne jamais effacer ce qu'une autre session a écrit** : ajouter une entrée datée.

**Avant d'écrire dans ce dépôt**, vérifier qu'il est à jour avec le distant. Un dépôt local en retard fait écraser le travail des sessions distantes.

Référence : décision `D-SCM-2026-11-29-ATTRIBUTION-01`, qui révoque l'ancienne hiérarchie de vérité. Celle-ci obligeait à lire plusieurs sources pour arbitrer un conflit : trop cher, et jamais fait.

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
  `recette-publique` ne tourne plus le lundi, seulement à la main.
- Pousser moins souvent : regrouper les corrections, un push validé plutôt que trois.
- Aucune nouvelle action GitHub sans l'accord du propriétaire.
