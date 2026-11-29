import { createServerFn } from "@tanstack/react-start";
import type { SupabaseClient } from "@supabase/supabase-js";
import { publicClient } from "@/lib/supabase-public";
import { check } from "@/lib/check";
import { readingMinutes } from "@/lib/reading";
import { lireReglages } from "@/lib/editorial-regles";
import { etiquetteIndexable } from "@/lib/maillage";
import {
  BLOG_PAGE_SIZE,
  cleanBlogPage,
  cleanBlogSearch,
  cleanBlogSlug,
  cleanBlogTag,
  type BlogListInput,
  type BlogListPost,
} from "@/lib/blog";

export const listFaq = createServerFn({ method: "GET" }).handler(async () => {
  const data = check(
    await publicClient()
      .from("faq_items")
      .select("id, question, answer, category, position")
      .eq("published", true)
      .order("position", { ascending: true }),
    { contexte: "faq_items" },
  );
  return data ?? [];
});

export const listPlans = createServerFn({ method: "GET" }).handler(async () => {
  const data = check(
    await publicClient()
      .from("pricing_plans")
      .select(
        "id, name, tagline, price_cents, currency, period, features, cta_label, highlighted, position",
      )
      .eq("active", true)
      .order("position", { ascending: true }),
    { contexte: "pricing_plans" },
  );
  return data ?? [];
});

/**
 * Articles du blog : lignes « article » de contenus_publics (modèle commun, socle 1.9.0). Les
 * colonnes sont renommées à la lecture (title, excerpt…) : les pages gardent leurs noms.
 */
const ARTICLES = "contenus_publics";
const COLONNES_ARTICLE =
  "id, slug, title:titre, excerpt:chapo, cover_url:image_url, published_at:publie_le, tags:etiquettes";

/** Articles au plus dans le flux RSS : les plus récents. */
const FEED_LIMIT = 50;
/** Adresses d'articles au plus dans le plan du site. */
const SITEMAP_POSTS_LIMIT = 5000;

/**
 * Page de la liste des articles : filtrée et paginée en base (recherche dans le titre, le
 * résumé et le texte, étiquette exacte), sans jamais envoyer le texte complet au navigateur.
 * `tags` : toutes les étiquettes des articles publiés, pour le filtre, quelle que soit la page.
 */
export const listBlogPage = createServerFn({ method: "GET" })
  .inputValidator((input: Partial<BlogListInput>): BlogListInput => ({
    page: cleanBlogPage(input?.page),
    q: cleanBlogSearch(input?.q),
    tag: cleanBlogTag(input?.tag),
    rubrique: cleanBlogSlug(input?.rubrique),
    serie: cleanBlogSlug(input?.serie),
  }))
  .handler(async ({ data: input }) => {
    const client = publicClient();
    const tagRows =
      check(
        await client
          .from(ARTICLES)
          .select("tags:etiquettes")
          .eq("type", "article")
          .eq("publie", true),
        { contexte: ARTICLES },
      ) ?? [];
    const tags = [...new Set(tagRows.flatMap((row) => row.tags ?? []))].sort((a, b) =>
      a.localeCompare(b, "fr"),
    );
    if (input.q) return { ...(await rechercherArticles(input)), tags };
    // Sans recherche : liste filtrée par étiquette, paginée en base. Décompte d'abord : une page
    // au-delà de la dernière est ramenée à la dernière (PostgREST refuse un décalage trop grand).
    const filtered = <T extends { contains(column: "etiquettes", value: string[]): T }>(
      query: T,
    ): T => (input.tag ? query.contains("etiquettes", [input.tag]) : query);
    const countRes = await filtered(
      client
        .from(ARTICLES)
        .select("id", { count: "exact", head: true })
        .eq("type", "article")
        .eq("publie", true),
    );
    check(countRes, { contexte: ARTICLES });
    const total = countRes.count ?? 0;
    const pageCount = Math.max(1, Math.ceil(total / BLOG_PAGE_SIZE));
    const page = Math.min(input.page, pageCount);
    const from = (page - 1) * BLOG_PAGE_SIZE;
    const rows =
      total === 0
        ? []
        : (check(
            await filtered(
              client
                .from(ARTICLES)
                .select(`${COLONNES_ARTICLE}, content:corps`)
                .eq("type", "article")
                .eq("publie", true),
            )
              .order("publie_le", { ascending: false })
              .range(from, from + BLOG_PAGE_SIZE - 1),
            { contexte: ARTICLES },
          ) ?? []);
    const posts: BlogListPost[] = rows.map(({ content, ...post }) => ({
      ...post,
      reading_minutes: readingMinutes(content),
    }));
    return { posts, total, page, pageCount, tags, facettes: [], suggestion: null };
  });

