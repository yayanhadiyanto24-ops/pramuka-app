-- Break the circular RLS dependency between Misi Sangga sessions, members and tasks.
create or replace function private.is_misi_sangga_member(p_session_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select auth.uid() is not null
     and exists (
       select 1
       from public.misi_sangga_members m
       where m.session_id = p_session_id
         and m.user_id = auth.uid()
     );
$function$;

revoke all on function private.is_misi_sangga_member(uuid) from public, anon, authenticated;
grant usage on schema private to authenticated;
revoke usage on schema private from anon;
grant execute on function private.is_misi_sangga_member(uuid) to authenticated;

drop policy if exists "misi sessions same team read" on public.misi_sangga_sessions;
create policy "misi sessions same team read"
on public.misi_sangga_sessions
for select to authenticated
using (
  exists (
    select 1 from public.profil_peserta_didik p
    where p.id_user = (select auth.uid())
      and p.status_keanggotaan = 'aktif'
      and p.id_pangkalan = misi_sangga_sessions.id_pangkalan
      and p.id_sangga = misi_sangga_sessions.id_sangga
  )
  or private.is_active_role('admin_utama')
  or exists (
    select 1
    from public.profil_pembina pb
    join public.users u on u.id_user = pb.id_user
    where pb.id_user = (select auth.uid())
      and u.status_akun = 'aktif'
      and pb.id_pangkalan = misi_sangga_sessions.id_pangkalan
  )
  or private.is_misi_sangga_member(misi_sangga_sessions.id)
);

drop policy if exists "misi team members close expedition" on public.misi_sangga_sessions;
create policy "misi team members close expedition"
on public.misi_sangga_sessions
for update to authenticated
using (private.is_misi_sangga_member(misi_sangga_sessions.id))
with check (
  status = 'completed'
  and private.is_misi_sangga_member(misi_sangga_sessions.id)
);

drop policy if exists "misi members same team read" on public.misi_sangga_members;
create policy "misi members same team read"
on public.misi_sangga_members
for select to authenticated
using (
  private.is_misi_sangga_member(misi_sangga_members.session_id)
  or exists (
    select 1
    from public.misi_sangga_sessions s
    join public.profil_peserta_didik p
      on p.id_pangkalan = s.id_pangkalan
     and p.id_sangga = s.id_sangga
    where s.id = misi_sangga_members.session_id
      and p.id_user = (select auth.uid())
      and p.status_keanggotaan = 'aktif'
  )
  or private.is_active_role('admin_utama')
);

drop policy if exists "misi tasks members read" on public.misi_sangga_tasks;
create policy "misi tasks members read"
on public.misi_sangga_tasks
for select to authenticated
using (
  private.is_misi_sangga_member(misi_sangga_tasks.session_id)
  or private.is_active_role('admin_utama')
);

drop policy if exists "misi tasks member claim answer" on public.misi_sangga_tasks;
create policy "misi tasks member claim answer"
on public.misi_sangga_tasks
for update to authenticated
using (
  private.is_misi_sangga_member(misi_sangga_tasks.session_id)
  and (assigned_user_id is null or assigned_user_id = (select auth.uid()))
)
with check (
  private.is_misi_sangga_member(misi_sangga_tasks.session_id)
  and assigned_user_id = (select auth.uid())
);

drop policy if exists "misi team members save result" on public.misi_sangga_team_results;
create policy "misi team members save result"
on public.misi_sangga_team_results
for insert to authenticated
with check (
  private.is_misi_sangga_member(misi_sangga_team_results.session_id)
  and exists (
    select 1 from public.misi_sangga_sessions s
    where s.id = misi_sangga_team_results.session_id
      and s.id_pangkalan = misi_sangga_team_results.id_pangkalan
      and s.id_sangga = misi_sangga_team_results.id_sangga
  )
);
