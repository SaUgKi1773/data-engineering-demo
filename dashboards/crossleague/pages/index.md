---
sidebar: never
hide_toc: true
title: Cross-League Dashboard
hide_title: true
description: Football leagues side by side.
---

<script>
  import Kpi from '../components/Kpi.svelte';
  import SiteFooter from '../components/SiteFooter.svelte';

  // One fixed colour per league, on every chart.
  const LEAGUES = {
    'Bundesliga': '#008300', 'La Liga': '#2a78d6', 'Liga MX': '#eb6834', 'Premier League': '#4a3aa7',
    'Premiership': '#1baf7a', 'Superliga': '#eda100', 'Süper Lig': '#e87ba4', '2. Bundesliga': '#e34948'
  };
  const TWO_DECIMALS = ['goals_per_match', 'yellow_cards_per_match', 'red_cards_per_match'];

  // Evidence lists tooltip rows in series order. Same look, highest value first;
  // a league without that season is left out.
  const sortedTooltip = (decimals) => (params) =>
    `<span style="font-weight: 600;">${params[0].value[0]}</span>` +
    params
      .filter((p) => p.value[1] != null)
      .sort((a, b) => b.value[1] - a.value[1])
      .map((p) => `<br><span style="font-size: 11px;">${p.marker} ${p.seriesName}</span><span style="float: right; margin-left: 10px; font-size: 12px;">${Number(p.value[1]).toFixed(decimals)}</span>`)
      .join('');
</script>

```sql last_updated
select last_updated from crossleague.last_updated
```

```sql seasons
select distinct season from crossleague.mart_league_season
union all select 'All seasons'
order by season desc
```

```sql current_season
select max(season) as season from crossleague.mart_league_season
```

```sql leagues
select distinct league_name from crossleague.mart_league_season order by league_name
```

```sql measures
select * from (values
  (1,  'Goals per match',           'goals_per_match'),
  (2,  'Home wins (%)',             'home_win_pct'),
  (3,  'Draws (%)',                 'draw_pct'),
  (4,  'Away wins (%)',             'away_win_pct'),
  (5,  'Both teams scored (%)',     'both_scored_pct'),
  (6,  'Shots on target per match', 'shots_on_target_per_match'),
  (7,  'Corners per match',         'corners_per_match'),
  (8,  'Fouls per match',           'fouls_per_match'),
  (9,  'Yellow cards per match',    'yellow_cards_per_match'),
  (10, 'Red cards per match',       'red_cards_per_match')
) t(sort, label, col)
```

```sql by_season
select
  league_name, season,
  sum(matches) as matches, sum(goals) as goals,
  sum(goals)           / nullif(sum(matches), 0)       as goals_per_match,
  100 * sum(home_wins)   / nullif(sum(matches), 0)     as home_win_pct,
  100 * sum(draws)       / nullif(sum(matches), 0)     as draw_pct,
  100 * sum(away_wins)   / nullif(sum(matches), 0)     as away_win_pct,
  100 * sum(both_scored) / nullif(sum(matches), 0)     as both_scored_pct,
  sum(shots_on_target) / nullif(sum(stat_matches), 0)  as shots_on_target_per_match,
  sum(corners)         / nullif(sum(stat_matches), 0)  as corners_per_match,
  sum(fouls)           / nullif(sum(stat_matches), 0)  as fouls_per_match,
  sum(yellow_cards)    / nullif(sum(stat_matches), 0)  as yellow_cards_per_match,
  sum(red_cards)       / nullif(sum(event_matches), 0) as red_cards_per_match
from crossleague.mart_league_season
where league_name in ${inputs.league.value}
group by 1, 2
order by season, league_name
```

