// hey ai — 떠오르면 말로 툭, 책상에 앉으면 AI 에게 한 번에.
// 데이터는 이 기기의 localStorage 에만 저장된다 (서버 없음).
import { KINDS, KIND_ORDER, STYLES, DEFAULT_PROJECTS, parseProjects, guessKind, guessProject, when, pick, buildPrompt, weekStats } from './core.js';

const $ = (s) => document.querySelector(s);
const KEY = 'heyai.notes.v1';
const PKEY = 'heyai.projects.v1';
const SKEY = 'heyai.style.v1';

let notes = load(KEY, []);
let projectsText = localStorage.getItem(PKEY) || DEFAULT_PROJECTS;
let projects = parseProjects(projectsText);
let filter = 'all';
let query = '';
const selected = new Set();

function load(k, d) { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch { return d; } }
function save() { localStorage.setItem(KEY, JSON.stringify(notes)); }

function addNote(text) {
  text = text.trim();
  if (!text) return;
  notes.unshift({ id: Date.now().toString(36) + Math.random().toString(36).slice(2, 6), text,
    kind: guessKind(text), project: guessProject(text, projects), at: Date.now(), done: false });
  save(); render();
  toast('저장했어요 ✓');
  navigator.vibrate?.(30);
}

// ---------- 화면 그리기 ----------
const visible = () => pick(notes, filter, query);

function render() {
  // 필터 칩
  const open = notes.filter((n) => !n.done);
  const chips = [['all', `전부 ${open.length}`]];
  for (const k of KIND_ORDER) { const c = open.filter((n) => n.kind === k).length; if (c) chips.push([k, `${KINDS[k].label} ${c}`]); }
  for (const p of projects) { const c = open.filter((n) => n.project === p.name).length; if (c) chips.push([p.name, `#${p.name} ${c}`]); }
  if (notes.some((n) => n.done)) chips.push(['done', '보낸 것']);
  if (!chips.some(([v]) => v === filter)) filter = 'all';
  $('#filters').replaceChildren(...chips.map(([v, label]) => {
    const b = el('button', { className: v === filter ? 'on' : '' }, label);
    b.onclick = () => { filter = v; selected.clear(); render(); };
    return b;
  }));

  // 목록
  const items = visible();
  $('#empty').hidden = items.length > 0;
  $('#empty').textContent = query ? `'${query}' 는 없어요` : '아직 없어요. 떠오르면 바로 말해보세요 🎤';
  $('#search').hidden = notes.length < 3 && !query;
  $('#list').replaceChildren(...items.map((n) => {
    const li = el('li', { className: 'item' + (selected.has(n.id) ? ' sel' : '') + (n.done ? ' done' : '') });
    const chk = el('button', { className: 'chk', ariaLabel: '고르기' }, selected.has(n.id) ? '✓' : '');
    const body = el('div');
    const text = el('div', { className: 'text' }, n.text);
    const kind = el('button', { className: 'tag kind-' + n.kind, title: '눌러서 바꾸기' }, KINDS[n.kind].label);
    const proj = el('button', { className: 'tag proj', title: '눌러서 바꾸기' }, '#' + n.project);
    const star = el('button', { className: 'star' + (n.star ? ' on' : ''), ariaLabel: n.star ? '중요 풀기' : '중요' }, n.star ? '★' : '☆');
    const ans = el('button', { className: 'tag' }, n.answer ? '받은 답 고치기' : '받은 답 적기');
    const del = el('button', { className: 'del', ariaLabel: '지우기' }, '✕');
    const meta = el('div', { className: 'meta' }, kind, proj, el('span', {}, when(n.at)));
    if (n.done || n.answer) meta.append(ans);
    meta.append(star, del);
    body.append(text);
    if (n.answer) body.append(el('div', { className: 'answer' }, n.answer));
    body.append(meta);
    li.append(chk, body);

    const toggle = () => { selected.has(n.id) ? selected.delete(n.id) : selected.add(n.id); render(); };
    chk.onclick = toggle;
    text.onclick = toggle;
    text.ondblclick = () => { const t = prompt('고치기', n.text); if (t != null && t.trim()) { n.text = t.trim(); save(); render(); } };
    kind.onclick = () => { n.kind = KIND_ORDER[(KIND_ORDER.indexOf(n.kind) + 1) % KIND_ORDER.length]; save(); render(); };
    proj.onclick = () => { const i = projects.findIndex((p) => p.name === n.project); n.project = projects[(i + 1) % projects.length].name; save(); render(); };
    star.onclick = () => { n.star = !n.star; save(); render(); };
    ans.onclick = () => openAnswer(n);
    del.onclick = () => {
      const i = notes.indexOf(n); notes.splice(i, 1); selected.delete(n.id); save(); render();
      toast('지웠어요 · 되돌리기', () => { notes.splice(i, 0, n); save(); render(); });
    };
    return li;
  }));

  // 아래 보내기 바
  const sendable = filter === 'done' ? [] : items;
  $('#sendBar').hidden = sendable.length === 0;
  $('#sendCount').textContent = selected.size ? `${selected.size}개 고름` : `${sendable.length}개 전부`;
}

