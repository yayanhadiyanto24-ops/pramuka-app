revoke all on function public.ingatan_pramuka_finish_round(integer,text,jsonb,integer) from public,anon,authenticated;
grant execute on function public.ingatan_pramuka_finish_round_v2(uuid,text,jsonb,jsonb,integer) to authenticated;
grant execute on function public.ingatan_pramuka_start_round(integer) to authenticated;