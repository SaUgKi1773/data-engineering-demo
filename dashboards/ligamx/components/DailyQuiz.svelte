<script>
  // The daily quiz: one question at a time, then the score.
  // Questions and answers come from mart_daily_quiz. Progress and streak are kept
  // in the visitor's own browser only.
  import { onMount } from 'svelte';
  import { navGroups } from './navItems.js';

  export let data = [];
  export let brand = '';
  export let accent = '#3d2f8f';

  const DAY_KEY = 'daily_quiz_today';
  const STREAK_KEY = 'daily_quiz_streak';
  const ROUND_DAY = 'Last Round Tuesday';   // the theme day, see mart_daily_quiz
  const pages = new Map(navGroups.flatMap((g) => g.items).map((i) => [i.href, i.label]));

  // Where to see the answer; nothing when the page is not on this site
  function link(q) {
    if (!q.page) return null;
    if (q.page.startsWith('/match-analysis')) return 'See it in Match Analysis';
    return pages.has(q.page) ? `See it in ${pages.get(q.page)}: ${q.where}` : null;
  }

  let answers = {};   // question number → chosen option text
  let joker = null;   // the 50/50, once per quiz: { n: question number, gone: the two wrong options it removed }
  let jokerInfo = false;   // is the explanation next to the Joker open
  let step = 0;       // index of the question on screen; 5 = the result
  let streak = 0;
  let ready = false;
  let copied = false;

  $: rows = Array.from(data ?? []);
  $: questions = Object.values(
    rows.reduce((all, r) => {
      const n = Number(r.question_number);
      all[n] ??= { n, category: r.category, text: r.question, page: r.page, where: r.where_to_look, bars: r.chart ? r.chart.split(',').map(Number) : null, barsTitle: r.chart_title, labels: r.chart_labels?.split(','), options: [] };
      all[n].options.push({ text: r.option, correct: r.is_correct, detail: r.detail });
      return all;
    }, {})
  );
  $: date = rows[0]?.quiz_date;
  $: weekday = date ? new Date(date).getUTCDay() : null;
  $: isRoundDay = weekday === 2;
  // Saved answers only count for exactly these questions
  $: signature = date + questions.map((q) => q.text + q.options.map((o) => o.text)).join('|');

  $: question = questions[step];
  $: chosen = question ? answers[question.n] : null;
  $: isRight = (q) => q.options.find((o) => o.correct)?.text === answers[q.n];
  $: withJoker = (q) => joker?.n === q.n;
  // Right with the Joker counts, but it is yellow
  $: mark = (q) => (!isRight(q) ? 'wrong' : withJoker(q) ? 'joker' : 'right');
  $: score = questions.filter(isRight).length;
  $: squares = questions.map((q) => ({ right: '🟩', joker: '🟨', wrong: '🟥' })[mark(q)]).join('');
  $: verdict = score === 5 && joker ? 'All five, with a little help from the Joker.' : ['Tough day. Tomorrow is a new one.', 'One on the board.', 'Not bad.', 'Solid.', 'So close to perfect.', 'Perfect!'][score];

  const read = (key) => { try { return JSON.parse(localStorage.getItem(key)); } catch { return null; } };
  const write = (key, value) => { try { localStorage.setItem(key, JSON.stringify(value)); } catch {} };
  const dayBefore = (d) => new Date(Date.parse(d) - 86400000).toISOString().slice(0, 10);

  let mounted = false;
  onMount(() => (mounted = true));
  $: if (mounted && questions.length && !ready) {
    const saved = read(DAY_KEY);
    if (saved?.signature === signature) ({ answers, step, joker = null } = saved);
    const s = read(STREAK_KEY);
    streak = s && (s.date === date || s.date === dayBefore(date)) ? s.days : 0;
    ready = true;
  }

  const save = () => write(DAY_KEY, { signature, answers, step, joker });

  function answer(option) {
    if (chosen) return;
    answers = { ...answers, [question.n]: option.text };
    save();
  }

  function playJoker() {
    if (joker || chosen) return;
    const wrong = question.options.filter((o) => !o.correct).map((o) => o.text);
    wrong.splice(Math.floor(Math.random() * wrong.length), 1);   // one wrong answer stays
    joker = { n: question.n, gone: wrong };
    save();
  }

  function next() {
    step += 1;
    jokerInfo = false;
    if (step === questions.length && read(STREAK_KEY)?.date !== date) {
      streak += 1;
      write(STREAK_KEY, { date, days: streak });
    }
    save();
  }

  // Phones open their share menu, computers copy the text
  async function share() {
    const text = `${brand} · ${isRoundDay ? ROUND_DAY : 'Data Quiz'} ${squares} ${score}/${questions.length}\n${window.location.origin}/daily-quiz`;
    try {
      if (navigator.share && window.matchMedia('(pointer: coarse)').matches) return await navigator.share({ text });
      await navigator.clipboard.writeText(text);
      copied = true;
      setTimeout(() => (copied = false), 2000);
    } catch {}
  }

  // Bars around a zero line, in a box of 100 x 124; zero itself is a thin mark on the line.
  // The axis counts one by one up to 8, then in bigger steps.
  const layout = (bars) => {
    const up = Math.max(0, ...bars), down = Math.max(0, ...bars.map((b) => -b)), unit = 96 / Math.max(1, up + down), w = 100 / bars.length;
    const y = (value) => 14 + (up - value) * unit;
    const step = Math.max(1, Math.ceil((up + down) / 8)), ticks = [];
    for (let t = -Math.floor(down / step) * step; t <= up; t += step) ticks.push({ value: t, y: y(t) });
    return {
      ticks,
      bars: bars.map((b, i) => ({
        value: b, x: i * w + w * 0.15, w: w * 0.7,
        y: b === 0 ? y(0) - 1.5 : y(Math.max(b, 0)), h: b === 0 ? 3 : Math.abs(b) * unit
      }))
    };
  };
