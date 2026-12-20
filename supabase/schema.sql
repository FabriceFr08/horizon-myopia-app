-- Horizon — Mode Recherche : schéma Supabase.
-- À exécuter dans l'éditeur SQL du projet Supabase de l'étude.
--
-- Principe : l'application (clé publique « anon ») peut seulement AJOUTER des
-- lignes. Elle ne peut ni lire, ni modifier, ni supprimer, sauf le retrait
-- d'un participant via la fonction withdraw_participant.
-- Les chercheurs lisent les données avec la clé de service, côté serveur.

create table if not exists public.participants (
  participant_id  uuid primary key,
  enrolled_on     date not null,
  age_group       text not null,
  parents_myopic  text not null,
  sibling_myopic  boolean not null,
  correction      text not null,
  progression     text not null,
  last_eye_exam   text not null,
  app_version     text,
  received_at     timestamptz not null default now()
);

create table if not exists public.daily_aggregates (
  participant_id        uuid not null
                        references public.participants (participant_id) on delete cascade,
  day                   date not null,
  outdoor_minutes       integer,
  avg_distance_cm       real,
  pauses_done           integer,
  screen_minutes        integer,
  night_screen_minutes  integer,
  study_lux             real,
  scroll_events         integer,
  scroll_active_minutes integer,
  scroll_bursts         integer,
  received_at           timestamptz not null default now(),
  primary key (participant_id, day)
);

alter table public.participants     enable row level security;
alter table public.daily_aggregates enable row level security;

drop policy if exists "app can enroll" on public.participants;
create policy "app can enroll" on public.participants
  for insert to anon with check (true);

drop policy if exists "app can send days" on public.daily_aggregates;
create policy "app can send days" on public.daily_aggregates
  for insert to anon with check (day <= current_date);
-- (La clé étrangère garantit que le participant existe.)

-- Retrait : supprime le participant et, en cascade, toutes ses journées.
create or replace function public.withdraw_participant(pid uuid)
returns void
language sql
security definer
set search_path = public
as $$
  delete from public.participants where participant_id = pid;
$$;

revoke all on function public.withdraw_participant(uuid) from public;
grant execute on function public.withdraw_participant(uuid) to anon;
