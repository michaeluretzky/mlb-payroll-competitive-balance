"""Build the published report (docs/index.html) from README.md. Run after editing README.md."""
import re
import markdown
from bs4 import BeautifulSoup

REPO = "https://github.com/michaeluretzky/mlb-payroll-competitive-balance"
SITE = "https://michaeluretzky.github.io/mlb-payroll-competitive-balance/"
LEAD = "quartile_outcomes"

md = open("README.md", encoding="utf-8").read()

# Drop the title block (rendered as the header) and repo-only sections.
body = md[md.index("## Context"):]
for sec in ["## Data model", "## How to run", "## Repository layout"]:
    a = body.index(sec); b = body.index("\n## ", a + 3)
    body = body[:a] + body[b + 1:]
body = re.sub(r"\]\(docs/img/([a-z_]+)\.png\)", r"](img/\1.svg)", body)
body = re.sub(r"\]\((docs/[^)]+|LICENSE|CITATION\.cff)\)", lambda m: f"]({REPO}/blob/main/{m.group(1)})", body)
body = re.sub(r"`((?:sql|scripts|outputs|data)/[^`]+)`", lambda m: f"[`{m.group(1)}`]({REPO}/blob/main/{m.group(1)})", body)

html = markdown.markdown(body, extensions=["tables", "fenced_code", "toc", "sane_lists"])
soup = BeautifulSoup(html, "html.parser")

SOURCES = {
    "quartile_outcomes": "Source: Cot's Baseball Contracts (opening-day payroll); MLB Stats API (results). Clubs are ranked into quartiles within each season. 2020 is excluded.",
    "long_run_correlation": "Source: Cot's Baseball Contracts; MLB Stats API. Grey lines show 95% confidence intervals. The dashed blue line is the pooled 2006-2026 estimate excluding 2020. Orange marks the 60-game 2020 season.",
    "balance_vs_payroll_spread": "Source: Spotrac (luxury-tax payroll); MLB Stats API. Labels show each season's World Series champion.",
    "floor_cap_by_club": "Source: Spotrac 2026 luxury-tax payroll; proposal terms from AP and MLB.com. Orange: below the proposed floor. Blue: above the proposed cap. Shaded band: between the two.",
    "spending_concentration": "Source: Cot's Baseball Contracts. Blue marks 2026. Orange hatching marks the 60-game 2020 season.",
    "cardinals_payroll_index": "Source: Cot's Baseball Contracts. 1.0x is the league-average opening-day payroll. Orange shading marks seasons below average; the open marker is 2020.",
    "contract_length_limit": "Source: Baseball-Reference (bWAR); contract terms from AP, ESPN and MLB.com (data/reference/notable_contracts.csv). Pay is headline AAV, with 2020 prorated. Orange: pay after year five that returned no value. Blue: pay after year five that did.",
    "policy_scenarios": "Source: author's static scenarios on 2026 luxury-tax payroll (sql/analysis/18_policy_scenarios.sql). Assumes full compliance and no other changes.",
}
TABLE_CAPTIONS = {
    4: "Payroll and win percentage by sample, 2006-2026",
    5: "Outcomes by opening-day payroll quartile, 2006-2026 excluding 2020",
    6: "Opening-day payroll, in-season changes and winning",
    7: "Payroll and winning by season, 2021-2026",
    13: "Deferred salary on the largest contracts",
    15: "Contract value before and after year five",
}

# Figures: number them, use alt text as caption, add a source note. The lead chart sits in the header.
fig_n = 1
seen = set()
lead_alt = ""
for p in soup.find_all("p"):
    img = p.find("img")
    if not img or p.get_text(strip=True):
        continue
    key = re.search(r"img/([a-z_]+)\.svg", img["src"]).group(1)
    if key == LEAD or key in seen:
        lead_alt = img.get("alt", lead_alt) if key == LEAD else lead_alt
        p.decompose(); continue
    seen.add(key)
    fig_n += 1
    fig = soup.new_tag("figure", id=f"figure-{fig_n}")
    cap = BeautifulSoup(f'<figcaption><span class="label">Figure {fig_n}</span> {img.get("alt", "")}</figcaption>', "html.parser")
    fig.append(cap)
    img["loading"] = "lazy"; img["width"] = "960"
    fig.append(img.extract())
    note = soup.new_tag("p", attrs={"class": "source"}); note.string = SOURCES.get(key, "")
    fig.append(note)
    p.replace_with(fig)

