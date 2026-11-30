-- Semua sangga menjalani tantangan yang sama: 8 tantangan di masing-masing dari 5 pos.
create or replace function private.enforce_misi_sangga_fixed_challenge_count()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
 if new.tasks_per_post <> 8 or new.post_task_counts <> '[8,8,8,8,8]'::jsonb then
   raise exception 'Setiap ekspedisi Misi Sangga wajib memiliki tepat 8 tantangan pada setiap pos.';
 end if;
 return new;
end; $$;
revoke all on function private.enforce_misi_sangga_fixed_challenge_count() from public,anon,authenticated;
drop trigger if exists trg_misi_sangga_fixed_challenge_count on public.misi_sangga_sessions;
create trigger trg_misi_sangga_fixed_challenge_count before insert on public.misi_sangga_sessions
for each row execute function private.enforce_misi_sangga_fixed_challenge_count();

-- Nilai akhir dan nilai tiap pos dihitung ulang dari data tantangan yang tersimpan.
create or replace function private.calculate_misi_sangga_team_result()
returns trigger language plpgsql set search_path=public,pg_temp as $$
declare
 v_total integer; v_done integer; v_points integer; v_members integer;
 v_posts jsonb; v_member_names jsonb;
begin
 select count(*),count(*) filter(where status='completed'),
        coalesce(sum(points) filter(where status='completed'),0)
 into v_total,v_done,v_points
 from public.misi_sangga_tasks where session_id=new.session_id;
 select count(*) into v_members from public.misi_sangga_members where session_id=new.session_id;
 select coalesce(jsonb_agg(display_name order by joined_at),'[]'::jsonb)
 into v_member_names from public.misi_sangga_members where session_id=new.session_id;
 select jsonb_agg(jsonb_build_object(
   'post',p.n,
   'name',case p.n
     when 1 then 'Gerbang Penjelajahan'
     when 2 then 'Orientasi Medan'
     when 3 then 'Jembatan Keterampilan'
     when 4 then 'Rimba Kecakapan'
     else 'Puncak Pengabdian' end,
   'completed',coalesce(x.done,0),
   'total',8,
   'points',coalesce(x.points,0),
   'score',round(coalesce(x.points,0)::numeric/80*100)::integer
 ) order by p.n)
 into v_posts
 from generate_series(1,5) as p(n)
 left join lateral (
   select count(*) filter(where t.status='completed') as done,
          coalesce(sum(t.points) filter(where t.status='completed'),0) as points
   from public.misi_sangga_tasks t where t.session_id=new.session_id and t.post_no=p.n
 ) x on true;
 new.tasks_total:=40;
 new.tasks_completed:=v_done;
 new.member_count:=v_members;
 new.score:=round(v_points::numeric/400*100)::integer;
 new.summary:=jsonb_build_object('posts',coalesce(v_posts,'[]'::jsonb),'members',v_member_names);
 return new;
end; $$;
revoke all on function private.calculate_misi_sangga_team_result() from public,anon,authenticated;
drop trigger if exists trg_calculate_misi_sangga_team_result on public.misi_sangga_team_results;
create trigger trg_calculate_misi_sangga_team_result before insert on public.misi_sangga_team_results
for each row execute function private.calculate_misi_sangga_team_result();
