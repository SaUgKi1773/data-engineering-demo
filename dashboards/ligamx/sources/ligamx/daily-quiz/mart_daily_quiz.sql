-- Today's quiz: five questions with four options each.
-- Grain: one row per question and option.
--
-- Only the question types are written here. Clubs, players, seasons and answers
-- all come from gold, so the same question can have another answer next month.
--   * Every answer can be found on a page of this site (answer_pages).
--   * The right answer is first in the ranking, the wrong ones are the next three.
--   * A tie for first place: the question sits out that day.
--   * A measure is only used in a season where every match has it. Goalscorers
--     need a lead that is bigger than the number of goals without an event.
--   * The date picks the questions, so a second build on the same day and data
--     gives the same quiz.
WITH settings AS (
    SELECT 223746 AS league_id, CURRENT_DATE AS today
),
matches AS (
    SELECT
        f.match_sk, m.match_id, d.date, m.match_name,
        d.season_mexico                             AS season,
        m.match_round_number                         AS round,
        m.match_type = 'Regular League'              AS in_table,
        t.team_name                                  AS club,
        o.opponent_team_name                         AS opponent,
        ts.team_side                                 AS side,
        r.match_result                               AS result,
        f.team_sk, f.goals_scored, f.goals_conceded, f.corner_kicks, f.ball_possession_pct, f.fouls, f.goalkeeper_saves,
        f.shots_on_target, f.shots_on_target + f.shots_off_target + COALESCE(f.shots_blocked, 0) AS shots,
        f.passes_successful, f.passes_total, f.key_passes, f.big_chances_created, f.passes_final_third, f.expected_assists,
        f.dribbles_successful, f.dribbles, f.tackles_successful, f.tackles, f.interceptions, f.clearances,
        f.aerial_duels_successful, f.aerial_duels
    FROM superligaen.gold.fct_team_matches       f
    JOIN superligaen.gold.dim_league        l  ON l.league_sk         = f.league_sk
    JOIN superligaen.gold.dim_date          d  ON d.date_sk           = f.date_sk
    JOIN superligaen.gold.dim_match         m  ON m.match_sk          = f.match_sk
    JOIN superligaen.gold.dim_team          t  ON t.team_sk           = f.team_sk
    JOIN superligaen.gold.dim_opponent_team o  ON o.opponent_team_sk  = f.opponent_team_sk
    JOIN superligaen.gold.dim_team_side     ts ON ts.team_side_sk     = f.team_side_sk
    JOIN superligaen.gold.dim_match_result  r  ON r.match_result_sk   = f.match_result_sk
    WHERE l.league_id = (SELECT league_id FROM settings)
      AND d.season_mexico >= '2020/21'
),
played AS (
    SELECT * FROM matches
    WHERE result IN ('Win', 'Draw', 'Loss') AND date < (SELECT today FROM settings)
),
goals AS (
    SELECT p.*, pl.player_name AS player, pl.player_id IS NOT NULL AS has_player,
           mm.minute_bucket, mm.minute_bucket_sort, mm.minute_of_match, mm.stoppage_offset,
           et.event_type_name NOT IN ('Goal', 'Penalty') AS is_own_goal
    FROM superligaen.gold.fct_match_events          e
    JOIN superligaen.gold.dim_match_event_type et ON et.match_event_type_sk = e.match_event_type_sk
    JOIN superligaen.gold.dim_match_minute     mm ON mm.match_minute_sk     = e.match_minute_sk
    JOIN superligaen.gold.dim_player           pl ON pl.player_sk           = e.player_sk
    JOIN played                                p  ON p.match_sk = e.match_sk AND p.team_sk = e.team_sk
    WHERE et.event_group = 'Goal'
),

