---
sidebar: never
hide_toc: true
title: About This Project
---

<script>
  import SiteFooter from '../../components/SiteFooter.svelte';
</script>

## The Idea

I am **Salih Ugur Kimilli**, a data engineer who loves turning raw data into insights. This site started life as <a class="markdown" href="https://saugki1773.github.io/data-engineering-blog/" target="_blank" rel="noopener noreferrer">Superliga Analytics</a> — an end-to-end data engineering project for Danish football built entirely on free, open-source tools: no vendor lock-in, no cloud bills.

The data pipeline was built league-agnostic from the start, so it grew from Denmark to Scotland, Mexico, Turkey and Spain. When the data provider opened up the **Premier League**, it could join the same warehouse with the same model, measured the same way as every other league.

That's how this site was born.

## What Was Built

A fully automated data pipeline that:

- Ingests live match data from <a class="markdown" href="https://www.sportmonks.com/" target="_blank" rel="noopener noreferrer">Sportmonks</a> into a **MotherDuck** cloud data warehouse
- Transforms raw JSON through **Bronze → Silver → Gold** layers using **dbt**
- Serves analytics via this **Evidence.dev** dashboard, deployed on **Vercel**
- Runs nightly via **GitHub Actions**

```sql last_updated
select * from england.last_updated
```

<SiteFooter lastUpdated={last_updated[0]?.last_updated} />
