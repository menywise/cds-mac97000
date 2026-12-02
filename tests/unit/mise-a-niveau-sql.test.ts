/**
 * Mise à niveau en quelques lots (socle 1.26.0, scripts/mise-a-niveau-sql.mjs) : logique pure, sur
 * les vrais blocs de supabase/seed et sur des cas fictifs. Le passage réel des lots sur une base
 * neuve (schéma identique à celui des migrations) se vérifie à la main : docs/MISE_A_NIVEAU.md.
 * Lancer : node --test tests/unit/*.test.ts
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync } from "node:fs";
import { join } from "node:path";
import {
  attendus,
  caracteresRefuses,
  controles,
  doitPasserSeul,
  estControle,
  lireVersion,
  lots,
  portees,
  trierBlocs,
  valeurComparable,
  versionsDesDossiers,
  // @ts-expect-error script Node sans déclaration de types
} from "../../scripts/mise-a-niveau-sql.mjs";

const SEED = join(import.meta.dirname, "..", "..", "supabase", "seed");
const VERSIONS: string[] = versionsDesDossiers(readdirSync(SEED));
const TOUTES = VERSIONS.map((v) => lireVersion(v));

test("versions triées dans l'ordre des numéros, dossiers étrangers ignorés", () => {
  assert.deepEqual(versionsDesDossiers(["v1_10_0", "v1_9_0", "identite_neutre", "v1_9_1"]), [
    "1.9.0",
    "1.9.1",
    "1.10.0",
  ]);
});

test("blocs triés par numéro, pas par ordre alphabétique", () => {
  assert.deepEqual(trierBlocs(["10_inscription.sql", "2_a.sql", "1_b.sql", "LISEZMOI.md"]), [
    "1_b.sql",
    "2_a.sql",
    "10_inscription.sql",
  ]);
  assert.equal(estControle("13_controle.sql"), true);
  assert.equal(estControle("3_controle_reglage.sql"), false);
});

test("portée lue dans le tableau du LISEZMOI ; colonnes absentes : oui partout", () => {
  const p = portees(
    "| `1_a.sql` | effet | oui | oui |\n| `2_b.sql` | effet | non | oui |\n| `3_c.sql` | effet |\n",
  );
  assert.deepEqual(p.get("1_a.sql"), { socle: true, installation: true });
  assert.deepEqual(p.get("2_b.sql"), { socle: false, installation: true });
  assert.deepEqual(p.get("3_c.sql"), { socle: true, installation: true });
});

test("chaque bloc de chaque version figure dans le tableau de son LISEZMOI", () => {
  for (const v of TOUTES) {
    const p = portees(v.lisezmoi);
    for (const b of v.blocs) assert.ok(p.has(b.nom), `${v.version}/${b.nom} absent du LISEZMOI`);
  }
});

test("valeur attendue : colonne Installation, Socle ou Valeur ; texte libre non comparable", () => {
  const lisezmoi =
    "## Résultat attendu du bloc 9\n\n| Contrôle | Socle | Installation neuve |\n| --- | --- | --- |\n" +
    "| version du socle | 1.2.0 | 1.2.0 |\n| modules allumes | ceux choisis | aucun |\n| points | 22 | 0 (sinon : voir) |\n";
  assert.equal(attendus(lisezmoi).get("points"), "0 (sinon : voir)");
  assert.equal(attendus(lisezmoi, true).get("points"), "22");
  assert.equal(valeurComparable("0 (sinon : voir)"), "0");
  assert.equal(valeurComparable("`true`"), "true");
  assert.equal(valeurComparable("1.25.1"), "1.25.1");
  assert.equal(valeurComparable("ceux choisis"), null);
  const simple = "## Résultat attendu\n\n| Contrôle | Valeur |\n| --- | --- |\n| x | 3 |\n";
  assert.equal(attendus(simple).get("x"), "3");
});

test("lots : ordre conservé, aucun bloc coupé, taille respectée, contrôles à part", () => {
  const decoupe = lots(TOUTES, { taille: 40000 });
  const passes = decoupe.flatMap((l: { blocs: string[] }) => l.blocs);
  const attendusBlocs = TOUTES.flatMap(
    (v: { version: string; lisezmoi: string; blocs: { nom: string }[] }) =>
      v.blocs
        .filter(
          (b) => !estControle(b.nom) && portees(v.lisezmoi).get(b.nom)?.installation !== false,
        )
        .map((b) => `${v.version}/${b.nom}`),
  );
  assert.deepEqual(passes, attendusBlocs);
  for (const l of decoupe)
    if (l.blocs.length > 1)
      assert.ok(Buffer.byteLength(l.sql) <= 40000, `lot trop gros : ${l.blocs[0]}`);
});

test("lots du socle : les blocs « installation seulement » sont exclus", () => {
  const passes = lots(TOUTES, { socle: true }).flatMap((l: { blocs: string[] }) => l.blocs);
  assert.ok(!passes.includes("1.1.0/6_inscription.sql"));
  assert.ok(!passes.includes("1.1.0/5_purge_nocturne.sql"));
  assert.ok(passes.includes("1.1.0/1_versions.sql"));
});

test("un ALTER TYPE … ADD VALUE passe seul dans son lot", () => {
  assert.equal(
    doitPasserSeul("ALTER TYPE public.app_role ADD VALUE IF NOT EXISTS 'redacteur';"),
    true,
  );
  assert.equal(doitPasserSeul("ALTER TABLE t ADD COLUMN x int;"), false);
  const decoupe = lots(TOUTES);
  const seuls = decoupe.filter((l: { seul: boolean }) => l.seul);
  assert.ok(seuls.length >= 1);
  for (const l of seuls) assert.equal(l.blocs.length, 1);
  const fictif = [
    {
      version: "9.0.0",
      lisezmoi: "",
      blocs: [
        { nom: "1_a.sql", sql: "SELECT 1;" },
        { nom: "2_role.sql", sql: "ALTER TYPE x ADD VALUE 'y';" },
        { nom: "3_b.sql", sql: "SELECT 2;" },
      ],
    },
  ];
  assert.deepEqual(
    lots(fictif).map((l: { blocs: string[] }) => l.blocs),
    [["9.0.0/1_a.sql"], ["9.0.0/2_role.sql"], ["9.0.0/3_b.sql"]],
  );
});

test("contrôle : une mesure par version, version du socle attendue à l'arrivée", () => {
  const sql = controles(TOUTES, { cible: VERSIONS.at(-1) }).join("\n");
  for (const v of TOUTES) assert.ok(sql.includes(`SELECT '${v.version}' AS version`), v.version);
  assert.ok(sql.includes(`('1.2.0', 'version du socle', '${VERSIONS.at(-1)}'`));
  assert.ok(!sql.includes("('1.2.0', 'version du socle', '1.2.0'"));
  assert.ok(sql.includes(`('1.1.0', 'reglage socle', '${VERSIONS.at(-1)}'`));
});

test("contrôle découpé par taille, aucun contrôle perdu", () => {
  const gros = controles(TOUTES, { taille: 1_000_000 });
  const petits = controles(TOUTES, { taille: 20000 });
  assert.equal(gros.length, 1);
  assert.ok(petits.length > 1);
  const compter = (l: string[]) => l.join("\n").match(/ AS version, c\.controle/g)!.length;
  assert.equal(compter(petits), compter(gros));
});

test("lots et contrôles acceptés par l'éditeur SQL de Lovable (ni antislash ni « ? »)", () => {
  assert.equal(caracteresRefuses("SELECT 'a?';"), true);
  for (const l of lots(TOUTES)) assert.equal(caracteresRefuses(l.sql), false, l.blocs[0]);
  for (const c of controles(TOUTES)) assert.equal(caracteresRefuses(c), false);
});