-- ── Seasons and what is complete in them ────────────────────────────────────
-- Goals of a club in a match that the events do not explain, or name no player for
missing_goals AS (
    SELECT p.season, p.match_sk, p.club, p.side,
           ABS(p.goals_scored - COALESCE(g.goals, 0)) + COALESCE(g.unnamed, 0) AS missing
    FROM played p
    LEFT JOIN (SELECT match_sk, team_sk, COUNT(*) AS goals, COUNT(*) FILTER (WHERE NOT has_player) AS unnamed
               FROM goals GROUP BY 1, 2) g ON g.match_sk = p.match_sk AND g.team_sk = p.team_sk
),
seasons AS (
    SELECT
        season,
        season = MAX(season) OVER ()                                       AS is_current,
        'in the ' || REPLACE(season, ' - ', ' ') AS when_text,
        COUNT(corner_kicks)        = COUNT(*)                              AS corners_ok,
        COUNT(ball_possession_pct) = COUNT(*)                              AS possession_ok,
        COUNT(fouls)               = COUNT(*)                              AS fouls_ok,
        COUNT(goalkeeper_saves)    = COUNT(*)                              AS saves_ok,
        COUNT(shots)               = COUNT(*)                              AS shots_ok,
        COUNT(passes_total)        = COUNT(*)                              AS passes_ok,
        COUNT(key_passes) = COUNT(*) AND COUNT(big_chances_created) = COUNT(*) AND COUNT(passes_final_third) = COUNT(*)
            AND COUNT(dribbles) = COUNT(*) AND COUNT(tackles) = COUNT(*) AND COUNT(interceptions) = COUNT(*)
            AND COUNT(clearances) = COUNT(*) AND COUNT(aerial_duels) = COUNT(*) AS details_ok
    FROM played
    GROUP BY season
),
last_round AS (
    SELECT season, round FROM played WHERE round IS NOT NULL ORDER BY date DESC, round DESC LIMIT 1
),

-- ── The numbers behind the questions ────────────────────────────────────────
league_table AS (
    SELECT
        s.season, s.is_current, s.when_text, p.club,
        COUNT(*) FILTER (WHERE result = 'Win')  AS wins,
        COUNT(*) FILTER (WHERE result = 'Draw') AS draws,
        COUNT(*) FILTER (WHERE result = 'Loss') AS losses,
        SUM(goals_scored) - SUM(goals_conceded) AS goal_difference
    FROM played p JOIN seasons s USING (season)
    WHERE p.in_table
    GROUP BY ALL
),
clubs AS (
    SELECT
        s.*, p.club,
        COUNT(*)                                                      AS matches,
        COUNT(*) FILTER (WHERE result = 'Win')                        AS wins,
        COUNT(*) FILTER (WHERE result = 'Draw')                       AS draws,
        COUNT(*) FILTER (WHERE result = 'Loss')                       AS losses,
        SUM(goals_scored)                                             AS goals_for,
        SUM(goals_scored)   / COUNT(*)::DOUBLE                        AS scored,
        SUM(goals_conceded) / COUNT(*)::DOUBLE                        AS conceded,
        100.0 * COUNT(*) FILTER (WHERE goals_conceded = 0) / COUNT(*) AS clean_sheet_pct,
        SUM(corner_kicks) / COUNT(*)::DOUBLE                          AS corners,
        AVG(ball_possession_pct)                                      AS possession,
        SUM(fouls) / COUNT(*)::DOUBLE                                 AS fouls,
        SUM(goalkeeper_saves) / COUNT(*)::DOUBLE                      AS saves,
        SUM(shots_on_target) / COUNT(*)::DOUBLE                       AS shots_on_goal,
        100.0 * SUM(shots_on_target) / NULLIF(SUM(shots), 0)          AS shot_pct,
        100.0 * SUM(passes_successful) / NULLIF(SUM(passes_total), 0) AS pass_pct,
        SUM(key_passes) / COUNT(*)::DOUBLE                            AS key_passes,
        SUM(big_chances_created) / COUNT(*)::DOUBLE                   AS big_chances,
        SUM(passes_final_third) / COUNT(*)::DOUBLE                    AS final_third_passes,
        100.0 * SUM(dribbles_successful) / NULLIF(SUM(dribbles), 0)   AS dribble_pct,
        100.0 * SUM(tackles_successful) / NULLIF(SUM(tackles), 0)     AS tackle_pct,
        SUM(interceptions) / COUNT(*)::DOUBLE                         AS interceptions,
        SUM(clearances) / COUNT(*)::DOUBLE                            AS clearances,
        100.0 * SUM(aerial_duels_successful) / NULLIF(SUM(aerial_duels), 0) AS aerial_pct,
        SUM(aerial_duels) / COUNT(*)::DOUBLE                          AS aerial_duels
    FROM played p JOIN seasons s USING (season)
    GROUP BY ALL
),
home_away AS (
    SELECT s.season, s.is_current, s.when_text, p.club, p.side,
           100.0 * COUNT(*) FILTER (WHERE result = 'Win') / COUNT(*) AS win_pct,
           SUM(goals_scored)   / COUNT(*)::DOUBLE                    AS scored,
           SUM(goals_conceded) / COUNT(*)::DOUBLE                    AS conceded
    FROM played p JOIN seasons s USING (season)
    GROUP BY ALL
    HAVING COUNT(*) >= 3
),
round_clubs AS (
    -- a measure counts only when every match of the round has it
    SELECT p.*,
           COUNT(ball_possession_pct) OVER () = COUNT(*) OVER () AS possession_ok,
           COUNT(shots)               OVER () = COUNT(*) OVER () AS shots_ok,
           COUNT(passes_total)        OVER () = COUNT(*) OVER () AS passes_ok,
           COUNT(corner_kicks)        OVER () = COUNT(*) OVER () AS corners_ok,
           COUNT(goalkeeper_saves)    OVER () = COUNT(*) OVER () AS saves_ok,
           COUNT(big_chances_created) OVER () = COUNT(*) OVER () AS chances_ok
    FROM played p JOIN last_round USING (season, round)
),
-- Matches played on this day in earlier years
this_day AS (
    SELECT p.*, 'On this day in ' || YEAR(p.date) || ', ' || p.club || ' played ' || p.opponent || ' at home. ' AS intro
    FROM played p, settings
    WHERE p.side = 'Home' AND MONTH(p.date) = MONTH(today) AND DAY(p.date) = DAY(today)
      AND (SELECT SUM(missing) FROM missing_goals x WHERE x.match_sk = p.match_sk) = 0
),

