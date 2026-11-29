import { createFileRoute } from "@tanstack/react-router";
import type { SupabaseClient } from "@supabase/supabase-js";
import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { AdminShell } from "@/components/cds/AdminShell";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Skeleton } from "@/components/ui/skeleton";
import { requireFeature } from "@/config/features";
import { supabase } from "@/integrations/supabase/client";
import { ORIGINES, libelleFinDroit } from "@/lib/acces-contenus";
import { messageErreur } from "@/lib/editorial";
import { seo } from "@/lib/seo";

export const Route = createFileRoute("/_authenticated/admin/offres-lecture")({
  beforeLoad: () => requireFeature("blog"),
  head: () =>
    seo({
      title: "Offres de lecture",
      description: "Contenus réservés : offres, droits de lecture accordés et terminés.",
      path: "/admin/offres-lecture",
      noindex: true,
    }),
  component: OffresLecturePage,
});

const brut = supabase as unknown as SupabaseClient;
const carte =
  "rounded-xl border border-border bg-card p-5 shadow-[var(--shadow-card-tactile)] sm:p-6";

type Offre = { id: string; slug: string; nom: string; description: string; active: boolean };
type Droit = {
  id: string;
  user_id: string;
  offre_id: string | null;
  origine: string;
  debut: string;
  fin: string | null;
  fini_le: string | null;
  motif_fin: string | null;
  motif: string;
};
type Compte = { id: string; email: string | null; full_name: string | null };

const enCours = (d: Droit) =>
  !d.fini_le && new Date(d.debut) <= new Date() && (!d.fin || new Date(d.fin) > new Date());
const finLue = (d: Droit) =>
  d.motif_fin ?? (d.fin && new Date(d.fin) <= new Date() ? "echeance" : null);

function OffresLecturePage() {
  const [offres, setOffres] = useState<Offre[] | null>(null);
  const [droits, setDroits] = useState<Droit[]>([]);
  const [comptes, setComptes] = useState<Map<string, Compte>>(new Map());
  const [absent, setAbsent] = useState(false);

  const recharger = useCallback(async () => {
    const [o, d, p] = await Promise.all([
      brut.from("offres_lecture").select("id, slug, nom, description, active").order("nom"),
      brut
        .from("droits_lecture")
        .select("id, user_id, offre_id, origine, debut, fin, fini_le, motif_fin, motif")
        .order("debut", { ascending: false }),
      supabase.from("profiles").select("id, email, full_name"),
    ]);
    if (o.error) {
      setAbsent(true);
      setOffres([]);
      return;
    }
    setOffres((o.data ?? []) as Offre[]);
    setDroits((d.data ?? []) as Droit[]);
    setComptes(new Map(((p.data ?? []) as Compte[]).map((c) => [c.id, c])));
  }, []);
  useEffect(() => {
    void recharger();
  }, [recharger]);

  const nomOffre = (id: string | null) =>
    id ? (offres?.find((o) => o.id === id)?.nom ?? "Offre retirée") : "Tous les contenus réservés";
  const compte = (id: string) => comptes.get(id)?.email ?? "Compte supprimé";

  return (
    <AdminShell
      title="Offres de lecture"
      intro="Les contenus réservés et ceux qui peuvent les lire. Un droit ne s'efface pas : il se termine, et l'historique reste."
    >
      {absent ? (
        <p className="text-foreground">
          Passer les blocs 1.25.0 dans la base pour gérer les offres.
        </p>
      ) : offres === null ? (
        <Skeleton className="h-40 w-full" />
      ) : (
        <div className="space-y-6">
          <NouvelleOffre recharger={recharger} />
          <section className={`space-y-3 ${carte}`} aria-labelledby="offres-liste">
            <h2 id="offres-liste" className="text-base font-semibold text-foreground">
              Offres
            </h2>
            {offres.length === 0 ? (
              <p className="text-sm text-foreground">Aucune offre pour l'instant.</p>
            ) : (
              <ul className="divide-y divide-border rounded-md border border-border">
                {offres.map((o) => (
                  <li
                    key={o.id}
                    className="flex flex-wrap items-center gap-2 p-3 text-sm text-foreground"
                  >
                    <span className="min-w-0 flex-1 font-medium">{o.nom}</span>
                    <span>{o.active ? "Active" : "Inactive"}</span>
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={async () => {
                        const { error } = await brut
                          .from("offres_lecture")
                          .update({ active: !o.active })
                          .eq("id", o.id);
                        if (error) toast.error(messageErreur(error));
                        await recharger();
                      }}
                    >
                      {o.active ? "Désactiver" : "Activer"}
                    </Button>
                  </li>
                ))}
              </ul>
            )}
          </section>
          <AccorderDroit offres={offres} comptes={[...comptes.values()]} recharger={recharger} />
          <section className={`space-y-3 ${carte}`} aria-labelledby="droits-liste">
            <h2 id="droits-liste" className="text-base font-semibold text-foreground">
              Droits de lecture
            </h2>
            {droits.length === 0 ? (
              <p className="text-sm text-foreground">Aucun droit accordé.</p>
            ) : (
              <ul className="divide-y divide-border rounded-md border border-border">
                {droits.map((d) => (
                  <li
                    key={d.id}
                    className="flex flex-wrap items-center gap-2 p-3 text-sm text-foreground"
                  >
                    <span className="min-w-0 flex-1">
                      {compte(d.user_id)} · {nomOffre(d.offre_id)} ·{" "}
                      {ORIGINES[d.origine] ?? d.origine}
                      {d.fin ? ` · jusqu'au ${d.fin.slice(0, 10)}` : " · sans fin"}
                    </span>
                    <span className="font-medium">{libelleFinDroit(finLue(d))}</span>
                    {enCours(d) ? <TerminerDroit id={d.id} recharger={recharger} /> : null}
                  </li>
                ))}
              </ul>
            )}
          </section>
        </div>
      )}
    </AdminShell>
  );
}

