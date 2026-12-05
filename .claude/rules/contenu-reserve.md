---
paths:
  - "src/lib/acces-contenus.ts"
  - "src/components/cds/ContenuReserve.tsx"
  - "src/routes/**"
  - "supabase/**"
  - "docs/plans/CONTENU_RESERVE*.md"
  - "tests/**/*reserve*"
  - "tests/**/*acces*"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Contenu réservé aux membres (socle 1.25.0)

Un article est `public`, réservé aux `membres` ou inclus dans une `offre` de lecture. Plan :
`docs/plans/CONTENU_RESERVE.md`.

- Le texte d'un contenu réservé vit dans `contenus_reserves`, lu par `texte_reserve()` seulement :
  aucune fonction de recherche, de flux ou de maillage ne doit le lire. Une version qui ajoute une
  lecture du texte passe par `texte_reserve()` ou par la ligne publique, jamais par la table.
- `peut_lire()` fait foi : admin toujours ; membre approuvé (`est_membre()`, accroche
  `greffe_est_membre`) pour `membres` ; droit en cours pour une offre.
- Un droit de lecture ne s'efface pas : il se termine (échéance, remboursement, retrait motivé,
  compte supprimé). Garde-fou : `tests/db/test_55_contenu_reserve.sql`.
- Achat (1.25.1) : un produit `acces` ouvre une offre, pour `duree_jours` ou sans fin. La commande
  payée crée le droit (origine `achat`, `commande_id`) ; remboursée, elle le termine. Garde-fou :
  `tests/db/test_56_acces_achat.sql`.
