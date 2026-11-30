create table if not exists public.tts_pramuka_results (
  id uuid primary key default gen_random_uuid(),
  student_user_id uuid not null references auth.users(id) on delete cascade,
  id_pangkalan bigint not null references public.pangkalan(id_pangkalan) on delete restrict,
  id_sangga bigint references public.pangkalan_sangga(id_sangga) on delete set null,
  level_name text not null check (level_name in ('Tamu','Calon','Bantara','Laksana','Garuda')),
  level_order smallint not null check (level_order between 1 and 5),
  score integer not null check (score between 0 and 1000),
  correct_words smallint not null check (correct_words >= 0),
  total_words smallint not null check (total_words between 1 and 40),
  duration_seconds integer not null check (duration_seconds >= 0),
  answers jsonb not null default '[]'::jsonb,
  completed_at timestamptz not null default now(),
  constraint tts_pramuka_results_level_consistency check (
    (level_order = 1 and level_name = 'Tamu') or
    (level_order = 2 and level_name = 'Calon') or
    (level_order = 3 and level_name = 'Bantara') or
    (level_order = 4 and level_name = 'Laksana') or
    (level_order = 5 and level_name = 'Garuda')
  )
);

create index if not exists tts_pramuka_results_student_completed_idx
  on public.tts_pramuka_results (student_user_id, completed_at desc);
create index if not exists tts_pramuka_results_pangkalan_completed_idx
  on public.tts_pramuka_results (id_pangkalan, completed_at desc);
create index if not exists tts_pramuka_results_sangga_idx
  on public.tts_pramuka_results (id_sangga);

alter table public.tts_pramuka_results enable row level security;

drop policy if exists "TTS hasil dapat dilihat sesuai lingkup akun" on public.tts_pramuka_results;
create policy "TTS hasil dapat dilihat sesuai lingkup akun"
on public.tts_pramuka_results
for select
to authenticated
using (
  student_user_id = (select auth.uid())
  or (select private.can_review_student(tts_pramuka_results.student_user_id))
  or (select private.is_active_role('admin_utama'::text))
);

drop policy if exists "Peserta aktif hanya menyimpan hasil TTS sendiri" on public.tts_pramuka_results;
create policy "Peserta aktif hanya menyimpan hasil TTS sendiri"
on public.tts_pramuka_results
for insert
to authenticated
with check (
  student_user_id = (select auth.uid())
  and exists (
    select 1 from public.users u
    where u.id_user = (select auth.uid())
      and u.role::text = 'peserta_didik'
      and u.status_akun::text = 'aktif'
  )
  and exists (
    select 1 from public.profil_peserta_didik pd
    where pd.id_user = (select auth.uid())
      and pd.id_pangkalan = tts_pramuka_results.id_pangkalan
      and pd.id_sangga = tts_pramuka_results.id_sangga
      and pd.status_keanggotaan = 'aktif'
  )
);

grant select, insert on public.tts_pramuka_results to authenticated;
revoke all on public.tts_pramuka_results from anon;
