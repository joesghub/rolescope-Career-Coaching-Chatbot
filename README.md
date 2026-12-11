# RoleScope

![RoleScope Logo](web/public/rolescope-logo.png)
> AI Development Residency — Week 7 — Career Coaching Chatbot

**🔗 Live demo:** <https://rolescope-careers.vercel.app>

**RoleScope** is a **career-coaching chatbot** that answers questions about careers using **only** the
U.S. Department of Labor [O*NET dataset](https://www.onetcenter.org/database.html) — a
**Closed RAG** (Retrieval-Augmented Generation) system. It never uses the open internet
or the model's own general knowledge, and it says so when an answer isn't in the data
instead of guessing.

## See it in action

<p align="center">
  <img src="docs/screenshots/01-ask.jpg" alt="RoleScope start screen with example career questions" width="90%" />
</p>

<p align="center">
  <em>Ask about any occupation, or start from an example.</em>
</p>

<p align="center">
  <img src="docs/screenshots/02-answer.jpg" alt="RoleScope answering what a registered nurse does, citing O*NET occupations" width="90%" />
</p>

<p align="center">
  <em>An answer grounded in O*NET, with the occupations it drew from cited as sources.</em>
</p>

<p align="center">
  <img src="docs/screenshots/03-refusal.jpg" alt="RoleScope refusing a nurse-salary question while still citing the matched nursing roles" width="90%" />
</p>

<p align="center">
  <em>Grounding in action: RoleScope finds the right roles but refuses when the data has no answer, rather than guessing.</em>
</p>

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

Created a US Dept of Labor ONET dataset closed RAG AI chatbot to help job seekers prepare with official information. It works in browser sending calls through a Supabase Edge Function that runs SQL queries and uses an OpenAI model (GPT-4o-mini) through OpenRouter. The bot stems the user question and inverted-index matches against the ONET database records. Once the context is collected it is sent alongside the user question to the OpenRouter model. The model has a grounding prompt to prevent it from responding with information outside of the context provided. Once complete, the user receives a response it can trust is based solely in the US DOL's data.

My frontend is a simple chat interface that takes user questions and returns a response including the source roles referenced. I built it with React and it is hosted on Vercel. The OpenRouter API key is kept secure as a secret environment variable. 

## What I Learned

I learned there are many gates in a system. The first gate I noticed was the search functionality. How do I parse the user question accurately to pull the associated context? Thats when tokenization, stemming, and inverted-index searching became tools that were major levers to the core experience of the app. I began with the database and developed functions to pull the appropriate context for the user question. The second gate I noticed was connecting the search context to the model call. How do I connect the information in the database to the model securely? Thats where Edge Functions came into play. I can call the edge function on my database that runs my sql functions to gather context, then calls the OpenRouter API letting the model know its role, guardrails, the question, and context.

The next thing I learned about was security. The Supabase anon key is supposed to be publicly accessible so calls can be made to my database. This is only because the data is publicly accessible and won't impact user accounts. The OpenRouter key is connected to my personal account so it is stored as a secret to prevent bad actors from exploiting my account. I added a spend cap to my OpenRouter key because the app is publicly accessible and a bad actor can run multiple searches on the app to slowly drain my account credits. Adding the cap limits how many credits can be spent on the app before the key stops working.

I also ran into a couple of search gotchas. My original search query was written with AND so all the matching was strict. Sources needed to contain all the search terms from a user's question; however, some questions would ask for information that isn't in the database but the question was about a role that did exist in the database. This led to responses that had no sources and refused to respond, when it should have only refused to respond but included the appropriate role sources. In my updated version, I use OR so the query is more flexible. It allows the agent to match the right sources then make an informed judgement that the information sought does not exist, rather than outright rejecting the entire request.

The second gotcha was with stopwords. I did some testing and found that there are role titles that can be misinterpreted by the agent because the tokenization process removed parts of the role title thinking they were stopwords. When tokenizing a sentence, transition words like and, the, it, for, are removed; however, in a role like IT Engineer, the word IT is short for Information Technology. Going forward I will need to update the query so roles with stopwords are taken as they are. 
