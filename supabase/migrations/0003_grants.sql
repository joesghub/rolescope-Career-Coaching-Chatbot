-- Rolescope — grant read access to the API roles
-- Run this in the Supabase SQL Editor.
--
-- Postgres has TWO access gates on a table:
--   1. table GRANT  — may this role touch the table at all?   (this file)
--   2. RLS policy   — which rows may it see?                   (0001_init_schema.sql)
--
-- RLS only runs AFTER the role clears the GRANT. Tables made in the dashboard
-- Table Editor get these grants automatically; tables made with raw `create table`
-- (like ours) do NOT, which is why anon hit "permission denied" (code 42501).
--
-- These are READ-only grants on public reference data. No insert/update/delete,
-- and RLS (public-read policies) still governs the rows — correct for O*NET.

grant usage  on schema public             to anon, authenticated;
grant select on all tables in schema public to anon, authenticated;
