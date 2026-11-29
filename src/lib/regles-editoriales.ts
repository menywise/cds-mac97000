/**
 * Registre des règles éditoriales (socle 1.24.0) : lecture et changement par la base. Les règles
 * pures (libellés, tri) sont dans regles-editoriales-regles.ts.
 */
import type { SupabaseClient } from "@supabase/supabase-js";
import { supabase } from "@/integrations/supabase/client";
import { messageErreur } from "@/lib/editorial";
import type { Regle, SourceRegle, VersionRegle } from "@/lib/regles-editoriales-regles";

const brut = supabase as unknown as SupabaseClient;

export type Registre = {
  regles: Regle[];
  sources: Map<string, SourceRegle[]>;
  versions: Map<string, VersionRegle[]>;
};

const grouper = <T extends { regle_code: string }>(lignes: T[]): Map<string, T[]> => {
  const m = new Map<string, T[]>();
  for (const l of lignes) m.set(l.regle_code, [...(m.get(l.regle_code) ?? []), l]);
  return m;
};

/** Le registre entier ; null si les tables n'existent pas encore (base antérieure à la 1.24.0). */
export async function fetchRegistre(): Promise<Registre | null> {
  const [r, s, v] = await Promise.all([
    brut
      .from("regles_editoriales")
      .select(
        "code, famille, enonce, force, application, statut, a_revoir_le, assouplissement, justification, portee, version, codes_manque, reglage",
      )
      .order("code"),
    brut
      .from("regles_editoriales_sources")
      .select("regle_code, intitule, adresse, nature, edition, consultee_le, lue_en_entier")
      .order("intitule"),
    brut
      .from("regles_editoriales_versions")
      .select("regle_code, version, motif, created_at")
      .order("version", { ascending: false }),
  ]);
  if (r.error?.code === "42P01" || r.error?.code === "PGRST205") return null;
  if (r.error || s.error || v.error) throw new Error("registre");
  return {
    regles: (r.data ?? []) as Regle[],
    sources: grouper((s.data ?? []) as SourceRegle[]),
    versions: grouper((v.data ?? []) as VersionRegle[]),
  };
}

/** Change une règle (admins), motif obligatoire. Rend un message d'erreur, ou une chaîne vide. */
export async function changerRegle(
  code: string,
  champs: Partial<
    Pick<Regle, "enonce" | "statut" | "assouplissement" | "justification" | "a_revoir_le">
  >,
  motif: string,
): Promise<string> {
  const { error } = await brut.rpc("changer_regle", {
    _code: code,
    _champs: champs,
    _motif: motif,
  });
  return messageErreur(error);
}

/** Ajoute une règle propre au projet (admins), code ED-P-xxx. */
export async function ajouterRegleProjet(
  r: Pick<Regle, "code" | "famille" | "enonce" | "force" | "justification" | "a_revoir_le">,
): Promise<string> {
  const { error } = await brut
    .from("regles_editoriales")
    .insert({ ...r, application: "aucune", portee: "projet" });
  if (error?.code === "23505") return "Ce code de règle existe déjà.";
  if (error?.code === "23514")
    return "Règle refusée : vérifier le code, l'énoncé et la justification.";
  return messageErreur(error);
}
