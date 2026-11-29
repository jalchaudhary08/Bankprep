-- BankPrep Supabase foundation (run once in Supabase SQL Editor)
create extension if not exists pgcrypto;
create table if not exists public.profiles(
 id uuid primary key references auth.users(id) on delete cascade,
 display_name text,target_exam text,exam_date date,daily_minutes int not null default 120,
 xp int not null default 0,streak int not null default 0,last_active_date date,created_at timestamptz default now());
create table if not exists public.questions(
 id uuid primary key default gen_random_uuid(),exam_tags text[] not null default '{}',subject text not null,topic text,
 difficulty smallint default 2 check(difficulty between 1 and 3),question text not null,options jsonb not null,
 correct_index smallint not null check(correct_index between 0 and 4),explanation text,
 source text not null default 'original' check(source in('original','verified_pyq')),reviewed boolean not null default false,created_at timestamptz default now());
create table if not exists public.attempts(
 id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,
 question_id uuid not null references public.questions(id) on delete cascade,chosen_index smallint,is_correct boolean not null,
 time_ms int,test_id uuid,created_at timestamptz default now());
create index if not exists attempts_user_time on public.attempts(user_id,created_at desc);
create index if not exists attempts_user_q on public.attempts(user_id,question_id);
create table if not exists public.question_reports(
 id uuid primary key default gen_random_uuid(),user_id uuid references auth.users(id) on delete set null,
 question_id uuid references public.questions(id) on delete cascade,message text,created_at timestamptz default now());
create table if not exists public.daily_facts(
 id uuid primary key default gen_random_uuid(),fact_date date not null,category text,fact text not null,created_at timestamptz default now());
alter table public.profiles enable row level security;
alter table public.questions enable row level security;
alter table public.attempts enable row level security;
alter table public.question_reports enable row level security;
alter table public.daily_facts enable row level security;
drop policy if exists "profile read own" on public.profiles;
create policy "profile read own" on public.profiles for select using(auth.uid()=id);
drop policy if exists "profile insert own" on public.profiles;
create policy "profile insert own" on public.profiles for insert with check(auth.uid()=id);
drop policy if exists "profile update own" on public.profiles;
create policy "profile update own" on public.profiles for update using(auth.uid()=id) with check(auth.uid()=id);
drop policy if exists "questions read reviewed" on public.questions;
create policy "questions read reviewed" on public.questions for select using(reviewed=true);
drop policy if exists "facts read all" on public.daily_facts;
create policy "facts read all" on public.daily_facts for select using(true);
drop policy if exists "attempts read own" on public.attempts;
create policy "attempts read own" on public.attempts for select using(auth.uid()=user_id);
drop policy if exists "attempts insert own" on public.attempts;
create policy "attempts insert own" on public.attempts for insert with check(auth.uid()=user_id);
drop policy if exists "reports insert own" on public.question_reports;
create policy "reports insert own" on public.question_reports for insert with check(auth.uid()=user_id);
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into public.profiles(id,display_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name',split_part(new.email,'@',1)));return new;end;$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
create or replace view public.topic_accuracy with(security_invoker=true) as
select a.user_id,q.subject,q.topic,count(*) attempts,round(100.0*avg(a.is_correct::int),1) accuracy_pct,round(avg(a.time_ms)/1000.0,1) avg_sec
from public.attempts a join public.questions q on q.id=a.question_id group by a.user_id,q.subject,q.topic;
