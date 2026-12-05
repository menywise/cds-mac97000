---
paths:
  - "src/lib/agents*.ts"
  - "src/routes/api.agent.ts"
  - "src/routes/_authenticated/admin.agents.tsx"
  - "src/greffe/**"
  - "supabase/**"
  - "tests/**/*agent*"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Co-intervenant IA (socle 1.17.0)

Une IA qui écrit dans l'application est un intervenant comme un autre : une clé (`agent_cles`) avec
sa fiche obligatoire (usage, utilisateur, dernier jour), un niveau (`lecture`, `completer`,
`corriger`), et la trace de chaque écriture (`agent_journal`). Écran : Admin → Co-intervenants IA.

- Une session d'agent qui doit écrire reçoit sa clé d'un administrateur, pour la durée du travail ;
  la clé expire le jour où le travail finit. Jamais de clé partagée, jamais de clé dans le dépôt.
- Le socle authentifie et journalise (`/api/agent`, `src/lib/agents.server.ts`) ; les actions se
  déclarent dans la prise de greffe (`actionsAgent`, `docs/CLONER.md`, « Co-intervenant IA »).
  Une action écrit par `journaliser`, jamais à côté.
- Règles pures dans `src/lib/agents.ts` (copie exacte dans les installations) ; garde-fous :
  `tests/unit/agents.test.ts`, `tests/db/test_47_agents.sql`.
- Clé d'usage (socle 1.21.0) : niveau `usage` et nom de l'usage (`usage_code`), hors de l'échelle.
  Une action déclarée par `usage` ne répond qu'aux clés de cet usage ; la clé d'usage ne fait que ses
  actions et `aide` (`cleAutorisee`). Le serveur identifie la clé par `agent_identifier()` ;
  `agent_authentifier()` refuse une clé d'usage. Garde-fou : `tests/db/test_50_cles_usage.sql`.
