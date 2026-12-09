-- Rolescope — retrieval fix: AND-first, OR-fallback
-- Run this in the Supabase SQL Editor (it REPLACES search_occupations from 0002).
--
-- THE PROBLEM we hit:
--   websearch_to_tsquery ANDs every content word together. A chatty question like
--   "how much do nurses get paid" became  much & nurs & get & paid  — and no single
--   occupation's text contains ALL of those, so retrieval returned nothing and the
--   bot refused a question it should have engaged with.
--
-- THE FIX — two passes, precise first:
--   1. AND pass: the strict query. If it finds matches, we use them (high precision).
--   2. OR  pass: only if AND found NOTHING, re-run with the same parsed terms joined
--      by OR instead of AND, so any one matching word (e.g. "nurs") can surface the
--      occupation. ts_rank still floats the best matches to the top.
--
-- The OR query is built by taking websearch's own parsed, stemmed, stopword-cleaned
-- output and swapping '&' for '|'. Still fully parsed by Postgres = no injection risk.
--
-- Note: for truly off-topic questions ("tell me a joke") BOTH passes find nothing, so
-- the Closed-RAG gate still refuses. And if the OR pass pulls in loosely-related rows,
-- the grounding prompt is the second net — the model says it doesn't have the answer
-- rather than inventing one. Defense in depth.

create or replace function public.search_occupations(q text, max_results int default 4)
returns jsonb
language sql
stable
security invoker          -- runs as the caller (anon), so RLS still applies
as $$
  with
  -- the two forms of the query
  q_and as (select websearch_to_tsquery('english', q) as tsq),
  q_or  as (select replace(websearch_to_tsquery('english', q)::text, '&', '|')::tsquery as tsq),

  -- pass 1: strict AND
  and_hits as (
    select o.onetsoc_code, o.title, o.description,
           ts_rank(o.search, (select tsq from q_and)) as rank
    from occupations o
    where o.search @@ (select tsq from q_and)
    order by rank desc
    limit max_results
  ),

  -- pass 2: looser OR, used ONLY when AND found nothing
  or_hits as (
    select o.onetsoc_code, o.title, o.description,
           ts_rank(o.search, (select tsq from q_or)) as rank
    from occupations o
    where o.search @@ (select tsq from q_or)
    order by rank desc
    limit max_results
  ),

  matched as (
    select * from and_hits
    union all
    select * from or_hits where not exists (select 1 from and_hits)
  )

  -- same shape as before: each match bundled with job zone, top tasks, top skills.
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'onetsoc_code', m.onetsoc_code,
      'title',        m.title,
      'description',  m.description,
      'job_zone', (
        select jsonb_build_object(
                 'zone', jz.job_zone, 'name', jzr.name, 'education', jzr.education)
        from job_zones jz
        join job_zone_reference jzr on jzr.job_zone = jz.job_zone
        where jz.onetsoc_code = m.onetsoc_code
      ),
      'top_tasks', (
        select jsonb_agg(task order by task_id)
        from (
          select task, task_id from tasks
          where onetsoc_code = m.onetsoc_code and task_type = 'Core'
          order by task_id
          limit 5
        ) t
      ),
      'top_skills', (
        select jsonb_agg(element_name order by data_value desc)
        from (
          select element_name, data_value from skills
          where onetsoc_code = m.onetsoc_code and scale_id = 'IM'
          order by data_value desc
          limit 8
        ) s
      )
    )
    order by m.rank desc
  ), '[]'::jsonb)
  from matched m;
$$;