/**
 * Recherche dans les articles (socle 1.13.0) : recherche_articles en base (opérateurs, synonymes,
 * filtres, extrait surligné, pondération), facettes et suggestion de mot proche.
 */
async function rechercherArticles(input: BlogListInput) {
  const client = publicClient();
  const etiquette = input.tag
    ? (check(
        await client.from("etiquettes").select("slug").eq("libelle", input.tag).maybeSingle(),
        { contexte: "etiquettes" },
      )?.slug ?? null)
    : null;
  const appel = (page: number) =>
    client.rpc("recherche_articles", {
      _q: input.q,
      ...(input.rubrique ? { _rubrique: input.rubrique } : {}),
      ...(etiquette ? { _etiquette: etiquette } : {}),
      ...(input.serie ? { _serie: input.serie } : {}),
      _limite: BLOG_PAGE_SIZE,
      _decalage: (page - 1) * BLOG_PAGE_SIZE,
    });
  const [resultatsRes, facettesRes, suggestionRes] = await Promise.all([
    appel(input.page),
    client.rpc("recherche_articles_facettes", { _q: input.q }),
    client.rpc("suggestion_recherche", { _q: input.q }),
  ]);
  let lignes = check(resultatsRes, { contexte: "recherche_articles" }) ?? [];
  let total = lignes[0]?.total ?? 0;
  // Page au-delà de la dernière : le total vient de la première page, le routeur ramène à la dernière.
  if (lignes.length === 0 && input.page > 1) {
    const premiere = check(await appel(1), { contexte: "recherche_articles" }) ?? [];
    total = premiere[0]?.total ?? 0;
    lignes = [];
  }
  const pageCount = Math.max(1, Math.ceil(total / BLOG_PAGE_SIZE));
  const posts: BlogListPost[] = lignes.map((l) => ({
    id: l.id,
    slug: l.slug,
    title: l.titre,
    excerpt: l.chapo,
    cover_url: null,
    published_at: l.publie_le,
    tags: l.etiquettes,
    reading_minutes: 0,
    extrait: l.extrait,
  }));
  const suggestion = check(suggestionRes, { contexte: "suggestion_recherche" }) ?? null;
  return {
    posts,
    total,
    page: Math.min(input.page, pageCount),
    pageCount,
    facettes: check(facettesRes, { contexte: "recherche_articles_facettes" }) ?? [],
    suggestion: suggestion && suggestion !== input.q ? suggestion : null,
  };
}

/** Flux RSS : titre, résumé, date et adresse des articles les plus récents, sans le texte. */
/**
 * Flux RSS : titre, résumé, date, adresse et étiquettes des articles les plus récents, sans le
 * texte. Filtre facultatif par rubrique (sous-rubriques comprises) ou par étiquette (socle 1.12.0) :
 * `titre` nomme le filtre ; null si le filtre ne correspond à rien.
 */
