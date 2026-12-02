#!/usr/bin/env node
// Mise à niveau d'une base en quelques lots (socle 1.26.0, docs/MISE_A_NIVEAU.md). Rassemble les
// blocs SQL de supabase/seed/vX_Y_Z/ d'une plage de versions, dans l'ordre, en quelques fichiers
// prêts pour l'éditeur SQL de Lovable ou pour un outil de requête : 1 à 4 passages au lieu d'un par
// bloc. Les contrôles de chaque version sont regroupés en une ou deux requêtes finales, qui comparent
// chaque valeur mesurée à la valeur attendue du LISEZMOI de sa version.
//
// Le script écrit des fichiers et n'ouvre aucune base : le passage reste l'affaire d'un humain ou
// d'une session autorisée. Logique pure exportée : tests/unit/mise-a-niveau-sql.test.ts.
//
// Usage : node scripts/mise-a-niveau-sql.mjs --de 1.17.0 [--a 1.25.1] [--sortie <dossier>]
//                                            [--socle] [--taille 40000] [--plan]
//   --de      première version à passer (la version suivant celle de la base)
//   --a       dernière version (par défaut : la plus haute des blocs)
//   --socle   blocs du socle ; par défaut, blocs d'une installation (colonne « Installation »)
//   --taille  taille maximale d'un lot, en octets (par défaut 40 000)
//   --plan    affiche les lots sans rien écrire
//   --sortie  dossier des fichiers (par défaut : mise-a-niveau-<de>-<a>, dans le dossier courant)
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const RACINE = join(import.meta.dirname, "..");
const SEED = join(RACINE, "supabase", "seed");
export const TAILLE_PAR_DEFAUT = 40000;

// --- Versions et blocs -----------------------------------------------------------------------------

/** Compare deux versions « 1.15.7 » : négatif, zéro ou positif. */
export function comparer(a, b) {
  const [x, y] = [a.split(".").map(Number), b.split(".").map(Number)];
  for (let i = 0; i < 3; i++) if (x[i] !== y[i]) return (x[i] ?? 0) - (y[i] ?? 0);
  return 0;
}

/** Versions des dossiers de blocs (« v1_16_0 » → « 1.16.0 »), triées. */
export function versionsDesDossiers(noms) {
  return noms
    .filter((n) => /^v\d+_\d+_\d+$/.test(n))
    .map((n) => n.slice(1).replaceAll("_", "."))
    .sort(comparer);
}

/** Blocs d'un dossier triés par numéro (« 2_x.sql » avant « 10_y.sql »). */
export function trierBlocs(noms) {
  return noms
    .filter((n) => /^\d+_[a-z0-9_]+\.sql$/.test(n))
    .sort((a, b) => parseInt(a, 10) - parseInt(b, 10));
}

/** Le bloc de contrôle final d'une version : « N_controle.sql ». */
export const estControle = (nom) => /^\d+_controle\.sql$/.test(nom);

/**
 * Lecture du tableau des blocs du LISEZMOI : pour chaque fichier, s'il se passe dans le socle et
 * dans une installation. Colonnes absentes ou illisibles : « oui » partout.
 */
export function portees(lisezmoi) {
  const resultat = new Map();
  for (const ligne of lisezmoi.split("\n")) {
    const m = /^\|\s*`(\d+_[a-z0-9_]+\.sql)`\s*\|(.*)\|\s*$/.exec(ligne);
    if (!m) continue;
    const cellules = m[2].split("|").map((c) => c.trim().toLowerCase());
    const [socle, installation] = cellules.slice(-2);
    const lu = (c) => (c === "oui" ? true : c === "non" ? false : true);
    resultat.set(m[1], { socle: lu(socle), installation: lu(installation) });
  }
  return resultat;
}

/** Valeur comparable d'une cellule attendue (« 0 (sinon : …) » → « 0 »), sinon null. */
export function valeurComparable(cellule) {
  const brut = cellule.replaceAll("`", "").trim();
  const m = /^(true|false|\d+(\.\d+){0,2})(\s*\(.*\))?$/.exec(brut);
  return m ? m[1] : null;
}

/**
 * Valeurs attendues du contrôle, lues dans la section « Résultat attendu » du LISEZMOI. Colonne
 * choisie : « Installation… » (ou « Socle » avec --socle), sinon « Valeur », sinon la deuxième.
 */
