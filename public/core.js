// hey ai 의 규칙 모음 (화면과 분리된 순수 함수 — test/ 에서 검사)
// 같은 규칙이 아이폰 앱 ios/App/Store.swift 에도 있다. 바꿀 땐 둘 다.

export const KINDS = {
  todo:     { label: '할 일',   words: ['해줘', '해 줘', '만들어', '고쳐', '추가', '바꿔', '넣어', '빼줘', '해야', '수정', '구현', '바꾸기', '만들기'] },
  question: { label: '궁금',    words: ['어떻게', '어케', '어떡', '왜 ', '왜그', '뭘까', '걸까', '는걸까', '인가', '일까', '뭐지', '뭐야', '궁금', '?', '알고 싶', '무슨 뜻', '뜻이'] },
  review:   { label: '후기',    words: ['써봤', '해봤', '써보니', '해보니', '후기', '좋았', '불편', '안 돼', '안돼', '안됨', '별로', '버그', '느려', '이상해', '헷갈'] },
  idea:     { label: '아이디어', words: [] },
};
export const KIND_ORDER = ['todo', 'question', 'review', 'idea'];

export const STYLES = {
  normal: { label: '보통', line: '' },
  short:  { label: '짧게', line: '답은 항목마다 세 줄 안으로 짧게 해줘.' },
  deep:   { label: '자세히', line: '답은 예시와 이유까지 자세히 해줘.' },
};

export const DEFAULT_PROJECTS = `공부: 공부, 강의, 독서, 시험
일: 회사, 회의, 업무, 코드
일상:`;

export function parseProjects(t) {
  return t.split('\n').map((l) => l.trim()).filter(Boolean).map((l) => {
    const [name, rest = ''] = l.split(/:(.*)/s);
    return { name: name.trim(), words: rest.split(',').map((w) => w.trim().toLowerCase()).filter(Boolean) };
  }).filter((p) => p.name);
}

export function guessKind(text) {
  for (const k of ['review', 'question', 'todo']) if (KINDS[k].words.some((w) => text.includes(w))) return k;
  return 'idea';
}

export function guessProject(text, projects) {
  const t = text.toLowerCase();
  return projects.find((p) => p.words.some((w) => t.includes(w)))?.name ?? projects.at(-1)?.name ?? '일상';
}

export function when(ts, now = new Date()) {
  const d = new Date(ts);
  const hm = d.toLocaleTimeString('ko-KR', { hour: 'numeric', minute: '2-digit' });
  if (d.toDateString() === now.toDateString()) return '오늘 ' + hm;
  const y = new Date(now); y.setDate(now.getDate() - 1);
  if (d.toDateString() === y.toDateString()) return '어제 ' + hm;
  return `${d.getMonth() + 1}/${d.getDate()} ${hm}`;
}

/** 검색: 띄어 쓴 낱말이 모두 들어 있는 기록 (내용 · 받은 답 · 프로젝트 · 종류) */
export function matches(note, query) {
  const hay = [note.text, note.answer, note.project, KINDS[note.kind]?.label].join(' ').toLowerCase();
  return query.toLowerCase().split(/\s+/).filter(Boolean).every((w) => hay.includes(w));
}

/** 목록에 보일 기록. 검색 중이면 보낸 것까지 찾고, 중요한 것이 맨 위로 온다 */
export function pick(notes, filter, query = '') {
  const q = query.trim();
  const list = notes.filter((n) => {
    if (q && !matches(n, q)) return false;
    if (filter === 'done') return n.done;
    if (filter === 'all') return q ? true : !n.done;
    if (n.done) return false;
    return KINDS[filter] ? n.kind === filter : n.project === filter;
  });
  return [...list.filter((n) => n.star), ...list.filter((n) => !n.star)];
}

/** AI 요청문: 프로젝트 → 종류 순서로 묶고, 중요한 것에 표시를 단다 */
export function buildPrompt(list, style = 'normal', now = new Date()) {
  const out = ['일상에서 떠오를 때마다 짧게 남긴 메모야. 말로 하거나 대충 쓴 거라 문장이 엉성할 수 있으니 뜻을 짐작해서 읽어줘.',
    '- [궁금] 은 중학생도 알 수 있게 쉽게 설명하고, 내 생각이 맞는지도 짚어줘.',
    '- [할 일] 은 우선순위를 매겨서 바로 시작할 수 있게 계획을 세워줘.',
    '- [후기] 는 고칠 점으로 정리하고, [아이디어] 는 솔직한 의견과 다음 단계를 알려줘.'];
  if (list.some((n) => n.star)) out.push('- ★ 표시한 것부터 먼저 답해줘.');
  if (STYLES[style]?.line) out.push('- ' + STYLES[style].line);
  out.push('애매한 건 질문해줘.', '');
  const ordered = [...list].sort((a, b) => a.at - b.at);
  for (const p of new Set(ordered.map((n) => n.project))) {
    out.push(`## ${p}`);
    for (const k of KIND_ORDER) {
      const g = ordered.filter((n) => n.project === p && n.kind === k);
      if (!g.length) continue;
      out.push(`[${KINDS[k].label}]`);
      for (const n of g) out.push(`- ${n.star ? '★ ' : ''}${n.text} (${when(n.at, now)})`);
    }
    out.push('');
  }
  return out.join('\n').trim();
}

/** 최근 7일 돌아보기: 날마다 몇 개, 종류별 몇 개, 물어본 비율 */
export function weekStats(notes, now = new Date()) {
  const start = new Date(now); start.setHours(0, 0, 0, 0); start.setDate(start.getDate() - 6);
  const days = Array.from({ length: 7 }, (_, i) => {
    const d = new Date(start); d.setDate(start.getDate() + i);
    return { label: i === 6 ? '오늘' : '일월화수목금토'[d.getDay()], key: d.toDateString(), count: 0 };
  });
  const recent = notes.filter((n) => n.at >= start.getTime() && n.at <= now.getTime());
  for (const n of recent) { const d = days.find((x) => x.key === new Date(n.at).toDateString()); if (d) d.count++; }
  const kinds = KIND_ORDER.map((k) => ({ kind: k, count: recent.filter((n) => n.kind === k).length }));
  return { total: recent.length, done: recent.filter((n) => n.done).length, answered: recent.filter((n) => n.answer).length, days, kinds };
}
