---
paths:
  - "scripts/radar-socle.mjs"
  - "docs/RADAR.md"
  - "supabase/**"
  - "tests/unit/radar-socle.test.ts"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Radar des installations (socle 1.20.0)

`scripts/radar-socle.mjs` dit où chaque installation en est par rapport au socle : code, base,
ajouts hors greffe, copies exactes, remontées ouvertes. Méthode, empreinte et passage hebdomadaire :
`docs/RADAR.md`.

- Lecture seule : le radar constate et propose une action par écart, il ne corrige ni ne porte rien.
  Un ajout d'installation est une question posée au propriétaire, jamais un portage.
- Aucune installation nommée dans le socle : le recensement se refait à chaque passage, les
  observations et le rapport vivent hors du dépôt.
- Une version du socle qui crée une table ou une fonction lui donne un témoin pour le radar ; une
  version sans objet nouveau ne se mesure que par la version enregistrée en base.
- Garde-fous : `tests/unit/radar-socle.test.ts`.
