-- Standardize Adu Cerdas on five answer choices (A-E).
-- Existing active question rows are updated separately in the production seed data.
alter table public.adu_cerdas_questions
  add constraint adu_cerdas_questions_options_check
    check (jsonb_typeof(options) = 'array' and jsonb_array_length(options) = 5),
  add constraint adu_cerdas_questions_correct_index_check
    check (correct_index >= 0 and correct_index <= 4);

create or replace function private.adu_cerdas_vote(p_match_id uuid, p_option_index smallint)
returns jsonb language plpgsql security definer
set search_path to 'public','private','pg_temp'
as $function$
declare v_uid uuid:=auth.uid(); v_match public.adu_cerdas_matches%rowtype; v_team uuid;
begin
 if p_option_index not between 0 and 4 then raise exception 'Pilihan tidak valid.'; end if;
 select * into v_match from public.adu_cerdas_matches where id=p_match_id for update;
 if not found or v_match.status<>'berjalan' or now()>v_match.question_started_at+interval '45 seconds' then raise exception 'Waktu voting sudah habis atau pertandingan tidak aktif.'; end if;
 select team_id into v_team from public.adu_cerdas_match_players where match_id=p_match_id and user_id=v_uid;
 if v_team is null then raise exception 'Anda bukan anggota pertandingan.'; end if;
 if exists(select 1 from public.adu_cerdas_match_answers where match_id=p_match_id and question_no=v_match.current_question and team_id=v_team) then raise exception 'Kapten sudah mengunci jawaban sangga.'; end if;
 insert into public.adu_cerdas_match_votes(match_id,question_no,team_id,user_id,option_index) values(p_match_id,v_match.current_question,v_team,v_uid,p_option_index)
 on conflict(match_id,question_no,user_id) do update set option_index=excluded.option_index,updated_at=now();
 return jsonb_build_object('saved',true,'question_no',v_match.current_question);
end $function$;

create or replace function private.adu_cerdas_submit_final(p_match_id uuid, p_option_index smallint default null)
returns jsonb language plpgsql security definer
set search_path to 'public','private','pg_temp'
as $function$
declare v_uid uuid:=auth.uid(); v_match public.adu_cerdas_matches%rowtype; v_team public.adu_cerdas_match_teams%rowtype; v_qid uuid; v_correct smallint; v_ok boolean; v_count integer; v_next integer;
begin
 select * into v_match from public.adu_cerdas_matches where id=p_match_id for update;
 if not found or v_match.status<>'berjalan' then raise exception 'Pertandingan tidak sedang berjalan.'; end if;
 select * into v_team from public.adu_cerdas_match_teams where match_id=p_match_id and captain_user_id=v_uid;
 if not found then raise exception 'Hanya kapten sangga yang dapat mengirim jawaban final.'; end if;
 if p_option_index is not null and p_option_index not between 0 and 4 then raise exception 'Pilihan final tidak valid.'; end if;
 if now()>v_match.question_started_at+interval '45 seconds' and p_option_index is not null then raise exception 'Waktu 45 detik sudah habis. Kirim jawaban kosong untuk melewati soal.'; end if;
 if exists(select 1 from public.adu_cerdas_match_answers where match_id=p_match_id and question_no=v_match.current_question and team_id=v_team.id) then raise exception 'Jawaban final sangga sudah dikunci.'; end if;
 v_qid:=v_match.question_ids[v_match.current_question];
 select correct_index into v_correct from public.adu_cerdas_questions where id=v_qid;
 v_ok:=p_option_index is not null and p_option_index=v_correct;
 insert into public.adu_cerdas_match_answers(match_id,question_no,team_id,captain_user_id,option_index,is_correct) values(p_match_id,v_match.current_question,v_team.id,v_uid,p_option_index,v_ok);
 select count(*) into v_count from public.adu_cerdas_match_answers where match_id=p_match_id and question_no=v_match.current_question;
 if v_count=2 then
  if v_match.current_question=20 then
   update public.adu_cerdas_matches set status='selesai',completed_at=now() where id=p_match_id;
   insert into public.adu_cerdas_match_results(match_id,team_id,id_pangkalan,team_name,score,correct_count,participant_count)
   select p_match_id,t.id,v_match.id_pangkalan,t.team_name,count(a.id) filter(where a.is_correct)*100,count(a.id) filter(where a.is_correct),(select count(*) from public.adu_cerdas_match_players p where p.team_id=t.id)
   from public.adu_cerdas_match_teams t left join public.adu_cerdas_match_answers a on a.match_id=p_match_id and a.team_id=t.id where t.match_id=p_match_id group by t.id,t.team_name;
  else
   v_next:=v_match.current_question+1;
   update public.adu_cerdas_matches set current_question=v_next,question_started_at=now() where id=p_match_id;
  end if;
 end if;
 return jsonb_build_object('submitted',true,'correct',v_ok,'waiting_for_opponent',(v_count<2),'completed',(v_match.current_question=20 and v_count=2));
end $function$;

create or replace function private.adu_cerdas_submit_individual(p_session_id uuid, p_answers jsonb, p_duration_seconds integer default null)
returns jsonb language plpgsql security definer
set search_path to 'public','private','pg_temp'
as $function$
declare v_uid uuid:=auth.uid(); v_session public.adu_cerdas_sessions%rowtype; v_correct integer; v_result uuid;
begin
 if v_uid is null then raise exception 'Sesi masuk tidak ditemukan.'; end if;
 if not exists(select 1 from public.users where id_user=v_uid and role::text='peserta_didik' and status_akun::text='aktif') then raise exception 'Akun Peserta Didik tidak aktif.'; end if;
 select * into v_session from public.adu_cerdas_sessions where id=p_session_id and student_user_id=v_uid for update;
 if not found then raise exception 'Sesi permainan tidak ditemukan.'; end if;
 if v_session.status<>'berjalan' then raise exception 'Permainan ini sudah diselesaikan.'; end if;
 if jsonb_typeof(p_answers)<>'array' then raise exception 'Format jawaban tidak valid.'; end if;
 if exists(select 1 from jsonb_array_elements(p_answers) a(value) where a.value<>'null'::jsonb group by a.value->>'question_id' having count(*)>1) then raise exception 'Terdapat jawaban ganda untuk satu soal.'; end if;
 if exists(select 1 from jsonb_array_elements(p_answers) a(value) where a.value<>'null'::jsonb and a.value ? 'option_index' and ((a.value->>'option_index') !~ '^[0-4]$')) then raise exception 'Pilihan jawaban tidak valid.'; end if;
 select count(*) into v_correct from unnest(v_session.question_ids) as selected(question_id)
 join public.adu_cerdas_questions q on q.id=selected.question_id
 join lateral (select (a.value->>'option_index')::smallint as option_index from jsonb_array_elements(p_answers) a(value) where a.value<>'null'::jsonb and a.value->>'question_id'=selected.question_id::text limit 1) submitted on true
 where q.correct_index=submitted.option_index;
 update public.adu_cerdas_sessions set status='selesai',completed_at=now() where id=p_session_id;
 insert into public.adu_cerdas_results(session_id,student_user_id,id_pangkalan,mode,questions_total,correct_count,score,accuracy_percent,duration_seconds)
 values(p_session_id,v_uid,v_session.id_pangkalan,'individu',20,v_correct,v_correct*100,v_correct*5,greatest(0,least(coalesce(p_duration_seconds,0),7200))) returning id into v_result;
 return jsonb_build_object('result_id',v_result,'correct_count',v_correct,'score',v_correct*100,'accuracy_percent',v_correct*5,'questions_total',20);
end $function$;
