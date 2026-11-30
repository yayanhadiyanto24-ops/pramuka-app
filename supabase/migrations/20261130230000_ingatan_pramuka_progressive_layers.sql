create or replace function public.ingatan_pramuka_start_round(p_level integer)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare
 v_uid uuid:=auth.uid(); v_highest integer; v_pairs integer; v_layers integer;
 v_symbols text[]:=array['TUNAS','LILIT','KOMPAS','TANDA','TONGKAT','KEMAH','PETA','APIUNGGUN','PELOPOR','SANGGA','AMBALAN','BANTARA','LAKSANA','GARUDA','PIONERING','MORSE','SEMAPHORE','P3K'];
 v_board jsonb; v_session uuid;
begin
 if v_uid is null then raise exception 'Silakan masuk ke akun RUANG TEGAK.'; end if;
 if not exists(select 1 from public.users where id_user=v_uid and role::text='peserta_didik' and status_akun::text='aktif') then raise exception 'Ingatan Pramuka hanya dapat dimainkan oleh akun Peserta Didik aktif.'; end if;
 perform public.ingatan_pramuka_init();
 select highest_level into v_highest from public.ingatan_pramuka_progress where user_id=v_uid for update;
 if p_level is null or p_level<1 or p_level>v_highest then raise exception 'Level ini belum terbuka.'; end if;
 v_pairs:=least(18,4+floor((p_level-1)::numeric/2)::integer);
 v_layers:=least(4,1+floor((p_level-1)::numeric/7)::integer);
 select jsonb_agg(jsonb_build_object('id','card-'||n,'symbol',symbol,'layer',case when v_layers=1 then 0 else floor((pair_no-1)::numeric/ceil(v_pairs::numeric/v_layers))::integer end) order by random()) into v_board
 from (
  select row_number() over(order by random()) as n, symbol, pair_no
  from (
   select symbol,row_number() over(order by random()) as pair_no
   from (select s as symbol from unnest(v_symbols) s order by random() limit v_pairs) chosen
  ) pairs cross join generate_series(1,2)
 ) deck;
 insert into public.ingatan_pramuka_round_sessions(user_id,level_no,board) values(v_uid,p_level,v_board) returning id into v_session;
 return jsonb_build_object('session_id',v_session,'level',p_level,'board',v_board,'pair_count',v_pairs,'layer_count',v_layers,'base_reward',100);
end; $$;
revoke all on function public.ingatan_pramuka_start_round(integer) from public,anon;
grant execute on function public.ingatan_pramuka_start_round(integer) to authenticated;