function el(tag, props = {}, ...kids) {
  const e = Object.assign(document.createElement(tag), props);
  if (props.ariaLabel) e.setAttribute('aria-label', props.ariaLabel);
  e.append(...kids);
  return e;
}

// ---------- AI 요청문 ----------
let style = STYLES[localStorage.getItem(SKEY)] ? localStorage.getItem(SKEY) : 'normal';
let sending = [];
$('#sendBtn').onclick = () => {
  sending = selected.size ? notes.filter((n) => selected.has(n.id)) : visible();
  drawPrompt();
  $('#promptDlg').showModal();
};
function drawPrompt() {
  $('#promptText').value = buildPrompt(sending, style);
  $('#styles').replaceChildren(...Object.entries(STYLES).map(([k, s]) => {
    const b = el('button', { className: k === style ? 'on' : '' }, s.label);
    b.setAttribute('aria-pressed', k === style);
    b.onclick = () => { style = k; localStorage.setItem(SKEY, k); drawPrompt(); };
    return b;
  }));
}
$('#copyBtn').onclick = async () => {
  const t = $('#promptText').value;
  try { await navigator.clipboard.writeText(t); }
  catch { $('#promptText').select(); document.execCommand('copy'); }
  toast('복사했어요 · 쓰는 AI 에 붙여넣기');
};
$('#doneBtn').onclick = () => {
  for (const n of sending) n.done = true;
  selected.clear(); save(); $('#promptDlg').close(); render();
  toast(`${sending.length}개 보낸 걸로 표시`);
};

// ---------- 받은 답 ----------
let answering = null;
function openAnswer(n) {
  answering = n;
  $('#answerFor').textContent = n.text;
  $('#answerText').value = n.answer || '';
  $('#answerDlg').showModal();
}
$('#saveAnswer').onclick = () => {
  const t = $('#answerText').value.trim();
  if (t) answering.answer = t; else delete answering.answer;
  save(); $('#answerDlg').close(); render(); toast(t ? '답을 저장했어요' : '답을 지웠어요');
};

// ---------- 검색 ----------
$('#search').oninput = (e) => { query = e.target.value; selected.clear(); render(); };

// ---------- 이번 주 돌아보기 ----------
$('#weekBtn').onclick = () => {
  const s = weekStats(notes);
  const max = Math.max(1, ...s.days.map((d) => d.count));
  $('#weekSum').textContent = s.total ? `7일 동안 ${s.total}개 떠올렸고, ${s.done}개를 AI 에게 물어봤어요.` : '7일 동안 남긴 것이 없어요.';
  $('#weekBars').replaceChildren(...s.days.map((d) => {
    const bar = el('i'); bar.style.height = `${(d.count / max) * 100}%`;
    return el('div', { className: 'day' }, el('b', {}, d.count ? String(d.count) : ''), el('div', { className: 'track' }, bar), el('span', {}, d.label));
  }));
  $('#weekKinds').replaceChildren(...s.kinds.filter((k) => k.count).map((k) => el('span', { className: 'tag kind-' + k.kind }, `${KINDS[k.kind].label} ${k.count}`)));
  $('#weekDlg').showModal();
};