# Tables: numbered captions from the nearest heading, numeric columns right-aligned, scroll wrapper.
num = re.compile(r"^[\s+\-\u2212\u2013(~<>]*[$]?\d")
for i, t in enumerate(soup.find_all("table"), start=1):
    head = t.find_previous(["h2", "h3", "h4"])
    title = TABLE_CAPTIONS.get(i) or (re.sub(r"^\d+\.\s*", "", head.get_text()) if head else "")
    rows = t.find_all("tr")
    ncol = len(rows[0].find_all(["th", "td"]))
    for c in range(ncol):
        cells = [r.find_all(["th", "td"])[c] for r in rows[1:] if len(r.find_all(["th", "td"])) > c]
        vals = [x.get_text(strip=True) for x in cells if x.get_text(strip=True) not in ("", "-", "n/a")]
        if vals and sum(bool(num.match(v)) for v in vals) / len(vals) >= .7 and c > 0:
            for r in rows:
                cs = r.find_all(["th", "td"])
                if len(cs) > c:
                    cs[c]["class"] = cs[c].get("class", []) + ["num"]
    heads = [h.get_text(" ", strip=True) for h in rows[0].find_all(["th", "td"])]
    for r in rows[1:]:
        for c, cell in enumerate(r.find_all(["th", "td"])):
            if c < len(heads):
                cell["data-label"] = heads[c]
    if ncol > 2:
        t["class"] = t.get("class", []) + ["stack"]
    wrap = soup.new_tag("div", attrs={"class": "table-block"})
    cap = BeautifulSoup(f'<p class="table-caption"><span class="label">Table {i}</span> {title}</p>', "html.parser")
    scroller = soup.new_tag("div", attrs={"class": "table-scroll", "tabindex": "0", "role": "region", "aria-label": f"Table {i}"})
    t.wrap(scroller); scroller.wrap(wrap); wrap.insert(0, cap)

for a in soup.find_all("a", href=re.compile(r"^https?://")):
    a["target"] = "_blank"; a["rel"] = "noopener"
for bq in soup.find_all("blockquote"):
    bq.name = "aside"; bq["class"] = "note"

# Section ids for the contents list.
toc = "".join(f'<li><a href="#{h["id"]}">{h.get_text()}</a></li>' for h in soup.find_all("h2"))
article = str(soup)

FINDINGS = [
    ("13%", "of the variation in win percentage is explained by payroll over 600 club-seasons (r = 0.36, 95% CI 0.29-0.43)."),
    ("10 of 20", "World Series since 2006 were won by the top payroll quartile. The bottom quartile won none."),
    ("0.97", "correlation between opening-day and year-end payroll. Payroll is set before results, so winners adding salary does not explain the link."),
    ("29.3%", "of league payroll was spent by the five biggest payrolls in 2026, the highest share in 21 seasons."),
    ("2.40x", "top-to-bottom payroll ratio under a floor alone, down from 5.13x, with no pay cut for any player. MLB's cap and floor reach 1.43x."),
    ("0.57x", "the Cardinals' 2026 opening-day payroll versus the league average, their lowest in 21 seasons. They need +$73.0M to reach the floor."),
]
findings = "".join(f'<li><span class="figure-num">{n}</span><p>{t}</p></li>' for n, t in FINDINGS)

