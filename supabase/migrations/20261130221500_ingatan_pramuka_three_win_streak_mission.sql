create or replace function public.ingatan_pramuka_award_streak_mission()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if new.current_streak is distinct from old.current_streak
    and new.current_streak > 0
    and mod(new.current_streak,3)=0 then
  insert into public.ingatan_pramuka_inventory(user_id,help_code,quantity)
  values(new.user_id,'hint',1)
  on conflict(user_id,help_code)
  do update set quantity=public.ingatan_pramuka_inventory.quantity+1,updated_at=now();
 end if;
 return new;
end; $$;
drop trigger if exists ingatan_pramuka_three_win_mission on public.ingatan_pramuka_progress;
create trigger ingatan_pramuka_three_win_mission
after update of current_streak on public.ingatan_pramuka_progress
for each row execute function public.ingatan_pramuka_award_streak_mission();
revoke all on function public.ingatan_pramuka_award_streak_mission() from public,anon,authenticated;