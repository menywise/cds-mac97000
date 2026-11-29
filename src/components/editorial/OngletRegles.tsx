/**
 * Onglet « Règles » du poste éditorial (socle 1.24.0) : le registre des règles éditoriales.
 * Rédacteurs et admins lisent ; les admins seuls changent une règle, toujours avec un motif.
 * La base reste juge : droits, garde-fous et versions vivent dans regles_editoriales.
 */
import { useCallback, useEffect, useMemo, useState } from "react";
import { toast } from "sonner";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Skeleton } from "@/components/ui/skeleton";
import { Textarea } from "@/components/ui/textarea";
import {
  ajouterRegleProjet,
  changerRegle,
  fetchRegistre,
  type Registre,
} from "@/lib/regles-editoriales";
import {
  FAMILLES,
  aRevoir,
  controleDeBase,
  erreurRegleProjet,
  libelleApplication,
  libelleFamille,
  libelleForce,
  libelleStatut,
  trierRegles,
  type Force,
  type Regle,
} from "@/lib/regles-editoriales-regles";

const carte =
  "rounded-xl border border-border bg-card p-5 shadow-[var(--shadow-card-tactile)] sm:p-6";

const TON_FORCE: Record<Force, string> = {
  texte: "border-info-border bg-info-soft text-info-text",
  pratique: "border-neutral-border bg-neutral-soft text-neutral-text",
  sans_source: "border-warning-border bg-warning-soft text-warning-text",
};
const TON_STATUT: Record<string, string> = {
  "En vigueur": "border-success-border bg-success-soft text-success-text",
  Assouplie: "border-violet-border bg-violet-soft text-violet-text",
  Retirée: "border-neutral-border bg-neutral-soft text-neutral-text",
  "À revoir": "border-warning-border bg-warning-soft text-warning-text",
};

const aujourdhui = () => new Date().toISOString().slice(0, 10);

function Pastille({ ton, children }: { ton: string; children: React.ReactNode }) {
  return (
    <span className={`inline-block rounded-full border px-2 py-0.5 text-xs font-medium ${ton}`}>
      {children}
    </span>
  );
}

/** Compteurs du registre pour l'onglet Pilotage : règles à revoir, règles pas encore outillées. */
export function useCompteursRegles(): { aRevoir: number; nonOutillees: number } | null {
  const [n, setN] = useState<{ aRevoir: number; nonOutillees: number } | null>(null);
  useEffect(() => {
    fetchRegistre()
      .then((r) => {
        if (!r) {
          setN(null);
          return;
        }
        const jour = aujourdhui();
        const actives = r.regles.filter((x) => x.statut !== "retiree");
        setN({
          aRevoir: actives.filter((x) => aRevoir(x, jour)).length,
          nonOutillees: actives.filter((x) => x.application === "aucune").length,
        });
      })
      .catch(() => setN(null));
  }, []);
  return n;
}

export function OngletRegles({ admin }: { admin: boolean }) {
  const [registre, setRegistre] = useState<Registre | null | undefined>(undefined);
  const [echec, setEchec] = useState(false);
  const [famille, setFamille] = useState("");
  const [force, setForce] = useState("");
  const [ouverte, setOuverte] = useState<string | null>(null);

  const recharger = useCallback(async () => {
    setEchec(false);
    try {
      setRegistre(await fetchRegistre());
    } catch {
      setEchec(true);
    }
  }, []);
  useEffect(() => {
    void recharger();
  }, [recharger]);

  const jour = aujourdhui();
  const liste = useMemo(
    () =>
      trierRegles(registre?.regles ?? [], jour).filter(
        (r) => (!famille || r.famille === famille) && (!force || r.force === force),
      ),
    [registre, famille, force, jour],
  );

  if (echec) {
    return (
      <Alert variant="destructive">
        <AlertTitle>Chargement impossible</AlertTitle>
        <AlertDescription>
          Les règles n'ont pas pu être chargées.{" "}
          <button type="button" className="underline" onClick={() => void recharger()}>
            Réessayer
          </button>
        </AlertDescription>
      </Alert>
    );
  }
  if (registre === undefined) return <Skeleton className="h-40 w-full" />;
  if (registre === null) {
    return (
      <Alert>
        <AlertTitle>Registre absent</AlertTitle>
        <AlertDescription>
          Passer les blocs 1.24.0 dans la base pour afficher les règles éditoriales.
        </AlertDescription>
      </Alert>
    );
  }

  return (
    <div className="space-y-4">
      <section className={`space-y-3 ${carte}`} aria-labelledby="regles-titre">
        <h2 id="regles-titre" className="text-base font-semibold text-foreground">
          Règles éditoriales
        </h2>
        <p className="text-sm text-foreground">
          Chaque règle dit sa force et sa source. Une règle imposée par un texte ne s'assouplit pas.
        </p>
        <div className="flex flex-wrap gap-3">
          <div className="space-y-1">
            <Label htmlFor="regles-famille">Famille</Label>
            <select
              id="regles-famille"
              className="h-9 rounded-md border border-input bg-background px-2 text-sm text-foreground"
              value={famille}
              onChange={(e) => setFamille(e.target.value)}
            >
              <option value="">Toutes</option>
              {Object.entries(FAMILLES).map(([v, l]) => (
                <option key={v} value={v}>
                  {l}
                </option>
              ))}
            </select>
          </div>
          <div className="space-y-1">
            <Label htmlFor="regles-force">Force</Label>
            <select
              id="regles-force"
              className="h-9 rounded-md border border-input bg-background px-2 text-sm text-foreground"
              value={force}
              onChange={(e) => setForce(e.target.value)}
            >
              <option value="">Toutes</option>
              <option value="texte">{libelleForce("texte")}</option>
              <option value="pratique">{libelleForce("pratique")}</option>
              <option value="sans_source">{libelleForce("sans_source")}</option>
            </select>
          </div>
        </div>
        <ul className="divide-y divide-border rounded-md border border-border">
          {liste.map((r) => (
            <li key={r.code} className="p-3">
              <button
                type="button"
                className="flex w-full flex-wrap items-center gap-2 text-left text-sm text-foreground"
                aria-expanded={ouverte === r.code}
                onClick={() => setOuverte(ouverte === r.code ? null : r.code)}
              >
                <span className="font-semibold">{r.code}</span>
                <span className="min-w-0 flex-1">{r.enonce}</span>
                <Pastille ton={TON_FORCE[r.force]}>{libelleForce(r.force)}</Pastille>
                <Pastille ton={TON_STATUT[libelleStatut(r.statut, r.a_revoir_le, jour)] ?? ""}>
                  {libelleStatut(r.statut, r.a_revoir_le, jour)}
                </Pastille>
              </button>
              {ouverte === r.code ? (
                <FicheRegle regle={r} registre={registre} admin={admin} recharger={recharger} />
              ) : null}
            </li>
          ))}
        </ul>
      </section>
      {admin ? <NouvelleRegle recharger={recharger} /> : null}
    </div>
  );
}

