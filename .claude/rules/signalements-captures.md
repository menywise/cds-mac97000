---
paths:
  - "src/lib/captures*.ts"
  - "src/lib/reports*.ts"
  - "src/components/cds/ReportButton.tsx"
  - "src/routes/api.cron.purge-contact.ts"
  - "supabase/**"
  - "tests/**/*captures*"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Signalements : capture d'écran (socle 1.19.0)

La personne qui signale peut joindre une capture d'écran, facultative : choisie ou collée dans la
fenêtre « Signaler », réécrite par le navigateur (métadonnées retirées, 2 000 pixels et 2 Mo au plus),
déposée après l'envoi sous `<code de suivi>/capture` dans le dossier privé `signalements-captures`.

- Dépôt par l'auteur du signalement seul, dans les 15 minutes, une capture par signalement
  (`report_capture_permise`) ; lecture et effacement réservés aux administrateurs, par lien signé.
- Effacement 3 mois après le traitement, 12 mois après l'envoi, aussitôt avec le signalement : la base
  dresse la liste (`report_captures_a_effacer`), l'interface des fichiers efface (écran Admin →
  Signalements, `/api/cron/purge-contact`). Jamais de `DELETE` SQL sur `storage.objects`.
- Règles pures dans `src/lib/captures.ts` ; garde-fous : `tests/unit/captures.test.ts`,
  `tests/db/test_49_captures_signalements.sql`.