export const listFeedPosts = createServerFn({ method: "GET" })
  .inputValidator((input?: { rubrique?: string; etiquette?: string }) => ({
    rubrique: String(input?.rubrique ?? "").slice(0, 80),
    etiquette: String(input?.etiquette ?? "").slice(0, 80),
  }))
  .handler(async ({ data: input }) => {
    const client = publicClient();
    let query = client
      .from(ARTICLES)
      .select("slug, title:titre, excerpt:chapo, published_at:publie_le, tags:etiquettes")
      .eq("type", "article")
      .eq("publie", true);
    let titre = "";
    if (input.rubrique) {
      const rubriques =
        check(await client.from("rubriques").select("id, slug, libelle, parent_id"), {
          contexte: "rubriques",
        }) ?? [];
      const r = rubriques.find((x) => x.slug === input.rubrique);
      if (!r) return null;
      titre = r.libelle;
      query = query.in("rubrique_id", [
        r.id,
        ...rubriques.filter((x) => x.parent_id === r.id).map((x) => x.id),
      ]);
    } else if (input.etiquette) {
      const e = check(
        await client.from("etiquettes").select("libelle").eq("slug", input.etiquette).maybeSingle(),
        { contexte: "etiquettes" },
      );
      if (!e) return null;
      titre = e.libelle;
      query = query.contains("etiquettes", [e.libelle]);
    }
    const posts =
      check(await query.order("publie_le", { ascending: false }).limit(FEED_LIMIT), {
        contexte: ARTICLES,
      }) ?? [];
    return { titre, posts };
  });

/** Plan du site : adresse et date réelle de modification de chaque article publié. */
export const listSitemapPosts = createServerFn({ method: "GET" }).handler(async () => {
  const data = check(
    await publicClient()
      .from(ARTICLES)
      .select("slug, titre, image_url, image_alt, updated_at, published_at:publie_le")
      .eq("type", "article")
      .eq("publie", true)
      .order("publie_le", { ascending: false })
      .limit(SITEMAP_POSTS_LIMIT),
    { contexte: ARTICLES },
  );
  return data ?? [];
});

