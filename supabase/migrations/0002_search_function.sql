-- Rolescope — retrieval function for Closed RAG
-- Run this in the Supabase SQL Editor.
--
-- One call does all the retrieval: given a free-text question, it finds the
-- best-matching occupations via full-text search and returns each one bundled
-- with its job zone, top Core tasks, and top skills — as a single JSON value
-- the Edge Function can hand straight to the model.

create or replace function public.search_occupations(q text, max_results int default 4)
returns jsonb
language sql
stable
security invoker          -- runs as the caller (anon), so RLS still applies
as $$
  -- Step 1: rank occupations by how well they match the question.
  -- websearch_to_tsquery parses natural language safely (phrases, "or", etc.),
  -- unlike to_tsquery which needs operator syntax and errors on raw user text.
  with matched as (
    select o.onetsoc_code, o.title, o.description,
           ts_rank(o.search, websearch_to_tsquery('english', q)) as rank
    from occupations o
    where o.search @@ websearch_to_tsquery('english', q)
    order by rank desc
    limit max_results
  )
  -- Step 2: for each match, attach its job zone + top tasks + top skills,
  -- and roll the whole thing into one JSON array.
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
          where onetsoc_code = m.onetsoc_code and scale_id = 'IM'   -- rank by Importance
          order by data_value desc
          limit 8
        ) s
      )
    )
  ), '[]'::jsonb)
  from matched m;
$$;

-- Execute is granted to PUBLIC by default, so the anon API role can call it.
-- That's correct here: this reads only public reference data (unlike the
-- Patiencents account-creation function, where we had to REVOKE public execute).
