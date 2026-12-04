-- Rolescope — O*NET 31.0 data import
-- Run from the `data/` directory:  psql "<connection string>" -f import.sql
-- Re-runnable: it truncates the clean tables first, so you can run it again safely.
--
-- Two load styles:
--   * DIRECT  — CSV already matches the table (occupations, job_zone_reference)
--   * STAGING — CSV is wider than the table; load all columns into stg_*, then
--               INSERT ... SELECT only the columns we keep, then drop staging.

-- ============================================================
-- 0. Clean slate (so a re-run doesn't double-load / hit PK errors)
-- ============================================================
truncate table
  occupations, tasks, skills, interests,
  job_zone_reference, job_zones, related_occupations, titles
  cascade;

-- ============================================================
-- 1. occupations  — DIRECT (CSV cols: code, title, description)
--    Note the column list: it skips the generated `search` column,
--    which Postgres fills in automatically.
-- ============================================================
\copy occupations (onetsoc_code, title, description) from 'raw/occupation_data.csv' with (format csv, header true)

-- ============================================================
-- 2. job_zone_reference  — DIRECT (CSV cols already match the table)
-- ============================================================
\copy job_zone_reference from 'raw/job_zone_reference.csv' with (format csv, header true)

-- ============================================================
-- 3. tasks  — STAGING (CSV has 8 cols, we keep 4)
-- ============================================================
drop table if exists stg_tasks;
create table stg_tasks (
  onetsoc_code text, title text, task_id text, task text, task_type text,
  incumbents_responding text, task_date text, domain_source text
);
\copy stg_tasks from 'raw/task_statements.csv' with (format csv, header true)

insert into tasks (onetsoc_code, task_id, task, task_type)
select onetsoc_code, task_id::int, task, task_type
from stg_tasks;
drop table stg_tasks;

-- ============================================================
-- 4. skills  — STAGING (CSV has 15 cols, we keep 5; KEEP both IM and LV)
--    data_value is blank for suppressed rows -> nullif turns '' into NULL.
-- ============================================================
drop table if exists stg_skills;
create table stg_skills (
  onetsoc_code text, title text, element_id text, element_name text,
  scale_id text, scale_name text, data_value text, n_val text,
  standard_error text, lower_ci text, upper_ci text,
  recommend_suppress text, not_relevant text, s_date text, domain_source text
);
\copy stg_skills from 'raw/essential_skills.csv' with (format csv, header true)

insert into skills (onetsoc_code, element_id, element_name, scale_id, data_value)
select onetsoc_code, element_id, element_name, scale_id,
       nullif(data_value, '')::numeric
from stg_skills;
drop table stg_skills;

-- ============================================================
-- 5. interests  — STAGING (CSV has 9 cols, we keep 5)
-- ============================================================
drop table if exists stg_interests;
create table stg_interests (
  onetsoc_code text, title text, element_id text, element_name text,
  scale_id text, scale_name text, data_value text, i_date text, domain_source text
);
\copy stg_interests from 'raw/career_interest_types.csv' with (format csv, header true)

insert into interests (onetsoc_code, element_id, element_name, scale_id, data_value)
select onetsoc_code, element_id, element_name, scale_id,
       nullif(data_value, '')::numeric
from stg_interests;
drop table stg_interests;

-- ============================================================
-- 6. job_zones  — STAGING (CSV has 5 cols, we keep 2)
--    Loads AFTER job_zone_reference because of the FK.
-- ============================================================
drop table if exists stg_job_zones;
create table stg_job_zones (
  onetsoc_code text, title text, job_zone text, jz_date text, domain_source text
);
\copy stg_job_zones from 'raw/job_zones.csv' with (format csv, header true)

insert into job_zones (onetsoc_code, job_zone)
select onetsoc_code, job_zone::int
from stg_job_zones;
drop table stg_job_zones;

-- ============================================================
-- 7. related_occupations  — STAGING (CSV has 6 cols, we keep 5)
--    ON CONFLICT DO NOTHING guards against any duplicate (occ, related) pair.
-- ============================================================
drop table if exists stg_related;
create table stg_related (
  onetsoc_code text, title text, related_onetsoc_code text,
  related_title text, relatedness_tier text, idx text
);
\copy stg_related from 'raw/related_occupations.csv' with (format csv, header true)

insert into related_occupations
  (onetsoc_code, related_onetsoc_code, related_title, relatedness_tier, idx)
select onetsoc_code, related_onetsoc_code, related_title, relatedness_tier,
       nullif(idx, '')::int
from stg_related
on conflict do nothing;
drop table stg_related;

-- ============================================================
-- 8. titles  — STAGING (from sample_of_reported_titles; 4 cols, we keep 2)
-- ============================================================
drop table if exists stg_titles;
create table stg_titles (
  onetsoc_code text, title text, reported_job_title text, shown_next_move text
);
\copy stg_titles from 'raw/sample_of_reported_titles.csv' with (format csv, header true)

insert into titles (onetsoc_code, reported_title)
select onetsoc_code, reported_job_title
from stg_titles;
drop table stg_titles;

-- ============================================================
-- 9. Verify — row counts for every table
-- ============================================================
select 'occupations'        as table, count(*) from occupations
union all select 'tasks',               count(*) from tasks
union all select 'skills',              count(*) from skills
union all select 'interests',           count(*) from interests
union all select 'job_zone_reference',  count(*) from job_zone_reference
union all select 'job_zones',           count(*) from job_zones
union all select 'related_occupations', count(*) from related_occupations
union all select 'titles',              count(*) from titles;