export const getPost = createServerFn({ method: "GET" })
  .inputValidator((input: { slug: string }) => input)
  .handler(async ({ data: input }) => {
    const client = publicClient();
    const post = check(
      await client
        .from(ARTICLES)
        .select(
          `${COLONNES_ARTICLE}, content:corps, description, image_alt, updated_at, relu_le, sources, auteur_fonction, auteur_nom, rubrique_id, serie_id, serie_ordre, genre, evenement, evenement_le, liens_interets, niveau_preuve, relecteurs, appel_action_id`,
        )
        .eq("type", "article")
        .eq("publie", true)
        .eq("slug", input.slug)
        .maybeSingle(),
      { contexte: ARTICLES },
    );
    if (!post) return null;
    // Commentaires, suggestions de lecture, réglages et taxonomie : en parallèle.
    const [commentsRes, relatedRes, reglagesRes, etiquettesRes, rubriquesRes, serieRes, refsRes] =
      await Promise.all([
        client
          .from("blog_comments")
          .select("id, author_name, content, created_at, moderation_note, moderated_at")
          .eq("post_id", post.id)
          .eq("approved", true)
          .order("created_at", { ascending: true }),
        client.rpc("lire_ensuite", { _id: post.id, _n: 3 }),
        client.from("site_settings").select("value").eq("key", "editorial").maybeSingle(),
        client
          .from("etiquettes")
          .select("slug, libelle")
          .in("libelle", post.tags ?? []),
        client.from("rubriques").select("id, slug, libelle, parent_id"),
        post.serie_id
          ? client
              .from(ARTICLES)
              .select("slug, titre, serie_ordre, serie:series(slug, titre)")
              .eq("type", "article")
              .eq("publie", true)
              .eq("serie_id", post.serie_id)
              .order("serie_ordre", { ascending: true, nullsFirst: false })
          : Promise.resolve({ data: [], error: null }),
        client
          .from("references_contenu")
          .select("rang, auteurs, titre, revue, annee, doi, pmid, url")
          .eq("contenu_id", post.id)
          .order("rang"),
      ]);
    const comments = check(commentsRes, { contexte: "blog_comments" });
    const related = (check(relatedRes, { contexte: "lire_ensuite" }) ?? []).map((r) => ({
      id: r.id,
      slug: r.slug,
      title: r.titre,
      excerpt: r.chapo,
    }));
    const reglages = lireReglages(check(reglagesRes, { contexte: "site_settings" })?.value);
    // Appel à l'action : celui de l'article, sinon celui du site ; un encart inactif n'est pas lu.
    const appelId = post.appel_action_id || reglages.appel_action_defaut;
    const appel = appelId
      ? check(
          await client
            .from("appels_action")
            .select("titre, texte, bouton, lien")
            .eq("id", appelId)
            .eq("actif", true)
            .maybeSingle(),
          { contexte: "appels_action" },
        )
      : null;
    const etiquettes = check(etiquettesRes, { contexte: "etiquettes" }) ?? [];
    const rubriques = check(rubriquesRes, { contexte: "rubriques" }) ?? [];
    const rubrique = rubriques.find((r) => r.id === post.rubrique_id) ?? null;
    const parent = rubrique?.parent_id
      ? (rubriques.find((r) => r.id === rubrique.parent_id) ?? null)
      : null;
    const acces = await lireAcces(client as unknown as SupabaseClient, post.id);
    const suite = check(serieRes, { contexte: "series" }) ?? [];
    const rang = suite.findIndex((a) => a.slug === post.slug);
    const serieInfo = suite[0]?.serie as { slug: string; titre: string } | null | undefined;
    return {
      post,
      acces,
      comments: comments ?? [],
      related,
      editorial: {
        auteur_mode: reglages.auteur_mode,
        avertissement: reglages.avertissement,
        type_page: reglages.type_page,
        format_citation: reglages.format_citation,
      },
      references: check(refsRes, { contexte: "references_contenu" }) ?? [],
      appel,
      etiquettes: etiquettes.map((e) => ({ slug: e.slug, libelle: e.libelle })),
      fil: [parent, rubrique]
        .filter((r): r is NonNullable<typeof r> => r !== null)
        .map((r) => ({ slug: r.slug, libelle: r.libelle })),
      serie:
        serieInfo && rang >= 0
          ? {
              slug: serieInfo.slug,
              titre: serieInfo.titre,
              rang: rang + 1,
              total: suite.length,
              precedent:
                rang > 0 ? { slug: suite[rang - 1]!.slug, titre: suite[rang - 1]!.titre } : null,
              suivant:
                rang < suite.length - 1
                  ? { slug: suite[rang + 1]!.slug, titre: suite[rang + 1]!.titre }
                  : null,
            }
          : null,
    };
  });

/** Niveau d'accès d'un article (socle 1.25.0). */
export type AccesArticle = {
  acces: "public" | "membres" | "offre";
  extrait: string;
  offre: { nom: string; slug: string } | null;
};

/**
 * Niveau d'accès d'un article, lu à part : une base antérieure à la 1.25.0 n'a pas ces colonnes, et
 * l'article reste alors public. Le texte réservé n'est jamais lu ici : la page le demande à
 * texte_reserve(), avec la session du lecteur.
 */
async function lireAcces(base: SupabaseClient, id: string): Promise<AccesArticle> {
  const { data, error } = await base
    .from(ARTICLES)
    .select("acces, extrait_public, offre:offres_lecture(nom, slug)")
    .eq("id", id)
    .maybeSingle();
  // Colonne ou table absente (base antérieure à la 1.25.0) : l'article reste public. Toute autre
  // erreur est une panne et remonte, comme partout ailleurs (check).
  if (error && !["42703", "42P01", "PGRST200", "PGRST204"].includes(error.code ?? "")) {
    throw new Error(`Base indisponible (${ARTICLES})`);
  }
  if (error || !data) return { acces: "public", extrait: "", offre: null };
  const d = data as unknown as {
    acces: string;
    extrait_public: string;
    offre: { nom: string; slug: string } | null;
  };
  const acces = d.acces === "membres" || d.acces === "offre" ? d.acces : "public";
  return { acces, extrait: d.extrait_public ?? "", offre: d.offre ?? null };
}

