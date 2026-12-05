---
paths:
  - "scripts/mise-a-niveau-sql.mjs"
  - "docs/MISE_A_NIVEAU.md"
  - "supabase/seed/**"
  - "tests/unit/mise-a-niveau-sql.test.ts"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Mise à niveau en quelques lots (socle 1.26.0)

`scripts/mise-a-niveau-sql.mjs --de <version>` rassemble les blocs de `supabase/seed/` d'une plage de
versions en lots de 40 Ko au plus, puis écrit une ou deux requêtes qui comparent chaque contrôle à sa
valeur attendue (`LISEZMOI.md` de sa version). Méthode : `docs/MISE_A_NIVEAU.md`, « Méthode générale ».

- Le script écrit des fichiers et n'ouvre aucune base : le passage reste l'affaire d'un humain ou
  d'une session autorisée, lot par lot, arrêt à la première erreur.
- Il lit le tableau des blocs et la section « Résultat attendu » de chaque `LISEZMOI.md` : une version
  nouvelle garde leur forme (colonnes « Socle » et « Installation », tableau « Contrôle »).
- Garde-fous : `tests/unit/mise-a-niveau-sql.test.ts`.
