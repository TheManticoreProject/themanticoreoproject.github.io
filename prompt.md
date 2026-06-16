# SEO Analysis Prompt for a Hugo Site

Use this prompt with an agentic coding assistant (Claude Code, etc.) that has shell + file access to a Hugo repository. It reproduces a full, prioritized SEO review.

---

## Prompt

> You are an SEO engineer reviewing a **Hugo static site**. Do a thorough, evidence-based SEO audit of this repository and produce a **prioritized list of concrete, actionable optimizations**. Do not make changes yet — first deliver the review, then ask which scope to implement.
>
> ### Step 1 — Discover how the site is built
> Inspect, don't assume. Read the actual files and the **generated `public/` output** (build the site first if `public/` is stale: run `hugo` once, ideally with `hugo --gc --minify`).
>
> Gather:
> - `hugo.toml` / `hugo.yaml` / `config/**` — `baseURL`, `languageCode`, `title`, `[params]`, `enableRobotsTXT`, `[taxonomies]`, `[outputs]`, `[markup]`, `[sitemap]`, `[minify]`.
> - `themes/*/layouts/_default/baseof.html` (and any `layouts/_default/baseof.html` override) — the `<head>`: title pattern, meta description, canonical, OG/Twitter, JSON-LD, favicons, hreflang, RSS alternate link, internal templates used (`_internal/opengraph.html`, `_internal/twitter_cards.html`, `_internal/schema.html`).
> - `layouts/partials/` — is there a `head`/`seo`/`schema` partial? `footer.html`, `navbar.html` for link rel attributes.
> - Section + single templates (`index.html`, `_default/single.html`, `_default/list.html`, and any per-section `list.html`/`single.html`) — heading hierarchy and `<img>` usage.
> - `content/_index.md` and every section `_index.md` — do they have unique `title` and `description`?
> - `static/` — favicons, `apple-touch-icon`, a default Open Graph share image, `robots.txt`, `manifest`.
> - Front matter across `content/**` — `title`, `description`, `date`, `lastmod`, `images`, `draft`, `tags`.
>
> ### Step 2 — Verify against the generated HTML
> From `public/`, confirm what actually ships:
> - `sed -n '/<head>/,/<\/head>/p' public/index.html` and the same for a section page and a single post.
> - `ls public/robots.txt public/sitemap.xml public/index.xml public/**/index.xml` — sitemap, RSS, robots present?
> - Heading structure per page type: `grep -oE '<h1[^>]*>|<h2[^>]*>' public/<page>/index.html` — exactly one `<h1>`? logical `<h2>`s?
> - `grep -rl 'canonical\|twitter:card\|application/ld+json' public/` — present anywhere?
> - `grep -rn '<img' themes/*/layouts/` — do images have `alt`, `width`/`height`, `loading="lazy"`?
> - Check `og:title`/`og:image`/`og:url` on home, a section, and a post. Watch for generic `og:title` like "Home", and **missing `og:image`** (broken social cards). Note: `og:url` showing `localhost` just means it was built with `hugo serve`; production uses `baseURL`.
>
> ### Step 3 — Check the usual high-value gaps
> For each, state PRESENT / MISSING with the file + line as evidence:
> 1. **Canonical URL** (`<link rel="canonical" href="{{ .Permalink }}">`).
> 2. **Open Graph image** — a default 1200×630 fallback + per-page override; absolute URL.
> 3. **Twitter Card** tags (`summary_large_image`).
> 4. **Structured data (JSON-LD)** — `Organization`/`WebSite` on home, `Article`/`BlogPosting` on posts (headline, datePublished, dateModified, author, publisher+logo, image), `BreadcrumbList`.
> 5. **`robots.txt`** generated (`enableRobotsTXT = true`) and referencing the sitemap.
> 6. **Unique titles + meta descriptions** per page; section `_index.md` descriptions; description length ~150–160 chars (flag any much longer/shorter).
> 7. **RSS discovery** `<link rel="alternate" type="application/rss+xml">` in `<head>`.
> 8. **Image performance / CLS** — `width`, `height`, `loading="lazy"` on content images.
> 9. **Heading hierarchy** — one `<h1>`, no skipped levels.
> 10. **Internal linking** — do posts link to related posts and to relevant tool/product/section pages, or only outward?
> 11. **Duplicate content** — two pieces of content targeting the same topic/URL; near-duplicate slugs; missing canonicals on paginated/taxonomy pages.
> 12. **Thin taxonomy pages** — auto-generated `/tags/*` term pages with one item each; consider enriching or `noindex,follow`.
> 13. **Crawlability** — `draft: true` leftovers, `noindex` where unintended, broken internal links, orphan pages.
> 14. Polish: `lang`/`og:locale` correctness, `<meta name="author">`, styled `404.html`, sitemap `changefreq`/`priority`, language form (`en-US` vs `en-us`), security `rel="noopener noreferrer"` on external links.
>
> ### Step 4 — Deliver the review
> Output a single review organized as:
> - **What's already in good shape** (so nothing already-correct gets "fixed").
> - **High-impact gaps**, **Medium-impact**, **Low/polish** — each item: the problem, file:line evidence, and the concrete fix (with a code/config snippet where useful).
> - Keep it specific to THIS repo's actual setup — cite real files and real generated output, not generic advice.
>
> ### Step 5 — Offer implementation
> End by asking which scope to implement (e.g. *High only* / *High+Medium* / *Everything* / *Just the review*). Do not edit files until the user chooses. When implementing, prefer a single reusable `partials/seo.html` (or `head/seo.html`) included from `baseof.html` over scattering meta tags, keep all OG/Twitter image URLs absolute, and rebuild with `hugo --gc --minify` to confirm no template errors before finishing.
>
> **Constraints:** Don't invent metrics or rankings you can't verify. Don't delete or rewrite content you didn't create without asking. Preserve any uncommitted local changes (check `git diff` / `git status` first). Don't introduce em-dashes or other house-style violations into content.