page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor | Michael Uretzky</title>
<meta name="description" content="A 21-season PostgreSQL study of MLB payroll and winning, the proposed 2028 cap and floor, deferred salary, and the 2026 lockout, with the Cardinals as the case example.">
<meta property="og:title" content="MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor">
<meta property="og:description" content="630 club-seasons, 2006-2026. Payroll explains about 13% of win variation; the top quartile won 10 of 20 titles. A floor alone delivers most of a cap's compression without cutting player pay.">
<meta property="og:image" content="{SITE}img/social_card.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="627">
<meta property="og:image:alt" content="Top payrolls won 10 of 20 World Series titles, 2006-2026. The bottom quartile won none.">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:image" content="{SITE}img/social_card.png">
<meta property="og:url" content="{SITE}">
<meta property="og:type" content="article">
<meta name="author" content="Michael Uretzky">
<link rel="icon" href="data:,">
<link rel="canonical" href="{SITE}">
<style>
:root{{--ink:#000;--text:#1a1a1a;--muted:#555;--faint:#767676;--rule:#000;--line:#dcdcdc;--soft:#f5f5f3;--blue:#1f5fae;--orange:#b4501a;--orange-bg:#fbf1ea;
--font:"Helvetica Neue",Helvetica,Arial,sans-serif}}
*{{box-sizing:border-box}}
html{{-webkit-text-size-adjust:100%;scroll-padding-top:24px}}
body{{margin:0;background:#fff;color:var(--text);font:400 17px/1.6 var(--font)}}
a{{color:var(--blue);text-decoration:underline;text-decoration-thickness:1px;text-underline-offset:3px}}
a:hover{{color:var(--ink)}}
a:focus-visible,.table-scroll:focus-visible,summary:focus-visible{{outline:2px solid var(--blue);outline-offset:2px}}
a:has(code){{text-decoration:none}}
a code{{border-bottom:1px solid currentColor;padding-bottom:1px}}
code{{font:400 .86em ui-monospace,Menlo,Consolas,monospace;overflow-wrap:anywhere}}
.wrap{{max-width:1200px;margin:0 auto;padding:0 32px}}

/* Masthead */
.masthead{{border-bottom:1px solid var(--line)}}
.masthead .wrap{{display:flex;justify-content:space-between;align-items:center;gap:16px;min-height:56px}}
.masthead .name{{font-weight:700;color:var(--ink);text-decoration:none}}
.masthead nav{{display:flex;gap:24px;font-size:15px}}
.masthead nav a{{color:var(--muted);text-decoration:none}}
.masthead nav a:hover{{color:var(--ink);text-decoration:underline}}

/* Title block with lead chart */
.intro{{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.05fr);gap:56px;align-items:center;padding:56px 0 48px;border-bottom:2px solid var(--rule)}}
.kicker{{font-size:15px;color:var(--muted);margin:0 0 16px}}
h1{{font-size:44px;line-height:1.1;font-weight:700;color:var(--ink);margin:0 0 20px;letter-spacing:-.01em;text-wrap:balance}}
.standfirst{{font-size:20px;line-height:1.5;color:var(--text);margin:0 0 24px;max-width:560px}}
.byline{{font-size:15px;color:var(--muted);margin:0;line-height:1.7}}
.byline strong{{color:var(--ink);font-weight:700}}
.lead-figure{{margin:0}}
.lead-figure figcaption{{font-size:16px;font-weight:700;color:var(--ink);margin:0 0 12px;line-height:1.35}}
.lead-figure img{{width:100%;height:auto;display:block}}

/* Key findings */
.findings{{padding:40px 0 48px;border-bottom:1px solid var(--line)}}
.findings h2{{font-size:24px;margin:0 0 24px;color:var(--ink)}}
.findings ol{{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:32px 40px}}
.findings li{{border-top:2px solid var(--ink);padding-top:16px}}
.figure-num{{display:block;font-size:36px;line-height:1.1;font-weight:700;color:var(--blue);font-variant-numeric:tabular-nums;margin-bottom:8px}}
.findings li:last-child .figure-num{{color:var(--orange)}}
.findings p{{margin:0;font-size:16px;line-height:1.5}}

/* Body */
.layout{{display:grid;grid-template-columns:220px minmax(0,1fr);gap:64px;padding:48px 0 96px}}
.toc{{position:sticky;top:24px;align-self:start;font-size:14px;max-height:calc(100vh - 48px);overflow:auto}}
.toc h2{{font-size:14px;font-weight:700;color:var(--ink);margin:0 0 12px}}
.toc ol{{list-style:none;margin:0;padding:0;border-left:1px solid var(--line)}}
.toc a{{display:block;padding:4px 0 4px 12px;margin-left:-1px;border-left:2px solid transparent;color:var(--muted);text-decoration:none;line-height:1.4}}
.toc a:hover{{color:var(--ink)}}
.toc a.active{{color:var(--ink);font-weight:700;border-left-color:var(--ink)}}
.toc-mobile{{display:none}}
article{{max-width:760px;min-width:0}}
article > h2{{font-size:30px;line-height:1.2;font-weight:700;color:var(--ink);margin:64px 0 16px;padding-top:16px;border-top:2px solid var(--rule)}}
article > h2:first-child{{margin-top:0}}
article h3{{font-size:21px;line-height:1.3;font-weight:700;color:var(--ink);margin:48px 0 12px}}
article h4{{font-size:18px;line-height:1.35;font-weight:700;color:var(--ink);margin:32px 0 8px}}
article p,article li{{max-width:70ch}}
article ul,article ol{{padding-left:24px}}
article li{{margin:8px 0}}
article strong{{color:var(--ink)}}

/* Figures */
figure{{margin:32px 0 36px;padding:0}}
figcaption{{font-size:16px;line-height:1.4;font-weight:700;color:var(--ink);margin:0 0 12px;padding-top:12px;border-top:1px solid var(--ink)}}
.label{{color:var(--blue);font-weight:700;margin-right:6px}}
figure img{{width:100%;height:auto;display:block}}
.source{{font-size:13px;line-height:1.5;color:var(--faint);margin:10px 0 0;max-width:none}}

/* Tables */
.table-block{{margin:28px 0 32px}}
.table-caption{{font-size:15px;font-weight:700;color:var(--ink);margin:0 0 8px;max-width:none}}
.table-scroll{{overflow-x:auto;-webkit-overflow-scrolling:touch}}
.scroll-hint{{display:none;font-size:13px;color:var(--faint);margin:6px 0 0}}
.table-block.overflow .scroll-hint{{display:block}}
table{{border-collapse:collapse;width:100%;font-size:14.5px;line-height:1.4;font-variant-numeric:tabular-nums;border-top:2px solid var(--ink);border-bottom:2px solid var(--ink)}}
th,td{{padding:8px 12px 8px 0;text-align:left;vertical-align:top}}
th:last-child,td:last-child{{padding-right:0}}
thead th{{font-weight:700;color:var(--ink);border-bottom:1px solid var(--ink);vertical-align:bottom}}
td:first-child{{min-width:9em}}
tbody tr+tr td{{border-top:1px solid var(--line)}}
th.num,td.num{{text-align:right;padding-left:12px}}

/* Note */
.note{{margin:28px 0;padding:16px 20px;background:var(--orange-bg);border-top:2px solid var(--orange)}}
.note p{{margin:0;max-width:none}}
.note strong{{color:var(--orange)}}

footer{{border-top:2px solid var(--rule);padding:32px 0 48px;font-size:14px;color:var(--muted)}}
footer p{{margin:0 0 8px;max-width:80ch}}

@media (max-width:1040px){{
  .intro{{grid-template-columns:1fr;gap:32px}}
  .findings ol{{grid-template-columns:repeat(2,minmax(0,1fr))}}
  .layout{{grid-template-columns:1fr;gap:0}}
  .toc{{display:none}}
  .toc-mobile{{display:block;margin:0 0 32px;border-top:1px solid var(--ink);border-bottom:1px solid var(--line)}}
  .toc-mobile summary{{cursor:pointer;padding:12px 0;font-weight:700;color:var(--ink)}}
  .toc-mobile ol{{margin:0 0 12px;padding-left:20px;font-size:15px}}
  .toc-mobile li{{margin:6px 0}}
}}
@media (max-width:640px){{
  .wrap{{padding:0 20px}}
  body{{font-size:16px}}
  .masthead nav{{gap:16px;font-size:14px}}
  .masthead nav .opt{{display:none}}
  .intro{{padding:32px 0}}
  h1{{font-size:31px}}
  .standfirst{{font-size:18px}}
  .findings ol{{grid-template-columns:1fr;gap:24px}}
  .figure-num{{font-size:30px}}
  .layout{{padding:32px 0 64px}}
  article > h2{{font-size:25px;margin-top:48px}}
  article h3{{font-size:19px;margin-top:40px}}
  table{{font-size:14.5px}}
  td:first-child{{min-width:0}}
  table.stack thead{{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}}
  table.stack,table.stack tbody,table.stack tr,table.stack td{{display:block;width:100%}}
  table.stack tr{{padding:10px 0}}
  table.stack tbody tr+tr{{border-top:1px solid var(--line)}}
  table.stack tbody tr+tr td{{border-top:0}}
  table.stack td{{display:flex;justify-content:space-between;align-items:baseline;gap:16px;padding:3px 0;text-align:right}}
  table.stack td::before{{content:attr(data-label);flex:0 0 46%;text-align:left;color:var(--muted);font-weight:400}}
  table.stack td:first-child{{display:block;text-align:left;font-weight:700;color:var(--ink);padding:0 0 4px}}
  table.stack td:first-child::before{{content:none}}
  table.stack td.num{{padding-left:0}}
}}
@media print{{
  .masthead nav,.toc,.toc-mobile{{display:none}}
  .layout{{grid-template-columns:1fr}}
  a{{color:inherit}}
  figure,.table-block{{break-inside:avoid}}
}}
</style>
</head>
<body>
<header class="masthead"><div class="wrap">
<a class="name" href="https://www.linkedin.com/in/michael-uretzky/" target="_blank" rel="noopener">Michael Uretzky</a>
<nav aria-label="Project links">
<a href="{REPO}" target="_blank" rel="noopener">Code and data</a>
<a class="opt" href="{REPO}/tree/main/outputs" target="_blank" rel="noopener">Result tables</a>
<a class="opt" href="{REPO}/blob/main/docs/qa_log.md" target="_blank" rel="noopener">QA log</a>
</nav>
</div></header>

<main>
<div class="wrap">
<section class="intro">
<div>
<p class="kicker">Research report &middot; Baseball economics &middot; 2006-2026</p>
<h1>MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor</h1>
<p class="standfirst">How much does payroll buy, what would MLB's proposed cap and floor change, and what does it mean for the Cardinals? A 21-season study of 630 club-seasons, built in PostgreSQL during the 2026 lockout.</p>
<p class="byline"><strong>Michael Uretzky</strong><br>Published December 8, 2026 &middot; Version 1.0 &middot; Data through the 2026 season</p>
</div>
<figure class="lead-figure" id="figure-1">
<figcaption><span class="label">Figure 1</span> {lead_alt}</figcaption>
<img src="img/{LEAD}.svg" alt="{lead_alt}" width="960">
<p class="source">{SOURCES[LEAD]}</p>
</figure>
</section>

<section class="findings" aria-labelledby="key-findings">
<h2 id="key-findings">Key findings</h2>
<ol>{findings}</ol>
</section>

<div class="layout">
<nav class="toc" aria-label="Contents"><h2>Contents</h2><ol>{toc}</ol></nav>
<article>
<details class="toc-mobile"><summary>Contents</summary><ol>{toc}</ol></details>
{article}
</article>
</div>
</div>
</main>

<footer><div class="wrap">
<p>Methods, SQL, data-quality checks and every source file are in the <a href="{REPO}" target="_blank" rel="noopener">GitHub repository</a>. This page is generated from the repository README by <code>scripts/build_report.py</code>.</p>
<p>Code is MIT licensed. Data belongs to its original sources.</p>
</div></footer>

<script>
document.querySelectorAll('.table-block').forEach(function(b){{
  var s=b.querySelector('.table-scroll'); var h=document.createElement('p'); h.className='scroll-hint'; h.textContent='Scroll sideways to see all columns'; b.appendChild(h);
  function f(){{b.classList.toggle('overflow', s.scrollWidth > s.clientWidth + 2);}} f(); window.addEventListener('resize', f);
}});
(function(){{
  var links=[].slice.call(document.querySelectorAll('.toc a')); if(!links.length) return;
  var heads=[].slice.call(document.querySelectorAll('article > h2[id]'));
  function upd(){{ var cur=null; heads.forEach(function(h){{ if(h.getBoundingClientRect().top < 140) cur=h.id; }});
    links.forEach(function(a){{ a.classList.toggle('active', a.getAttribute('href')==='#'+cur); }}); }}
  window.addEventListener('scroll', upd, {{passive:true}}); upd();
}})();
</script>
</body>
</html>
"""
open("docs/index.html", "w", encoding="utf-8").write(page)
print("docs/index.html written,", len(page), "bytes")
