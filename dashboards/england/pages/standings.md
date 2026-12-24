---
sidebar: never
hide_toc: true
title: Standings
---

<script>
  import SiteFooter from '../../components/SiteFooter.svelte';
</script>



```sql seasons
select season from (
  select season, max(is_current_season::int) as is_current
  from england.mart_standings
  group by season
) order by is_current desc, season desc
```

```sql rounds
select
    min(match_round_number) as min_round,
    max(match_round_number) as max_round
from england.mart_standings
where season = '${inputs.season.value}'
  and result in ('Win', 'Draw', 'Loss')
```

<details class="mb-6 rounded-xl border border-blue-100 bg-blue-50">
  <summary class="cursor-pointer px-4 py-3 text-sm font-semibold text-blue-700 flex items-center gap-2">
    ℹ️ How does the Premier League season work?
  </summary>
  <div class="px-4 pb-4 pt-2 text-sm text-gray-700 space-y-3">
    <p><strong>One table, start to finish.</strong> Twenty clubs play each other twice, home and away: 38 rounds, 380 matches. The club on top at the end is champion. There is no split and no play-off.</p>
    <p><strong>Level on points?</strong> Goal difference decides, then goals scored.</p>
    <p><strong>At stake:</strong> the top places lead to the Champions League, the next ones to the Europa League and Conference League. How many clubs qualify varies by season and depends on the cup winners. The bottom three are relegated to the Championship.</p>
    <p><strong>Points deductions are not included.</strong> This table counts points won on the pitch. In 2023/24 Everton lost 8 points and Nottingham Forest 4, so the official table for that season is different.</p>
  </div>
</details>

{#key seasons[0]?.season}
<Dropdown data={seasons} name=season value=season label=season order="season desc" defaultValue={seasons[0]?.season} />
{/key}

{#key `${inputs.season.value}:${rounds[0]?.max_round}`}
<div style="padding:0 1.5rem 0 0;">
<Slider name=round data={rounds} minColumn=min_round maxColumn=max_round defaultValue=max_round title="Show standings as of round" size=full showInput=true fmt=num0 />
</div>
{/key}

```sql regular
select
    row_number() over (order by pts desc, gd desc, gf desc) as rank,
    team_name as team, team_short_name as team_short,
    '<div style="display:flex;align-items:center;gap:6px;"><img src="' || team_logo || '" style="height:20px;width:20px;object-fit:contain;" onerror="this.style.display=''none''"><span>' || team_name || '</span></div>'       as team_col,
    '<div style="display:flex;align-items:center;gap:6px;"><img src="' || team_logo || '" style="height:20px;width:20px;object-fit:contain;" onerror="this.style.display=''none''"><span>' || team_short_name || '</span></div>' as team_col_mobile,
    gp, w, d, l, gf, ga, gd, pts
from (
    select
        team_name,
        team_short_name,
        max(team_logo)                                    as team_logo,
        count(distinct match_id)                          as gp,
        sum(case when result = 'Win'  then 1 else 0 end) as w,
        sum(case when result = 'Draw' then 1 else 0 end) as d,
        sum(case when result = 'Loss' then 1 else 0 end) as l,
        sum(goals_scored)                                 as gf,
        sum(goals_conceded)                               as ga,
        sum(goals_scored) - sum(goals_conceded)           as gd,
        sum(points_earned)                                as pts
    from england.mart_standings
    where season = '${inputs.season.value}'
      and result in ('Win', 'Draw', 'Loss')
      and match_round_number <= ${inputs.round ?? 999}
    group by team_name, team_short_name
)
```

```sql all_teams
select
    team_short_name as team,
    sum(points_earned)                                as pts,
    sum(case when result = 'Win'  then 1 else 0 end)  as w,
    sum(case when result = 'Draw' then 1 else 0 end)  as d,
    sum(case when result = 'Loss' then 1 else 0 end)  as l
from england.mart_standings
where season = '${inputs.season.value}'
  and result in ('Win', 'Draw', 'Loss')
  and match_round_number <= ${inputs.round ?? 999}
group by team_short_name
order by pts desc
```

## {inputs.season.label} Season Standings

<p style="font-size:0.8rem;color:#6b7280;margin:-0.5rem 0 1rem 0;">Showing the table <strong>as of round {inputs.round}</strong>. Drag the slider above to step back through the season.</p>

<div class="standings-table block md:hidden">
<DataTable data={regular} rows=20>
    <Column id=rank title="#"   align=center />
    <Column id=team_col_mobile title="Team" contentType=html width="max-content" />
    <Column id=gp   title="GP"  align=center />
    <Column id=w    title="W"   align=center />
    <Column id=d    title="D"   align=center />
    <Column id=l    title="L"   align=center />
    <Column id=gd   title="GD"  align=center />
    <Column id=pts  title="Pts" align=center contentType=colorscale colorPalette={['white','#6366f1']} />
</DataTable>
</div>
<div class="standings-table hidden md:block">
<DataTable data={regular} rows=20>
    <Column id=rank title="#"   align=center />
    <Column id=team_col title="Team" contentType=html />
    <Column id=gp   title="GP"  align=center />
    <Column id=w    title="W"   align=center />
    <Column id=d    title="D"   align=center />
    <Column id=l    title="L"   align=center />
    <Column id=gf   title="GF"  align=center />
    <Column id=ga   title="GA"  align=center />
    <Column id=gd   title="GD"  align=center />
    <Column id=pts  title="Pts" align=center contentType=colorscale colorPalette={['white','#6366f1']} />
</DataTable>
</div>

---

<BarChart
    data={all_teams}
    x=team
    y=pts
    title="Points by Team — {inputs.season.label}"
    yAxisTitle="Points"
    xAxisTitle="Team"
    sort=false
    swapXY=true
/>

<BarChart
    data={all_teams}
    x=team
    y={['w','d','l']}
    title="Wins, Draws & Losses by Team — {inputs.season.label}"
    yAxisTitle="Matches"
    xAxisTitle="Team"
    sort=false
    swapXY=true
    type=stacked
    colorPalette={['#22c55e','#eab308','#ef4444']}
/>

```sql last_updated
select * from england.last_updated
```

<SiteFooter lastUpdated={last_updated[0]?.last_updated} />
