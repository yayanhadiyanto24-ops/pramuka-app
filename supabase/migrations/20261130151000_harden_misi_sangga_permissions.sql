-- Harden collaborative Misi Sangga: immutable team identity, task ownership, private answer keys, server-side score.
drop policy if exists "misi members heartbeat own" on public.misi_sangga_members;
revoke update on public.misi_sangga_members from authenticated;
grant select,insert on public.misi_sangga_members to authenticated;

revoke update on public.misi_sangga_sessions from authenticated;
grant update(status,completed_at) on public.misi_sangga_sessions to authenticated;
drop policy if exists "misi sessions creator update" on public.misi_sangga_sessions;
create policy "misi sessions creator update" on public.misi_sangga_sessions for update to authenticated
using (created_by=(select auth.uid()) and exists(select 1 from public.profil_peserta_didik p where p.id_user=(select auth.uid()) and p.id_pangkalan=misi_sangga_sessions.id_pangkalan and p.id_sangga=misi_sangga_sessions.id_sangga))
with check (created_by=(select auth.uid()) and exists(select 1 from public.profil_peserta_didik p where p.id_user=(select auth.uid()) and p.id_pangkalan=misi_sangga_sessions.id_pangkalan and p.id_sangga=misi_sangga_sessions.id_sangga));

revoke update on public.misi_sangga_tasks from authenticated;
grant update(assigned_user_id,status,answer,completed_at) on public.misi_sangga_tasks to authenticated;
revoke select on public.misi_sangga_tasks from authenticated;
grant select(id,session_id,post_no,task_no,category,title,prompt,visual,options,explanation,assigned_user_id,answer,status,points,completed_at) on public.misi_sangga_tasks to authenticated;

create or replace function private.enforce_misi_sangga_task_transition()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
 if old.status='completed' then raise exception 'Tantangan yang sudah selesai tidak dapat diubah.'; end if;
 if old.status='available' then
   if new.status<>'claimed' or new.assigned_user_id is distinct from auth.uid() or old.assigned_user_id is not null then
     raise exception 'Tantangan hanya dapat diambil satu anggota pada satu waktu.';
   end if;
 elsif old.status='claimed' then
   if old.assigned_user_id is distinct from auth.uid() or new.assigned_user_id is distinct from auth.uid() or new.status<>'completed' or nullif(trim(new.answer),'') is null then
     raise exception 'Hanya anggota pemegang tugas yang dapat mengirim jawaban.';
   end if;
   new.points := case when new.answer = old.answer_key then 10 else 4 end;
   new.completed_at := coalesce(new.completed_at,now());
 end if;
 return new;
end; $$;
revoke all on function private.enforce_misi_sangga_task_transition() from public,anon,authenticated;
drop trigger if exists trg_misi_sangga_task_transition on public.misi_sangga_tasks;
create trigger trg_misi_sangga_task_transition before update on public.misi_sangga_tasks for each row execute function private.enforce_misi_sangga_task_transition();

create or replace function private.calculate_misi_sangga_team_result()
returns trigger language plpgsql set search_path=public,pg_temp as $$
declare v_total integer; v_done integer; v_points integer; v_members integer;
begin
 select count(*),count(*) filter(where status='completed'),coalesce(sum(points) filter(where status='completed'),0)
 into v_total,v_done,v_points from public.misi_sangga_tasks where session_id=new.session_id;
 select count(*) into v_members from public.misi_sangga_members where session_id=new.session_id;
 new.tasks_total:=v_total;
 new.tasks_completed:=v_done;
 new.member_count:=v_members;
 new.score:=case when v_total=0 then 0 else round((v_points::numeric/(v_total*10))*100)::integer end;
 return new;
end; $$;
revoke all on function private.calculate_misi_sangga_team_result() from public,anon,authenticated;
drop trigger if exists trg_calculate_misi_sangga_team_result on public.misi_sangga_team_results;
create trigger trg_calculate_misi_sangga_team_result before insert on public.misi_sangga_team_results for each row execute function private.calculate_misi_sangga_team_result();

-- Any current team member may end the shared expedition and persist its team result.
drop policy if exists "misi sessions creator update" on public.misi_sangga_sessions;
create policy "misi team members close expedition" on public.misi_sangga_sessions for update to authenticated
using (exists(select 1 from public.misi_sangga_members m where m.session_id=misi_sangga_sessions.id and m.user_id=(select auth.uid())))
with check (status='completed' and exists(select 1 from public.misi_sangga_members m where m.session_id=misi_sangga_sessions.id and m.user_id=(select auth.uid())));
drop policy if exists "misi results creator insert" on public.misi_sangga_team_results;
create policy "misi team members save result" on public.misi_sangga_team_results for insert to authenticated
with check (exists(select 1 from public.misi_sangga_members m where m.session_id=misi_sangga_team_results.session_id and m.user_id=(select auth.uid()))
 and exists(select 1 from public.misi_sangga_sessions s where s.id=misi_sangga_team_results.session_id and s.id_pangkalan=misi_sangga_team_results.id_pangkalan and s.id_sangga=misi_sangga_team_results.id_sangga));
