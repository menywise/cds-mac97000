/**
 * Contenu réservé aux membres (socle 1.25.0) : libellés validés par le propriétaire le 29/11/2026.
 * Lancer : node --test tests/unit/*.test.ts
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { estReserve, libelleAcces, libelleFinDroit } from "../../src/lib/acces-contenus.ts";

test("libellés d'accès : mots validés", () => {
  assert.equal(libelleAcces("membres", null), "Réservé aux membres");
  assert.equal(libelleAcces("offre", "Guides pratiques"), "Inclus dans l'offre Guides pratiques");
  assert.equal(libelleAcces("public", null), "");
  assert.equal(estReserve("public"), false);
  assert.equal(estReserve("offre"), true);
});

test("fins de droit : libellés lisibles", () => {
  assert.equal(libelleFinDroit("echeance"), "Arrivé à échéance");
  assert.equal(libelleFinDroit("remboursement"), "Remboursé");
  assert.equal(libelleFinDroit("retrait_admin"), "Retiré par un administrateur");
  assert.equal(libelleFinDroit(null), "En cours");
});
