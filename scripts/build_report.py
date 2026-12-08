"""Build the published report (docs/index.html) from README.md. Run after editing README.md."""
import re, markdown
REPO = "https://github.com/michaeluretzky/mlb-payroll-competitive-balance"
md = open("README.md", encoding="utf-8").read()

# Drop the title block (rendered as the hero) and repo-only sections.
body = md[md.index("## Context"):]
for sec in ["## Data model", "## How to run", "## Repository layout"]:
    a = body.index(sec); b = body.index("\n## ", a + 3)
    body = body[:a] + body[b + 1:]
body = body.replace("](docs/img/", "](img/")
body = re.sub(r"\]\((docs/[^)]+|LICENSE|CITATION\.cff)\)", lambda m: f"]({REPO}/blob/main/{m.group(1)})", body)
body = re.sub(r"`((?:sql|scripts|outputs|data)/[^`]+)`", lambda m: f"[`{m.group(1)}`]({REPO}/blob/main/{m.group(1)})", body)

html = markdown.markdown(body, extensions=["tables", "fenced_code", "toc", "sane_lists"])
html = html.replace("<table>", '<div class="table-wrap"><table>').replace("</table>", "</table></div>")
html = re.sub(r'<a href="(https?://[^"]+)"', r'<a href="\1" target="_blank" rel="noopener"', html)
html = re.sub(r"<p><img ([^>]+)></p>", r'<figure><img \1></figure>', html)
html = html.replace("<blockquote>", '<aside class="callout">').replace("</blockquote>", "</aside>")

toc = "".join(f'<li><a href="#{i}">{t}</a></li>' for i, t in re.findall(r'<h2 id="([^"]+)">([^<]+)</h2>', html))