/**
 * Ancienne adresse du site : nouvelle adresse, ou null. Articles renommés (socle 1.11.0) et toute
 * adresse d'un ancien site, fichiers compris (socle 1.23.0) : la base cherche avec et sans barre
 * oblique finale, une adresse à la fois (`redirection_pour`). Base pas encore en 1.23.0 : lecture
 * directe de la table, comme avant.
 */
export const trouverRedirection = createServerFn({ method: "GET" })
  .inputValidator((input: { chemin: string }) => ({
    chemin: String(input?.chemin ?? "").slice(0, 300),
  }))
  .handler(async ({ data: input }) => {
    const client = publicClient();
    try {
      return (
        check(await client.rpc("redirection_pour", { _chemin: input.chemin }), {
          contexte: "redirections",
        }) ?? null
      );
    } catch {
      // Base pas encore en 1.23.0 : la fonction manque, lecture directe comme en 1.11.0. En cas
      // d'échec, aucune redirection : le visiteur reçoit la page introuvable, jamais une erreur.
      try {
        const data = check(
          await client.from("redirections").select("vers").eq("de", input.chemin).maybeSingle(),
          { contexte: "redirections" },
        );
        return data?.vers ?? null;
      } catch {
        return null;
      }
    }
  });

/** Articles en ligne d'une liste, du plus récent au plus ancien, sans le texte. */
const LISTE_ARTICLE =
  "id, slug, title:titre, excerpt:chapo, published_at:publie_le, tags:etiquettes";

/** Page de rubrique : rubrique, sous-rubriques, articles en ligne (sous-rubriques comprises). */
export const getRubrique = createServerFn({ method: "GET" })
  .inputValidator((input: { slug: string }) => input)
  .handler(async ({ data: input }) => {
    const client = publicClient();
    const rubriques =
      check(await client.from("rubriques").select("id, slug, libelle, intro, parent_id, ordre"), {
        contexte: "rubriques",
      }) ?? [];
    const rubrique = rubriques.find((r) => r.slug === input.slug);
    if (!rubrique) return null;
    const enfants = rubriques
      .filter((r) => r.parent_id === rubrique.id)
      .sort((a, b) => a.ordre - b.ordre || a.libelle.localeCompare(b.libelle, "fr"));
    const parent = rubriques.find((r) => r.id === rubrique.parent_id) ?? null;
    const posts =
      check(
        await client
          .from(ARTICLES)
          .select(LISTE_ARTICLE)
          .eq("type", "article")
          .eq("publie", true)
          .in("rubrique_id", [rubrique.id, ...enfants.map((e) => e.id)])
          .order("publie_le", { ascending: false })
          .limit(100),
        { contexte: ARTICLES },
      ) ?? [];
    return {
      rubrique: { slug: rubrique.slug, libelle: rubrique.libelle, intro: rubrique.intro },
      parent: parent ? { slug: parent.slug, libelle: parent.libelle } : null,
      enfants: enfants.map((e) => ({ slug: e.slug, libelle: e.libelle })),
      posts,
    };
  });

/** Page d'étiquette : définition, articles en ligne, et indexation selon le seuil réglé. */
export const getEtiquette = createServerFn({ method: "GET" })
  .inputValidator((input: { slug: string }) => input)
  .handler(async ({ data: input }) => {
    const client = publicClient();
    const etiquette = check(
      await client
        .from("etiquettes")
        .select("slug, libelle, definition")
        .eq("slug", input.slug)
        .maybeSingle(),
      { contexte: "etiquettes" },
    );
    if (!etiquette) return null;
    const [postsRes, reglagesRes] = await Promise.all([
      client
        .from(ARTICLES)
        .select(LISTE_ARTICLE)
        .eq("type", "article")
        .eq("publie", true)
        .contains("etiquettes", [etiquette.libelle])
        .order("publie_le", { ascending: false })
        .limit(100),
      client.from("site_settings").select("value").eq("key", "editorial").maybeSingle(),
    ]);
    const posts = check(postsRes, { contexte: ARTICLES }) ?? [];
    const reglages = lireReglages(check(reglagesRes, { contexte: "site_settings" })?.value);
    return {
      etiquette,
      posts,
      indexable: etiquetteIndexable(posts.length, reglages.seuil_etiquette),
    };
  });

