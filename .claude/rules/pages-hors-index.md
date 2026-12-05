---
paths:
  - "src/routes/**"
  - "supabase/**"
  - "tests/db/test_51_*"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Page hors index (socle 1.22.0)

Une page libre peut être un satellite de campagne (inscription à un webinaire, remerciement, page
d'un séminaire envoyée par e-mail) : case « Page satellite » dans Admin → Pages, colonne `hors_index`.
Elle reste en ligne pour qui a le lien, porte la balise `noindex`, et sort du plan du site, de la page
« Plan du site » et de la recherche du site. La page d'accueil ne peut pas l'être (contrainte en base).
Garde-fou : `tests/db/test_51_pages_hors_index.sql`.