-- ── Question types ──────────────────────────────────────────────────────────
-- value ranks the options, detail is what the visitor sees after answering.
-- margin is the lead that first place needs at least.
candidates AS (
    SELECT v.question_type, 'clubs' AS theme, t.season AS scope, t.season AS period, t.is_current AS is_fresh,
           v.question || ' ' || t.when_text || '?' AS question, t.club AS entity, v.value::DOUBLE AS value, 0 AS margin, v.detail,
           NULL::VARCHAR AS chart, NULL::VARCHAR AS chart_labels
    FROM league_table t, LATERAL (VALUES
        ('club_wins',       'Which club won the most regular season matches',        wins,            wins || ' wins'),
        ('club_draws',      'Which club drew the most regular season matches',       draws,           draws || ' draws'),
        ('club_losses',     'Which club lost the most regular season matches',       losses,          losses || ' defeats'),
        ('club_difference', 'Which club had the best goal difference in the regular season', goal_difference, FORMAT('{:+d}', goal_difference::INT))
    ) v(question_type, question, value, detail)

    UNION ALL
    SELECT v.question_type, v.theme, c.season, c.season, c.is_current,
           v.question || ' ' || c.when_text || '?', c.club, v.value::DOUBLE, 0, v.detail, NULL, NULL
    FROM clubs c, LATERAL (VALUES
        ('club_goals',          'clubs',            'Which club scored the most goals per match',             scored,          FORMAT('{:.2f} per match', scored)),
        ('ball_corners',        'with the ball',    'Which club won the most corners per match',              CASE WHEN corners_ok THEN corners END,            FORMAT('{:.2f} per match', corners)),
        ('ball_possession',     'with the ball',    'Which club had the most possession',                     CASE WHEN possession_ok THEN possession END,      FORMAT('{:.1f}%', possession)),
        ('ball_shots',          'with the ball',    'Which club had the most shots on goal per match',        CASE WHEN shots_ok THEN shots_on_goal END,        FORMAT('{:.2f} per match', shots_on_goal)),
        ('ball_accuracy',       'with the ball',    'Which club was the most accurate with its shots',  CASE WHEN shots_ok THEN shot_pct END,             FORMAT('{:.1f}%', shot_pct)),
        ('ball_passing',        'with the ball',    'Which club had the best pass accuracy',                  CASE WHEN passes_ok THEN pass_pct END,            FORMAT('{:.1f}%', pass_pct)),
        ('ball_key_passes',     'with the ball',    'Which club played the most key passes per match',        CASE WHEN details_ok THEN key_passes END,         FORMAT('{:.2f} per match', key_passes)),
        ('ball_chances',        'with the ball',    'Which club created the most big chances per match',      CASE WHEN details_ok THEN big_chances END,        FORMAT('{:.2f} per match', big_chances)),
        ('ball_final_third',    'with the ball',    'Which club played the most passes into the final third per match', CASE WHEN details_ok THEN final_third_passes END, FORMAT('{:.1f} per match', final_third_passes)),
        ('ball_dribbles',       'with the ball',    'Which club completed the largest share of its dribbles', CASE WHEN details_ok THEN dribble_pct END,        FORMAT('{:.1f}%', dribble_pct)),
        ('defence_goals',       'without the ball', 'Which club conceded the fewest goals per match',         -conceded,       FORMAT('{:.2f} per match', conceded)),
        ('defence_clean_sheets','without the ball', 'Which club kept a clean sheet most often',               clean_sheet_pct, FORMAT('{:.0f}% of matches', clean_sheet_pct)),
        ('defence_saves',       'without the ball', 'Which club made the most saves per match',               CASE WHEN saves_ok THEN saves END,                FORMAT('{:.2f} per match', saves)),
        ('defence_tackling',    'without the ball', 'Which club won the largest share of its tackles',        CASE WHEN details_ok THEN tackle_pct END,         FORMAT('{:.1f}%', tackle_pct)),
        ('defence_interceptions','without the ball','Which club made the most interceptions per match',       CASE WHEN details_ok THEN interceptions END,      FORMAT('{:.2f} per match', interceptions)),
        ('defence_aerials',     'without the ball', 'Which club won the largest share of its aerial duels',   CASE WHEN details_ok THEN aerial_pct END,         FORMAT('{:.1f}%', aerial_pct)),
        ('odd_fouls',           'odd',              'Which club committed the most fouls per match',          CASE WHEN fouls_ok THEN fouls END,                FORMAT('{:.2f} per match', fouls)),
        ('odd_conceded',        'odd',              'Which club conceded the most goals per match',           conceded,        FORMAT('{:.2f} per match', conceded)),
        ('odd_accuracy',        'odd',              'Which club was the least accurate with its shots', CASE WHEN shots_ok THEN -shot_pct END,            FORMAT('{:.1f}%', shot_pct)),
        ('odd_possession',      'odd',              'Which club had the least possession',                    CASE WHEN possession_ok THEN -possession END,     FORMAT('{:.1f}%', possession)),
        ('odd_passing',         'odd',              'Which club had the lowest pass accuracy',                CASE WHEN passes_ok THEN -pass_pct END,           FORMAT('{:.1f}%', pass_pct)),
        ('odd_corners',         'odd',              'Which club won the fewest corners per match',            CASE WHEN corners_ok THEN -corners END,           FORMAT('{:.2f} per match', corners)),
        ('odd_clearances',      'odd',              'Which club made the most clearances per match',          CASE WHEN details_ok THEN clearances END,         FORMAT('{:.2f} per match', clearances)),
        ('odd_aerial_duels',    'odd',              'Which club had the most aerial duels per match',         CASE WHEN details_ok THEN aerial_duels END,       FORMAT('{:.2f} per match', aerial_duels))
    ) v(question_type, theme, question, value, detail)

    UNION ALL
    SELECT v.question_type, 'home and away', h.season, h.season, h.is_current,
           v.question || ' ' || h.when_text || '?', h.club, v.value::DOUBLE, 0, v.detail, NULL, NULL
    FROM home_away h, LATERAL (VALUES
        ('home_wins',    'Home', 'Which club won the largest share of its home matches',     win_pct,   FORMAT('{:.0f}%', win_pct)),
        ('home_goals',   'Home', 'Which club scored the most goals per match at home',       scored,    FORMAT('{:.2f} per match', scored)),
        ('home_defence', 'Home', 'Which club conceded the fewest goals per match at home',   -conceded, FORMAT('{:.2f} per match', conceded)),
        ('away_wins',    'Away', 'Which club won the largest share of its away matches',     win_pct,   FORMAT('{:.0f}%', win_pct)),
        ('away_goals',   'Away', 'Which club scored the most goals per match away from home', scored,   FORMAT('{:.2f} per match', scored)),
        ('away_defence', 'Away', 'Which club conceded the fewest goals per match away from home', -conceded, FORMAT('{:.2f} per match', conceded))
    ) v(question_type, side, question, value, detail)
    WHERE v.side = h.side

    -- Goalscorers per player and club, as on the page
    UNION ALL
    SELECT g.question_type, 'goalscorers', g.season, g.season, g.is_current, g.question || ' ' || g.when_text || '?',
           g.player, g.goals::DOUBLE,
           (SELECT SUM(missing) FROM missing_goals x WHERE x.season = g.season AND (g.side = 'All' OR x.side = g.side)),
           g.goals || ' goals for ' || g.club, NULL, NULL
    FROM (
        SELECT v.*, s.season, s.is_current, s.when_text, g.player, g.club, COUNT(*) AS goals
        FROM goals g JOIN seasons s USING (season)
        JOIN (VALUES
            ('scorer_goals', 'All',  'Who scored the most goals'),
            ('scorer_home',  'Home', 'Who scored the most goals at home'),
            ('scorer_away',  'Away', 'Who scored the most goals away from home')
        ) v(question_type, side, question) ON v.side IN ('All', g.side)
        WHERE NOT g.is_own_goal
        GROUP BY ALL
    ) g

    UNION ALL
    SELECT 'scorer_club', 'goalscorers', g.season || g.club, g.season, g.is_current,
           'Who scored the most goals for ' || g.club || ' ' || g.when_text || '?', g.player, g.goals::DOUBLE,
           (SELECT SUM(missing) FROM missing_goals x WHERE x.season = g.season AND x.club = g.club),
           g.goals || ' goals', NULL, NULL
    FROM (
        SELECT s.season, s.is_current, s.when_text, g.player, g.club, COUNT(*) AS goals
        FROM goals g JOIN seasons s USING (season)
        WHERE NOT g.is_own_goal
        GROUP BY ALL
    ) g

    -- The last round
    UNION ALL
    SELECT v.question_type, 'last round', 'round ' || m.round, m.season || ', round ' || m.round, TRUE,
           'Which match in round ' || m.round || ' had the most ' || v.what || '?', m.match_name, v.value::DOUBLE, 0, v.detail, NULL, NULL
    FROM (
        SELECT match_name, season, round, SUM(goals_scored) AS goals, CASE WHEN BOOL_AND(chances_ok) THEN SUM(big_chances_created) END AS chances,
               MAX(goals_scored) FILTER (WHERE side = 'Home') || '-' || MAX(goals_scored) FILTER (WHERE side = 'Away') AS score
        FROM round_clubs GROUP BY 1, 2, 3
    ) m, LATERAL (VALUES
        ('round_goals',   'goals',       goals,   score),
        ('round_chances', 'big chances', chances, chances::INT || ' big chances')
    ) v(question_type, what, value, detail)

    UNION ALL
    SELECT v.question_type, 'last round', 'round ' || m.round, m.season || ', round ' || m.round, TRUE, v.question || ' in round ' || m.round || '?',
           m.club, v.value::DOUBLE, 0, v.detail || ' against ' || opponent, NULL, NULL
    FROM round_clubs m, LATERAL (VALUES
        ('round_possession', 'Which club had the most possession',    CASE WHEN possession_ok THEN ball_possession_pct END, FORMAT('{:.0f}%', ball_possession_pct)),
        ('round_shots',      'Which club had the most shots on goal', CASE WHEN shots_ok THEN shots_on_target END,          shots_on_target::INT || ' shots'),
        ('round_passing',    'Which club had the best pass accuracy', CASE WHEN passes_ok THEN passes_successful / NULLIF(passes_total, 0) END, FORMAT('{:.1f}%', 100.0 * passes_successful / NULLIF(passes_total, 0))),
        ('round_corners',    'Which club won the most corners',       CASE WHEN corners_ok THEN corner_kicks END,           corner_kicks::INT || ' corners'),
        ('round_saves',      'Which club made the most saves',        CASE WHEN saves_ok THEN goalkeeper_saves END,         goalkeeper_saves::INT || ' saves')
    ) v(question_type, question, value, detail)

    -- On this day: one match from an earlier year
    UNION ALL
    SELECT 'day_score', 'on this day', h.match_id::VARCHAR, '', TRUE, h.intro || 'What was the score?',
           o.score, (o.score = h.goals_scored || '-' || h.goals_conceded)::INT::DOUBLE, 0,
           CASE WHEN o.score = h.goals_scored || '-' || h.goals_conceded THEN 'the final score' ELSE '' END, NULL, NULL
    FROM this_day h
    JOIN (
        -- the other options are real scores with the same outcome
        SELECT goals_scored || '-' || goals_conceded AS score, result, goals_scored + goals_conceded AS goals, COUNT(*) AS times
        FROM played WHERE side = 'Home' GROUP BY ALL
    ) o ON o.result = h.result
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY h.match_id
        ORDER BY o.score = h.goals_scored || '-' || h.goals_conceded DESC,
                 ABS(o.goals - h.goals_scored - h.goals_conceded), o.times DESC, o.score) <= 4

    -- the first scorer against the top scorers of the two clubs in that season
    UNION ALL
    SELECT 'day_first_goal', 'on this day', h.match_id::VARCHAR, '', TRUE, h.intro || 'Who scored the first goal?',
           o.player, (o.player = f.player AND o.club = f.club)::INT::DOUBLE, 0,
           CASE WHEN o.player = f.player AND o.club = f.club THEN 'minute ' || f.minute_of_match ELSE '' END, NULL, NULL
    FROM this_day h
    JOIN (SELECT * FROM goals QUALIFY RANK() OVER (PARTITION BY match_sk ORDER BY minute_of_match, stoppage_offset) = 1
                                  AND COUNT(*) OVER (PARTITION BY match_sk, minute_of_match, stoppage_offset) = 1
                                  AND BOOL_AND(minute_bucket_sort IS NOT NULL) OVER (PARTITION BY match_sk)) f
      ON f.match_id = h.match_id AND f.has_player AND NOT f.is_own_goal
    JOIN (SELECT season, club, player, COUNT(*) AS goals FROM goals WHERE has_player AND NOT is_own_goal GROUP BY 1, 2, 3) o
      ON o.season = h.season AND o.club IN (h.club, h.opponent)
    QUALIFY ROW_NUMBER() OVER (PARTITION BY h.match_id ORDER BY o.player = f.player AND o.club = f.club DESC, o.goals DESC, o.player) <= 4

    -- Hidden charts: the club behind the bars
    UNION ALL
    SELECT 'chart_results', 'chart', t.season || t.club, t.season, t.is_current, 'Which club had these results ' || t.when_text || '?',
           o.club, (o.club = t.club)::INT::DOUBLE, 0, o.wins || ' wins, ' || o.draws || ' draws, ' || o.losses || ' defeats', t.bars, NULL
    FROM (
        SELECT s.season, s.is_current, s.when_text, p.club, STRING_AGG(goals_scored - goals_conceded, ',' ORDER BY date, match_id) AS bars
        FROM played p JOIN seasons s USING (season) GROUP BY ALL HAVING COUNT(*) >= 8
    ) t
    JOIN clubs o ON o.season = t.season
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.season, t.club ORDER BY o.club = t.club DESC, MD5(t.club || o.club || t.season)) <= 4

    UNION ALL
    SELECT t.question_type, 'chart', t.season || t.club, t.season, t.is_current, t.question || ' ' || t.when_text || '?',
           o.club, (o.club = t.club)::INT::DOUBLE, 0,
           CASE t.question_type WHEN 'chart_minutes' THEN o.goals_for || ' goals' ELSE FORMAT('{:.2f} per match', o.conceded) END, t.bars, t.labels
    FROM (
        SELECT v.question_type, v.question, c.season, c.is_current, c.when_text, c.club,
               STRING_AGG(COALESCE(g.goals, 0), ',' ORDER BY b.minute_bucket_sort) AS bars,
               STRING_AGG(b.minute_bucket, ',' ORDER BY b.minute_bucket_sort)      AS labels
        FROM clubs c
        CROSS JOIN (VALUES ('chart_minutes',  'Which club scored its goals like this'),
                           ('chart_conceded', 'Which club conceded its goals like this')) v(question_type, question)
        CROSS JOIN (SELECT DISTINCT minute_bucket, minute_bucket_sort FROM goals WHERE minute_bucket_sort <= 8) b
        LEFT JOIN (SELECT 'chart_minutes' AS question_type, season, club, minute_bucket, COUNT(*) AS goals FROM goals GROUP BY ALL
                   UNION ALL
                   SELECT 'chart_conceded', season, opponent, minute_bucket, COUNT(*) FROM goals GROUP BY ALL) g
               ON g.question_type = v.question_type AND g.season = c.season AND g.club = c.club AND g.minute_bucket = b.minute_bucket
        -- every goal in the matches of this club has to be there
        WHERE NOT EXISTS (SELECT 1 FROM missing_goals x JOIN played p ON p.match_sk = x.match_sk
                          WHERE x.missing > 0 AND p.club = c.club AND p.season = c.season)
        GROUP BY ALL HAVING SUM(COALESCE(g.goals, 0)) >= 12
    ) t
    JOIN clubs o ON o.season = t.season
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.question_type, t.season, t.club ORDER BY o.club = t.club DESC, MD5(t.club || o.club || t.season)) <= 4
),

