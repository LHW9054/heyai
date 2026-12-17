// 분류·검색·요청문 규칙 검사: npm test
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { KINDS, DEFAULT_PROJECTS, parseProjects, guessKind, guessProject, matches, pick, buildPrompt, weekStats } from '../public/core.js';

const now = new Date(2026, 11, 17, 12);
const at = (daysAgo) => now.getTime() - daysAgo * 86_400_000;
const notes = [
  { id: 'a', text: '다리는 어떻게 짓지?', kind: 'question', project: '일상', at: at(0), done: false },
  { id: 'b', text: '로그인 화면 고쳐줘', kind: 'todo', project: '일', at: at(1), done: false, star: true },
  { id: 'c', text: '무지개는 왜 둥글까', kind: 'question', project: '공부', at: at(2), done: true, answer: '물방울이 빛을 꺾어서' },
  { id: 'd', text: '오래된 생각', kind: 'idea', project: '일상', at: at(30), done: false },
];

test('말에서 종류와 프로젝트를 알아낸다', () => {
  assert.deepEqual(['건물은 어떻게 짓지?', '버튼 추가해줘', '써봤는데 느려', '고양이 카페'].map(guessKind), ['question', 'todo', 'review', 'idea']);
  const ps = parseProjects(DEFAULT_PROJECTS);
  assert.deepEqual(['회의 준비', '독서 목록', '산책'].map((t) => guessProject(t, ps)), ['일', '공부', '일상']);
  assert.equal(parseProjects(' : 이름 없음\n').length, 0);
});
test('검색은 받은 답과 보낸 것까지 찾는다', () => {
  assert.ok(matches(notes[2], '무지개 물방울'));
  assert.deepEqual(pick(notes, 'all', '물방울').map((n) => n.id), ['c']);
  assert.deepEqual(pick(notes, 'all', '없는말'), []);
});
test('중요한 것이 맨 위, 보낸 것은 따로', () => {
  assert.deepEqual(pick(notes, 'all').map((n) => n.id), ['b', 'a', 'd']);
  assert.deepEqual(pick(notes, 'done').map((n) => n.id), ['c']);
  assert.deepEqual(pick(notes, 'question').map((n) => n.id), ['a']);
  assert.deepEqual(pick(notes, '일').map((n) => n.id), ['b']);
});
test('요청문: 프로젝트로 묶고 ★ 와 답 길이를 넣는다', () => {
  const p = buildPrompt(notes.slice(0, 2), 'short', now);
  assert.ok(p.indexOf('## 일\n[할 일]\n- ★ 로그인') < p.indexOf('## 일상\n[궁금]'));
  assert.match(p, /★ 표시한 것부터/);
  assert.match(p, /세 줄 안으로/);
  assert.doesNotMatch(buildPrompt([notes[0]], 'normal', now), /★|세 줄/);
});
test('이번 주: 7일 안의 것만 센다', () => {
  const s = weekStats(notes, now);
  assert.deepEqual([s.total, s.done, s.answered], [3, 1, 1]);
  assert.deepEqual(s.days.map((d) => d.count), [0, 0, 0, 0, 1, 1, 1]);
  assert.equal(s.days.at(-1).label, '오늘');
});
test('아이폰 앱과 낱말 규칙이 같다', () => {
  const swift = fs.readFileSync(new URL('../ios/App/Store.swift', import.meta.url), 'utf8');
  for (const k of ['todo', 'question', 'review']) {
    const line = swift.match(new RegExp(`${k}Words = \\[(.*)\\]`))[1];
    assert.deepEqual([...line.matchAll(/"([^"]*)"/g)].map((m) => m[1]), KINDS[k].words, k);
  }
});