export function attendus(lisezmoi, socle = false) {
  const section = lisezmoi.split(/^## /m).find((s) => s.startsWith("Résultat attendu"));
  if (!section) return new Map();
  const lignes = section
    .split("\n")
    .filter((l) => l.trim().startsWith("|"))
    .map((l) =>
      l
        .trim()
        .replace(/^\||\|$/g, "")
        .split("|")
        .map((c) => c.trim()),
    );
  if (lignes.length < 2) return new Map();
  const entete = lignes[0].map((c) => c.toLowerCase());
  const chercher = (re) => entete.findIndex((c, i) => i > 0 && re.test(c));
  let col = socle ? chercher(/^socle/) : chercher(/^installation/);
  if (col < 0) col = chercher(/^valeur/);
  if (col < 0) col = 1;
  const resultat = new Map();
  for (const cells of lignes.slice(1)) {
    if (cells.every((c) => /^-*$/.test(c.replace(/:/g, "")))) continue;
    resultat.set(cells[0].replaceAll("`", ""), cells[col] ?? "");
  }
  return resultat;
}

/** Une version et ses blocs, lus sur le disque. */
export function lireVersion(version, dossier = SEED) {
  const rep = join(dossier, `v${version.replaceAll(".", "_")}`);
  const lisezmoi = existsSync(join(rep, "LISEZMOI.md"))
    ? readFileSync(join(rep, "LISEZMOI.md"), "utf8")
    : "";
  const blocs = trierBlocs(readdirSync(rep)).map((nom) => ({
    nom,
    sql: readFileSync(join(rep, nom), "utf8"),
  }));
  return { version, lisezmoi, blocs };
}

// --- Lots ------------------------------------------------------------------------------------------

/** Un bloc qui ajoute une valeur à un type énuméré doit passer seul (ALTER TYPE … ADD VALUE). */
export const doitPasserSeul = (sql) => /ALTER\s+TYPE\s+[\w."]+\s+ADD\s+VALUE/i.test(sql);

const octets = (texte) => Buffer.byteLength(texte, "utf8");
const enTete = (version, nom) => `-- ##### ${version} ${nom}\n`;

/**
 * Découpe les blocs (hors contrôles) d'une liste de versions en lots d'au plus `taille` octets,
 * sans couper un bloc. Un bloc à passer seul forme son propre lot.
 */
export function lots(versions, { socle = false, taille = TAILLE_PAR_DEFAUT } = {}) {
  const resultat = [];
  let courant = null;
  const fermer = () => {
    if (courant && courant.blocs.length) resultat.push(courant);
    courant = null;
  };
  for (const v of versions) {
    const p = portees(v.lisezmoi);
    for (const b of v.blocs) {
      if (estControle(b.nom)) continue;
      const portee = p.get(b.nom) ?? { socle: true, installation: true };
      if (!(socle ? portee.socle : portee.installation)) continue;
      const morceau = enTete(v.version, b.nom) + b.sql.trimEnd() + "\n";
      if (doitPasserSeul(b.sql)) {
        fermer();
        resultat.push({ seul: true, blocs: [`${v.version}/${b.nom}`], sql: morceau });
        continue;
      }
      if (courant && octets(courant.sql) + octets(morceau) + 1 > taille) fermer();
      courant ??= { seul: false, blocs: [], sql: "" };
      courant.sql += (courant.sql ? "\n" : "") + morceau;
      courant.blocs.push(`${v.version}/${b.nom}`);
    }
  }
  fermer();
  return resultat;
}

/** Contrôles qui lisent la version courante de la base : ils attendent la version d'arrivée. */
const VERSION_DU_SOCLE = new Set(["version du socle", "reglage socle"]);

const litteral = (texte) => `'${String(texte).replaceAll("'", "''")}'`;

/**
 * Requêtes de contrôle : chaque contrôle de version, mesuré, à côté de sa valeur attendue, en une
 * requête par groupe de versions d'au plus `taille` octets (une seule le plus souvent).
 * « version du socle » attend la version d'arrivée (la base y est quand la requête passe).
 * État : « ok » ; « ÉCART » sur la version d'arrivée ; sur une version antérieure, « écart, à revoir »
 * (une version suivante a pu changer la valeur) ; « à lire » quand l'attendu est un texte.
 */
export function controles(versions, { socle = false, cible, taille = TAILLE_PAR_DEFAUT } = {}) {
  const parts = [];
  for (const v of versions) {
    const ctrl = v.blocs.find((b) => estControle(b.nom));
    if (!ctrl) continue;
    const corps = ctrl.sql.trim().replace(/;\s*$/, "");
    const mesure =
      `  SELECT ${litteral(v.version)} AS version, c.controle::text AS controle, c.valeur::text AS valeur\n` +
      `  FROM (\n${corps}\n  ) AS c`;
    const valeurs = [...attendus(v.lisezmoi, socle)].map(([controle, cellule]) => {
      const attendu = VERSION_DU_SOCLE.has(controle) ? (cible ?? v.version) : cellule;
      const comparable = valeurComparable(attendu);
      return (
        `    (${litteral(v.version)}, ${litteral(controle)}, ${litteral(attendu)}, ` +
        `${comparable === null ? "NULL" : litteral(comparable)})`
      );
    });
    parts.push({ mesure, valeurs });
  }
  const requete = (groupe) => {
    const valeurs = groupe.flatMap((g) => g.valeurs);
    const attendusSql = valeurs.length
      ? `attendus (version, controle, texte, valeur) AS (\n  VALUES\n${valeurs.join(",\n")}\n)`
      : "attendus (version, controle, texte, valeur) AS (SELECT NULL::text, NULL::text, NULL::text, NULL::text WHERE false)";
    return (
      `WITH ${attendusSql},\nmesures AS (\n${groupe.map((g) => g.mesure).join("\n  UNION ALL\n")}\n)\n` +
      "SELECT m.version, m.controle, m.valeur, a.texte AS attendu,\n" +
      "  CASE WHEN m.valeur = a.valeur OR m.valeur = a.texte THEN 'ok'\n" +
      "       WHEN a.valeur IS NULL THEN 'à lire'\n" +
      `       WHEN m.version = ${litteral(cible ?? "")} THEN 'ÉCART'\n` +
      "       ELSE 'écart, à revoir (une version suivante a pu le changer)' END AS etat\n" +
      "FROM mesures m LEFT JOIN attendus a ON a.version = m.version AND a.controle = m.controle\n" +
      "ORDER BY CASE WHEN m.valeur = a.valeur OR m.valeur = a.texte THEN 3 WHEN a.valeur IS NULL THEN 2\n" +
      `  WHEN m.version = ${litteral(cible ?? "")} THEN 0 ELSE 1 END,\n` +
      "  string_to_array(m.version, '.')::int[];\n"
    );
  };
  const resultat = [];
  let groupe = [];
  for (const p of parts) {
    if (groupe.length && octets(requete([...groupe, p])) > taille) {
      resultat.push(requete(groupe));
      groupe = [];
    }
    groupe.push(p);
  }
  if (groupe.length) resultat.push(requete(groupe));
  return resultat;
}

/** Caractères que l'éditeur SQL de Lovable refuse ou interprète : antislash et point d'interrogation. */
export const caracteresRefuses = (sql) => /[\\?]/.test(sql);

// --- Ligne de commande -----------------------------------------------------------------------------

function options(argv) {
  const o = { socle: false, plan: false, taille: TAILLE_PAR_DEFAUT };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--socle") o.socle = true;
    else if (a === "--plan") o.plan = true;
    else if (["--de", "--a", "--sortie", "--taille"].includes(a)) o[a.slice(2)] = argv[++i];
    else throw new Error(`Option inconnue : ${a}`);
  }
  o.taille = Number(o.taille);
  return o;
}

if (process.argv[1] && import.meta.filename === process.argv[1]) {
  const o = options(process.argv.slice(2));
  const toutes = versionsDesDossiers(readdirSync(SEED));
  if (!o.de) {
    console.error("Préciser --de <version> : la version qui suit celle de la base.");
    process.exit(2);
  }
  o.a ??= toutes.at(-1);
  for (const v of [o.de, o.a])
    if (!toutes.includes(v)) {
      console.error(`Version ${v} absente de supabase/seed/.`);
      process.exit(2);
    }
  const choisies = toutes
    .filter((v) => comparer(v, o.de) >= 0 && comparer(v, o.a) <= 0)
    .map((v) => lireVersion(v));
  const decoupe = lots(choisies, o);
  const verifs = controles(choisies, { socle: o.socle, cible: o.a, taille: o.taille });
  const public_ = o.socle ? "socle" : "installation";
  console.log(
    `${choisies.length} version(s), de ${o.de} à ${o.a} (${public_}) : ${decoupe.length} lot(s) puis ${verifs.length} contrôle(s).`,
  );
  decoupe.forEach((l, i) =>
    console.log(
      `  lot ${i + 1}${l.seul ? " (seul)" : ""} : ${(octets(l.sql) / 1000).toFixed(1)} Ko, ` +
        `${l.blocs[0]} → ${l.blocs.at(-1)} (${l.blocs.length} bloc(s))`,
    ),
  );
  const refuses = [...decoupe.map((l) => l.sql), ...verifs].some(caracteresRefuses);
  if (refuses)
    console.warn("Attention : antislash ou « ? » présent, refusé par l'éditeur de Lovable.");
  if (o.plan) process.exit(0);
  const sortie = o.sortie ?? `mise-a-niveau-${o.de}-${o.a}`;
  mkdirSync(sortie, { recursive: true });
  const chiffres = String(decoupe.length + verifs.length).length;
  const nom = (i, suffixe) => `${String(i).padStart(chiffres, "0")}_${suffixe}.sql`;
  decoupe.forEach((l, i) =>
    writeFileSync(
      join(sortie, nom(i + 1, `lot${l.seul ? "_seul" : ""}`)),
      `-- Mise à niveau ${o.de} → ${o.a} (${public_}), lot ${i + 1} sur ${decoupe.length}.\n` +
        `-- Passer les lots dans l'ordre, chacun en une fois ; arrêter à la première erreur.\n\n` +
        l.sql,
    ),
  );
  verifs.forEach((v, i) =>
    writeFileSync(
      join(sortie, nom(decoupe.length + i + 1, "controle")),
      `-- Contrôle ${i + 1} sur ${verifs.length} de la mise à niveau ${o.de} → ${o.a} : lecture seule.\n` +
        `-- Écarts en tête ; « à lire » : l'attendu est un texte, le comparer au LISEZMOI de la version.\n\n` +
        v,
    ),
  );
  console.log(`Fichiers écrits dans ${sortie}/`);
}