</script>

{#if questions.length && ready}
<div class="mx-auto max-w-2xl">
  <div class="overflow-hidden rounded-2xl border border-gray-200 bg-white shadow-sm">
    {#if isRoundDay}
      <div class="flex flex-wrap items-baseline justify-between gap-x-4 px-5 py-3 text-white md:px-7" style="background:{accent};">
        <span class="text-base font-bold tracking-tight md:text-lg">⚽ {ROUND_DAY}</span>
        <span class="text-xs opacity-80">Five questions about the last game week</span>
      </div>
    {/if}
    <div class="p-5 md:p-7">

    <div class="mb-5 flex items-center justify-between gap-4">
      <div class="text-[11px] font-semibold uppercase tracking-widest text-gray-400">
        {question ? question.category : 'Your result'}
      </div>
      <div class="flex gap-1.5" aria-label="Progress">
        {#each questions as q, i}
          <span class="h-2 w-6 rounded-full" style="background:{answers[q.n] ? { right: '#16a34a', joker: '#eab308', wrong: '#dc2626' }[mark(q)] : i === step ? '#4b5563' : '#e5e7eb'};"></span>
        {/each}
      </div>
    </div>

    {#if question}
      <div class="mb-1 text-xs text-gray-400">Question {step + 1} of {questions.length}</div>
      <div class="mb-5 text-lg font-semibold leading-snug text-gray-900 md:text-xl">{question.text}</div>

      {#if question.bars}
        {@const isResults = question.bars.some((b) => b < 0)}
        {@const chart = layout(question.bars)}
        <div class="mb-5 rounded-xl bg-gray-50 px-3 py-3">
          <div class="mb-2 flex flex-wrap items-center justify-between gap-x-4 gap-y-1 px-1 text-xs text-gray-600">
            <span class="font-medium">{question.barsTitle}</span>
            {#if isResults}
              <span class="flex gap-3">
                {#each [['Won', '#16a34a'], ['Drawn', '#9ca3af'], ['Lost', '#dc2626']] as [label, colour]}
                  <span class="flex items-center gap-1"><span class="h-2 w-2 rounded-sm" style="background:{colour};"></span>{label}</span>
                {/each}
              </span>
            {/if}
          </div>
          <div class="flex gap-1.5">
            <div class="relative h-36 w-5 flex-shrink-0 text-right text-[10px] text-gray-400 md:text-xs">
              {#each chart.ticks as t}
                <span class="absolute right-0 -translate-y-1/2 leading-none" style="top:{t.y / 1.24}%;">{isResults && t.value > 0 ? '+' : ''}{t.value}</span>
              {/each}
            </div>
            <div class="min-w-0 flex-1">
              <div class="relative h-36">
                <svg viewBox="0 0 100 124" preserveAspectRatio="none" class="block h-full w-full" role="img" aria-label="Bars: {question.bars.join(', ')}">
                  {#each chart.ticks as t}
                    <line x1="0" x2="100" y1={t.y} y2={t.y} stroke={t.value === 0 ? '#d1d5db' : '#e5e7eb'} stroke-width="1" vector-effect="non-scaling-stroke" />
                  {/each}
                  {#each chart.bars as b}
                    <rect x={b.x} y={b.y} width={b.w} height={b.h} fill={b.value === 0 ? '#9ca3af' : !isResults ? accent : b.value > 0 ? '#16a34a' : '#dc2626'} />
                  {/each}
                </svg>
              </div>
              {#if question.labels}
              <div class="mt-1 flex border-t border-gray-200 pt-1 text-center text-[10px] text-gray-400 md:text-xs">
                {#each question.labels as label}<span class="flex-1">{label}</span>{/each}
              </div>
              {/if}
            </div>
          </div>
        </div>
      {/if}

      <div class="grid gap-2.5">
        {#each question.options as option}
          {@const gone = withJoker(question) && joker.gone.includes(option.text)}
          <button
            type="button"
            disabled={!!chosen || gone}
            on:click={() => answer(option)}
            class="flex min-h-[3rem] w-full items-center justify-between gap-3 rounded-xl border px-4 py-2.5 text-left text-sm font-medium transition-colors
              {!chosen && gone ? 'border-dashed border-gray-200 bg-gray-50 text-gray-300 line-through'
                : !chosen ? 'border-gray-200 bg-white text-gray-800 hover:border-gray-400 hover:bg-gray-50'
                : option.correct && mark(question) === 'joker' ? 'border-yellow-500 bg-yellow-50 text-yellow-900'
                : option.correct ? 'border-green-600 bg-green-50 text-green-900'
                : option.text === chosen ? 'border-red-500 bg-red-50 text-red-900'
                : 'border-gray-200 bg-white text-gray-500'}"
          >
            <span>{#if chosen && option.correct}✓ {:else if option.text === chosen}✗ {/if}{option.text}</span>
            {#if chosen}<span class="flex-shrink-0 text-xs font-normal opacity-80">{option.detail}</span>{/if}
          </button>
        {/each}
      </div>

      {#if !chosen && !joker}
        <div class="mt-4 flex items-center justify-center gap-1">
          <button type="button" on:click={playJoker} class="rounded-full border border-yellow-500 bg-yellow-50 px-4 py-2 text-sm font-semibold text-yellow-900 transition-colors hover:bg-yellow-100">🃏 Joker</button>
          <button type="button" on:click={() => (jokerInfo = !jokerInfo)} aria-label="What does the Joker do?" aria-expanded={jokerInfo} class="group p-2">
            <span class="flex h-5 w-5 items-center justify-center rounded-full bg-blue-600 font-serif text-xs font-bold italic leading-none text-white transition-colors group-hover:bg-blue-700">i</span>
          </button>
        </div>
        {#if jokerInfo}
          <div class="mt-2 text-center text-xs text-gray-600" role="status">You have one Joker a day. It takes away two wrong answers.</div>
        {/if}
      {/if}

      {#if chosen}
        <div class="mt-5 flex flex-wrap items-center justify-between gap-3" aria-live="polite">
          <div class="text-sm">
            <span class="font-semibold {{ right: 'text-green-700', joker: 'text-yellow-700', wrong: 'text-red-600' }[mark(question)]}">{{ right: 'Correct!', joker: 'Correct, with the Joker!', wrong: 'Not this time.' }[mark(question)]}</span>
            {#if link(question)}
              <a href={question.page} class="mt-1 block text-xs text-gray-500 underline underline-offset-2 hover:text-gray-900">{link(question)}</a>
            {/if}
          </div>
          <button type="button" on:click={next} class="rounded-full px-5 py-2 text-sm font-semibold text-white transition-opacity hover:opacity-90" style="background:{accent};">
            {step + 1 === questions.length ? 'See your score' : 'Next question'}
          </button>
        </div>
      {/if}

    {:else}
      <div class="py-4 text-center">
        <div class="text-5xl font-bold tracking-tight text-gray-900">{score}<span class="text-gray-300">/{questions.length}</span></div>
        <div class="mt-3 text-2xl tracking-widest">{squares}</div>
        <div class="mt-3 text-sm text-gray-600">{verdict} {streak > 1 ? `${streak} days in a row 🔥` : ''}</div>
        <button type="button" on:click={share} class="mt-5 rounded-full px-6 py-2.5 text-sm font-semibold text-white transition-opacity hover:opacity-90" style="background:{accent};">
          {copied ? 'Copied!' : 'Share your result'}
        </button>
        <div class="mt-3 text-xs text-gray-400">{weekday === 1 ? `Tomorrow: ${ROUND_DAY}` : 'Five new questions tomorrow'}</div>
      </div>

      <div class="mt-3 divide-y divide-gray-100 border-t border-gray-100">
        {#each questions as q}
          {@const right = q.options.find((o) => o.correct)}
          <div class="flex gap-3 py-3 text-sm">
            <span class="font-semibold {{ right: 'text-green-700', joker: 'text-yellow-700', wrong: 'text-red-600' }[mark(q)]}">{isRight(q) ? '✓' : '✗'}</span>
            <div>
              <div class="text-gray-500">{q.text}</div>
              <div class="font-medium text-gray-900">{right.text} <span class="font-normal text-gray-500">({right.detail})</span></div>
              {#if link(q)}<a href={q.page} class="text-xs text-gray-400 underline underline-offset-2 hover:text-gray-900">{link(q)}</a>{/if}
            </div>
          </div>
        {/each}
      </div>
    {/if}
    </div>
  </div>
</div>
{/if}