function FicheRegle({
  regle,
  registre,
  admin,
  recharger,
}: {
  regle: Regle;
  registre: Registre;
  admin: boolean;
  recharger: () => Promise<void>;
}) {
  const [motif, setMotif] = useState("");
  const [assouplissement, setAssouplissement] = useState(regle.assouplissement);
  const [enonce, setEnonce] = useState(regle.enonce);
  const sources = registre.sources.get(regle.code) ?? [];
  const versions = registre.versions.get(regle.code) ?? [];

  const agir = async (champs: Parameters<typeof changerRegle>[1]) => {
    const erreur = await changerRegle(regle.code, champs, motif);
    if (erreur) {
      toast.error(erreur);
      return;
    }
    toast.success(`Règle ${regle.code} enregistrée.`);
    setMotif("");
    await recharger();
  };

  return (
    <div className="mt-3 space-y-3 text-sm text-foreground">
      <dl className="grid gap-2 sm:grid-cols-2">
        <div>
          <dt className="font-medium">Famille</dt>
          <dd>{libelleFamille(regle.famille)}</dd>
        </div>
        <div>
          <dt className="font-medium">Application</dt>
          <dd>{libelleApplication(regle.application)}</dd>
        </div>
        <div>
          <dt className="font-medium">À revoir le</dt>
          <dd>{regle.a_revoir_le}</dd>
        </div>
        <div>
          <dt className="font-medium">Version</dt>
          <dd>{regle.version}</dd>
        </div>
      </dl>
      {regle.force === "sans_source" ? (
        <p>
          <span className="font-medium">Justification : </span>
          {regle.justification}
        </p>
      ) : (
        <div>
          <p className="font-medium">Sources</p>
          <ul className="list-disc pl-5">
            {sources.map((s) => (
              <li key={s.intitule}>
                {s.adresse ? (
                  <a className="underline" href={s.adresse} rel="noreferrer" target="_blank">
                    {s.intitule}
                  </a>
                ) : (
                  s.intitule
                )}
                {s.edition ? `, ${s.edition}` : ""} · consultée le {s.consultee_le}
                {s.lue_en_entier ? "" : " · extrait seulement, à relire"}
              </li>
            ))}
          </ul>
        </div>
      )}
      {regle.statut === "assouplie" ? (
        <p>
          <span className="font-medium">Assouplie : </span>
          {regle.assouplissement}
        </p>
      ) : null}
      <div>
        <p className="font-medium">Versions</p>
        <ul className="list-disc pl-5">
          {versions.map((v) => (
            <li key={v.version}>
              v{v.version}, {v.created_at.slice(0, 10)} : {v.motif}
            </li>
          ))}
        </ul>
      </div>
      {admin ? (
        <div className="space-y-2 rounded-md border border-border p-3">
          <Label htmlFor={`motif-${regle.code}`}>Motif du changement</Label>
          <Input
            id={`motif-${regle.code}`}
            value={motif}
            onChange={(e) => setMotif(e.target.value)}
          />
          {regle.portee === "projet" ? (
            <>
              <Label htmlFor={`enonce-${regle.code}`}>Énoncé</Label>
              <Textarea
                id={`enonce-${regle.code}`}
                value={enonce}
                onChange={(e) => setEnonce(e.target.value)}
              />
              <Button
                size="sm"
                variant="outline"
                disabled={!motif.trim()}
                onClick={() => void agir({ enonce })}
              >
                Réécrire la règle
              </Button>
            </>
          ) : null}
          {controleDeBase(regle) ? (
            <p>Contrôle de base de l'application : il reste actif et ne s'assouplit pas.</p>
          ) : null}
          {regle.force !== "texte" && regle.statut !== "retiree" && !controleDeBase(regle) ? (
            <>
              <Label htmlFor={`assoupl-${regle.code}`}>
                Assouplissement (ce que le site fait autrement)
              </Label>
              <Textarea
                id={`assoupl-${regle.code}`}
                value={assouplissement}
                onChange={(e) => setAssouplissement(e.target.value)}
              />
            </>
          ) : null}
          <div className="flex flex-wrap gap-2">
            {regle.force !== "texte" && regle.statut === "en_vigueur" && !controleDeBase(regle) ? (
              <Button
                size="sm"
                variant="outline"
                disabled={!motif.trim() || !assouplissement.trim()}
                onClick={() => void agir({ statut: "assouplie", assouplissement })}
              >
                Assouplir
              </Button>
            ) : null}
            {regle.statut !== "en_vigueur" ? (
              <Button
                size="sm"
                variant="outline"
                disabled={!motif.trim()}
                onClick={() => void agir({ statut: "en_vigueur", assouplissement: "" })}
              >
                Remettre en vigueur
              </Button>
            ) : null}
            {regle.statut !== "retiree" && regle.force !== "texte" && !controleDeBase(regle) ? (
              <Button
                size="sm"
                variant="outline"
                disabled={!motif.trim()}
                onClick={() => void agir({ statut: "retiree" })}
              >
                Retirer
              </Button>
            ) : null}
            <Button
              size="sm"
              variant="outline"
              disabled={!motif.trim()}
              onClick={() => {
                const d = new Date();
                d.setFullYear(d.getFullYear() + 1);
                void agir({ a_revoir_le: d.toISOString().slice(0, 10) });
              }}
            >
              Revue faite : revoir dans un an
            </Button>
          </div>
        </div>
      ) : null}
    </div>
  );
}

