-- Perbaiki hak akses Data API untuk anggota Misi Sangga.
-- RLS tetap menjadi pengendali akses per sesi dan per anggota.
grant select, insert, update on table public.misi_sangga_tasks to authenticated;
revoke delete, references, trigger, truncate on table public.misi_sangga_tasks from authenticated;
