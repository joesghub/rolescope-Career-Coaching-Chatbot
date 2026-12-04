-- O*NET 31.0 Career-Coaching Knowledge Base — schema
-- Run this in the Supabase SQL Editor (one transaction).
--
-- Shape: one parent table (occupations) + child tables linked by the
-- O*NET-SOC Code (the occupation's primary key, a foreign key on each child).
--
-- v1 WIRED:   occupations, tasks, skills, job_zones, interests
-- v1 LOADED (not yet wired into retrieval): related_occupations, titles

-- ============================================================
-- Parent: occupations  (~1,017 rows — one per job)
-- ============================================================
create table public.occupations (
  onetsoc_code text primary key,          -- e.g. '29-1141.00' (Registered Nurses)
  title        text not null,
  description  text
);

-- Full-text search index over title + description.
-- `generated ... stored` = Postgres keeps this search column in sync automatically,
-- so we never have to update it by hand. This is what retrieval searches.
alter table public.occupations
  add column search tsvector
  generated always as (
    to_tsvector('english', coalesce(title, '') || ' ' || coalesce(description, ''))
  ) stored;
create index occupations_search_idx on public.occupations using gin (search);

-- ============================================================
-- tasks  (~18,800 rows)  — "what does a ___ do?"
-- One occupation -> many tasks (one-to-many).
-- ============================================================
create table public.tasks (
  onetsoc_code text not null references public.occupations (onetsoc_code),
  task_id      integer not null,
  task         text not null,
  task_type    text,                       -- 'Core' | 'Supplemental'
  primary key (onetsoc_code, task_id)
);
create index tasks_occ_idx on public.tasks (onetsoc_code);

-- ============================================================
-- skills  (~18,200 rows)  — "what skills do I need?"
-- Two rows per skill per occupation: Scale 'IM' (importance) and 'LV' (level).
-- Per our design call: we KEEP BOTH. Rank top skills by IM; LV shows how
-- advanced you must get (the learning target).
-- ============================================================
create table public.skills (
  onetsoc_code text not null references public.occupations (onetsoc_code),
  element_id   text not null,              -- O*NET content-model id, e.g. '2.A.1.a'
  element_name text not null,              -- e.g. 'Reading Comprehension'
  scale_id     text not null,              -- 'IM' or 'LV'
  data_value   numeric,                    -- the score
  primary key (onetsoc_code, element_id, scale_id)
);
create index skills_occ_idx        on public.skills (onetsoc_code);
create index skills_occ_scale_idx  on public.skills (onetsoc_code, scale_id);  -- fast "top IM skills for X"

-- ============================================================
-- interests  (~8,300 rows)  — RIASEC fit. Loaded + lightly wired.
-- Scale 'OI' = Occupational Interests. element_name is Realistic / Investigative /
-- Artistic / Social / Enterprising / Conventional.
-- ============================================================
create table public.interests (
  onetsoc_code text not null references public.occupations (onetsoc_code),
  element_id   text not null,
  element_name text not null,              -- RIASEC type
  scale_id     text not null,              -- 'OI'
  data_value   numeric,
  primary key (onetsoc_code, element_id, scale_id)
);
create index interests_occ_idx on public.interests (onetsoc_code);

-- ============================================================
-- job_zones  (~920 rows, one per occupation)  — "how much education/prep?"
-- Job Zone is 1..5; the reference table explains each zone in plain English.
-- ============================================================
create table public.job_zone_reference (
  job_zone     integer primary key,        -- 1..5
  name         text,
  experience   text,
  education    text,
  job_training text,
  examples     text,
  svp_range    text
);
create table public.job_zones (
  onetsoc_code text primary key references public.occupations (onetsoc_code),
  job_zone     integer references public.job_zone_reference (job_zone)
);

-- ============================================================
-- related_occupations  (~18,500 rows)  — "careers like this one".
-- O*NET precomputes these, so no semantic matching needed. idx = rank order.
-- ============================================================
create table public.related_occupations (
  onetsoc_code         text not null references public.occupations (onetsoc_code),
  related_onetsoc_code text not null,
  related_title        text,
  relatedness_tier     text,               -- e.g. 'Primary-Short'
  idx                  integer,            -- rank (1 = most related)
  primary key (onetsoc_code, related_onetsoc_code)
);
create index related_occ_idx on public.related_occupations (onetsoc_code);

-- ============================================================
-- titles  (~8,200 rows)  — real-world job titles people actually type.
-- Maps 'RN', 'CEO', 'Staff Nurse' -> the official occupation. Improves matching.
-- ============================================================
create table public.titles (
  onetsoc_code   text not null references public.occupations (onetsoc_code),
  reported_title text not null
);
create index titles_occ_idx on public.titles (onetsoc_code);

-- ============================================================
-- Row-Level Security
-- This is PUBLIC, non-sensitive reference data (O*NET, CC BY 4.0) — unlike the
-- user-owned rows in Patiencents. So a world-readable SELECT policy is correct
-- here. (Recall the pentest: `using (true)` was a red flag on USER data; on
-- public reference data it's exactly right.) No INSERT/UPDATE/DELETE policies =
-- nobody can write through the anon/authenticated API; data only loads via import.
-- ============================================================
alter table public.occupations        enable row level security;
alter table public.tasks              enable row level security;
alter table public.skills             enable row level security;
alter table public.interests          enable row level security;
alter table public.job_zone_reference enable row level security;
alter table public.job_zones          enable row level security;
alter table public.related_occupations enable row level security;
alter table public.titles             enable row level security;

create policy "public read" on public.occupations        for select using (true);
create policy "public read" on public.tasks              for select using (true);
create policy "public read" on public.skills             for select using (true);
create policy "public read" on public.interests          for select using (true);
create policy "public read" on public.job_zone_reference for select using (true);
create policy "public read" on public.job_zones          for select using (true);
create policy "public read" on public.related_occupations for select using (true);
create policy "public read" on public.titles             for select using (true);