function NouvelleOffre({ recharger }: { recharger: () => Promise<void> }) {
  const [nom, setNom] = useState("");
  const [slug, setSlug] = useState("");
  return (
    <section className={`space-y-3 ${carte}`} aria-labelledby="offre-nouvelle">
      <h2 id="offre-nouvelle" className="text-base font-semibold text-foreground">
        Nouvelle offre
      </h2>
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="space-y-1">
          <Label htmlFor="offre-nom">Nom</Label>
          <Input id="offre-nom" value={nom} onChange={(e) => setNom(e.target.value)} />
        </div>
        <div className="space-y-1">
          <Label htmlFor="offre-slug">Adresse (minuscules et tirets)</Label>
          <Input id="offre-slug" value={slug} onChange={(e) => setSlug(e.target.value)} />
        </div>
      </div>
      <Button
        size="sm"
        disabled={!nom.trim() || !/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug)}
        onClick={async () => {
          const { error } = await brut.from("offres_lecture").insert({ nom: nom.trim(), slug });
          if (error) {
            toast.error(
              error.code === "23505" ? "Cette adresse est déjà prise." : messageErreur(error),
            );
            return;
          }
          toast.success("Offre créée.");
          setNom("");
          setSlug("");
          await recharger();
        }}
      >
        Créer l'offre
      </Button>
    </section>
  );
}

function AccorderDroit({
  offres,
  comptes,
  recharger,
}: {
  offres: Offre[];
  comptes: Compte[];
  recharger: () => Promise<void>;
}) {
  const [compte, setCompte] = useState("");
  const [offre, setOffre] = useState("");
  const [fin, setFin] = useState("");
  return (
    <section className={`space-y-3 ${carte}`} aria-labelledby="droit-nouveau">
      <h2 id="droit-nouveau" className="text-base font-semibold text-foreground">
        Accorder un droit
      </h2>
      <div className="grid gap-3 sm:grid-cols-3">
        <div className="space-y-1">
          <Label htmlFor="droit-compte">Compte</Label>
          <select
            id="droit-compte"
            className="h-9 w-full rounded-md border border-input bg-background px-2 text-sm text-foreground"
            value={compte}
            onChange={(e) => setCompte(e.target.value)}
          >
            <option value="">Choisir un compte</option>
            {comptes.map((c) => (
              <option key={c.id} value={c.id}>
                {c.email ?? c.full_name ?? c.id}
              </option>
            ))}
          </select>
        </div>
        <div className="space-y-1">
          <Label htmlFor="droit-offre">Offre</Label>
          <select
            id="droit-offre"
            className="h-9 w-full rounded-md border border-input bg-background px-2 text-sm text-foreground"
            value={offre}
            onChange={(e) => setOffre(e.target.value)}
          >
            <option value="">Tous les contenus réservés</option>
            {offres
              .filter((o) => o.active)
              .map((o) => (
                <option key={o.id} value={o.id}>
                  {o.nom}
                </option>
              ))}
          </select>
        </div>
        <div className="space-y-1">
          <Label htmlFor="droit-fin">Fin (vide : sans fin)</Label>
          <Input id="droit-fin" type="date" value={fin} onChange={(e) => setFin(e.target.value)} />
        </div>
      </div>
      <Button
        size="sm"
        disabled={!compte}
        onClick={async () => {
          const { error } = await brut.rpc("accorder_droit", {
            _user: compte,
            _offre: offre || null,
            _fin: fin ? `${fin}T23:59:59` : null,
          });
          if (error) {
            toast.error(messageErreur(error));
            return;
          }
          toast.success("Droit accordé.");
          await recharger();
        }}
      >
        Accorder
      </Button>
    </section>
  );
}

function TerminerDroit({ id, recharger }: { id: string; recharger: () => Promise<void> }) {
  const [motif, setMotif] = useState("");
  return (
    <span className="flex items-center gap-2">
      <Label htmlFor={`fin-${id}`} className="sr-only">
        Motif de la fin du droit
      </Label>
      <Input
        id={`fin-${id}`}
        className="h-8 w-48"
        placeholder="Motif"
        value={motif}
        onChange={(e) => setMotif(e.target.value)}
      />
      <Button
        size="sm"
        variant="outline"
        disabled={!motif.trim()}
        onClick={async () => {
          const { error } = await brut.rpc("terminer_droit", { _id: id, _motif: motif });
          if (error) {
            toast.error(messageErreur(error));
            return;
          }
          toast.success("Droit terminé.");
          await recharger();
        }}
      >
        Terminer
      </Button>
    </span>
  );
}