// ---------- 음성 ----------
const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
let rec = null, finalText = '', listening = false;

function startListening() {
  finalText = '';
  rec = new SR();
  rec.lang = 'ko-KR';
  rec.continuous = true;
  rec.interimResults = true;
  rec.onresult = (e) => {
    let interim = '';
    for (let i = e.resultIndex; i < e.results.length; i++) {
      const r = e.results[i];
      if (r.isFinal) finalText += r[0].transcript + ' ';
      else interim += r[0].transcript;
    }
    $('#live').textContent = (finalText + interim).trim();
  };
  rec.onerror = (e) => {
    if (e.error === 'not-allowed' || e.error === 'service-not-allowed') toast('마이크 권한을 허용해주세요');
    else if (e.error !== 'no-speech' && e.error !== 'aborted') toast('음성 인식 오류: ' + e.error);
  };
  rec.onend = () => {
    const t = ($('#live').textContent || '').trim();
    setListening(false);
    if (t) addNote(t);
    $('#live').textContent = '';
  };
  rec.start();
  setListening(true);
}
function setListening(on) {
  listening = on;
  $('#mic').classList.toggle('on', on);
  $('#hint').textContent = on ? '듣고 있어요… 다시 누르면 저장' : '눌러서 말하기 · 다시 누르면 저장';
}

$('#mic').onclick = () => {
  if (!SR) { $('#typeInput').focus(); toast('여기선 음성 인식이 안 돼요 · 키보드 🎤 를 써주세요'); return; }
  if (listening) rec.stop(); else startListening();
};

$('#typeForm').onsubmit = (e) => {
  e.preventDefault();
  addNote($('#typeInput').value);
  $('#typeInput').value = '';
};

// ---------- 설정·백업 ----------
$('#settingsBtn').onclick = () => { $('#projectsText').value = projectsText; $('#settingsDlg').showModal(); };
$('#saveSettings').onclick = () => {
  const t = $('#projectsText').value.trim() || DEFAULT_PROJECTS;
  const ps = parseProjects(t);
  if (!ps.length) return;
  projectsText = t; projects = ps; localStorage.setItem(PKEY, t);
  const names = new Set(ps.map((p) => p.name));
  for (const n of notes) if (!names.has(n.project)) n.project = ps.at(-1).name;
  save(); $('#settingsDlg').close(); render(); toast('저장했어요');
};
$('#exportBtn').onclick = () => {
  const blob = new Blob([JSON.stringify({ notes, projectsText }, null, 2)], { type: 'application/json' });
  const a = el('a', { href: URL.createObjectURL(blob), download: `heyai-백업-${new Date().toISOString().slice(0, 10)}.json` });
  a.click(); URL.revokeObjectURL(a.href);
};
$('#importFile').onchange = async (e) => {
  const f = e.target.files[0]; if (!f) return;
  try {
    const data = JSON.parse(await f.text());
    if (!Array.isArray(data.notes)) throw 0;
    const have = new Set(notes.map((n) => n.id));
    notes = [...notes, ...data.notes.filter((n) => n && n.id && n.text && !have.has(n.id))].sort((a, b) => b.at - a.at);
    save(); render(); toast('불러왔어요');
  } catch { toast('백업 파일이 아니에요'); }
  e.target.value = '';
};
document.querySelectorAll('[data-close]').forEach((b) => (b.onclick = () => b.closest('dialog').close()));

// ---------- 알림 ----------
let toastTimer;
function toast(msg, undo) {
  const t = $('#toast');
  t.textContent = msg;
  t.style.pointerEvents = undo ? 'auto' : 'none';
  t.onclick = undo ? () => { undo(); t.classList.remove('show'); } : null;
  t.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => t.classList.remove('show'), undo ? 4000 : 1800);
}

// 홈 화면에서 열었을 때 바로 듣기: /?go=1 (단축어·위젯용)
if (new URLSearchParams(location.search).get('go') && SR) setTimeout(() => { try { startListening(); } catch {} }, 300);

if ('serviceWorker' in navigator && location.hostname !== 'localhost') navigator.serviceWorker.register('/sw.js');
render();