-- ── Where the answer can be seen ────────────────────────────────────────────
-- The rule of the quiz: a question type that is not in this list is not asked.
answer_pages AS (
    SELECT * FROM (VALUES
        ('club_wins',             '/standings',        '{period}, column W'),
        ('club_draws',            '/standings',        '{period}, column D'),
        ('club_losses',           '/standings',        '{period}, column L'),
        ('club_difference',       '/standings',        '{period}, column GD'),
        ('club_goals',            '/league-analytics', '{period}, Attacking, Goals per Match'),
        ('ball_corners',          '/league-analytics', '{period}, Attacking, Corners per Match'),
        ('ball_possession',       '/league-analytics', '{period}, Possession & Control, Average Possession %'),
        ('ball_shots',            '/league-analytics', '{period}, Attacking, Shots on Goal per Match'),
        ('ball_accuracy',         '/league-analytics', '{period}, Attacking, Shot Accuracy %'),
        ('ball_passing',          '/league-analytics', '{period}, Possession & Control, Pass Accuracy %'),
        ('ball_key_passes',       '/league-analytics', '{period}, Creativity, Key Passes per Match'),
        ('ball_chances',          '/league-analytics', '{period}, Creativity, Big Chances Created per Match'),
        ('ball_final_third',      '/league-analytics', '{period}, Creativity, Passes into Final Third per Match'),
        ('ball_dribbles',         '/league-analytics', '{period}, Possession & Control, Dribble Success %'),
        ('defence_goals',         '/league-analytics', '{period}, Defending, Goals Conceded per Match'),
        ('defence_clean_sheets',  '/league-analytics', '{period}, Winning, Clean Sheet %'),
        ('defence_saves',         '/league-analytics', '{period}, Defending, Saves per Match'),
        ('defence_tackling',      '/league-analytics', '{period}, Defending, Tackle Success %'),
        ('defence_interceptions', '/league-analytics', '{period}, Defending, Interceptions per Match'),
        ('defence_aerials',       '/league-analytics', '{period}, Physicality, Aerial Success %'),
        ('odd_fouls',             '/league-analytics', '{period}, Physicality, Fouls per Match'),
        ('odd_conceded',          '/league-analytics', '{period}, Defending, Goals Conceded per Match'),
        ('odd_accuracy',          '/league-analytics', '{period}, Attacking, Shot Accuracy %'),
        ('odd_possession',        '/league-analytics', '{period}, Possession & Control, Average Possession %'),
        ('odd_passing',           '/league-analytics', '{period}, Possession & Control, Pass Accuracy %'),
        ('odd_corners',           '/league-analytics', '{period}, Attacking, Corners per Match'),
        ('odd_clearances',        '/league-analytics', '{period}, Defending, Clearances per Match'),
        ('odd_aerial_duels',      '/league-analytics', '{period}, Physicality, Aerial Duels per Match'),
        ('home_wins',             '/league-analytics', '{period}, Home, Winning, Win Rate %'),
        ('home_goals',            '/league-analytics', '{period}, Home, Attacking, Goals per Match'),
        ('home_defence',          '/league-analytics', '{period}, Home, Defending, Goals Conceded per Match'),
        ('away_wins',             '/league-analytics', '{period}, Away, Winning, Win Rate %'),
        ('away_goals',            '/league-analytics', '{period}, Away, Attacking, Goals per Match'),
        ('away_defence',          '/league-analytics', '{period}, Away, Defending, Goals Conceded per Match'),
        ('scorer_goals',          '/league-analytics', '{period}, Season Awards, Top Scorer'),
        ('scorer_home',           '/league-analytics', '{period}, Home, Season Awards, Top Scorer'),
        ('scorer_away',           '/league-analytics', '{period}, Away, Season Awards, Top Scorer'),
        ('scorer_club',           '/league-analytics', '{period} and the club, Season Awards, Top Scorer'),
        ('round_goals',           '/match-results',    '{period}, Goals'),
        ('round_chances',         '/match-results',    '{period}, Big Chances'),
        ('round_possession',      '/league-analytics', '{period}, Possession & Control, Average Possession %'),
        ('round_shots',           '/league-analytics', '{period}, Attacking, Shots on Goal per Match'),
        ('round_passing',         '/league-analytics', '{period}, Possession & Control, Pass Accuracy %'),
        ('round_corners',         '/league-analytics', '{period}, Attacking, Corners per Match'),
        ('round_saves',           '/league-analytics', '{period}, Defending, Saves per Match'),
        ('day_score',             '/match-analysis',   ''),
        ('day_first_goal',        '/match-analysis',   ''),
        ('chart_results',         '/team-analytics',   '{period} and the club, Match Log'),
        ('chart_minutes',         '/team-analytics',   '{period} and the club, When Goals Happen'),
        ('chart_conceded',        '/team-analytics',   '{period} and the club, When Goals Happen')
    ) t(question_type, page, where_to_look)
),

