---
sidebar: never
hide_toc: true
title: Daily Data Quiz
description: "A Süper Lig data game: five questions made from the data itself, refreshed every day. How many can you get right?"
---

<script>
  import DailyQuiz from '../../components/DailyQuiz.svelte';
  import SiteFooter from '../../components/SiteFooter.svelte';
</script>

```sql last_updated
select * from turkey.last_updated
```

```sql quiz
select * from turkey.mart_daily_quiz order by question_number, option_number
```

<p style="font-size:0.75rem;color:#6b7280;margin:0 0 1.25rem 0;font-style:italic;">A data game: five questions made from the data itself, refreshed every day.</p>

<DailyQuiz data={quiz} brand="Süper Lig Analytics" accent="#a80812" />

<SiteFooter lastUpdated={last_updated[0]?.last_updated} />
