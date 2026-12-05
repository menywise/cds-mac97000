---
paths:
  - "src/lib/*editorial*.ts"
  - "src/lib/regles-editoriales*.ts"
  - "src/components/editorial/**"
  - "src/routes/_authenticated/editorial.tsx"
  - "supabase/**"
  - "docs/plans/REGLES_EDITORIALES*.md"
  - "tests/**/*regles*"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Registre des règles éditoriales (socle 1.24.0)

Chaque règle éditoriale vit dans `regles_editoriales` : code stable (`ED-001`, `ED-P-001` pour un
projet), force (`texte`, `pratique`, `sans_source`), sources datées, application, versions, date à
revoir. Écran : poste `/editorial`, onglet Règles. Plan : `docs/plans/REGLES_EDITORIALES.md`.

- Le socle porte les principes ; chaque projet porte ses sources, sa niche, sa ligne éditoriale.
  Aucune donnée de départ du socle ne nomme une niche, une marque ou une source de terrain.
- Une règle change par `changer_regle()`, motif obligatoire ; une règle `texte` ne s'assouplit ni ne
  se retire (1.24.1) ;
  une règle du socle ne se réécrit pas dans une installation (l'assouplir, la retirer, ou ajouter une
  règle de projet).
- Un nouveau code de manque ou un nouveau réglage `exiger_*` a sa règle dans la même version :
  `regles_manquantes()` exigée vide par `tests/db/test_53_regles_editoriales.sql`.
- `manques_contenu()` enveloppe `manques_contenu_sans_regle()` pour ajouter « Règle ED-xxx. » : une
  version qui change les manques modifie `manques_contenu_sans_regle()`, pas l'enveloppe.