function NouvelleRegle({ recharger }: { recharger: () => Promise<void> }) {
  const [code, setCode] = useState("ED-P-");
  const [famille, setFamille] = useState("gouvernance");
  const [enonce, setEnonce] = useState("");
  const [justification, setJustification] = useState("");
  const ajouter = async () => {
    const refus = erreurRegleProjet(code, enonce, justification);
    if (refus) {
      toast.error(refus);
      return;
    }
    const d = new Date();
    d.setFullYear(d.getFullYear() + 1);
    const erreur = await ajouterRegleProjet({
      code: code.trim(),
      famille,
      enonce: enonce.trim(),
      force: "sans_source",
      justification,
      a_revoir_le: d.toISOString().slice(0, 10),
    });
    if (erreur) {
      toast.error(erreur);
      return;
    }
    toast.success(`Règle ${code} ajoutée.`);
    setCode("ED-P-");
    setEnonce("");
    setJustification("");
    await recharger();
  };
  return (
    <section className={`space-y-3 ${carte}`} aria-labelledby="regle-nouvelle">
      <h2 id="regle-nouvelle" className="text-base font-semibold text-foreground">
        Ajouter une règle propre au site
      </h2>
      <p className="text-sm text-foreground">
        Code de la forme ED-P-001. Elle part sans source, avec sa justification.
      </p>
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="space-y-1">
          <Label htmlFor="regle-code">Code</Label>
          <Input id="regle-code" value={code} onChange={(e) => setCode(e.target.value)} />
        </div>
        <div className="space-y-1">
          <Label htmlFor="regle-famille">Famille</Label>
          <select
            id="regle-famille"
            className="h-9 w-full rounded-md border border-input bg-background px-2 text-sm text-foreground"
            value={famille}
            onChange={(e) => setFamille(e.target.value)}
          >
            {Object.entries(FAMILLES).map(([v, l]) => (
              <option key={v} value={v}>
                {l}
              </option>
            ))}
          </select>
        </div>
      </div>
      <div className="space-y-1">
        <Label htmlFor="regle-enonce">Énoncé (20 à 400 caractères)</Label>
        <Textarea id="regle-enonce" value={enonce} onChange={(e) => setEnonce(e.target.value)} />
      </div>
      <div className="space-y-1">
        <Label htmlFor="regle-justif">Justification</Label>
        <Textarea
          id="regle-justif"
          value={justification}
          onChange={(e) => setJustification(e.target.value)}
        />
      </div>
      <Button
        size="sm"
        disabled={!enonce.trim() || !justification.trim()}
        onClick={() => void ajouter()}
      >
        Ajouter la règle
      </Button>
    </section>
  );
}
