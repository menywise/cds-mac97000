/**
 * Texte d'un article réservé (socle 1.25.0). La page publique ne porte que la vitrine : l'extrait
 * public et un encart. Le texte est demandé à texte_reserve() avec la session du lecteur ; la base
 * répond selon son droit (admin toujours, membre approuvé, droit en cours sur l'offre).
 */
import { Link } from "@tanstack/react-router";
import { useEffect, useState } from "react";
import { CorpsArticle } from "@/components/cds/CorpsArticle";
import { supabase } from "@/integrations/supabase/client";
import { useAuth } from "@/hooks/useAuth";
import { libelleAcces } from "@/lib/acces-contenus";
import type { AccesArticle } from "@/lib/content.functions";

export function ContenuReserve({ contenuId, acces }: { contenuId: string; acces: AccesArticle }) {
  const { user } = useAuth();
  const [texte, setTexte] = useState<string | null | undefined>(undefined);

  useEffect(() => {
    if (!user) {
      setTexte(null);
      return;
    }
    let annule = false;
    void (supabase.rpc as unknown as (n: string, a: object) => Promise<{ data: unknown }>)(
      "texte_reserve",
      { _id: contenuId },
    ).then(({ data }) => {
      if (!annule) setTexte(typeof data === "string" && data.trim() ? data : null);
    });
    return () => {
      annule = true;
    };
  }, [user, contenuId]);

  return (
    <div className="contenu-reserve mt-6 space-y-4">
      {acces.extrait ? <p className="text-foreground">{acces.extrait}</p> : null}
      {texte ? (
        <CorpsArticle texte={texte} />
      ) : (
        <aside className="rounded-xl border border-info-border bg-info-soft p-5 text-info-text">
          <p className="font-semibold">{libelleAcces(acces.acces, acces.offre?.nom ?? null)}</p>
          {texte === undefined ? (
            <p className="mt-1 text-sm">Vérification de l'accès…</p>
          ) : user ? (
            <p className="mt-1 text-sm">
              {acces.acces === "offre"
                ? "Ton compte n'a pas encore accès à cette offre."
                : "Ton compte n'a pas encore accès à ce contenu."}
            </p>
          ) : (
            <p className="mt-1 text-sm">
              <Link to="/login" className="underline">
                Se connecter
              </Link>{" "}
              pour lire la suite.
            </p>
          )}
        </aside>
      )}
    </div>
  );
}
