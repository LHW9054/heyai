// hey ai — 떠오르면 말로 툭, 책상에 앉으면 AI 에게 한 번에.
// 데이터는 이 기기의 localStorage 에만 저장된다 (서버 없음).
'use strict';

const $ = (s) => document.querySelector(s);
const KEY = 'heyai.notes.v1';
const PKEY = 'heyai.projects.v1';

const KINDS = {
  todo:   { label: '할 일',   words: ['해줘', '해 줘', '만들어', '고쳐', '추가', '바꿔', '넣어', '빼줘', '해야', '수정', '구현', '바꾸기', '만들기'] },
  question: { label: '궁금', words: ['어떻게', '어케', '어떡', '왜 ', '왜그', '뭘까', '걸까', '인가', '일까', '뭐지', '뭐야', '궁금', '?', '알고 싶', '무슨 뜻', '뜻이'] },
  review: { label: '후기',    words: ['써봤', '해봤', '써보니', '해보니', '후기', '좋았', '불편', '안 돼', '안돼', '안됨', '별로', '버그', '느려', '이상해', '헷갈'] },
  idea:   { label: '아이디어', words: [] },
};
const KIND_ORDER = ['todo', 'question', 'review', 'idea'];

const DEFAULT_PROJECTS = `엔셈: 엔셈, 엔샘, yensem, 계산기, 블로그, 애드센스
alfred: 알프레드, alfred, 가계부, 지갑, 주짓수
hey ai: 헤이 ai, 헤이에이아이, hey ai, 이 앱
일상:`;

let notes = load(KEY, []);
let projectsText = localStorage.getItem(PKEY) || DEFAULT_PROJECTS;
let projects = parseProjects(projectsText);
let filter = 'all';
const selected = new Set();

function load(k, d) { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch { return d; } }
function save() { localStorage.setItem(KEY, JSON.stringify(notes)); }

function parseProjects(t) {
  return t.split('\n').map((l) => l.trim()).filter(Boolean).map((l) => {
    const [name, rest = ''] = l.split(/:(.*)/s);
    return { name: name.trim(), words: rest.split(',').map((w) => w.trim().toLowerCase()).filter(Boolean) };
  });
}

function guessKind(text) {
  for (const k of ['review', 'question', 'todo']) if (KINDS[k].words.some((w) => text.includes(w))) return k;
  return 'idea';
}
function guessProject(text) {
  const t = text.toLowerCase();
  const p = projects.find((p) => p.words.some((w) => t.includes(w)));
  return p ? p.name : (projects.at(-1)?.name || '일상');
}

function addNote(text) {
  text = text.trim();
  if (!text) return;
  notes.unshift({ id: Date.now().toString(36) + Math.random().toString(36).slice(2, 6), text,
    kind: guessKind(text), project: guessProject(text), at: Date.now(), done: false });
  save(); render();
  toast('저장했어요 ✓');
  navigator.vibrate?.(30);
}

// ---------- 화면 그리기 ----------
function when(ts) {
  const d = new Date(ts), now = new Date();
  const hm = d.toLocaleTimeString('ko-KR', { hour: 'numeric', minute: '2-digit' });
  if (d.toDateString() === now.toDateString()) return '오늘 ' + hm;
  const y = new Date(now); y.setDate(now.getDate() - 1);
  if (d.toDateString() === y.toDateString()) return '어제 ' + hm;
  return `${d.getMonth() + 1}/${d.getDate()} ${hm}`;
}

function visible() {
  return notes.filter((n) => {
    if (filter === 'all') return !n.done;
    if (filter === 'done') return n.done;
    if (KINDS[filter]) return !n.done && n.kind === filter;
    return !n.done && n.project === filter;
  });
}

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
  $('#list').replaceChildren(...items.map((n) => {
    const li = el('li', { className: 'item' + (selected.has(n.id) ? ' sel' : '') + (n.done ? ' done' : '') });
    const chk = el('button', { className: 'chk', ariaLabel: '고르기' }, selected.has(n.id) ? '✓' : '');
    const body = el('div');
    const text = el('div', { className: 'text' }, n.text);
    const kind = el('button', { className: 'tag kind-' + n.kind, title: '눌러서 바꾸기' }, KINDS[n.kind].label);
    const proj = el('button', { className: 'tag proj', title: '눌러서 바꾸기' }, '#' + n.project);
    const del = el('button', { className: 'del', ariaLabel: '지우기' }, '✕');
    body.append(text, el('div', { className: 'meta' }, kind, proj, el('span', {}, when(n.at)), del));
    li.append(chk, body);

    const toggle = () => { selected.has(n.id) ? selected.delete(n.id) : selected.add(n.id); render(); };
    chk.onclick = toggle;
    text.onclick = toggle;
    text.ondblclick = () => { const t = prompt('고치기', n.text); if (t != null && t.trim()) { n.text = t.trim(); save(); render(); } };
    kind.onclick = () => { n.kind = KIND_ORDER[(KIND_ORDER.indexOf(n.kind) + 1) % KIND_ORDER.length]; save(); render(); };
    proj.onclick = () => { const i = projects.findIndex((p) => p.name === n.project); n.project = projects[(i + 1) % projects.length].name; save(); render(); };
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
function buildPrompt(list) {
  const out = ['일상에서 떠오를 때마다 짧게 남긴 메모야. 말로 하거나 대충 쓴 거라 문장이 엉성할 수 있으니 뜻을 짐작해서 읽어줘.',
    '- [궁금] 은 중학생도 알 수 있게 쉽게 설명하고, 내 생각이 맞는지도 짚어줘.',
    '- [할 일] 은 우선순위를 매겨서 바로 시작할 수 있게 계획을 세워줘.',
    '- [후기] 는 고칠 점으로 정리하고, [아이디어] 는 솔직한 의견과 다음 단계를 알려줘.',
    '애매한 건 질문해줘.', ''];
  const byProj = new Map();
  for (const n of [...list].reverse()) { if (!byProj.has(n.project)) byProj.set(n.project, []); byProj.get(n.project).push(n); }
  for (const [p, ns] of byProj) {
    out.push(`## ${p}`);
    for (const k of KIND_ORDER) {
      const g = ns.filter((n) => n.kind === k);
      if (!g.length) continue;
      out.push(`[${KINDS[k].label}]`);
      for (const n of g) out.push(`- ${n.text} (${when(n.at)})`);
    }
    out.push('');
  }
  return out.join('\n').trim();
}

let sending = [];
$('#sendBtn').onclick = () => {
  sending = selected.size ? notes.filter((n) => selected.has(n.id)) : visible();
  $('#promptText').value = buildPrompt(sending);
  $('#promptDlg').showModal();
};
$('#copyBtn').onclick = async () => {
  const t = $('#promptText').value;
  try { await navigator.clipboard.writeText(t); }
  catch { $('#promptText').select(); document.execCommand('copy'); }
  toast('복사했어요 · Claude 에 붙여넣기');
};
$('#doneBtn').onclick = () => {
  for (const n of sending) n.done = true;
  selected.clear(); save(); $('#promptDlg').close(); render();
  toast(`${sending.length}개 보낸 걸로 표시`);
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
