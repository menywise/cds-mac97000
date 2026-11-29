# Contenu réservé aux membres — plan de construction (socle 1.25.0 et 1.25.1)

> Exécution en ligne (superpowers:executing-plans), tâche par tâche, tests écrits avant le code.

**But :** un article public, réservé aux membres ou réservé à une offre ; texte réservé rangé à part
et lu par une fonction qui vérifie le droit ; droits donnés par un admin (1.25.0) ou par un achat
(1.25.1) ; toute fin de droit coupe l'accès et garde l'historique.

**Conception :** `docs/plans/CONTENU_RESERVE.md` (décisions du propriétaire du 29/11/2026 au §7).

## Contraintes globales

- 1.25.0 : migration `20261129120000_v1_25_0_contenu_reserve.sql`, blocs `supabase/seed/v1_25_0/`,
  test `tests/db/test_55_contenu_reserve.sql`. 1.25.1 : `20261130120000_v1_25_1_acces_achat.sql`,
  `supabase/seed/v1_25_1/`, `tests/db/test_56_acces_achat.sql`. Publiées le 2026-11-29.
- Niveaux d'accès : `public`, `membres`, `offre`. Origines d'un droit : `admin`, `achat`,
  `abonnement` (réservée à la 1.26.0). Motifs de fin : `echeance`, `remboursement`,
  `retrait_admin`, `compte_supprime`.
- Mots validés : « Réservé aux membres », « Inclus dans l'offre … ». Membre approuvé : un compte qui
  a un rôle dans `user_roles` ; une installation précise par `greffe_est_membre(uuid)` si elle existe.
- Renonciation : le composant `RetractionWaiver` existant, sujet « cet accès en ligne » (texte validé
  par le propriétaire, art. L221-28 13° du Code de la consommation, déjà cité par le socle).
- SQL pour l'éditeur de Lovable (ni antislash, ni point d'interrogation, aucune ligne vide dans une
  instruction), rejouable. Aucune politique de lecture `USING (true)`.

## Tâches

1. **Base 1.25.0** : `offres_lecture`, `droits_lecture`, `contenus_reserves` ; colonnes `acces`,
   `offre_id`, `extrait_public` ; déclencheur `contenus_publics_z_reserve` (dernier des BEFORE : les
   contrôles voient le texte, puis il est rangé à part) ; `est_membre`, `peut_lire`,
   `texte_reserve`, `accorder_droit`, `terminer_droit`, `mes_droits` ; manques calculés sur le texte
   réservé ; fin des droits à la suppression d'un compte (déclencheur sur `profiles`) ; ED-042 passe
   en « Rappel ». Test 55 : chaque rôle, chaque fin, aucune fuite par la recherche.
2. **Site** : page d'article (vitrine, encart, texte chargé côté navigateur par `texte_reserve`),
   données structurées `isAccessibleForFree`, fiche du poste éditorial (niveau, offre, extrait),
   règles pures `src/lib/acces-contenus.ts` et leur test.
3. **Écrans** : Admin → Offres de lecture (offres, droits, accorder, terminer) ; profil : mes droits.
4. **Version 1.25.0** : blocs, contrôle, `MISE_A_NIVEAU`, `AGENTS.md`, tests de version.
5. **1.25.1** : genre de produit `acces` (offre, durée), `shop_start_checkout` sans fichier pour ce
   genre et refus d'un rachat inutile, droit créé à la commande payée, terminé au remboursement ;
   test 56 ; version 1.25.1.
