# Rolescope

> AI Development Residency — Week 7 — Career Coaching Chatbot

**Rolescope** is a **career-coaching chatbot** that answers questions about careers using **only** the
U.S. Department of Labor [O*NET dataset](https://www.onetcenter.org/database.html) — a
**Closed RAG** (Retrieval-Augmented Generation) system. It never uses the open internet
or the model's own general knowledge, and it says so when an answer isn't in the data
instead of guessing.

## Architecture

```
Browser (chat UI, no secrets)
        │
        ▼
Supabase Edge Function  ── holds the OpenRouter key (server-side only)
        │  1. retrieve matching O*NET records from Postgres
        │  2. build a grounded prompt ("answer ONLY from these records")
        │  3. call the model via OpenRouter
        ▼
Supabase Postgres  ── the O*NET knowledge base (occupations, tasks, skills,
                      knowledge, education/experience, wage/outlook)
```

- **UI layer** — a lightweight React page hosted on Vercel. Holds no API keys.
- **Service layer** — a Supabase Edge Function. Does retrieval + the model call. The
  OpenRouter API key lives here as a secret and never reaches the browser.
- **Data layer** — Supabase Postgres, loaded from the O*NET database.
- **Model gateway** — [OpenRouter](https://openrouter.ai/).

See [`docs/adr/`](docs/adr/) for the decisions behind this (stack, retrieval approach).

## Grounding (how "Closed RAG" is enforced)

The model only ever sees the O*NET rows we retrieved for the question, and is instructed
to answer **only** from them and to **cite the occupation(s)** behind every answer. If
retrieval finds no good match, the bot says it doesn't have that information rather than
inventing a career, salary, or requirement.

## Setup

> _To be filled in as we build (Evenings 1–5)._

1. **Prerequisites:** Node, a Supabase project, an OpenRouter account.
2. **Data:** load the O*NET files into Postgres (see `data/`).
3. **Service layer:** deploy the Edge Function; set `OPENROUTER_API_KEY` as a secret.
4. **UI:** run locally, then deploy to Vercel.

### Environment variables

| Where | Name | Notes |
|---|---|---|
| Edge Function secret | `OPENROUTER_API_KEY` | **Server-side only.** Never in the browser bundle. |
| UI (public) | `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Public by design; RLS/limited scope protects data. |

## What I Did

> _Written by me, in my own words, at submission. Not AI-generated._

## What I Learned

> _Written by me, in my own words, at submission. Not AI-generated._
