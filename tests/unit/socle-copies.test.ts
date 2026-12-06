/**
 * Liste des copies exactes publiée par le socle (socle-copies.json, D-TDR-2026-12-06-TDR-INSTALLATION-CDS,
 * étape 2) : chaque fichier existe, chacun a son rôle, et la liste ne porte pas de version (elle vit
 * dans src/config/socle.ts : une seule source). La neutralité des fichiers est contrôlée par
 * socle-neutre.test.ts.
 * Lancer : node --test tests/unit/*.test.ts
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const RACINE = join(import.meta.dirname, "..", "..");
const MANIFESTE = JSON.parse(readFileSync(join(RACINE, "socle-copies.json"), "utf8"));

test("chaque copie publiée existe dans le socle et a son rôle", () => {
  const copies = Object.entries(MANIFESTE.copies as Record<string, string>);
  assert.ok(copies.length > 0);
  for (const [fichier, role] of copies) {
    assert.ok(existsSync(join(RACINE, fichier)), `${fichier} absent du socle`);
    assert.ok(role.trim().length > 0, `${fichier} sans rôle`);
  }
});

test("la liste ne porte pas de version : elle vit dans src/config/socle.ts", () => {
  assert.equal(MANIFESTE.version, undefined);
});

test("aucun fichier d'une installation (greffe) ni généré dans la liste", () => {
  for (const fichier of Object.keys(MANIFESTE.copies))
    assert.ok(
      !/greffe|routeTree\.gen|integrations\/supabase/.test(fichier),
      `${fichier} ne peut pas être une copie du socle`,
    );
});
