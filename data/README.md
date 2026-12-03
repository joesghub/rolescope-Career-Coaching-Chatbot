# O*NET data — what to download and how it's structured

The chatbot's "brain." We load the relevant O*NET files into Supabase Postgres and
retrieve from them at question time.

## Where to get it

Download from the official source: **https://www.onetcenter.org/database.html**

- **Format to grab:** the **tab-delimited text files** (the whole core database — ~45
  files — comes as one ZIP). O*NET also offers Excel and ready-made SQL files; the
  tab-delimited text is the cleanest to load into Postgres with `COPY`.
- Current release is in the 30.x / 31.0 range — just take the latest on that page.
- Put the unzipped files under `data/raw/` (gitignored — we don't commit the raw dump;
  this README is how anyone re-fetches it).

**File format notes:** first row is column headers; fields are tab-separated; null values
are written as `n/a` (handle these on import).

## Files we actually need (and what each gives the bot)

| File | Key columns | Why we need it |
|---|---|---|
| `Occupation Data.txt` | O*NET-SOC Code, Title, Description | The backbone — one row per occupation. Primary search target. |
| `Task Statements.txt` | O*NET-SOC Code, Task | "What does a ___ do?" |
| `Skills.txt` | O*NET-SOC Code, Element Name, Scale ID, Data Value | "What skills do I need?" |
| `Knowledge.txt` | O*NET-SOC Code, Element Name, Scale ID, Data Value | Subject-matter requirements. |
| `Interests.txt` | O*NET-SOC Code, Element Name (RIASEC), Data Value | "Careers for someone who likes working outdoors" (Realistic). |
| `Job Zones.txt` + `Job Zone Reference.txt` | O*NET-SOC Code, Job Zone (1–5) | Education/experience level, in plain language. |
| `Content Model Reference.txt` | Element ID, Element Name | Nice-to-have lookup (names are already in the files above). |

### The one structural gotcha — Scale IDs

`Skills.txt`, `Knowledge.txt`, etc. have **two rows per element**, distinguished by
`Scale ID`:
- `IM` = **Importance** (1–5)
- `LV` = **Level** (0–7)

So "top skills for registered nurses" = filter `Scale ID = 'IM'`, sort `Data Value`
descending for that occupation. Decide which scale you're ranking by before you query.

## Wage / outlook — important scope note

The assignment lists "wage/outlook information," but **those numbers are NOT in the O*NET
core database.** O*NET displays them by pulling from the **Bureau of Labor Statistics**:
- **Wages:** BLS Occupational Employment and Wage Statistics (OEWS).
- **Employment / outlook:** BLS Employment Projections.

These are keyed by the **SOC code** (the first part of the O*NET-SOC code) and are under
BLS terms, not O*NET's content license.

**Plan:** the MVP stays grounded in O*NET core (occupations, tasks, skills, knowledge,
education, interests). Adding BLS wages/outlook as a **second, clearly-labeled dataset**
is a stretch — the bot would cite "BLS OEWS" for pay, not O*NET, so grounding stays
honest.

## Sources

- O*NET Database (download + formats): https://www.onetcenter.org/database.html
- O*NET external data sources (wages/outlook come from BLS): https://www.onetonline.org/help/online/datasources
