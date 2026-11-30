-- Misi Sangga: ekspedisi kolaboratif lintas perangkat, dengan progres dan hasil atas nama sangga.
create table if not exists public.misi_sangga_sessions (
 id uuid primary key default gen_random_uuid(),
 id_pangkalan bigint not null references public.pangkalan(id_pangkalan) on delete cascade,
 id_sangga bigint not null references public.pangkalan_sangga(id_sangga) on delete cascade,
 sangga_name text not null,
 created_by uuid not null references auth.users(id) on delete restrict,
 status text not null default 'active' check (status in ('active','completed','cancelled')),
 tasks_per_post integer not null default 4 check (tasks_per_post between 1 and 8),
 post_task_counts jsonb not null default '[4,4,4,4,4]'::jsonb,
 created_at timestamptz not null default now(),
 completed_at timestamptz
);
create unique index if not exists misi_sangga_one_active_per_team on public.misi_sangga_sessions(id_pangkalan,id_sangga) where status='active';
create index if not exists misi_sangga_sessions_created_idx on public.misi_sangga_sessions(created_at desc);

create table if not exists public.misi_sangga_members (
 id uuid primary key default gen_random_uuid(),
 session_id uuid not null references public.misi_sangga_sessions(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 display_name text not null default 'Anggota sangga',
 joined_at timestamptz not null default now(),
 last_seen_at timestamptz not null default now(),
 unique(session_id,user_id)
);
create index if not exists misi_sangga_members_user_idx on public.misi_sangga_members(user_id,session_id);

create table if not exists public.misi_sangga_tasks (
 id uuid primary key default gen_random_uuid(),
 session_id uuid not null references public.misi_sangga_sessions(id) on delete cascade,
 post_no integer not null check(post_no between 1 and 5),
 task_no integer not null check(task_no between 1 and 8),
 category text not null,
 title text not null,
 prompt text not null,
 visual text not null default '',
 options jsonb not null default '[]'::jsonb,
 answer_key text not null,
 explanation text not null default '',
 assigned_user_id uuid references auth.users(id) on delete set null,
 answer text,
 status text not null default 'available' check(status in ('available','claimed','completed')),
 points integer not null default 0 check(points between 0 and 10),
 completed_at timestamptz,
 unique(session_id,post_no,task_no)
);
create index if not exists misi_sangga_tasks_session_idx on public.misi_sangga_tasks(session_id,post_no,task_no);

create table if not exists public.misi_sangga_team_results (
 id uuid primary key default gen_random_uuid(),
 session_id uuid not null unique references public.misi_sangga_sessions(id) on delete cascade,
 id_pangkalan bigint not null references public.pangkalan(id_pangkalan) on delete cascade,
 id_sangga bigint not null references public.pangkalan_sangga(id_sangga) on delete cascade,
 sangga_name text not null,
 score integer not null default 0,
 tasks_completed integer not null default 0,
 tasks_total integer not null default 0,
 member_count integer not null default 1,
 summary jsonb not null default '{}'::jsonb,
 completed_at timestamptz not null default now()
);

create schema if not exists private;
revoke all on schema private from public,anon,authenticated;
create or replace function private.enforce_misi_sangga_member_limit()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare v_count integer;
begin
 perform pg_advisory_xact_lock(hashtextextended(new.session_id::text,0));
 select count(*) into v_count from public.misi_sangga_members where session_id=new.session_id;
 if v_count >= 8 then raise exception 'Satu sangga maksimal 8 anggota dalam satu misi.'; end if;
 return new;
end; $$;
revoke all on function private.enforce_misi_sangga_member_limit() from public,anon,authenticated;
drop trigger if exists trg_misi_sangga_member_limit on public.misi_sangga_members;
create trigger trg_misi_sangga_member_limit before insert on public.misi_sangga_members for each row execute function private.enforce_misi_sangga_member_limit();

alter table public.misi_sangga_sessions enable row level security;
alter table public.misi_sangga_members enable row level security;
alter table public.misi_sangga_tasks enable row level security;
alter table public.misi_sangga_team_results enable row level security;

create policy "misi sessions same team read" on public.misi_sangga_sessions for select to authenticated using (
 exists(select 1 from public.profil_peserta_didik p where p.id_user=(select auth.uid()) and p.status_keanggotaan='aktif' and p.id_pangkalan=misi_sangga_sessions.id_pangkalan and p.id_sangga=misi_sangga_sessions.id_sangga)
 or exists(select 1 from public.users u where u.id_user=(select auth.uid()) and u.status_akun='aktif' and u.role='admin_utama')
 or exists(select 1 from public.profil_pembina pb join public.users u on u.id_user=pb.id_user where pb.id_user=(select auth.uid()) and u.status_akun='aktif' and pb.id_pangkalan=misi_sangga_sessions.id_pangkalan)
);
create policy "misi sessions create own team" on public.misi_sangga_sessions for insert to authenticated with check (
 created_by=(select auth.uid()) and exists(select 1 from public.profil_peserta_didik p where p.id_user=(select auth.uid()) and p.status_keanggotaan='aktif' and p.id_pangkalan=misi_sangga_sessions.id_pangkalan and p.id_sangga=misi_sangga_sessions.id_sangga)
);
create policy "misi sessions creator update" on public.misi_sangga_sessions for update to authenticated using (
 created_by=(select auth.uid()) and exists(select 1 from public.profil_peserta_didik p where p.id_user=(select auth.uid()) and p.id_pangkalan=misi_sangga_sessions.id_pangkalan and p.id_sangga=misi_sangga_sessions.id_sangga)
) with check(created_by=(select auth.uid()));

create policy "misi members same team read" on public.misi_sangga_members for select to authenticated using (
 exists(select 1 from public.misi_sangga_sessions s join public.profil_peserta_didik p on p.id_pangkalan=s.id_pangkalan and p.id_sangga=s.id_sangga where s.id=misi_sangga_members.session_id and p.id_user=(select auth.uid()) and p.status_keanggotaan='aktif')
 or exists(select 1 from public.users u where u.id_user=(select auth.uid()) and u.status_akun='aktif' and u.role='admin_utama')
);
create policy "misi members join own team" on public.misi_sangga_members for insert to authenticated with check (
 user_id=(select auth.uid()) and exists(select 1 from public.misi_sangga_sessions s join public.profil_peserta_didik p on p.id_pangkalan=s.id_pangkalan and p.id_sangga=s.id_sangga where s.id=misi_sangga_members.session_id and s.status='active' and p.id_user=(select auth.uid()) and p.status_keanggotaan='aktif')
);
create policy "misi members heartbeat own" on public.misi_sangga_members for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));

