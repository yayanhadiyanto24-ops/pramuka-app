create table if not exists public.ingatan_pramuka_round_sessions (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 level_no integer not null check(level_no >= 1),
 board jsonb not null,
 status text not null default 'active' check(status in ('active','completed')),
 started_at timestamptz not null default now(),
 completed_at timestamptz
);
create index if not exists ingatan_sessions_user_idx on public.ingatan_pramuka_round_sessions(user_id,started_at desc);
alter table public.ingatan_pramuka_round_results add column if not exists session_id uuid unique references public.ingatan_pramuka_round_sessions(id);
alter table public.ingatan_pramuka_round_sessions enable row level security;
drop policy if exists "Ingatan sessions own read" on public.ingatan_pramuka_round_sessions;
create policy "Ingatan sessions own read" on public.ingatan_pramuka_round_sessions for select to authenticated using(user_id=(select auth.uid()));
revoke all on public.ingatan_pramuka_round_sessions from anon,authenticated;
grant select on public.ingatan_pramuka_round_sessions to authenticated;

create or replace function public.ingatan_pramuka_start_round(p_level integer)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare
 v_uid uuid:=auth.uid(); v_highest integer; v_pairs integer;
 v_symbols text[]:=array['TUNAS','LILIT','KOMPAS','TANDA','TONGKAT','KEMAH','PETA','APIUNGGUN','PELOPOR','SANGGA','AMBALAN','BANTARA','LAKSANA','GARUDA','PIONERING','MORSE','SEMAPHORE','P3K'];
 v_board jsonb; v_session uuid;
begin
 if v_uid is null then raise exception 'Silakan masuk ke akun RUANG TEGAK.'; end if;
 if not exists(select 1 from public.users where id_user=v_uid and role::text='peserta_didik' and status_akun::text='aktif') then raise exception 'Ingatan Pramuka hanya dapat dimainkan oleh akun Peserta Didik aktif.'; end if;
 perform public.ingatan_pramuka_init();
 select highest_level into v_highest from public.ingatan_pramuka_progress where user_id=v_uid for update;
 if p_level is null or p_level<1 or p_level>v_highest then raise exception 'Level ini belum terbuka.'; end if;
 v_pairs:=least(18,4+floor((p_level-1)::numeric/2)::integer);
 select jsonb_agg(jsonb_build_object('id','card-'||n,'symbol',symbol) order by random()) into v_board
 from (
  select row_number() over(order by random()) as n, symbol
  from (select s as symbol from unnest(v_symbols) s order by random() limit v_pairs) chosen
  cross join generate_series(1,2)
 ) deck;
 insert into public.ingatan_pramuka_round_sessions(user_id,level_no,board) values(v_uid,p_level,v_board) returning id into v_session;
 return jsonb_build_object('session_id',v_session,'level',p_level,'board',v_board,'pair_count',v_pairs,'base_reward',100);
end; $$;

create or replace function public.ingatan_pramuka_finish_round_v2(
 p_session_id uuid,p_outcome text,p_helps_used jsonb default '[]'::jsonb,
 p_matched_card_ids jsonb default '[]'::jsonb,p_duration_seconds integer default 0
) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare
 v_uid uuid:=auth.uid(); v_session public.ingatan_pramuka_round_sessions%rowtype;
 v_existing public.ingatan_pramuka_round_results%rowtype; v_help jsonb;
 v_code text; v_qty integer; v_price integer; v_total integer:=0; v_net integer:=0;
 v_coins bigint; v_highest integer; v_streak integer; v_wins integer; v_losses integer;
 v_result uuid; v_board_ids jsonb; v_used_ids jsonb;
