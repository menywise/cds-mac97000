/**
 * Registre des règles éditoriales (socle 1.24.0) : libellés et tri, sans dépendance (lu aussi par
 * Node pour les tests). La base reste juge : garde-fous, versions et droits vivent dans
 * regles_editoriales et changer_regle(). Mots des statuts validés par le propriétaire le 29/11/2026.
 */
export type Force = "texte" | "pratique" | "sans_source";
export type Application = "bloque" | "alerte" | "rappel" | "aucune";
export type StatutRegle = "en_vigueur" | "assouplie" | "retiree";

export type Regle = {
  code: string;
  famille: string;
  enonce: string;
  force: Force;
  application: Application;
  statut: StatutRegle;
  a_revoir_le: string;
  assouplissement: string;
  justification: string;
  portee: "socle" | "projet";
  version: number;
  codes_manque: string[];
  reglage: string | null;
};

export type SourceRegle = {
  regle_code: string;
  intitule: string;
  adresse: string | null;
  nature: string;
  edition: string;
  consultee_le: string;
  lue_en_entier: boolean;
};

export type VersionRegle = {
  regle_code: string;
  version: number;
  motif: string;
  created_at: string;
};

const FORCES: Record<Force, string> = {
  texte: "Imposée par un texte",
  pratique: "Pratique",
  sans_source: "Sans source",
};
const APPLICATIONS: Record<Application, string> = {
  bloque: "La base bloque",
  alerte: "L'écran alerte",
  rappel: "Rappel",
  aucune: "Pas encore outillée",
};
export const FAMILLES: Record<string, string> = {
  sources: "Sources",
  transparence: "Transparence",
  redaction: "Rédaction",
  publication: "Publication",
  cycle_de_vie: "Cycle de vie",
  veille: "Veille",
  calendrier: "Calendrier",
  referencement: "Référencement",
  mesure: "Mesure",
  gouvernance: "Gouvernance",
};

export const libelleForce = (f: Force): string => FORCES[f] ?? f;
export const libelleApplication = (a: Application): string => APPLICATIONS[a] ?? a;
export const libelleFamille = (f: string): string => FAMILLES[f] ?? f;

/** Miroir de regle_libelle_statut() : « À revoir » quand la date est passée, sauf règle retirée. */
export function libelleStatut(statut: StatutRegle, aRevoirLe: string, aujourdhui: string): string {
  if (statut === "retiree") return "Retirée";
  if (aRevoirLe < aujourdhui) return "À revoir";
  return statut === "assouplie" ? "Assouplie" : "En vigueur";
}

export const aRevoir = (r: Regle, aujourdhui: string): boolean =>
  r.statut !== "retiree" && r.a_revoir_le < aujourdhui;

/** Règles à revoir en tête, puis par code. */
export function trierRegles(regles: Regle[], aujourdhui: string): Regle[] {
  return [...regles].sort(
    (a, b) =>
      Number(aRevoir(b, aujourdhui)) - Number(aRevoir(a, aujourdhui)) ||
      a.code.localeCompare(b.code),
  );
}

/** Contrôle d'une règle de projet avant l'envoi : mêmes bornes que la base. Chaîne vide si tout va. */
export function erreurRegleProjet(code: string, enonce: string, justification: string): string {
  if (!/^ED-P-[0-9]{3}$/.test(code.trim())) return "Code de la forme ED-P-001.";
  const n = enonce.trim().length;
  if (n < 20 || n > 400) return "Énoncé : de 20 à 400 caractères.";
  if (!justification.trim()) return "Justification obligatoire.";
  return "";
}

/**
 * Contrôle de base de l'application : la base bloque sans réglage pour le désactiver. Il reste
 * actif ; la base refuse de l'assouplir ou de le retirer (sauf ED-023, le registre lui-même).
 */
export const controleDeBase = (r: Regle): boolean =>
  r.application === "bloque" && r.reglage === null && r.code !== "ED-023";
