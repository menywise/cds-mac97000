/**
 * Registre des règles éditoriales (socle 1.24.0) : libellés et tri, miroir de la base.
 * Lancer : node --test tests/unit/*.test.ts
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  libelleApplication,
  libelleForce,
  libelleStatut,
  controleDeBase,
  erreurRegleProjet,
  trierRegles,
  type Regle,
} from "../../src/lib/regles-editoriales-regles.ts";

const regle = (
  code: string,
  a_revoir_le: string,
  statut: Regle["statut"] = "en_vigueur",
): Regle => ({
  code,
  famille: "sources",
  enonce: "Une règle d'essai pour le tri des règles.",
  force: "pratique",
  application: "aucune",
  statut,
  a_revoir_le,
  assouplissement: "",
  justification: "",
  portee: "socle",
  version: 1,
  codes_manque: [],
  reglage: null,
});

test("libellés : forces, applications et statuts validés par le propriétaire", () => {
  assert.equal(libelleForce("texte"), "Imposée par un texte");
  assert.equal(libelleForce("pratique"), "Pratique");
  assert.equal(libelleForce("sans_source"), "Sans source");
  assert.equal(libelleApplication("bloque"), "La base bloque");
  assert.equal(libelleApplication("aucune"), "Pas encore outillée");
  assert.equal(libelleStatut("en_vigueur", "2026-01-01", "2026-11-29"), "À revoir");
  assert.equal(libelleStatut("assouplie", "2027-01-01", "2026-11-29"), "Assouplie");
  assert.equal(libelleStatut("retiree", "2026-01-01", "2026-11-29"), "Retirée");
  assert.equal(libelleStatut("en_vigueur", "2027-11-29", "2026-11-29"), "En vigueur");
});

test("tri : les règles à revoir d'abord, puis par code", () => {
  const triees = trierRegles(
    [regle("ED-002", "2027-11-29"), regle("ED-001", "2027-11-29"), regle("ED-009", "2026-01-01")],
    "2026-11-29",
  ).map((r) => r.code);
  assert.deepEqual(triees, ["ED-009", "ED-001", "ED-002"]);
});

test("règle de projet : code, énoncé et justification contrôlés avant l'envoi", () => {
  assert.equal(
    erreurRegleProjet("ED-001", "Une règle propre au site, assez longue.", "Choix du site."),
    "Code de la forme ED-P-001.",
  );
  assert.equal(
    erreurRegleProjet("ED-P-1", "Une règle propre au site, assez longue.", "x"),
    "Code de la forme ED-P-001.",
  );
  assert.equal(
    erreurRegleProjet("ED-P-001", "Trop court", "x"),
    "Énoncé : de 20 à 400 caractères.",
  );
  assert.equal(
    erreurRegleProjet("ED-P-001", "Une règle propre au site, assez longue.", " "),
    "Justification obligatoire.",
  );
  assert.equal(
    erreurRegleProjet("ED-P-001", "Une règle propre au site, assez longue.", "Choix du site."),
    "",
  );
});

test("contrôle de base : une règle bloquante sans réglage ne s'assouplit pas", () => {
  assert.equal(
    controleDeBase({ ...regle("ED-046", "2027-11-29"), application: "bloque", reglage: null }),
    true,
  );
  assert.equal(
    controleDeBase({
      ...regle("ED-003", "2027-11-29"),
      application: "bloque",
      reglage: "exiger_sources",
    }),
    false,
  );
  assert.equal(
    controleDeBase({ ...regle("ED-023", "2027-11-29"), application: "bloque", reglage: null }),
    false,
  );
});