/** Page de série : présentation et articles en ligne, dans l'ordre de la série. */
export const getSerie = createServerFn({ method: "GET" })
  .inputValidator((input: { slug: string }) => input)
  .handler(async ({ data: input }) => {
    const client = publicClient();
    const serie = check(
      await client
        .from("series")
        .select("id, slug, titre, description")
        .eq("slug", input.slug)
        .maybeSingle(),
      { contexte: "series" },
    );
    if (!serie) return null;
    const posts =
      check(
        await client
          .from(ARTICLES)
          .select(LISTE_ARTICLE)
          .eq("type", "article")
          .eq("publie", true)
          .eq("serie_id", serie.id)
          .order("serie_ordre", { ascending: true, nullsFirst: false }),
        { contexte: ARTICLES },
      ) ?? [];
    return {
      serie: { slug: serie.slug, titre: serie.titre, description: serie.description },
      posts,
    };
  });

/** Plan du site : rubriques et séries ayant un article en ligne, étiquettes au-delà du seuil. */
export const listSitemapTaxonomie = createServerFn({ method: "GET" }).handler(async () => {
  const client = publicClient();
  const [postsRes, rubriquesRes, etiquettesRes, seriesRes, reglagesRes] = await Promise.all([
    client
      .from(ARTICLES)
      .select("rubrique_id, serie_id, etiquettes, updated_at")
      .eq("type", "article")
      .eq("publie", true)
      .limit(SITEMAP_POSTS_LIMIT),
    client.from("rubriques").select("id, slug, parent_id"),
    client.from("etiquettes").select("slug, libelle"),
    client.from("series").select("id, slug"),
    client.from("site_settings").select("value").eq("key", "editorial").maybeSingle(),
  ]);
  const posts = check(postsRes, { contexte: ARTICLES }) ?? [];
  const rubriques = check(rubriquesRes, { contexte: "rubriques" }) ?? [];
  const reglages = lireReglages(check(reglagesRes, { contexte: "site_settings" })?.value);
  const derniere = (filtre: (p: (typeof posts)[number]) => boolean) =>
    posts
      .filter(filtre)
      .reduce<string | null>((max, p) => (!max || p.updated_at > max ? p.updated_at : max), null);
  const out: { path: string; lastmod: string }[] = [];
  for (const r of rubriques) {
    const ids = [r.id, ...rubriques.filter((x) => x.parent_id === r.id).map((x) => x.id)];
    const d = derniere((p) => !!p.rubrique_id && ids.includes(p.rubrique_id));
    if (d) out.push({ path: `/blog/rubrique/${r.slug}`, lastmod: d });
  }
  for (const e of check(etiquettesRes, { contexte: "etiquettes" }) ?? []) {
    const avec = posts.filter((p) => (p.etiquettes ?? []).includes(e.libelle));
    if (etiquetteIndexable(avec.length, reglages.seuil_etiquette)) {
      const d = derniere((p) => (p.etiquettes ?? []).includes(e.libelle));
      if (d) out.push({ path: `/blog/etiquette/${e.slug}`, lastmod: d });
    }
  }
  for (const se of check(seriesRes, { contexte: "series" }) ?? []) {
    const d = derniere((p) => p.serie_id === se.id);
    if (d) out.push({ path: `/blog/serie/${se.slug}`, lastmod: d });
  }
  return out;
});

