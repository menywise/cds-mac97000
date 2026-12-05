---
paths:
  - "src/routes/$.tsx"
  - "src/lib/redirection*.ts"
  - "supabase/**"
  - "tests/**/*redirection*"
---

Règle chargée par Claude Code quand un fichier de ces chemins est lu. Déplacée de
`AGENTS.md` sans changement de fond (essai de veille active, D-TDR-2026-12-05-VEILLE-ACTIVE).

# Redirection de toute adresse (socle 1.23.0)

Une installation qui remplace un ancien site garde ses anciennes adresses. Toute adresse inconnue
du site (route `src/routes/$.tsx`) consulte `redirection_pour()` avant la page introuvable et
répond par une redirection permanente (301). Table `redirections` : fichiers acceptés (point,
majuscules, tiret bas), destination locale ou en https ; import en masse par Admin → Tables (CSV).
La table reste fermée à la lecture en masse : aucun visiteur ne la lit, un compte connecté la lit
s'il rédige ou administre (1.23.1). Garde-fou : `tests/db/test_52_redirections_toute_adresse.sql`.