```sql by_league
select
  league_name,
  sum(matches) as matches, sum(goals) as goals,
  sum(goals)           / nullif(sum(matches), 0)       as goals_per_match,
  100 * sum(home_wins)   / nullif(sum(matches), 0)     as home_win_pct,
  100 * sum(draws)       / nullif(sum(matches), 0)     as draw_pct,
  100 * sum(away_wins)   / nullif(sum(matches), 0)     as away_win_pct,
  100 * sum(both_scored) / nullif(sum(matches), 0)     as both_scored_pct,
  sum(shots_on_target) / nullif(sum(stat_matches), 0)  as shots_on_target_per_match,
  sum(corners)         / nullif(sum(stat_matches), 0)  as corners_per_match,
  sum(fouls)           / nullif(sum(stat_matches), 0)  as fouls_per_match,
  sum(yellow_cards)    / nullif(sum(stat_matches), 0)  as yellow_cards_per_match,
  sum(red_cards)       / nullif(sum(event_matches), 0) as red_cards_per_match
from crossleague.mart_league_season
where league_name in ${inputs.league.value}
  and ('${inputs.season.value}' = 'All seasons' or season = '${inputs.season.value}')
group by 1
order by league_name
```

```sql total
with scope as (
  select
    case when '${inputs.season.value}' = 'All seasons' or season = '${inputs.season.value}' then 'now' else 'before' end as part, *
  from crossleague.mart_league_season
  where league_name in ${inputs.league.value}
    and ('${inputs.season.value}' = 'All seasons'
         or season = '${inputs.season.value}'
         or season = (select max(season) from crossleague.mart_league_season where season < '${inputs.season.value}'))
)
select
  part,
  count(distinct league_name) as leagues,
  sum(matches) as matches, sum(goals) as goals,
  sum(goals)           / nullif(sum(matches), 0)       as goals_per_match,
  100 * sum(home_wins)   / nullif(sum(matches), 0)     as home_win_pct,
  100 * sum(draws)       / nullif(sum(matches), 0)     as draw_pct,
  100 * sum(away_wins)   / nullif(sum(matches), 0)     as away_win_pct,
  100 * sum(both_scored) / nullif(sum(matches), 0)     as both_scored_pct,
  sum(shots_on_target) / nullif(sum(stat_matches), 0)  as shots_on_target_per_match,
  sum(corners)         / nullif(sum(stat_matches), 0)  as corners_per_match,
  sum(fouls)           / nullif(sum(stat_matches), 0)  as fouls_per_match,
  sum(yellow_cards)    / nullif(sum(stat_matches), 0)  as yellow_cards_per_match,
  sum(red_cards)       / nullif(sum(event_matches), 0) as red_cards_per_match
from scope
group by 1
order by part desc
```

```sql measure_by_league
select league_name, ${inputs.measure.value} as value
from ${by_league}
where ${inputs.measure.value} is not null
order by value desc
```

```sql measure_by_season
select season, league_name, ${inputs.measure.value} as value
from ${by_season}
order by season, league_name
```

```sql results
select league_name, home_win_pct as "Home win", draw_pct as "Draw", away_win_pct as "Away win"
from ${by_league}
order by home_win_pct
```

```sql goal_groups
select
  league_name,
  100 * sum(matches_0_1_goals)    / nullif(sum(matches), 0) as "0-1 goals",
  100 * sum(matches_2_3_goals)    / nullif(sum(matches), 0) as "2-3 goals",
  100 * sum(matches_4_plus_goals) / nullif(sum(matches), 0) as "4+ goals"
from crossleague.mart_league_season
where league_name in ${inputs.league.value}
  and ('${inputs.season.value}' = 'All seasons' or season = '${inputs.season.value}')
group by 1
order by "4+ goals" desc
```

```sql scorers
select
  row_number() over (order by sum(goals) desc, player) as rank,
  player,
  string_agg(distinct club, ', ')        as club,
  string_agg(distinct league_name, ', ') as league,
  sum(goals)                             as goals
from crossleague.mart_scorer_season
where league_name in ${inputs.league.value}
  and ('${inputs.season.value}' = 'All seasons' or season = '${inputs.season.value}')
group by player_sk, player
order by rank
limit 10
```

