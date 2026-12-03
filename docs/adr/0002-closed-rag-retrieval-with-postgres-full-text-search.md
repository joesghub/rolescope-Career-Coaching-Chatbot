# ADR-0002: Closed RAG retrieval via Postgres full-text search (pgvector as a stretch)

## Date and status

2026-12-02 — Accepted

## Context

This is a **Closed RAG** system: every answer must be grounded in the O*NET dataset, and
the bot must refuse (not guess) when the data has no good match. The quality of the whole
app depends on *retrieval* — getting the right occupation(s) and their tasks/skills/etc.
in front of the model for each question. We need to choose how we match a free-text
question ("what skills do I need to become a nurse?", "careers for someone who likes
working outdoors") to O*NET records.

## Options

### 1. Postgres full-text search (`tsvector`/`tsquery`)
- **Good:** Built into Postgres, no extra infrastructure. Indexes occupation titles,
  descriptions, and tasks; handles keyword and phrase queries well. Fast to stand up and
  easy to reason about. Good enough for the literal questions in the rubric.
- **Bad:** Weaker on *semantic* matches where the user's words don't appear in the data
  (e.g. "working outdoors" vs. an occupation described as "forestry").

### 2. Vector embeddings with `pgvector`
- **Good:** Semantic matching — finds related occupations even without shared keywords.
  Best for the "describe your interests" and "careers like this one" stretch goals.
- **Bad:** More setup (embedding each occupation, storing vectors, an embedding model
  call at query time), more cost, more moving parts. Heavier than needed for an MVP.

### 3. No retrieval — just prompt the model
- **Good:** Trivial.
- **Bad:** **Disqualified** — that is *not* Closed RAG. The model would answer from its
  own general knowledge, which the assignment forbids and which cannot be grounded or
  cited.

## Decision

Start with **Postgres full-text search** over occupation title + description + task
statements (plus skill/knowledge names). It is the fastest path to a working, grounded,
citable bot. Keep **`pgvector` embeddings as a documented stretch** to add semantic
matching for the interest-based and "similar careers" features once the core works.

## Consequences

- **Easier:** No new infrastructure; retrieval is one indexed SQL query; grounding and
  citations fall out naturally because we pass real rows to the model.
- **Harder:** Interest/vibe-based questions may match poorly at first; we handle the
  "no good match" case explicitly so the bot declines instead of inventing.
- **Next steps:** Build the FTS index (Evening 2), wire retrieval into the Edge Function
  (Evening 3), and evaluate whether semantic gaps justify adding `pgvector` (stretch).