/** Grille de conformité du modèle : sert au pilotage et aux audits. */
export const listTemplateChecks = createServerFn({ method: "GET" }).handler(async () => {
  const data = check(
    await publicClient()
      .from("template_checks")
      .select(
        "id, code, area, label, requirement, status, severity, evidence, position, updated_at",
      )
      .order("position", { ascending: true }),
    { contexte: "template_checks" },
  );
  return data ?? [];
});

export const listReviews = createServerFn({ method: "GET" }).handler(async () => {
  const data = check(
    await publicClient()
      .from("reviews")
      .select("id, author_name, rating, title, content, created_at, moderation_note, moderated_at")
      .eq("approved", true)
      .order("created_at", { ascending: false }),
    { contexte: "reviews" },
  );
  return data ?? [];
});

/** Adresses de sujets au plus dans le plan du site. */
const SITEMAP_TOPICS_LIMIT = 5000;

/** Plan du site : identifiant et date réelle de dernière activité de chaque sujet du forum. */
export const listSitemapTopics = createServerFn({ method: "GET" }).handler(async () => {
  const data = check(
    await publicClient()
      .from("forum_topics")
      .select("id, created_at, updated_at, last_activity_at")
      .order("created_at", { ascending: false })
      .limit(SITEMAP_TOPICS_LIMIT),
    { contexte: "forum_topics" },
  );
  return data ?? [];
});

/* Pages libres (module « pages ») : la base ne renvoie que les pages publiées, module allumé.
   Le contenu brut (`data`) est normalisé par `toPageRow` (src/lib/pages.ts) côté route.
   Une page hors index (socle 1.22.0, satellite d'une campagne) s'ouvre par son lien, mais ne figure
   ni au plan du site ni dans la page « Plan du site » : `listPublicPages` l'écarte. */
const PAGE_COLUMNS =
  "id, slug, title, description, data, is_home, hors_index, published, published_at, updated_at";

export const getHomePage = createServerFn({ method: "GET" }).handler(async () => {
  return check(
    await publicClient()
      .from("pages")
      .select(PAGE_COLUMNS)
      .eq("is_home", true)
      .eq("published", true)
      .maybeSingle(),
    { contexte: "pages" },
  );
});

export const getPublicPage = createServerFn({ method: "GET" })
  .inputValidator((input: { slug: string }) => input)
  .handler(async ({ data: input }) => {
    return check(
      await publicClient()
        .from("pages")
        .select(PAGE_COLUMNS)
        .eq("slug", input.slug)
        .eq("published", true)
        .maybeSingle(),
      { contexte: "pages" },
    );
  });

export const listPublicPages = createServerFn({ method: "GET" }).handler(async () => {
  const data = check(
    await publicClient()
      .from("pages")
      .select("slug, title, is_home, updated_at")
      .eq("published", true)
      .eq("hors_index", false)
      .order("title", { ascending: true }),
    { contexte: "pages" },
  );
  return data ?? [];
});

/** Rubriques de premier niveau ayant au moins un article en ligne : navigation de /blog. */
export const listRubriquesBlog = createServerFn({ method: "GET" }).handler(async () => {
  const client = publicClient();
  const [rubriquesRes, postsRes] = await Promise.all([
    client.from("rubriques").select("id, slug, libelle, parent_id, ordre"),
    client.from(ARTICLES).select("rubrique_id").eq("type", "article").eq("publie", true),
  ]);
  const rubriques = check(rubriquesRes, { contexte: "rubriques" }) ?? [];
  const avecArticle = new Set(
    (check(postsRes, { contexte: ARTICLES }) ?? []).map((p) => p.rubrique_id).filter(Boolean),
  );
  return rubriques
    .filter(
      (r) =>
        !r.parent_id &&
        (avecArticle.has(r.id) ||
          rubriques.some((x) => x.parent_id === r.id && avecArticle.has(x.id))),
    )
    .sort((a, b) => a.ordre - b.ordre || a.libelle.localeCompare(b.libelle, "fr"))
    .map((r) => ({ slug: r.slug, libelle: r.libelle }));
});