create policy "misi tasks members read" on public.misi_sangga_tasks for select to authenticated using (
 exists(select 1 from public.misi_sangga_members m where m.session_id=misi_sangga_tasks.session_id and m.user_id=(select auth.uid()))
 or exists(select 1 from public.users u where u.id_user=(select auth.uid()) and u.status_akun='aktif' and u.role='admin_utama')
);
create policy "misi tasks creator seed" on public.misi_sangga_tasks for insert to authenticated with check (
 exists(select 1 from public.misi_sangga_sessions s where s.id=misi_sangga_tasks.session_id and s.created_by=(select auth.uid()))
);
create policy "misi tasks member claim answer" on public.misi_sangga_tasks for update to authenticated using (
 exists(select 1 from public.misi_sangga_members m where m.session_id=misi_sangga_tasks.session_id and m.user_id=(select auth.uid()))
 and (assigned_user_id is null or assigned_user_id=(select auth.uid()))
) with check (
 exists(select 1 from public.misi_sangga_members m where m.session_id=misi_sangga_tasks.session_id and m.user_id=(select auth.uid()))
 and assigned_user_id=(select auth.uid())
);

create policy "misi results same team read" on public.misi_sangga_team_results for select to authenticated using (
 exists(select 1 from public.profil_peserta_didik p where p.id_user=(select auth.uid()) and p.id_pangkalan=misi_sangga_team_results.id_pangkalan and p.id_sangga=misi_sangga_team_results.id_sangga)
 or exists(select 1 from public.users u where u.id_user=(select auth.uid()) and u.status_akun='aktif' and u.role='admin_utama')
 or exists(select 1 from public.profil_pembina pb join public.users u on u.id_user=pb.id_user where pb.id_user=(select auth.uid()) and u.status_akun='aktif' and pb.id_pangkalan=misi_sangga_team_results.id_pangkalan)
);
create policy "misi results creator insert" on public.misi_sangga_team_results for insert to authenticated with check (
 exists(select 1 from public.misi_sangga_sessions s where s.id=misi_sangga_team_results.session_id and s.created_by=(select auth.uid()) and s.id_pangkalan=misi_sangga_team_results.id_pangkalan and s.id_sangga=misi_sangga_team_results.id_sangga)
);
grant select,insert,update on public.misi_sangga_sessions,public.misi_sangga_members,public.misi_sangga_tasks to authenticated;
grant select,insert on public.misi_sangga_team_results to authenticated;
revoke all on public.misi_sangga_sessions,public.misi_sangga_members,public.misi_sangga_tasks,public.misi_sangga_team_results from anon;
