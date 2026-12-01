-- Grant scoped staff visibility to Ingatan Pramuka round results.
-- Participants retain the existing own-row policy.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.can_read_ingatan_result(p_owner uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    auth.uid() is not null
    and exists (
      select 1
      from public.users u
      where u.id_user = auth.uid()
        and u.status_akun::text = 'aktif'
        and (
          u.role::text = 'admin_utama'
          or (
            u.role::text = 'pembina'
            and exists (
              select 1
              from public.profil_pembina pb
              join public.profil_peserta_didik pp
                on pp.id_pangkalan = pb.id_pangkalan
              where pb.id_user = auth.uid()
                and pp.id_user = p_owner
            )
          )
        )
    );
$$;

revoke all on function private.can_read_ingatan_result(uuid) from public, anon;
grant execute on function private.can_read_ingatan_result(uuid) to authenticated;

drop policy if exists "Ingatan results staff scope read" on public.ingatan_pramuka_round_results;
create policy "Ingatan results staff scope read"
on public.ingatan_pramuka_round_results
for select
to authenticated
using (private.can_read_ingatan_result(user_id));
