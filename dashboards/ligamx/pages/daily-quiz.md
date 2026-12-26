---
sidebar: never
hide_toc: true
title: Daily Data Quiz
description: "A Liga MX data game: five questions made from the data itself, refreshed every day. How many can you get right?"
---

<script>
  import DailyQuiz from '../../components/DailyQuiz.svelte';
  import SiteFooter from '../../components/SiteFooter.svelte';
</script>

```sql last_updated
select * from ligamx.last_updated
```

```sql quiz
select * from ligamx.mart_daily_quiz order by question_number, option_number
```

<p style="font-size:0.75rem;color:#6b7280;margin:0 0 1.25rem 0;font-style:italic;">A data game: five questions made from the data itself, refreshed every day.</p>

<DailyQuiz data={quiz} brand="Liga MX Analytics" accent="#006847" />

<SiteFooter lastUpdated={last_updated[0]?.last_updated} />