begin
 if v_uid is null then raise exception 'Sesi masuk tidak ditemukan.'; end if;
 if p_outcome not in ('win','loss') then raise exception 'Hasil putaran tidak valid.'; end if;
 if jsonb_typeof(p_helps_used)<>'array' or jsonb_typeof(p_matched_card_ids)<>'array' then raise exception 'Data putaran tidak valid.'; end if;
 perform public.ingatan_pramuka_init();
 select * into v_session from public.ingatan_pramuka_round_sessions where id=p_session_id and user_id=v_uid for update;
 if not found then raise exception 'Sesi permainan tidak ditemukan.'; end if;
 select * into v_existing from public.ingatan_pramuka_round_results where session_id=p_session_id;
 if found then
  select coins into v_coins from public.ingatan_pramuka_wallets where user_id=v_uid;
  select highest_level,current_streak into v_highest,v_streak from public.ingatan_pramuka_progress where user_id=v_uid;
  return jsonb_build_object('result_id',v_existing.id,'outcome',v_existing.outcome,'base_reward',v_existing.base_reward,'help_deduction',v_existing.help_deduction,'net_reward',v_existing.net_reward,'coins',v_coins,'highest_level',v_highest,'current_streak',v_streak,'already_recorded',true);
 end if;
 if v_session.status<>'active' then raise exception 'Putaran ini sudah ditutup.'; end if;
 select jsonb_agg(x->>'id' order by x->>'id') into v_board_ids from jsonb_array_elements(v_session.board) x;
 select jsonb_agg(value order by value) into v_used_ids from (select distinct value from jsonb_array_elements_text(p_matched_card_ids)) ids;
 if p_outcome='win' and v_used_ids is distinct from v_board_ids then raise exception 'Papan belum seluruhnya cocok. Hadiah belum dapat diberikan.'; end if;
 if p_outcome='loss' and jsonb_array_length(p_matched_card_ids)>jsonb_array_length(v_session.board) then raise exception 'Data kekalahan tidak valid.'; end if;
 for v_help in select value from jsonb_array_elements(p_helps_used) loop
  v_code:=v_help->>'code'; v_qty:=coalesce((v_help->>'quantity')::integer,0);
  v_price:=case v_code when 'shuffle' then 30 when 'undo' then 30 when 'hint' then 50 when 'reveal' then 70 else null end;
  if v_price is null or v_qty<1 or v_qty>20 then raise exception 'Rincian bantuan tidak valid.'; end if;
  if exists(select 1 from jsonb_array_elements(p_helps_used) x where x.value->>'code'=v_code group by x.value->>'code' having count(*)>1) then raise exception 'Jenis bantuan tercatat ganda.'; end if;
  if not exists(select 1 from public.ingatan_pramuka_inventory where user_id=v_uid and help_code=v_code and quantity>=v_qty) then raise exception 'Persediaan bantuan tidak mencukupi.'; end if;
  v_total:=v_total+(v_price*v_qty);
 end loop;
 if p_outcome='win' and v_total>100 then raise exception 'Bantuan melebihi hadiah putaran. Bantuan terakhir tidak boleh digunakan.'; end if;
 for v_help in select value from jsonb_array_elements(p_helps_used) loop
  v_code:=v_help->>'code'; v_qty:=(v_help->>'quantity')::integer;
  update public.ingatan_pramuka_inventory set quantity=quantity-v_qty,updated_at=now() where user_id=v_uid and help_code=v_code;
 end loop;
 select highest_level,current_streak,total_wins,total_losses into v_highest,v_streak,v_wins,v_losses from public.ingatan_pramuka_progress where user_id=v_uid for update;
 if p_outcome='win' then
  v_net:=greatest(0,100-v_total); v_highest:=greatest(v_highest,v_session.level_no+1);
  v_streak:=v_streak+1; v_wins:=v_wins+1;
  update public.ingatan_pramuka_wallets set coins=coins+v_net,updated_at=now() where user_id=v_uid returning coins into v_coins;
  update public.ingatan_pramuka_progress set highest_level=v_highest,current_streak=v_streak,best_streak=greatest(best_streak,v_streak),total_wins=v_wins,updated_at=now() where user_id=v_uid;
 else
  v_streak:=0; v_losses:=v_losses+1;
  select coins into v_coins from public.ingatan_pramuka_wallets where user_id=v_uid;
  update public.ingatan_pramuka_progress set current_streak=0,total_losses=v_losses,updated_at=now() where user_id=v_uid;
 end if;
 insert into public.ingatan_pramuka_round_results(user_id,session_id,level_no,outcome,base_reward,help_deduction,net_reward,helps_used,duration_seconds)
 values(v_uid,p_session_id,v_session.level_no,p_outcome,100,v_total,v_net,p_helps_used,greatest(0,least(coalesce(p_duration_seconds,0),7200))) returning id into v_result;
 update public.ingatan_pramuka_round_sessions set status='completed',completed_at=now() where id=p_session_id;
 return jsonb_build_object('result_id',v_result,'outcome',p_outcome,'base_reward',100,'help_deduction',v_total,'net_reward',v_net,'coins',v_coins,'highest_level',v_highest,'current_streak',v_streak,'already_recorded',false);
end; $$;
revoke all on function public.ingatan_pramuka_start_round(integer) from public,anon;
revoke all on function public.ingatan_pramuka_finish_round_v2(uuid,text,jsonb,jsonb,integer) from public,anon;
grant execute on function public.ingatan_pramuka_start_round(integer) to authenticated;
grant execute on function public.ingatan_pramuka_finish_round_v2(uuid,text,jsonb,jsonb,integer) to authenticated;
