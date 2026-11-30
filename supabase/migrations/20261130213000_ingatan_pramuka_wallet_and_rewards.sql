-- Ingatan Pramuka: wallet and rewards are isolated from every other game.
create table if not exists public.ingatan_pramuka_wallets (
  user_id uuid primary key references auth.users(id) on delete cascade,
  coins bigint not null default 0 check (coins >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.ingatan_pramuka_inventory (
  user_id uuid not null references auth.users(id) on delete cascade,
  help_code text not null check (help_code in ('shuffle','undo','hint','reveal')),
  quantity integer not null default 0 check (quantity >= 0),
  updated_at timestamptz not null default now(),
  primary key(user_id,help_code)
);
create table if not exists public.ingatan_pramuka_progress (
  user_id uuid primary key references auth.users(id) on delete cascade,
  highest_level integer not null default 1 check (highest_level >= 1),
  current_streak integer not null default 0 check (current_streak >= 0),
  best_streak integer not null default 0 check (best_streak >= 0),
  total_wins integer not null default 0 check (total_wins >= 0),
  total_losses integer not null default 0 check (total_losses >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.ingatan_pramuka_round_results (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  level_no integer not null check (level_no >= 1),
  outcome text not null check (outcome in ('win','loss')),
  base_reward integer not null default 100 check (base_reward >= 0),
  help_deduction integer not null default 0 check (help_deduction >= 0),
  net_reward integer not null default 0 check (net_reward >= 0),
  helps_used jsonb not null default '[]'::jsonb,
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  completed_at timestamptz not null default now(),
  constraint ingatan_reward_consistency check (
    (outcome='win' and net_reward=greatest(0,base_reward-help_deduction))
    or (outcome='loss' and net_reward=0)
  )
);
create index if not exists ingatan_results_user_idx on public.ingatan_pramuka_round_results(user_id,completed_at desc);
alter table public.ingatan_pramuka_wallets enable row level security;
alter table public.ingatan_pramuka_inventory enable row level security;
alter table public.ingatan_pramuka_progress enable row level security;
alter table public.ingatan_pramuka_round_results enable row level security;
drop policy if exists "Ingatan wallet own read" on public.ingatan_pramuka_wallets;
create policy "Ingatan wallet own read" on public.ingatan_pramuka_wallets for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists "Ingatan inventory own read" on public.ingatan_pramuka_inventory;
create policy "Ingatan inventory own read" on public.ingatan_pramuka_inventory for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists "Ingatan progress own read" on public.ingatan_pramuka_progress;
create policy "Ingatan progress own read" on public.ingatan_pramuka_progress for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists "Ingatan results own read" on public.ingatan_pramuka_round_results;
create policy "Ingatan results own read" on public.ingatan_pramuka_round_results for select to authenticated using(user_id=(select auth.uid()));
revoke all on public.ingatan_pramuka_wallets,public.ingatan_pramuka_inventory,public.ingatan_pramuka_progress,public.ingatan_pramuka_round_results from anon,authenticated;
grant select on public.ingatan_pramuka_wallets,public.ingatan_pramuka_inventory,public.ingatan_pramuka_progress,public.ingatan_pramuka_round_results to authenticated;
create or replace function public.ingatan_pramuka_init()
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); v_wallet bigint; v_level integer;
begin
 if v_uid is null then raise exception 'Silakan masuk ke akun RUANG TEGAK.'; end if;
 if not exists(select 1 from public.users where id_user=v_uid and role::text='peserta_didik' and status_akun::text='aktif') then
   raise exception 'Ingatan Pramuka hanya dapat dimainkan oleh akun Peserta Didik aktif.';
 end if;
 insert into public.ingatan_pramuka_wallets(user_id) values(v_uid) on conflict(user_id) do nothing;
 insert into public.ingatan_pramuka_progress(user_id) values(v_uid) on conflict(user_id) do nothing;
 insert into public.ingatan_pramuka_inventory(user_id,help_code) values
  (v_uid,'shuffle'),(v_uid,'undo'),(v_uid,'hint'),(v_uid,'reveal')
 on conflict(user_id,help_code) do nothing;
 select coins into v_wallet from public.ingatan_pramuka_wallets where user_id=v_uid;
 select highest_level into v_level from public.ingatan_pramuka_progress where user_id=v_uid;
 return jsonb_build_object('coins',v_wallet,'highest_level',v_level);
end; $$;
create or replace function public.ingatan_pramuka_purchase_help(p_help_code text,p_quantity integer default 1)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); v_price integer; v_balance bigint;
begin
 if v_uid is null then raise exception 'Sesi masuk tidak ditemukan.'; end if;
 if not exists(select 1 from public.users where id_user=v_uid and role::text='peserta_didik' and status_akun::text='aktif') then raise exception 'Akun Peserta Didik tidak aktif.'; end if;
 if p_quantity is null or p_quantity not between 1 and 20 then raise exception 'Jumlah bantuan tidak valid.'; end if;
 v_price:=case p_help_code when 'shuffle' then 30 when 'undo' then 30 when 'hint' then 50 when 'reveal' then 70 else null end;
 if v_price is null then raise exception 'Jenis bantuan tidak dikenal.'; end if;
 perform public.ingatan_pramuka_init();
 select coins into v_balance from public.ingatan_pramuka_wallets where user_id=v_uid for update;
 if v_balance < v_price*p_quantity then raise exception 'Koin Ingatan Pramuka tidak mencukupi.'; end if;
 update public.ingatan_pramuka_wallets set coins=coins-v_price*p_quantity,updated_at=now() where user_id=v_uid;
 update public.ingatan_pramuka_inventory set quantity=quantity+p_quantity,updated_at=now() where user_id=v_uid and help_code=p_help_code;
 return jsonb_build_object('purchased',p_quantity,'price',v_price,'coins',v_balance-v_price*p_quantity);
end; $$;
create or replace function public.ingatan_pramuka_finish_round(
 p_level integer,p_outcome text,p_helps_used jsonb default '[]'::jsonb,p_duration_seconds integer default 0
) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); v_help jsonb; v_code text; v_qty integer; v_price integer; v_total integer:=0; v_base integer:=100; v_net integer:=0; v_coins bigint; v_highest integer; v_streak integer; v_wins integer; v_losses integer; v_result uuid;
begin
 if v_uid is null then raise exception 'Sesi masuk tidak ditemukan.'; end if;
 if not exists(select 1 from public.users where id_user=v_uid and role::text='peserta_didik' and status_akun::text='aktif') then raise exception 'Akun Peserta Didik tidak aktif.'; end if;
 if p_level is null or p_level<1 or p_level>100000 then raise exception 'Level tidak valid.'; end if;
 if p_outcome not in ('win','loss') then raise exception 'Hasil putaran tidak valid.'; end if;
 if jsonb_typeof(p_helps_used)<>'array' then raise exception 'Data bantuan tidak valid.'; end if;
 perform public.ingatan_pramuka_init();
 perform 1 from public.ingatan_pramuka_wallets where user_id=v_uid for update;
 select highest_level,current_streak,total_wins,total_losses into v_highest,v_streak,v_wins,v_losses from public.ingatan_pramuka_progress where user_id=v_uid for update;
 if p_level>v_highest then raise exception 'Level ini belum terbuka.'; end if;
 for v_help in select value from jsonb_array_elements(p_helps_used) loop
   v_code:=v_help->>'code';
   v_qty:=coalesce((v_help->>'quantity')::integer,0);
   v_price:=case v_code when 'shuffle' then 30 when 'undo' then 30 when 'hint' then 50 when 'reveal' then 70 else null end;
   if v_price is null or v_qty<1 or v_qty>20 then raise exception 'Rincian bantuan tidak valid.'; end if;
   if exists(select 1 from jsonb_array_elements(p_helps_used) x where x.value->>'code'=v_code group by x.value->>'code' having count(*)>1) then raise exception 'Jenis bantuan tercatat ganda.'; end if;
   if not exists(select 1 from public.ingatan_pramuka_inventory where user_id=v_uid and help_code=v_code and quantity>=v_qty) then raise exception 'Persediaan bantuan tidak mencukupi.'; end if;
   v_total:=v_total+(v_price*v_qty);
 end loop;
 if p_outcome='win' and v_total>v_base then raise exception 'Bantuan melebihi hadiah putaran. Bantuan terakhir tidak boleh digunakan.'; end if;
 for v_help in select value from jsonb_array_elements(p_helps_used) loop
   v_code:=v_help->>'code'; v_qty:=(v_help->>'quantity')::integer;
   update public.ingatan_pramuka_inventory set quantity=quantity-v_qty,updated_at=now() where user_id=v_uid and help_code=v_code;
 end loop;
 if p_outcome='win' then
   v_net:=greatest(0,v_base-v_total);
   v_highest:=greatest(v_highest,p_level+1);
   v_streak:=v_streak+1; v_wins:=v_wins+1;
   update public.ingatan_pramuka_wallets set coins=coins+v_net,updated_at=now() where user_id=v_uid returning coins into v_coins;
   update public.ingatan_pramuka_progress set highest_level=v_highest,current_streak=v_streak,best_streak=greatest(best_streak,v_streak),total_wins=v_wins,updated_at=now() where user_id=v_uid;
 else
   v_streak:=0; v_losses:=v_losses+1;
   select coins into v_coins from public.ingatan_pramuka_wallets where user_id=v_uid;
   update public.ingatan_pramuka_progress set current_streak=0,total_losses=v_losses,updated_at=now() where user_id=v_uid;
 end if;
 insert into public.ingatan_pramuka_round_results(user_id,level_no,outcome,base_reward,help_deduction,net_reward,helps_used,duration_seconds)
 values(v_uid,p_level,p_outcome,v_base,v_total,v_net,p_helps_used,greatest(0,least(coalesce(p_duration_seconds,0),7200))) returning id into v_result;
 return jsonb_build_object('result_id',v_result,'outcome',p_outcome,'base_reward',v_base,'help_deduction',v_total,'net_reward',v_net,'coins',v_coins,'highest_level',v_highest,'current_streak',v_streak);
end; $$;
revoke all on function public.ingatan_pramuka_init() from public,anon;
revoke all on function public.ingatan_pramuka_purchase_help(text,integer) from public,anon;
revoke all on function public.ingatan_pramuka_finish_round(integer,text,jsonb,integer) from public,anon;
grant execute on function public.ingatan_pramuka_init() to authenticated;
grant execute on function public.ingatan_pramuka_purchase_help(text,integer) to authenticated;
grant execute on function public.ingatan_pramuka_finish_round(integer,text,jsonb,integer) to authenticated;
