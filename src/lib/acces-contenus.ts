/**
 * Contenu réservé aux membres (socle 1.25.0) : libellés, sans dépendance (lu aussi par Node pour
 * les tests). La base reste juge : peut_lire() et texte_reserve(). Mots validés par le propriétaire
 * le 29/11/2026 : « Réservé aux membres », « Inclus dans l'offre … ».
 */
export type Acces = "public" | "membres" | "offre";
export type MotifFin = "echeance" | "remboursement" | "retrait_admin" | "compte_supprime";

export const estReserve = (acces: string): boolean => acces === "membres" || acces === "offre";

export function libelleAcces(acces: string, offreNom: string | null): string {
  if (acces === "membres") return "Réservé aux membres";
  if (acces === "offre") return `Inclus dans l'offre ${offreNom ?? ""}`.trim();
  return "";
}

const FINS: Record<MotifFin, string> = {
  echeance: "Arrivé à échéance",
  remboursement: "Remboursé",
  retrait_admin: "Retiré par un administrateur",
  compte_supprime: "Compte supprimé",
};

export const libelleFinDroit = (motif: string | null): string =>
  motif ? (FINS[motif as MotifFin] ?? motif) : "En cours";

export const ORIGINES: Record<string, string> = {
  admin: "Accordé par un administrateur",
  achat: "Achat",
  abonnement: "Abonnement",
};