page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor | Michael Uretzky</title>
<meta name="description" content="A 21-season PostgreSQL study of MLB payroll and winning, the proposed 2028 cap and floor, deferred salary, and the 2026 lockout, with the Cardinals as the case example.">
<meta property="og:title" content="MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor">
<meta property="og:description" content="630 club-seasons, 2006-2026. Payroll explains about 13% of win variation; the top quartile won 10 of 20 titles. A floor alone delivers most of a cap's compression without cutting player pay.">
<meta property="og:image" content="https://michaeluretzky.github.io/mlb-payroll-competitive-balance/img/long_run_correlation.png">
<meta property="og:type" content="article">
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 32 32%22%3E%3Ccircle cx=%2216%22 cy=%2216%22 r=%2215%22 fill=%22%23b3122e%22/%3E%3C/svg%3E">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Source+Serif+4:opsz,wght@8..60,500;8..60,700&family=IBM+Plex+Sans:wght@400;500;600&family=IBM+Plex+Mono:wght@400&display=swap" rel="stylesheet">
<style>
:root{{--bg:#faf8f4;--surface:#fff;--ink:#14213d;--muted:#5a6275;--line:#e3ded4;--red:#b3122e;--navy:#0c2340;--tint:#f3eee4}}
*{{box-sizing:border-box}}
html{{scroll-behavior:smooth;-webkit-text-size-adjust:100%}}
body{{margin:0;background:var(--bg);color:var(--ink);font:400 17px/1.65 'IBM Plex Sans',system-ui,sans-serif}}
a{{color:var(--red);text-underline-offset:2px}}
a:hover{{color:var(--navy)}}
code{{font:400 .86em 'IBM Plex Mono',ui-monospace,monospace;background:var(--tint);padding:.1em .35em;border-radius:4px;overflow-wrap:anywhere}}
a code{{color:inherit}}
.hero{{background:var(--navy);color:#fff;padding:56px 24px 40px}}
.hero-inner,.wrap{{max-width:1180px;margin:0 auto}}
.kicker{{font:600 13px/1 'IBM Plex Sans';letter-spacing:.12em;text-transform:uppercase;color:#f2b8c2;margin:0 0 16px}}
.hero h1{{font:700 clamp(30px,4.6vw,52px)/1.08 'Source Serif 4',serif;margin:0 0 18px;max-width:900px;text-wrap:balance}}
.lede{{font-size:clamp(17px,1.8vw,20px);max-width:760px;color:#dfe5ef;margin:0 0 22px}}
.byline{{font-size:15px;color:#c3cbd9;margin:0 0 26px}}
.byline a,.actions a{{color:#fff}}
.actions{{display:flex;flex-wrap:wrap;gap:12px}}
.btn{{display:inline-block;padding:10px 18px;border-radius:999px;border:1px solid rgba(255,255,255,.5);text-decoration:none;font-weight:600;font-size:15px}}
.btn.primary{{background:var(--red);border-color:var(--red)}}
.btn:hover{{background:#fff;color:var(--navy)!important}}
.kpis{{display:grid;grid-template-columns:repeat(4,1fr);gap:1px;background:var(--line);border:1px solid var(--line);border-radius:12px;overflow:hidden;margin:-28px auto 0;max-width:1180px;position:relative}}
.kpi{{background:var(--surface);padding:18px 20px}}
.kpi b{{display:block;font:700 30px/1.1 'Source Serif 4',serif;color:var(--red)}}
.kpi span{{font-size:14px;color:var(--muted);line-height:1.4;display:block;margin-top:6px}}
.layout{{display:grid;grid-template-columns:230px minmax(0,1fr);gap:48px;padding:40px 24px 80px}}
nav.toc{{position:sticky;top:20px;align-self:start;font-size:14px;max-height:calc(100vh - 40px);overflow:auto}}
nav.toc p{{font-weight:600;text-transform:uppercase;letter-spacing:.1em;font-size:12px;color:var(--muted);margin:0 0 10px}}
nav.toc ol{{list-style:none;margin:0;padding:0;border-left:2px solid var(--line)}}
nav.toc a{{display:block;padding:5px 12px;color:var(--muted);text-decoration:none;line-height:1.35}}
nav.toc a:hover{{color:var(--red)}}
article{{max-width:820px;min-width:0}}
article h2{{font:700 clamp(25px,2.8vw,32px)/1.2 'Source Serif 4',serif;margin:56px 0 14px;padding-top:18px;border-top:3px solid var(--navy);scroll-margin-top:16px}}
article h2:first-child{{margin-top:0}}
article h3{{font:700 21px/1.3 'Source Serif 4',serif;margin:36px 0 10px;color:var(--navy);scroll-margin-top:16px}}
article h4{{font-size:17px;margin:28px 0 8px;scroll-margin-top:16px}}
article li{{margin:6px 0}}
.table-wrap{{overflow-x:auto;margin:18px 0 22px;border:1px solid var(--line);border-radius:10px;background:var(--surface)}}
table{{border-collapse:collapse;width:100%;font-size:14.5px;font-variant-numeric:tabular-nums}}
th,td{{padding:9px 12px;text-align:left;border-bottom:1px solid var(--line);vertical-align:top}}
th{{background:var(--tint);font-weight:600;white-space:nowrap}}
tr:last-child td{{border-bottom:0}}
figure{{margin:22px 0;background:var(--surface);border:1px solid var(--line);border-radius:10px;padding:10px}}
figure img{{width:100%;height:auto;display:block}}
.callout{{margin:22px 0;padding:16px 20px;background:#fbeef0;border-left:4px solid var(--red);border-radius:0 10px 10px 0}}
.callout p{{margin:0}}
pre{{overflow-x:auto;background:var(--tint);padding:14px;border-radius:8px}}
footer{{border-top:1px solid var(--line);padding:28px 24px;color:var(--muted);font-size:14px}}
@media (max-width:960px){{.layout{{grid-template-columns:1fr;gap:0}}nav.toc{{display:none}}.kpis{{grid-template-columns:repeat(2,1fr);margin:-22px 16px 0}}}}
@media (max-width:520px){{body{{font-size:16px}}.hero{{padding:40px 18px 36px}}.layout{{padding:28px 18px 60px}}.kpi{{padding:14px}}.kpi b{{font-size:24px}}table{{font-size:13.5px;min-width:600px}}th{{white-space:normal}}th,td{{padding:8px 9px}}.table-wrap{{background:linear-gradient(90deg,#fff 30%,rgba(255,255,255,0)) left/40px 100% no-repeat local,linear-gradient(270deg,#fff 30%,rgba(255,255,255,0)) right/40px 100% no-repeat local,radial-gradient(farthest-side at 100% 50%,rgba(12,35,64,.22),transparent) right/14px 100% no-repeat scroll,#fff}}.table-wrap::before{{content:'Swipe to see all columns →';display:block;font-size:12px;color:var(--muted);padding:6px 9px 0;position:sticky;left:0}}}}
</style>
</head>
<body>
<header class="hero"><div class="hero-inner">
<p class="kicker">Baseball analytics case study · <span style="white-space:nowrap">2006-2026</span></p>
<h1>MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor</h1>
<p class="lede">How much does payroll buy, what would MLB's proposed cap and floor change, and what does it mean for the Cardinals? A 21-season PostgreSQL study built around the 2026 lockout.</p>
<p class="byline">By <a href="https://www.linkedin.com/in/michael-uretzky/" target="_blank" rel="noopener">Michael Uretzky</a> · Version 1.0 · December 8, 2026</p>
<div class="actions">
<a class="btn primary" href="{REPO}" target="_blank" rel="noopener">Code and data on GitHub</a>
<a class="btn" href="{REPO}/tree/main/outputs" target="_blank" rel="noopener">Result tables (CSV)</a>
<a class="btn" href="{REPO}/blob/main/docs/qa_log.md" target="_blank" rel="noopener">QA log</a>
</div>
</div></header>
<section class="kpis" aria-label="Key results">
<div class="kpi"><b>r = 0.36</b><span>Payroll vs win % over 600 club-seasons (95% CI 0.29-0.43)</span></div>
<div class="kpi"><b>10 of 20</b><span>World Series won by the top payroll quartile since 2006; bottom quartile: 0</span></div>
<div class="kpi"><b>29.3%</b><span>Share of league payroll spent by the top five clubs in 2026, a 21-season high</span></div>
<div class="kpi"><b>+$73.0M</b><span>Cardinals' gap to the proposed $180.2M floor</span></div>
</section>
<div class="wrap layout">
<nav class="toc" aria-label="Contents"><p>Contents</p><ol>{toc}</ol></nav>
<article>
{html}
</article>
</div>
<footer><div class="wrap">Methods, SQL, data-quality checks and every source file are in the <a href="{REPO}" target="_blank" rel="noopener">GitHub repository</a>. This page is generated from the repository README by <code>scripts/build_report.py</code>. Code is MIT licensed; data belongs to its original sources.</div></footer>
</body>
</html>
"""
open("docs/index.html", "w", encoding="utf-8").write(page)
print("docs/index.html written,", len(page), "bytes")