```sql clubs
select
  row_number() over (order by sum(points) / sum(matches) desc, club) as rank,
  club, league_name,
  sum(matches) as matches, sum(wins) as wins, sum(draws) as draws, sum(losses) as losses,
  sum(goals_for) - sum(goals_against) as goal_difference,
  sum(points) / sum(matches)          as points_per_match
from crossleague.mart_club_season
where league_name in ${inputs.league.value}
  and ('${inputs.season.value}' = 'All seasons' or season = '${inputs.season.value}')
group by club, league_name
order by rank
limit 10
```

<div class="flex flex-wrap items-center justify-between gap-x-6">
<div class="mb-4 mt-2 text-xl font-semibold text-gray-900">Cross-League Dashboard</div>
<div class="filters flex flex-wrap items-center gap-x-2">
{#key current_season[0]?.season}
<Dropdown data={seasons} name=season value=season order="season desc" defaultValue={current_season[0]?.season} title="Season" />
{/key}
<Dropdown data={leagues} name=league value=league_name multiple=true selectAllByDefault=true title="League" />
</div>
</div>

{#if total.length}
{@const now = total[0]}
{@const before = total[1]?.leagues === now.leagues ? total[1] : null}
<div class="mb-4 grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-6">
<Kpi label="Matches" value={now.matches} />
<Kpi label="Goals" value={now.goals} />
<Kpi label="Goals per match" value={now.goals_per_match} previous={before?.goals_per_match} decimals={2} />
<Kpi label="Home wins" value={now.home_win_pct} previous={before?.home_win_pct} decimals={1} suffix="%" />
<Kpi label="Yellow cards per match" value={now.yellow_cards_per_match} previous={before?.yellow_cards_per_match} decimals={2} />
<Kpi label="Red cards per match" value={now.red_cards_per_match} previous={before?.red_cards_per_match} decimals={2} />
</div>
{/if}

<div class="mb-4 rounded-lg border border-gray-200 bg-white p-4">
<div class="text-sm font-semibold text-gray-900">League comparison</div>
<div class="mb-3 text-xs text-gray-500">Shots on target, corners, fouls and cards are per match, both teams together</div>
<DataTable data={by_league} rows=all totalRow=true rowShading=false>
<Column id=league_name title="League" totalAgg="Total" />
<Column id=matches title="Matches" fmt='#,##0' />
<Column id=goals title="Goals" fmt='#,##0' />
<Column id=goals_per_match title="Goals / match" fmt='0.00' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.goals_per_match} totalFmt='0.00' />
<Column id=home_win_pct title="Home win %" fmt='0.0' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.home_win_pct} totalFmt='0.0' />
<Column id=draw_pct title="Draw %" fmt='0.0' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.draw_pct} totalFmt='0.0' />
<Column id=away_win_pct title="Away win %" fmt='0.0' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.away_win_pct} totalFmt='0.0' />
<Column id=both_scored_pct title="Both scored %" fmt='0.0' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.both_scored_pct} totalFmt='0.0' />
<Column id=shots_on_target_per_match title="Shots on target" fmt='0.0' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.shots_on_target_per_match} totalFmt='0.0' />
<Column id=corners_per_match title="Corners" fmt='0.0' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.corners_per_match} totalFmt='0.0' />
<Column id=fouls_per_match title="Fouls" fmt='0.0' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.fouls_per_match} totalFmt='0.0' />
<Column id=yellow_cards_per_match title="Yellow cards" fmt='0.00' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.yellow_cards_per_match} totalFmt='0.00' />
<Column id=red_cards_per_match title="Red cards" fmt='0.00' contentType=colorscale colorScale={['#ffffff','#9dc3ea']} totalAgg={total[0]?.red_cards_per_match} totalFmt='0.00' />
</DataTable>
</div>

