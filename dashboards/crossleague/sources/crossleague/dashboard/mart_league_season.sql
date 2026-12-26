-- Grain: one row per league per season (football year, e.g. 2025/26; Mexico's
-- two tournaments of a year share it). Additive counts only: the dashboard sums
-- them over any filter and divides afterwards. Each group of measures carries
-- the number of matches that reported it.
WITH matches AS (
    SELECT
        f.match_sk,
        l.league_name,
        LEFT(CASE l.league_id
            WHEN 271    THEN d.season_denmark
            WHEN 501    THEN d.season_scotland
            WHEN 8      THEN d.season_england
            WHEN 82     THEN d.season_germany
            WHEN 68013  THEN d.season_germany_2
            WHEN 119924 THEN d.season_spain
            WHEN 173537 THEN d.season_turkey
            WHEN 223746 THEN d.season_mexico
        END, 7) AS season,
        MAX(f.goals_scored) FILTER (WHERE ts.team_side = 'Home') AS home_goals,
        MAX(f.goals_scored) FILTER (WHERE ts.team_side = 'Away') AS away_goals,
        SUM(f.corner_kicks)                                      AS corners,
        SUM(f.yellow_cards)                                      AS yellow_cards,
        -- one provider reports these per team, the other per player
        SUM(COALESCE(f.shots_on_target, p.shots_on_target))      AS shots_on_target,
        SUM(COALESCE(f.fouls, p.fouls))                          AS fouls
    FROM superligaen.gold.fct_team_matches      f
    JOIN superligaen.gold.dim_league       l  ON l.league_sk       = f.league_sk
    JOIN superligaen.gold.dim_date         d  ON d.date_sk         = f.date_sk
    JOIN superligaen.gold.dim_match        m  ON m.match_sk        = f.match_sk
    JOIN superligaen.gold.dim_match_result r  ON r.match_result_sk = f.match_result_sk
    JOIN superligaen.gold.dim_team_side    ts ON ts.team_side_sk   = f.team_side_sk
    LEFT JOIN (
        SELECT match_sk, team_sk,
               SUM(shots_on_target) AS shots_on_target,
               SUM(fouls_committed) AS fouls
        FROM superligaen.gold.fct_player_appearances
        GROUP BY 1, 2
    ) p ON p.match_sk = f.match_sk AND p.team_sk = f.team_sk
    WHERE m.match_type = 'Regular League'
      AND r.match_result IN ('Win', 'Draw', 'Loss')
    GROUP BY 1, 2, 3
),
-- Red cards come from the events: a second yellow is a separate event at one
-- provider and a red card at the other, and the team totals miss some of them.
reds AS (
    SELECT e.match_sk,
           COUNT(*) FILTER (WHERE et.event_type_name IN ('Red Card', 'Second Yellow Card')) AS red_cards
    FROM superligaen.gold.fct_match_events          e
    JOIN superligaen.gold.dim_match_event_type et ON et.match_event_type_sk = e.match_event_type_sk
    GROUP BY 1
)
SELECT
    league_name,
    season,
    COUNT(*)::DOUBLE                                                 AS matches,
    SUM(home_goals + away_goals)::DOUBLE                             AS goals,
    (COUNT(*) FILTER (WHERE home_goals > away_goals))::DOUBLE        AS home_wins,
    (COUNT(*) FILTER (WHERE home_goals = away_goals))::DOUBLE        AS draws,
    (COUNT(*) FILTER (WHERE home_goals < away_goals))::DOUBLE        AS away_wins,
    (COUNT(*) FILTER (WHERE home_goals > 0 AND away_goals > 0))::DOUBLE AS both_scored,
    (COUNT(*) FILTER (WHERE home_goals + away_goals <= 1))::DOUBLE   AS matches_0_1_goals,
    (COUNT(*) FILTER (WHERE home_goals + away_goals IN (2, 3)))::DOUBLE AS matches_2_3_goals,
    (COUNT(*) FILTER (WHERE home_goals + away_goals >= 4))::DOUBLE   AS matches_4_plus_goals,
    -- a match without a single corner is one whose statistics were not recorded
    (COUNT(*) FILTER (WHERE corners > 0))::DOUBLE                    AS stat_matches,
    (SUM(shots_on_target) FILTER (WHERE corners > 0))::DOUBLE        AS shots_on_target,
    (SUM(corners)         FILTER (WHERE corners > 0))::DOUBLE        AS corners,
    (SUM(fouls)           FILTER (WHERE corners > 0))::DOUBLE        AS fouls,
    (SUM(yellow_cards)    FILTER (WHERE corners > 0))::DOUBLE        AS yellow_cards,
    COUNT(reds.red_cards)::DOUBLE                                    AS event_matches,
    SUM(reds.red_cards)::DOUBLE                                      AS red_cards
FROM matches
LEFT JOIN reds USING (match_sk)
WHERE season >= '2020/21'
GROUP BY 1, 2
ORDER BY 1, 2
