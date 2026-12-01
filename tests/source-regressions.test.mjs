import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
import vm from 'node:vm';

const read = (file) => fs.readFileSync(new URL('../' + file, import.meta.url), 'utf8');

test('Form login Belajar mempertahankan autofill Android', () => {
  const html = read('belajar.html');
  assert.match(html, /id="email" name="email" type="email"[^>]*autocomplete="username"/);
  assert.match(html, /id="password" name="password" type="password"[^>]*autocomplete="current-password"/);
  assert.match(html, /\$\('email'\)\.value=emailValue/);
  assert.match(html, /\$\('password'\)\.value=passwordValue/);
});

test('Subtitle progres pribadi berada pada baris kedua', () => {
  const source = read('belajar.html');
  assert.ok(source.includes('<span class="role-subtitle-line">Ruang Peserta Didik · Materi umum · Pembelajaran SKU</span><span class="role-subtitle-line">Progres pribadi</span>'));
});

test('Memilih halaman Peserta Didik/Pembina tidak mereset formulir', () => {
  const html = read('index.html');
  const start = html.indexOf('function switchTab(role)');
  const end = html.indexOf("let loadedPangkalanKey", start);
  assert.ok(start >= 0 && end > start, 'switchTab harus ditemukan');
  const handler = html.slice(start, end);
  assert.doesNotMatch(handler, /\.reset\s*\(/);
  assert.doesNotMatch(handler, /\.value\s*=\s*['"]['"]/);
  assert.match(handler, /activeRegistrationRole === 'peserta' && role === 'pembina'/);
  assert.match(handler, /activeRegistrationRole === 'pembina' && role === 'peserta'/);
  assert.match(handler, /if \(fromEmail && toEmail && !toEmail\.value\) toEmail\.value = fromEmail\.value/);
  assert.match(handler, /if \(fromPassword && toPassword && !toPassword\.value\) toPassword\.value = fromPassword\.value/);
  assert.match(handler, /activeRegistrationRole = role/);
  assert.doesNotMatch(handler, /localStorage|sessionStorage/);
});

test('Perpindahan tab benar-benar memindahkan email dan kata sandi dua arah', () => {
  const html = read('index.html');
  const start = html.indexOf("let activeRegistrationRole = 'peserta';");
  const end = html.indexOf('let loadedPangkalanKey', start);
  assert.ok(start >= 0 && end > start, 'kode switchTab ditemukan');
  const ids = ['pd-email','pd-password','pb-email','pb-password','form-peserta','form-pembina','form-admin-kwarran','tab-peserta','tab-pembina','tab-admin-kwarran'];
  const elements = Object.fromEntries(ids.map(id => [id, {
    value: '',
    className: '',
    classList: { toggle() {} }
  }]));
  const api = vm.runInNewContext(
    html.slice(start, end) + '\n({ switchTab, getRole: () => activeRegistrationRole })',
    { document: { getElementById: id => elements[id] || null }, hideAlert() {} }
  );
  elements['pd-email'].value = 'peserta@example.test';
  elements['pd-password'].value = 'password-peserta';
  api.switchTab('pembina');
  assert.equal(elements['pb-email'].value, 'peserta@example.test');
  assert.equal(elements['pb-password'].value, 'password-peserta');
  elements['pb-email'].value = 'pembina@example.test';
  elements['pb-password'].value = 'password-pembina';
  elements['pd-email'].value = '';
  elements['pd-password'].value = '';
  api.switchTab('peserta');
  assert.equal(elements['pd-email'].value, 'pembina@example.test');
  assert.equal(elements['pd-password'].value, 'password-pembina');
  elements['pd-email'].value = 'nilai-yang-sudah-ada@example.test';
  elements['pb-email'].value = 'jangan-ditimpa@example.test';
  api.switchTab('pembina');
  assert.equal(elements['pb-email'].value, 'jangan-ditimpa@example.test');
  assert.equal(api.getRole(), 'pembina');
});

test('Pendaftaran publik tidak dapat membuat Admin Utama dan undangan dibatasi sekali pakai', () => {
  const source = read('supabase/functions/pramuka-register/index.ts');
  assert.match(source, /!\["peserta_didik","pembina","admin_kwarran"\]\.includes\(role\)/);
  assert.doesNotMatch(source, /!\["peserta_didik","pembina","admin_kwarran","admin_utama"\]\.includes\(role\)/);
  assert.match(source, /sekretaris_kwarcab_invites/);
  assert.match(source, /\.is\("used_at",null\)\.is\("revoked_at",null\)/);
  assert.match(source, /\.eq\("status","pending"\)/);
  assert.match(source, /admin\.auth\.getUser\(token\)/);
  assert.match(source, /authData\.user\.email\.toLowerCase\(\)!==configuredEmail/);
});

test('Dashboard admin membatasi role, status, dan wilayah dari relasi akun', () => {
  const source = read('supabase/functions/pramuka-register/index.ts');
  const secretary = source.slice(source.indexOf('if(action==="sekretaris_dashboard")'), source.indexOf('if(action==="kwarran_options")'));
  const kwarran = source.slice(source.indexOf('if(action==="admin_kwarran_dashboard")'), source.indexOf('if(action==="save_profile")'));
  assert.match(secretary, /me\.role!=="sekretaris_kwarcab"/);
  assert.match(secretary, /me\.status_akun!=="aktif"/);
  assert.match(secretary, /\.eq\("singleton",true\)/);
  assert.match(kwarran, /me\.role!=="admin_kwarran"/);
  assert.match(kwarran, /me\.status_akun!=="aktif"/);
  assert.match(kwarran, /admin_kwarran/);
  assert.match(kwarran, /\.eq\("id_user",authData\.user\.id\)/);
});

test('Semua dataset dashboard memakai paginasi bertahap', () => {
  const source = read('supabase/functions/pramuka-register/index.ts');
  assert.match(source, /async function fetchAllRows\(buildQuery:\(\)=>any,pageSize=500\)/);
  assert.match(source, /buildQuery\(\)\.range\(offset,offset\+pageSize-1\)/);
  const blocks = [
    source.slice(source.indexOf('if(action==="sekretaris_dashboard")'), source.indexOf('if(action==="kwarran_options")')),
    source.slice(source.indexOf('if(action==="admin_kwarran_dashboard")'), source.indexOf('if(action==="save_profile")')),
    source.slice(source.indexOf('if(action==="dashboard")'), source.indexOf('if(action==="buat_kode_akses")'))
  ];
  const requiredByDashboard = [
    ['pangkalan','v_admin_ambalan_rekap','profil_pembina','profil_peserta_didik','sku_learning_progress','sku_items','v_pangkalan_peringkat','v_kwarran_comparison'],
    ['v_kwarran_comparison','pangkalan','v_admin_ambalan_rekap','v_pangkalan_peringkat'],
    ['pangkalan','v_admin_ambalan_rekap','profil_pembina','profil_peserta_didik','sku_learning_progress','sku_items','v_pangkalan_peringkat','v_kwarran_comparison']
  ];
  for (const [i, block] of blocks.entries()) {
    assert.ok(block.length > 0, 'Blok dashboard ' + i + ' ditemukan');
    for (const table of requiredByDashboard[i]) {
      assert.match(block, new RegExp('fetchAllRows\\(\\(\\)=>admin\\.from\\("' + table + '"\\)'));
    }
  }
});

test('Pembaruan pangkalan dan riwayat audit memakai satu RPC atomik', () => {
  const source = read('supabase/functions/pramuka-register/index.ts');
  assert.match(source, /admin\.rpc\("pembina_update_pangkalan_with_audit"/);
  assert.doesNotMatch(source, /admin\.from\("pangkalan_change_audit"\)\.insert/);
});

test('Service Worker tidak mengirim URL berbeda ke belajar.html saat offline', () => {
  const sw = read('sw.js');
  assert.match(sw, /cache\.match\(request\)\|\|await cache\.match\(requestedUrl\.toString\(\)\)/);
  assert.doesNotMatch(sw, /cache\.match\(['"]\.\/belajar\.html['"]\)/);
});

test('Android WebView mengizinkan autofill dan tidak menonaktifkannya', () => {
  const java = read('android/app/src/main/java/id/ruangtegak/app/MainActivity.java');
  assert.match(java, /setImportantForAutofill\(View\.IMPORTANT_FOR_AUTOFILL_YES\)/);
  assert.doesNotMatch(java, /IMPORTANT_FOR_AUTOFILL_NO/);
});

test('Workflow Android mendukung keystore rilis melalui GitHub Secrets', () => {
  const workflow = read('.github/workflows/build-android.yml');
  for (const secret of ['ANDROID_KEYSTORE_BASE64','ANDROID_KEYSTORE_PASSWORD','ANDROID_KEY_ALIAS','ANDROID_KEY_PASSWORD']) {
    assert.ok(workflow.includes('secrets.' + secret), 'Secret ' + secret);
  }
  assert.match(workflow, /gradle :app:assembleRelease/);
  assert.match(workflow, /ANDROID_SIGNING_READY == 'true'/);
});

test('Inline JavaScript pada halaman inti lolos pemeriksaan sintaks Node', () => {
  const pages = ['tantangan-pramuka.html','adu-cerdas.html','index.html','belajar.html','admin-utama.html','admin-kwarran.html','sekretaris-kwarcab.html','login-confirm.html','sekretaris-daftar.html','sandi-teka-teki.html','monitoring-sandi-teka-teki.html','riwayat-tts-pramuka.html','pusat-game.html','monitoring-seluruh-game.html','misi-sangga.html','monitoring-misi-sangga.html','ingatan-pramuka.html'];
  for (const page of pages) {
    const html = read(page);
    const scripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi)];
    for (const [index, match] of scripts.entries()) {
      if (/\bsrc\s*=/.test(match[1]) || /application\/(json|ld\+json)/i.test(match[1])) continue;
      const result = spawnSync(process.execPath, ['--check','-'], { input: match[2], encoding: 'utf8' });
      assert.equal(result.status, 0, page + ' script #' + (index + 1) + ': ' + result.stderr);
    }
  }
});


test('Bank soal aktif Tangga Prestasi memakai empat opsi unik dan indeks kunci yang valid', () => {
  const html = read('tantangan-pramuka.html');
  const start = html.indexOf('QUESTION_BANK.stages = {');
  const end = html.indexOf('\n        };', start);
  assert.ok(start >= 0 && end > start, 'bank tahap Penegak ditemukan');
  const block = html.slice(start, end);
  const pattern = /\{\s*["']?cat["']?\s*:\s*("[^"]*"|'[^']*')\s*,\s*["']?q["']?\s*:\s*("[^"]*"|'[^']*')\s*,\s*["']?options["']?\s*:\s*\[([\s\S]*?)\]\s*,\s*["']?answer["']?\s*:\s*(\d+)/g;
  const rows = [...block.matchAll(pattern)];
  assert.equal(rows.length, 50, 'lima tahap masing-masing berisi sepuluh soal');
  for (const row of rows) {
    const options = JSON.parse('[' + row[3] + ']');
    const answer = Number(row[4]);
    assert.equal(options.length, 4);
    assert.equal(new Set(options).size, 4);
    assert.ok(answer >= 0 && answer < options.length);
  }
  assert.match(html, /const letters = \['A', 'B', 'C', 'D'\]/);
  assert.match(html, /slice\(0, 2\)/, 'bantuan 50:50 menghapus dua pengecoh');
  assert.doesNotMatch(html, /id="opt-btn-4"/);
});

test('TTS Pramuka menggantikan kuis pilihan ganda dengan lima level teka-teki silang', () => {
  const html = read('sandi-teka-teki.html');
  assert.match(html, /id="crossword" class="crossword"/);
  assert.match(html, /id="across-clues"/);
  assert.match(html, /id="down-clues"/);
  assert.match(html, /id="cell-/);
  assert.match(html, /data-direction|direction/);
  assert.doesNotMatch(html, /class="choice"/);
  assert.match(html, /Tamu.*Calon.*Bantara.*Laksana.*Garuda/s);
  assert.match(html, /tts_pramuka_results/);
  const start = html.indexOf('const PUZZLES=');
  const end = html.indexOf('\n};\nlet sb=', start) + 2;
  assert.ok(start >= 0 && end > start, 'data teka-teki ditemukan');
  const puzzles = JSON.parse(html.slice(start + 'const PUZZLES='.length, end));
  const ranges = { Tamu:[5,8], Calon:[9,14], Bantara:[15,20], Laksana:[21,28], Garuda:[29,40] };
  for (const [name, puzzle] of Object.entries(puzzles)) {
    const [min,max] = ranges[name];
    assert.ok(puzzle.words.length >= min && puzzle.words.length <= max, name + ' jumlah kata');
    assert.ok(puzzle.words.some(w => w.direction === 'across'), name + ' mendatar');
    assert.ok(puzzle.words.some(w => w.direction === 'down'), name + ' menurun');
    assert.ok(puzzle.words.every(w => /^[A-Z]+$/.test(w.answer)), name + ' jawaban alfabet');
    const cells = new Map();
    for (const word of puzzle.words) {
      [...word.answer].forEach((letter,i) => {
        const r = word.row + (word.direction === 'down' ? i : 0);
        const col = word.col + (word.direction === 'across' ? i : 0);
        const key = r + ',' + col;
        if (cells.has(key)) assert.equal(cells.get(key), letter, name + ' persilangan ' + key);
        else cells.set(key, letter);
      });
    }
  }
});

test('TTS Pramuka memiliki penyimpanan hasil dan kebijakan RLS terpisah', () => {
  const migration = read('supabase/migrations/20261130103851_create_tts_pramuka_results.sql');
  assert.match(migration, /create table if not exists public\.tts_pramuka_results/);
  assert.match(migration, /enable row level security/);
  assert.match(migration, /private\.can_review_student/);
  assert.match(migration, /student_user_id = \(select auth\.uid\(\)\)/);
  assert.match(migration, /grant select, insert on public\.tts_pramuka_results to authenticated/);
});


test('Misi Sangga adalah ekspedisi visual kolaboratif lintas perangkat untuk 1–8 anggota', () => {
  const html = read('misi-sangga.html');
  assert.match(html, /map-board/);
  assert.match(html, /misi_sangga_sessions/);
  assert.match(html, /misi_sangga_members/);
  assert.match(html, /misi_sangga_tasks/);
  assert.match(html, /misi_sangga_team_results/);
  assert.match(html, /setInterval\(\(\)=>refreshData\(\)/);
  assert.match(html, /Ambil tantangan ini/);
  assert.match(html, /post_task_counts/);
  assert.match(html, /maksimal delapan orang/i);
  assert.match(html, /data-goto/);
  const migration = read('supabase/migrations/20261130150000_misi_sangga_collaborative_expedition.sql');
  assert.match(migration, /create table if not exists public\.misi_sangga_sessions/);
  assert.match(migration, /create table if not exists public\.misi_sangga_members/);
  assert.match(migration, /create table if not exists public\.misi_sangga_tasks/);
  assert.match(migration, /create table if not exists public\.misi_sangga_team_results/);
  assert.match(migration, /v_count >= 8/);
  assert.match(migration, /enable row level security/);
  assert.match(migration, /user_id=\(select auth\.uid\(\)\)/);
  const monitoring = read('monitoring-misi-sangga.html');
  assert.match(monitoring, /misi_sangga_team_results/);
  assert.match(monitoring, /peserta_didik.*pembina.*admin_utama/);
});


test('Misi Sangga selalu memakai 40 tantangan yang setara dan memiliki peringkat keseluruhan serta per pos', () => {
  const html = read('misi-sangga.html');
  assert.match(html, /const postCounts=\[8,8,8,8,8\]/);
  assert.match(html, /tasks_per_post:8/);
  assert.match(html, /5 pos × 8 tantangan = 40 tantangan/);
  assert.match(html, /function countsUI\(\)/);
  assert.doesNotMatch(html, /data-count=/);
  assert.match(html, /eq\('id',session\.id\)\.eq\('status','active'\)/);
  const bankStart = html.indexOf('const bank=[');
  const bankEnd = html.indexOf('\n];', bankStart);
  assert.ok(bankStart >= 0 && bankEnd > bankStart);
  const bankRows = html.slice(bankStart, bankEnd).split('\n').filter(line => /^\s*\["/.test(line));
  assert.equal(bankRows.length, 40, 'bank harus berisi 8 tantangan × 5 pos');
  const migration = read('supabase/migrations/20261130153000_misi_sangga_equal_challenge_ranking.sql');
  assert.match(migration, /new\.tasks_per_post <> 8/);
  assert.match(migration, /\[8,8,8,8,8\]/);
  assert.match(migration, /new\.tasks_total:=40/);
  assert.match(migration, /new\.score:=round\(v_points::numeric\/400\*100\)/);
  assert.match(migration, /'score',round\(coalesce\(x\.points,0\)::numeric\/80\*100\)/);
  const monitor = read('monitoring-misi-sangga.html');
  assert.match(monitor, /Peringkat Sangga/);
  assert.match(monitor, /overall-ranking/);
  assert.match(monitor, /post-rankings/);
  assert.match(monitor, /p\.score/);
  assert.match(monitor, /misi_sangga_sessions/);
  assert.match(monitor, /Ekspedisi yang sedang berlangsung/);
});

test('Monitoring Seluruh Game memakai tabel hasil Misi Sangga yang aktif dan menghitung sesi berjalan', () => {
  const monitor = read('monitoring-seluruh-game.html');
  assert.match(monitor, /\['misi','misi_sangga_team_results'/);
  assert.match(monitor, /misi_sangga_sessions/);
  assert.match(monitor, /Aktivitas Terbaru Seluruh Game/);
  assert.match(monitor, /readTable\(table,select/);
  assert.match(monitor, /TTS Pramuka/);
  assert.match(monitor, /id="misi-active"/);
});


test('Menu monitoring TTS staf mengarah ke halaman monitoring khusus', () => {
  const html = read('pusat-game.html');
  assert.match(html, /href="monitoring-sandi-teka-teki\.html"[^>]*><b class="text-amber-950">Monitoring TTS Pramuka/);
});


test('Monitoring Seluruh Game membuka halaman monitoring TTS khusus', () => {
  const html = read('monitoring-seluruh-game.html');
  assert.match(html, /href="monitoring-sandi-teka-teki\.html"[^>]*><b><span class="inline-flex items-center gap-2"><svg[\s\S]*?Monitoring TTS Pramuka<\/span><\/b>/);
});


test('Monitoring Seluruh Game menampilkan aktivitas terbaru dari seluruh sumber hasil', () => {
  const monitor = read('monitoring-seluruh-game.html');
  for (const table of ['tangga_prestasi_results','adu_cerdas_results','adu_cerdas_match_results','misi_sangga_team_results','tts_pramuka_results','misi_sangga_sessions']) {
    assert.ok(monitor.includes(table), 'sumber monitoring hilang: ' + table);
  }
  assert.match(monitor, /latest-activity/);
  assert.match(monitor, /Semua sumber data berhasil dibaca/);
  assert.match(monitor, /Sebagian sumber data gagal dibaca/);
});

test('Halaman monitoring TTS mengambil hasil dan menghubungkan profil peserta', () => {
  const monitor = read('monitoring-sandi-teka-teki.html');
  assert.match(monitor, /from\('tts_pramuka_results'\)/);
  assert.match(monitor, /from\('profil_peserta_didik'\)/);
  assert.match(monitor, /student_user_id/);
  assert.match(monitor, /Lihat petunjuk dan jawaban/);
});

test('Halaman monitoring Misi Sangga menampilkan sesi aktif dan hasil selesai', () => {
  const monitor = read('monitoring-misi-sangga.html');
  assert.match(monitor, /from\('misi_sangga_sessions'\)/);
  assert.match(monitor, /from\('misi_sangga_team_results'\)/);
  assert.match(monitor, /active-sessions/);
  assert.match(monitor, /overall-ranking/);
  assert.match(monitor, /post-rankings/);
});


test('Misi Sangga menghindari RLS recursion pada sesi, anggota, dan tantangan', () => {
  const migration = read('supabase/migrations/20261130184500_misi_sangga_rls_recursion_fix.sql');
  assert.match(migration, /private\.is_misi_sangga_member/);
  assert.match(migration, /security definer/);
  assert.match(migration, /auth\.uid\(\) is not null/);
  assert.match(migration, /revoke all on function private\.is_misi_sangga_member\(uuid\) from public, anon, authenticated/);
  assert.match(migration, /grant execute on function private\.is_misi_sangga_member\(uuid\) to authenticated/);
  assert.match(migration, /drop policy if exists "misi tasks member claim answer"/);
});


test('Monitoring yang diperbaiki memakai pola timeout agar tidak berhenti di Memuat', () => {
  for (const path of ['monitoring-misi-sangga.html','monitoring-sandi-teka-teki.html','monitoring-seluruh-game.html']) {
    const html = read(path);
    assert.match(html, /withTimeout|timed\(/, path + ' harus membatasi waktu query');
    assert.match(html, /catch\(e\)/, path + ' harus menampilkan kegagalan');
  }
});

test('Monitoring Seluruh Game membaca hasil Misi Sangga versi lama dan baru', () => {
  const html = read('monitoring-seluruh-game.html');
  assert.match(html, /misi_sangga_results/);
  assert.match(html, /misi_sangga_team_results/);
  assert.match(html, /Riwayat Lama/);
});


test('Halaman monitoring memeriksa pustaka Supabase sebelum inisialisasi agar error tidak meninggalkan spinner', () => {
  for (const path of ['monitoring-misi-sangga.html','monitoring-sandi-teka-teki.html','monitoring-seluruh-game.html']) {
    const html = read(path);
    assert.match(html, /if\(!window\.supabase\?\.createClient\)throw new Error/);
    assert.match(html, /sb=window\.supabase\.createClient/);
    assert.doesNotMatch(html, /const sb=window\.supabase\.createClient/);
  }
});


test('Ingatan Pramuka memiliki permainan pasangan, tray lima kartu, dan bantuan berharga', () => {
  const html = read('ingatan-pramuka.html');
  for (const text of ['Papan Ingatan','Tempat kartu sementara','0/5','Acak Kartu','Urungkan','Petunjuk Pasangan','Buka Tumpukan','ingatan_pramuka_init','ingatan_pramuka_purchase_help','ingatan_pramuka_finish_round']) {
    assert.ok(html.includes(text), 'Fitur Ingatan Pramuka hilang: ' + text);
  }
  assert.match(html, /function candidateReward\(\)[\s\S]*?Math\.max\(0,100-/);
  assert.match(html, /if\(remaining<p\)/);
  assert.match(html, /finish\('loss'\)/);
  assert.match(html, /cards\.every\(x=>x\.matched\)/);
  assert.match(html, /\(x\.revealed\|\|x\.hinted\)&&!x\.matched/);
  assert.match(html, /sb\.rpc\('ingatan_pramuka_finish_round_v2'/);
  assert.match(html, /sb\.rpc\('ingatan_pramuka_start_round'/);
  assert.match(html, /\$\('board'\)\.addEventListener\('click'/);
  assert.match(html, /p_session_id:sessionId/);
  assert.match(html, /sb\.rpc\('ingatan_pramuka_use_help'/);
  assert.match(html, /\$\('board'\)\.addEventListener\('click'/);
  assert.match(html, /Bank Koin berkurang/);
  assert.match(html, /face-up/);
  assert.match(html, /faceDownCount=Math\.min\(maxFaceDown,level\)/);
  assert.match(html, /Kartu tertutup/);
  assert.match(html, /pendingRevealId/);
  assert.ok(html.includes('id="next-level"'), 'Tombol Level Berikutnya harus tersedia');
  assert.match(html, /cards\.map\(c=>\{/);
  assert.match(html, /tile placeholder/);
  assert.match(html, /newBoard\(playedLevel\)/);
  assert.match(html, /newBoard\(Math\.max\(unlockedLevel,playedLevel\+1\)\)/);
  assert.match(html, /Kartu tertutup/);
});

test('Bank Koin Ingatan Pramuka terpisah dan transaksi bantuan divalidasi secara atomik di database', () => {
  const sql = read('supabase/migrations/20261130213000_ingatan_pramuka_wallet_and_rewards.sql');
  for (const table of ['ingatan_pramuka_wallets','ingatan_pramuka_inventory','ingatan_pramuka_progress','ingatan_pramuka_round_results']) {
    assert.match(sql, new RegExp('create table if not exists public\\.' + table));
  }
  assert.match(sql, /coins bigint not null default 0 check \(coins >= 0\)/);
  assert.match(sql, /v_price:=case p_help_code when 'shuffle' then 30 when 'undo' then 30 when 'hint' then 50 when 'reveal' then 70/);
  assert.match(sql, /set coins=coins-v_price\*p_quantity/);
  assert.match(sql, /v_net:=greatest\(0,v_base-v_total\)/);
  assert.match(sql, /if p_outcome='win' and v_total>v_base then raise exception/);
  assert.match(sql, /enable row level security/);
  assert.match(sql, /grant execute on function public\.ingatan_pramuka_finish_round/);
});

test('Ingatan Pramuka ditautkan dari Pusat Game dan masuk cache aplikasi', () => {
  const hub = read('pusat-game.html');
  const sw = read('sw.js');
  assert.match(hub, /href="ingatan-pramuka\.html">Mainkan Ingatan Pramuka/);
  assert.match(sw, /ruang-tegak-shell-v\d+/);
  assert.match(sw, /\.\/ingatan-pramuka\.html/);
});


test('Bantuan dipotong dari persediaan saat dipakai dan dicatat pada sesi server', () => {
  const html = read('ingatan-pramuka.html');
  const migration = read('supabase/migrations/20261130224500_ingatan_pramuka_atomic_help_use.sql');
  assert.match(html, /await sb\.rpc\('ingatan_pramuka_use_help'/);
  assert.match(migration, /helps_used jsonb not null default '\[\]'/);
  assert.match(migration, /set quantity=quantity-1/);
  assert.match(migration, /p_helps_used is distinct from v_session\.helps_used/);
  assert.match(migration, /v_net:=greatest\(0,100-v_total\)/);
});

test('Misi tiga kemenangan beruntun memberi satu petunjuk pasangan', () => {
  const migration = read('supabase/migrations/20261130221500_ingatan_pramuka_three_win_streak_mission.sql');
  const html = read('ingatan-pramuka.html');
  assert.match(migration, /mod\(new\.current_streak,3\)=0/);
  assert.match(migration, /values\(new\.user_id,'hint',1\)/);
  assert.match(html, /Misi beruntun tercapai/);
});


test('Ingatan Pramuka membuka lapisan kartu secara bertahap pada level lanjutan', () => {
  const html = read('ingatan-pramuka.html');
  const migration = read('supabase/migrations/20261130230000_ingatan_pramuka_progressive_layers.sql');
  assert.match(html, /function isCardAccessible\(c\)/);
  assert.match(html, /return !cards\.some\(other=>/);
  assert.match(html, /Number\(other\.z\|\|0\)<=z/);
  assert.match(html, /faceDownCount=Math\.min\(maxFaceDown,level\)/);
  assert.match(html, /data\.layer_count/);
  assert.match(migration, /v_layers:=least\(4,1\+floor/);
  assert.match(migration, /'layer',case when v_layers=1 then 0/);
});