-- ── Keep the questions with one clear answer ────────────────────────────────
ranked AS (
    SELECT c.*, ROW_NUMBER() OVER (PARTITION BY question_type, scope ORDER BY value DESC, entity) AS place
    FROM candidates c JOIN answer_pages USING (question_type)
    WHERE value IS NOT NULL AND entity IS NOT NULL
),
questions AS (
    SELECT
        question_type, scope, ANY_VALUE(theme) AS theme, ANY_VALUE(is_fresh) AS is_fresh,
        -- the bigger the lead, the easier the question
        (MAX(value) FILTER (WHERE place = 1) - MAX(value) FILTER (WHERE place = 2))
            / NULLIF(ABS(MAX(value) FILTER (WHERE place = 1)), 0) AS lead
    FROM ranked
    WHERE place <= 4
    GROUP BY 1, 2
    HAVING COUNT(DISTINCT entity) = 4
       AND MAX(value) FILTER (WHERE place = 1) - MAX(value) FILTER (WHERE place = 2) > ANY_VALUE(margin)
       -- the options have to differ on screen too, after rounding
       AND MAX(detail) FILTER (WHERE place = 1) <> MAX(detail) FILTER (WHERE place = 2)
),

-- ── Pick today's five ───────────────────────────────────────────────────────
themes AS (
    SELECT * FROM (VALUES
        (1, 'last round'), (2, 'clubs'), (3, 'goalscorers'), (4, 'with the ball'),
        (5, 'without the ball'), (6, 'home and away'), (7, 'on this day')
    ) t(weekday, theme)
),
-- one version of every type a day; the running season gets half of the turns
one_per_type AS (
    SELECT q.*, today, DATE_DIFF('day', DATE '2026-01-01', today) AS day_number
    FROM questions q, settings
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY question_type
        ORDER BY is_fresh AND MD5(question_type || today) < '8' DESC, MD5(question_type || scope || today)) = 1
),
rankings AS (
    SELECT o.*,
           -- today's theme first; when it is short, types from a theme that is not
           -- yesterday's or tomorrow's, each type every other day at most
           ROW_NUMBER() OVER (ORDER BY t.weekday = ISODOW(today) DESC, MD5(question_type || today)) AS pick
    FROM one_per_type o
    JOIN themes t USING (theme)
    WHERE t.weekday = ISODOW(today)
       OR ((t.weekday - ISODOW(today) + 7) % 7 NOT IN (1, 6)
           AND (ASCII(MD5(question_type)) + day_number) % 2 = 0)
),
todays AS (
    SELECT question_type, scope, theme,
           CASE ROW_NUMBER() OVER (ORDER BY lead DESC, question_type) WHEN 1 THEN 1 WHEN 2 THEN 2 ELSE 4 END AS question_number
    FROM rankings WHERE pick <= 3
    UNION ALL
    SELECT question_type, scope, theme, 3
    FROM (SELECT *, ROW_NUMBER() OVER (ORDER BY question_type) - 1 AS n, COUNT(*) OVER () AS total
          FROM one_per_type WHERE theme = 'chart')
    WHERE n = day_number % total
    UNION ALL
    SELECT question_type, scope, theme, 5
    FROM (SELECT *, ROW_NUMBER() OVER (ORDER BY MD5(question_type)) - 1 AS n, COUNT(*) OVER () AS total
          FROM one_per_type WHERE theme = 'odd')
    WHERE n = day_number % total
)
SELECT
    STRFTIME(s.today, '%Y-%m-%d')                                                   AS quiz_date,
    (SELECT theme FROM themes WHERE weekday = ISODOW(s.today))                      AS day_theme,
    t.question_number,
    ROW_NUMBER() OVER (PARTITION BY t.question_number ORDER BY MD5(r.entity || s.today)) AS option_number,
    t.question_type,
    r.question,
    CASE WHEN w.page = '/match-analysis' THEN '/match-analysis?match=' || t.scope ELSE w.page END AS page,
    REPLACE(w.where_to_look, '{period}', r.period) AS where_to_look,
    r.entity                                                                        AS option,
    r.place = 1                                                                     AS is_correct,
    -- "1 goals" becomes "1 goal", "1 key passes" becomes "1 key pass"
    REGEXP_REPLACE(REGEXP_REPLACE(CASE WHEN r.detail = '1 penalties' THEN '1 penalty' ELSE r.detail END,
        '(^|, )1 ((?:key )?)(punch|match|pass)es\b',                       '\1' || '1 ' || '\2\3', 'g'),
        '(^|, )1 ((?:yellow |red |own |big )?)([a-z]*[a-rt-z])s\b',        '\1' || '1 ' || '\2\3', 'g') AS detail,
    r.chart,
    CASE t.question_type
        WHEN 'chart_results' THEN 'Goal difference per match, from the first match to the last'
        WHEN 'chart_minutes' THEN 'Goals scored per part of the match'
        WHEN 'chart_conceded' THEN 'Goals conceded per part of the match'
    END                                                                             AS chart_title,
    r.chart_labels
FROM todays t
JOIN ranked r USING (question_type, scope)
JOIN answer_pages w USING (question_type), settings s
WHERE r.place <= 4
ORDER BY t.question_number, option_number