<div class="mb-4 rounded-lg border border-gray-200 bg-white p-4">
<div class="filters flex flex-wrap items-center justify-between gap-x-2">
<div class="text-sm font-semibold text-gray-900">{inputs.measure?.label ?? 'Goals per match'}</div>
<Dropdown data={measures} name=measure value=col label=label order=sort defaultValue="goals_per_match" title="Measure" />
</div>
<div class="grid grid-cols-1 gap-6 lg:grid-cols-2">
<div>
<div class="mt-2 text-xs text-gray-500">By league, {inputs.season?.value}</div>
<BarChart data={measure_by_league} x=league_name y=value series=league_name type=stacked swapXY=true seriesColors={LEAGUES} legend=false labels=true stackTotalLabel=false sort=false yAxisLabels=false yGridlines=false yFmt={TWO_DECIMALS.includes(inputs.measure?.value) ? '0.00' : '0.0'} chartAreaHeight=230 />
</div>
<div>
<div class="mt-2 text-xs text-gray-500">By season</div>
<LineChart data={measure_by_season} x=season y=value series=league_name seriesColors={LEAGUES} yScale=true sort=false markers=true yFmt={TWO_DECIMALS.includes(inputs.measure?.value) ? '0.00' : '0.0'} chartAreaHeight=215 echartsOptions={{ legend: { itemGap: 4, itemWidth: 19, textStyle: { fontSize: 11 } }, tooltip: { formatter: sortedTooltip(TWO_DECIMALS.includes(inputs.measure?.value) ? 2 : 1) } }} />
</div>
</div>
</div>

<div class="mb-4 grid grid-cols-1 gap-4 lg:grid-cols-2">
<div class="rounded-lg border border-gray-200 bg-white p-4">
<div class="text-sm font-semibold text-gray-900">Match results (%)</div>
<BarChart data={results} x=league_name y={['Home win','Draw','Away win']} type=stacked swapXY=true colorPalette={['#1f5fa8','#c9d1da','#7fb0e0']} labels=true stackTotalLabel=false sort=false yFmt='0' yMax=100 yAxisLabels=false yGridlines=false chartAreaHeight=230 />
</div>
<div class="rounded-lg border border-gray-200 bg-white p-4">
<div class="text-sm font-semibold text-gray-900">Goals in a match (% of matches)</div>
<BarChart data={goal_groups} x=league_name y={['0-1 goals','2-3 goals','4+ goals']} type=stacked swapXY=true colorPalette={['#c9dcf0','#7fb0e0','#1f5fa8']} labels=true stackTotalLabel=false sort=false yFmt='0' yMax=100 yAxisLabels=false yGridlines=false chartAreaHeight=230 />
</div>
</div>

<div class="mb-4 grid grid-cols-1 gap-4 lg:grid-cols-2">
<div class="rounded-lg border border-gray-200 bg-white p-4">
<div class="mb-3 text-sm font-semibold text-gray-900">Top scorers</div>
<DataTable data={scorers} rows=10 rowShading=false>
<Column id=rank title="#" align=center />
<Column id=player title="Player" />
<Column id=goals title="Goals" fmt='0' contentType=bar barColor='#9dc3ea' />
<Column id=club title="Club" wrap=true />
<Column id=league title="League" wrap=true />
</DataTable>
</div>
<div class="rounded-lg border border-gray-200 bg-white p-4">
<div class="mb-3 text-sm font-semibold text-gray-900">Top clubs by points per match</div>
<DataTable data={clubs} rows=10 rowShading=false>
<Column id=rank title="#" align=center />
<Column id=club title="Club" />
<Column id=league_name title="League" />
<Column id=matches title="MP" fmt='0' />
<Column id=wins title="W" fmt='0' />
<Column id=draws title="D" fmt='0' />
<Column id=losses title="L" fmt='0' />
<Column id=goal_difference title="GD" fmt='0' />
<Column id=points_per_match title="Points / match" fmt='0.00' contentType=bar barColor='#9dc3ea' />
</DataTable>
</div>
</div>

<SiteFooter lastUpdated={last_updated[0]?.last_updated} />
