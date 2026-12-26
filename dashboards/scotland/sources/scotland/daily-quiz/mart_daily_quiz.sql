-- Today's quiz: five questions with four options each.
-- Grain: one row per question and option.
--
-- Only the question types are written here. Clubs, players, seasons and answers
-- all come from gold, so the same question can have another answer next month.
--   * Every answer can be found on a page of this site (answer_pages).
--   * The right answer is first in the ranking, the wrong ones are the next three.
--   * A tie for first place: the question sits out that day.
--   * A season is only used when every match in it has the data the question needs.
--   * The date picks the questions, so a second build on the same day and data
--     gives the same quiz.
WITH settings AS (
    SELECT 501 AS league_id, CURRENT_DATE AS today
),
matches AS (
    SELECT
        f.match_sk, m.match_id, d.date, m.match_name, st.stadium_name AS stadium, rf.referee_common_name AS referee,
        d.season_scotland                             AS season,
        m.match_round_number                         AS round,
        t.team_name                                  AS club,
        o.opponent_team_name                         AS opponent,
        ts.team_side                                 AS side,
        r.match_result                               AS result,
        f.stadium_sk > 0                             AS has_stadium,
        f.referee_sk > 0                             AS has_referee,
        f.team_sk, f.goals_scored, f.goals_conceded, f.yellow_cards, f.red_cards, f.corner_kicks, f.ball_possession_pct
    FROM superligaen.gold.fct_team_matches       f
    JOIN superligaen.gold.dim_league        l  ON l.league_sk         = f.league_sk
    JOIN superligaen.gold.dim_date          d  ON d.date_sk           = f.date_sk
    JOIN superligaen.gold.dim_match         m  ON m.match_sk          = f.match_sk
    JOIN superligaen.gold.dim_team          t  ON t.team_sk           = f.team_sk
    JOIN superligaen.gold.dim_opponent_team o  ON o.opponent_team_sk  = f.opponent_team_sk
    JOIN superligaen.gold.dim_team_side     ts ON ts.team_side_sk     = f.team_side_sk
    JOIN superligaen.gold.dim_match_result  r  ON r.match_result_sk   = f.match_result_sk
    JOIN superligaen.gold.dim_stadium       st ON st.stadium_sk       = f.stadium_sk
    JOIN superligaen.gold.dim_referee       rf ON rf.referee_sk       = f.referee_sk
    WHERE l.league_id = (SELECT league_id FROM settings)
      AND m.match_type = 'Regular League'
      AND d.season_scotland >= '2020/21'
),
played AS (
    SELECT * FROM matches
    WHERE result IN ('Win', 'Draw', 'Loss') AND date < (SELECT today FROM settings)
),
events AS (
    SELECT p.*, e.player_sk, pl.player_name AS player, pl.player_id IS NOT NULL AS has_player,
           mm.minute_bucket, mm.minute_bucket_sort, mm.minute_of_match, mm.stoppage_offset, et.event_group,
           et.event_type_name = 'Own Goal' OR et.event_sub_type_name = 'Own Goal' AS is_own_goal,
           et.event_type_name = 'Penalty'  OR et.event_sub_type_name = 'Penalty'  AS is_penalty,
           LOWER(et.event_sub_type_name) = 'goal disallowed'                      AS is_goal_disallowed
    FROM superligaen.gold.fct_match_events          e
    JOIN superligaen.gold.dim_match_event_type et ON et.match_event_type_sk = e.match_event_type_sk
    JOIN superligaen.gold.dim_match_minute     mm ON mm.match_minute_sk     = e.match_minute_sk
    JOIN superligaen.gold.dim_player           pl ON pl.player_sk           = e.player_sk
    JOIN played                                p  ON p.match_sk = e.match_sk AND p.team_sk = e.team_sk
    WHERE et.event_group IN ('Goal', 'VAR')
),
goals AS (
    SELECT * FROM events WHERE event_group = 'Goal'
),
lineups AS (
    SELECT p.season, p.round, p.date, p.club, p.match_id, pl.player_name AS player, a.*
    FROM superligaen.gold.fct_player_appearances a
    JOIN superligaen.gold.dim_player pl ON pl.player_sk = a.player_sk
    JOIN played                      p  ON p.match_sk = a.match_sk AND p.team_sk = a.team_sk
),

-- ── Which seasons have complete data ────────────────────────────────────────
seasons AS (
    SELECT
        m.season,
        m.season = MAX(m.season) OVER ()          AS is_current,
        CASE WHEN m.season = MAX(m.season) OVER () THEN 'this season' ELSE 'in ' || m.season END AS when_text,
        BOOL_AND(m.goals = COALESCE(g.goals, 0))  AS goals_ok,
        SUM(COALESCE(g.penalties, 0)) = SUM(COALESCE(a.penalties, 0)) AS penalties_ok,
        BOOL_AND(COALESCE(m.corners, 0) > 0)      AS stats_ok,
        BOOL_AND(m.has_referee)                   AS referee_ok,
        BOOL_AND(m.has_stadium)                   AS stadium_ok,
        BOOL_AND(a.match_sk IS NOT NULL)          AS lineup_ok
    FROM (
        SELECT season, match_sk, SUM(goals_scored) AS goals, SUM(corner_kicks) AS corners,
               BOOL_AND(has_referee) AS has_referee, BOOL_AND(has_stadium) AS has_stadium
        FROM played GROUP BY 1, 2
    ) m
    LEFT JOIN (SELECT match_sk, COUNT(*) AS goals, COUNT(*) FILTER (WHERE is_penalty) AS penalties
               FROM goals GROUP BY 1) g ON g.match_sk = m.match_sk
    LEFT JOIN (SELECT match_sk, SUM(penalty_scored) AS penalties
               FROM lineups GROUP BY 1) a ON a.match_sk = m.match_sk
    GROUP BY m.season
),
last_round AS (
    SELECT season, round FROM played ORDER BY date DESC, round DESC LIMIT 1
),

-- ── The numbers behind the questions ────────────────────────────────────────
club_matches AS (
    SELECT p.*, l.* EXCLUDE (match_sk, team_sk)
    FROM played p
    LEFT JOIN (
        SELECT match_sk, team_sk,
               SUM(shots_on_target) AS shots_on_target, SUM(key_passes) AS key_passes, SUM(big_chances_created) AS big_chances,
               SUM(passes_final_third) AS final_third_passes, SUM(fouls_drawn) AS fouls_drawn, SUM(fouls_committed) AS fouls,
               SUM(passes_accurate) AS passes_accurate, SUM(passes_total) AS passes_total,
               SUM(tackles_won) AS tackles_won, SUM(tackles) AS tackles,
               SUM(duels_won) AS duels_won, SUM(duels_total) AS duels_total,
               SUM(aerials_won) AS aerials_won, SUM(aerials_won) + SUM(aerials_lost) AS aerials_total,
               SUM(dribbles_completed) AS dribbles_completed, SUM(dribbles_attempts) AS dribbles_attempts
        FROM lineups GROUP BY 1, 2
    ) l ON l.match_sk = p.match_sk AND l.team_sk = p.team_sk
),
clubs AS (
    SELECT
        s.season AS scope, s.is_current, s.when_text, s.stats_ok, s.lineup_ok, c.club,
        COUNT(*)                                                 AS matches,
        COUNT(*) FILTER (WHERE result = 'Win')                   AS wins,
        COUNT(*) FILTER (WHERE result = 'Draw')                  AS draws,
        COUNT(*) FILTER (WHERE result = 'Loss')                  AS losses,
        SUM(goals_scored)                                        AS goals_for,
        SUM(goals_conceded)                                      AS goals_against,
        100.0 * COUNT(*) FILTER (WHERE goals_conceded = 0) / COUNT(*) AS clean_sheet_pct,
        SUM(corner_kicks) / COUNT(*)::DOUBLE                     AS corners,
        AVG(ball_possession_pct)                                 AS possession,
        SUM(shots_on_target) / COUNT(*)::DOUBLE                  AS shots_on_target,
        SUM(key_passes) / COUNT(*)::DOUBLE                       AS key_passes,
        SUM(big_chances) / COUNT(*)::DOUBLE                      AS big_chances,
        SUM(final_third_passes) / COUNT(*)::DOUBLE               AS final_third_passes,
        SUM(fouls_drawn) / COUNT(*)::DOUBLE                      AS fouls_drawn,
        100.0 * SUM(passes_accurate) / SUM(passes_total)         AS pass_pct,
        100.0 * SUM(tackles_won) / SUM(tackles)                  AS tackle_pct,
        100.0 * SUM(duels_won) / SUM(duels_total)                AS duel_pct,
        100.0 * SUM(aerials_won) / SUM(aerials_total)            AS aerial_pct,
        100.0 * SUM(dribbles_completed) / SUM(dribbles_attempts) AS dribble_pct
    FROM club_matches c JOIN seasons s USING (season)
    GROUP BY ALL
),
players AS (
    SELECT
        s.season AS scope, s.is_current, s.when_text, s.penalties_ok, l.player,
        SUM(goals_scored) AS goals, SUM(assists) AS assists, SUM(shots_on_target) AS shots_on_target,
        SUM(key_passes) AS key_passes, SUM(big_chances_created) AS big_chances, SUM(saves) AS saves,
        SUM(interceptions) AS interceptions, SUM(yellow_cards) AS yellow_cards, SUM(penalty_scored) AS penalties,
        SUM(woodwork_hits) AS woodwork, SUM(own_goals) AS own_goals, SUM(offsides) AS offsides,
        SUM(dispossessed) AS dispossessed, SUM(times_dribbled_past) AS dribbled_past, SUM(fouls_committed) AS fouls,
        SUM(errors_leading_to_goal) AS errors, SUM(big_chances_missed) AS chances_missed, SUM(goalkeeper_punches) AS punches
    FROM lineups l JOIN seasons s USING (season)
    WHERE s.lineup_ok
    GROUP BY s.season, s.is_current, s.when_text, s.penalties_ok, l.player_sk, l.player
),
referees AS (
    SELECT
        s.season AS scope, s.is_current, s.when_text, s.goals_ok, c.referee,
        COUNT(DISTINCT c.match_sk) AS matches, SUM(c.yellow_cards) AS yellow_cards, SUM(c.red_cards) AS red_cards,
        SUM(c.fouls) AS fouls, MAX(v.reviews) AS var_reviews, MAX(v.disallowed) AS goals_disallowed
    FROM club_matches c JOIN seasons s USING (season)
    LEFT JOIN (SELECT season, referee, COUNT(*) AS reviews, COUNT(*) FILTER (WHERE is_goal_disallowed) AS disallowed
               FROM events WHERE event_group = 'VAR' GROUP BY 1, 2) v ON v.season = c.season AND v.referee = c.referee
    WHERE s.referee_ok AND s.stats_ok AND s.lineup_ok
    GROUP BY s.season, s.is_current, s.when_text, s.goals_ok, c.referee
),
stadiums AS (
    SELECT s.season AS scope, s.is_current, s.when_text, p.stadium, COUNT(*) AS matches,
           COUNT(*) FILTER (WHERE result = 'Loss') AS away_wins,
           COUNT(*) FILTER (WHERE result = 'Draw') AS draws,
           100.0 * COUNT(*) FILTER (WHERE result = 'Win') / COUNT(*) AS home_win_pct,
           SUM(goals_scored) / COUNT(*)::DOUBLE    AS home_goals
    FROM played p JOIN seasons s USING (season)
    WHERE s.stadium_ok AND p.side = 'Home'
    GROUP BY ALL
),
transfers AS (
    -- Deals of a club count for the years in which it played in this league
    SELECT d.year::VARCHAR AS scope, d.year = YEAR(today) AS is_current, t.team_name AS club, p.player_name AS player,
           tt.transfer_direction AS direction, f.transfer_fee_eur / 1e6 AS fee_m
    FROM superligaen.gold.fct_team_transfers    f
    JOIN superligaen.gold.dim_date          d  ON d.date_sk           = f.date_sk
    JOIN superligaen.gold.dim_team          t  ON t.team_sk           = f.team_sk
    JOIN superligaen.gold.dim_player        p  ON p.player_sk         = f.player_sk
    JOIN superligaen.gold.dim_transfer_type tt ON tt.transfer_type_sk = f.transfer_type_sk
    CROSS JOIN settings
    WHERE d.year >= 2021 AND d.date < today
      AND EXISTS (SELECT 1 FROM matches m WHERE m.team_sk = f.team_sk AND YEAR(m.date) = d.year)
),
-- Matches played on this day in earlier years
this_day AS (
    SELECT p.*, 'On this day in ' || YEAR(p.date) || ', ' || p.club || ' played ' || p.opponent || ' at home. ' AS intro
    FROM played p JOIN seasons s USING (season), settings
    WHERE p.side = 'Home' AND MONTH(p.date) = MONTH(today) AND DAY(p.date) = DAY(today) AND s.goals_ok AND s.lineup_ok
),

-- ── Question types ──────────────────────────────────────────────────────────
-- value ranks the options, detail is what the visitor sees after answering.
candidates AS (
    SELECT v.question_type, v.theme, c.scope, c.is_current AS is_fresh, v.question || ' ' || c.when_text || '?' AS question,
           c.club AS entity, v.value::DOUBLE AS value, v.detail, NULL::VARCHAR AS chart, NULL::VARCHAR AS chart_labels
    FROM clubs c, LATERAL (VALUES
        ('club_wins',         'clubs', 'Which club won the most matches',                         wins,            wins || ' wins'),
        ('club_draws',        'clubs', 'Which club drew the most matches',                        draws,           draws || ' draws'),
        ('club_losses',       'clubs', 'Which club lost the most matches',                        losses,          losses || ' defeats'),
        ('club_goals',        'clubs', 'Which club scored the most goals per match',              goals_for / matches::DOUBLE,      FORMAT('{:.2f} per match', goals_for / matches::DOUBLE)),
        ('club_defence',      'clubs', 'Which club conceded the fewest goals per match',          -goals_against / matches::DOUBLE, FORMAT('{:.2f} per match', goals_against / matches::DOUBLE)),
        ('club_clean_sheets', 'clubs', 'Which club kept a clean sheet most often',                clean_sheet_pct, FORMAT('{:.0f}% of matches', clean_sheet_pct)),
        ('style_corners',     'playing style', 'Which club won the most corners per match',        CASE WHEN stats_ok THEN corners END,             FORMAT('{:.2f} per match', corners)),
        ('style_possession',  'playing style', 'Which club had the most possession',               CASE WHEN stats_ok THEN possession END,          FORMAT('{:.1f}%', possession)),
        ('style_shots',       'playing style', 'Which club had the most shots on goal per match',  CASE WHEN lineup_ok THEN shots_on_target END,    FORMAT('{:.2f} per match', shots_on_target)),
        ('style_key_passes',  'playing style', 'Which club played the most key passes per match',  CASE WHEN lineup_ok THEN key_passes END,         FORMAT('{:.2f} per match', key_passes)),
        ('style_chances',     'playing style', 'Which club created the most big chances per match', CASE WHEN lineup_ok THEN big_chances END,       FORMAT('{:.2f} per match', big_chances)),
        ('style_final_third', 'playing style', 'Which club played the most passes into the final third per match', CASE WHEN lineup_ok THEN final_third_passes END, FORMAT('{:.1f} per match', final_third_passes)),
        ('style_fouls_drawn', 'playing style', 'Which club was fouled most often per match',       CASE WHEN lineup_ok THEN fouls_drawn END,        FORMAT('{:.2f} per match', fouls_drawn)),
        ('style_passing',     'playing style', 'Which club had the best pass accuracy',            CASE WHEN lineup_ok THEN pass_pct END,           FORMAT('{:.1f}%', pass_pct)),
        ('style_tackling',    'playing style', 'Which club won the largest share of its tackles',  CASE WHEN lineup_ok THEN tackle_pct END,         FORMAT('{:.1f}%', tackle_pct)),
        ('style_duels',       'playing style', 'Which club won the largest share of its duels',    CASE WHEN lineup_ok THEN duel_pct END,           FORMAT('{:.1f}%', duel_pct)),
        ('style_aerials',     'playing style', 'Which club won the largest share of its aerial duels', CASE WHEN lineup_ok THEN aerial_pct END, FORMAT('{:.1f}%', aerial_pct)),
        ('style_dribbles',    'playing style', 'Which club completed the largest share of its dribbles', CASE WHEN lineup_ok THEN dribble_pct END,  FORMAT('{:.1f}%', dribble_pct))
    ) v(question_type, theme, question, value, detail)

    UNION ALL
    SELECT v.question_type, v.theme, p.scope, p.is_current, v.question || ' ' || p.when_text || '?',
           p.player, v.value::DOUBLE, v.detail, NULL, NULL
    FROM players p, LATERAL (VALUES
        ('player_goals',         'players', 'Who scored the most goals',              goals,           goals || ' goals'),
        ('player_assists',       'players', 'Who set up the most goals',              assists,         assists || ' assists'),
        ('player_shots',         'players', 'Who had the most shots on target',       shots_on_target, shots_on_target || ' shots on target'),
        ('player_key_passes',    'players', 'Who played the most key passes',         key_passes,      key_passes || ' key passes'),
        ('player_big_chances',   'players', 'Who created the most big chances',       big_chances,     big_chances || ' big chances'),
        ('player_saves',         'players', 'Which goalkeeper made the most saves',   saves,           saves || ' saves'),
        ('player_interceptions', 'players', 'Who made the most interceptions',        interceptions,   interceptions || ' interceptions'),
        ('player_yellow',        'players', 'Who collected the most yellow cards',    yellow_cards,    yellow_cards || ' yellow cards'),
        ('player_penalties',     'players', 'Who scored the most penalties',          CASE WHEN penalties_ok THEN penalties END, penalties || ' penalties'),
        ('odd_woodwork',         'odd',     'Who hit the post or the bar most often', woodwork,        woodwork || ' times'),
        ('odd_own_goals',        'odd',     'Who scored the most own goals',          own_goals,       own_goals || ' own goals'),
        ('odd_offsides',         'odd',     'Who was caught offside most often',      offsides,        offsides || ' times'),
        ('odd_dispossessed',     'odd',     'Who had the ball taken away most often', dispossessed,    dispossessed || ' times'),
        ('odd_dribbled_past',    'odd',     'Who was dribbled past most often',       dribbled_past,   dribbled_past || ' times'),
        ('odd_fouls',            'odd',     'Who committed the most fouls',           fouls,           fouls || ' fouls'),
        ('odd_errors',           'odd',     'Who made the most errors that led to a goal', errors,     errors || ' errors'),
        ('odd_chances_missed',   'odd',     'Who missed the most big chances',        chances_missed,  chances_missed || ' big chances missed'),
        ('odd_punches',          'odd',     'Which goalkeeper punched the ball away most often', punches, punches || ' punches')
    ) v(question_type, theme, question, value, detail)

    -- Only players with one club that season: the page shows a player under one club
    UNION ALL
    SELECT 'player_club_goals', 'players', s.season || l.club, s.is_current,
           'Who scored the most goals for ' || l.club || ' ' || s.when_text || '?',
           l.player, SUM(l.goals_scored)::DOUBLE, SUM(l.goals_scored) || ' goals', NULL, NULL
    FROM lineups l JOIN seasons s USING (season)
    WHERE s.lineup_ok
      AND l.club NOT IN (SELECT UNNEST(LIST(DISTINCT x.club)) FROM lineups x WHERE x.season = l.season
                         GROUP BY x.player_sk HAVING COUNT(DISTINCT x.club) > 1)
    GROUP BY s.season, s.is_current, s.when_text, l.club, l.player_sk, l.player

    UNION ALL
    SELECT v.question_type, v.theme, r.scope, r.is_current, v.question || ' ' || r.when_text || '?',
           r.referee, v.value::DOUBLE, v.detail, NULL, NULL
    FROM referees r, LATERAL (VALUES
        ('referee_yellow',      'referees and stadiums', 'Which referee showed the most yellow cards',     yellow_cards, yellow_cards || ' yellow cards'),
        ('referee_matches',     'referees and stadiums', 'Which referee took charge of the most matches',  matches,      matches || ' matches'),
        ('referee_red',         'referees and stadiums', 'Which referee showed the most red cards',        red_cards,    red_cards || ' red cards'),
        ('odd_var',             'odd',                   'Which referee had the most VAR reviews',         var_reviews,  var_reviews || ' reviews'),
        ('odd_goals_disallowed','odd',                   'Which referee had the most goals disallowed by VAR', goals_disallowed, goals_disallowed || ' goals disallowed')
    ) v(question_type, theme, question, value, detail)

    UNION ALL
    SELECT v.question_type, 'referees and stadiums', x.scope, x.is_current, v.question || ' ' || x.when_text || '?',
           x.stadium, v.value::DOUBLE, v.detail, NULL, NULL
    FROM stadiums x, LATERAL (VALUES
        ('stadium_away_wins',  'At which stadium did the home side lose the most matches', away_wins, away_wins || ' defeats'),
        ('stadium_draws',      'Which stadium saw the most draws',                        draws,     draws || ' draws'),
        ('stadium_fortress',   'At which stadium did the home side win most often',       CASE WHEN matches >= 5 THEN home_win_pct END, FORMAT('{:.0f}% home wins', home_win_pct))
    ) v(question_type, question, value, detail)

    UNION ALL
    SELECT v.question_type, 'transfers', x.scope, x.is_current, v.question || ' ' || x.scope || '?',
           x.club, v.value::DOUBLE, v.detail, NULL, NULL
    FROM (
        SELECT scope, is_current, club,
               SUM(fee_m) FILTER (WHERE direction = 'Incoming') AS spent,
               SUM(fee_m) FILTER (WHERE direction = 'Outgoing') AS received
        FROM transfers GROUP BY ALL
    ) x, LATERAL (VALUES
        ('transfer_spent',    'Which club spent the most on transfers in',    spent,    FORMAT('€{:.0f}m', spent)),
        ('transfer_received', 'Which club received the most for players in',  received, FORMAT('€{:.0f}m', received))
    ) v(question_type, question, value, detail)

    UNION ALL
    SELECT CASE direction WHEN 'Incoming' THEN 'transfer_signing' ELSE 'transfer_sale' END, 'transfers', scope, is_current,
           CASE direction WHEN 'Incoming' THEN 'Who was the most expensive signing of ' ELSE 'Who was the most expensive sale of ' END || scope || '?',
           player, MAX(fee_m)::DOUBLE, FORMAT('€{:.1f}m', MAX(fee_m)), NULL, NULL
    FROM transfers
    WHERE direction IN ('Incoming', 'Outgoing') AND fee_m > 0
    GROUP BY direction, scope, is_current, player

    UNION ALL
    SELECT 'transfer_club_signing', 'transfers', scope || club, is_current,
           'Who was the most expensive signing of ' || club || ' in ' || scope || '?',
           player, MAX(fee_m)::DOUBLE, FORMAT('€{:.1f}m', MAX(fee_m)), NULL, NULL
    FROM transfers
    WHERE direction = 'Incoming' AND fee_m > 0
    GROUP BY scope, club, is_current, player

    -- The last round
    UNION ALL
    SELECT v.question_type, 'last round', 'round ' || m.round, TRUE,
           'Which match in round ' || m.round || ' had the most ' || v.what || '?', m.match_name, v.value::DOUBLE, v.detail, NULL, NULL
    FROM (
        SELECT match_name, round, SUM(goals_scored) AS goals, SUM(big_chances) AS big_chances,
               MAX(goals_scored) FILTER (WHERE side = 'Home') || '-' || MAX(goals_scored) FILTER (WHERE side = 'Away') AS score
        FROM club_matches JOIN last_round USING (season, round) GROUP BY 1, 2
    ) m, LATERAL (VALUES
        ('round_goals',   'goals',       goals,       score),
        ('round_chances', 'big chances', big_chances, big_chances || ' big chances')
    ) v(question_type, what, value, detail)

    UNION ALL
    SELECT v.question_type, 'last round', 'round ' || m.round, TRUE, v.question || ' in round ' || m.round || '?',
           m.club, v.value::DOUBLE, v.detail || ' against ' || opponent, NULL, NULL
    FROM club_matches m JOIN last_round USING (season, round), LATERAL (VALUES
        ('round_possession', 'Which club had the most possession',     ball_possession_pct, FORMAT('{:.0f}%', ball_possession_pct)),
        ('round_shots',      'Which club had the most shots on goal',  shots_on_target,     shots_on_target::INT || ' shots'),
        ('round_passing',    'Which club had the best pass accuracy',  passes_accurate / NULLIF(passes_total, 0), FORMAT('{:.1f}%', 100.0 * passes_accurate / NULLIF(passes_total, 0))),
        ('round_key_passes', 'Which club played the most key passes',  key_passes,          key_passes::INT || ' key passes')
    ) v(question_type, question, value, detail)

    -- On this day: one match from an earlier year
    UNION ALL
    SELECT 'day_score', 'on this day', h.match_id::VARCHAR, TRUE, h.intro || 'What was the score?',
           o.score, (o.score = h.goals_scored || '-' || h.goals_conceded)::INT::DOUBLE,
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

    UNION ALL
    SELECT 'day_rating', 'on this day', h.match_id::VARCHAR, TRUE, h.intro || 'Who got the best rating?',
           l.player, l.rating::DOUBLE, 'rating ' || l.rating, NULL, NULL
    FROM this_day h JOIN lineups l ON l.match_id = h.match_id
    WHERE l.rating > 0

    -- the first scorer against the best rated players of the same match
    UNION ALL
    SELECT 'day_first_goal', 'on this day', h.match_id::VARCHAR, TRUE, h.intro || 'Who scored the first goal?',
           l.player, (l.player_sk = f.player_sk)::INT::DOUBLE,
           CASE WHEN l.player_sk = f.player_sk THEN 'minute ' || f.minute_of_match ELSE '' END, NULL, NULL
    FROM this_day h
    JOIN (SELECT * FROM goals QUALIFY RANK() OVER (PARTITION BY match_sk ORDER BY minute_of_match, stoppage_offset) = 1
                                  AND COUNT(*) OVER (PARTITION BY match_sk, minute_of_match, stoppage_offset) = 1
                                  AND BOOL_AND(minute_bucket_sort IS NOT NULL) OVER (PARTITION BY match_sk)) f
      ON f.match_id = h.match_id AND f.has_player AND NOT f.is_own_goal
    JOIN lineups l ON l.match_id = h.match_id
    QUALIFY ROW_NUMBER() OVER (PARTITION BY h.match_id ORDER BY l.player_sk = f.player_sk DESC, l.goals_scored DESC, l.rating DESC, l.player) <= 4

    -- Hidden charts: the club or player behind the bars
    UNION ALL
    SELECT 'chart_results', 'chart', t.season || t.club, t.is_current, 'Which club had these results ' || t.when_text || '?',
           o.club, (o.club = t.club)::INT::DOUBLE, o.wins || ' wins, ' || o.draws || ' draws, ' || o.losses || ' defeats', t.bars, NULL
    FROM (
        SELECT s.season, s.is_current, s.when_text, p.club, STRING_AGG(goals_scored - goals_conceded, ',' ORDER BY date) AS bars
        FROM played p JOIN seasons s USING (season) GROUP BY ALL HAVING COUNT(*) >= 8
    ) t
    JOIN clubs o ON o.scope = t.season
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.season, t.club ORDER BY o.club = t.club DESC, MD5(t.club || o.club || t.season)) <= 4

    UNION ALL
    SELECT 'chart_minutes', 'chart', t.season || t.club, t.is_current, 'Which club scored its goals like this ' || t.when_text || '?',
           o.club, (o.club = t.club)::INT::DOUBLE, o.goals_for || ' goals', t.bars, t.labels
    FROM (
        SELECT c.season, c.is_current, c.when_text, c.club,
               STRING_AGG(COALESCE(g.goals, 0), ',' ORDER BY b.minute_bucket_sort) AS bars,
               STRING_AGG(b.minute_bucket, ',' ORDER BY b.minute_bucket_sort)      AS labels
        FROM (SELECT DISTINCT s.season, s.is_current, s.when_text, p.club FROM played p JOIN seasons s USING (season) WHERE s.goals_ok) c
        CROSS JOIN (SELECT DISTINCT minute_bucket, minute_bucket_sort FROM goals WHERE minute_bucket_sort <= 8) b
        LEFT JOIN (SELECT season, club, minute_bucket, COUNT(*) AS goals FROM goals GROUP BY 1, 2, 3) g
               ON g.season = c.season AND g.club = c.club AND g.minute_bucket = b.minute_bucket
        GROUP BY 1, 2, 3, 4 HAVING SUM(COALESCE(g.goals, 0)) >= 15
    ) t
    JOIN clubs o ON o.scope = t.season
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.season, t.club ORDER BY o.club = t.club DESC, MD5(t.club || o.club || t.season)) <= 4

    UNION ALL
    SELECT 'chart_scorer', 'chart', t.season || t.player_sk, t.is_current, 'Which player scored these goals ' || t.when_text || '?',
           o.player, (o.player_sk = t.player_sk)::INT::DOUBLE, o.goals || ' goals', t.bars, NULL
    FROM (
        SELECT s.season, s.is_current, s.when_text, l.player_sk, l.player, STRING_AGG(l.goals_scored::INT, ',' ORDER BY l.date) AS bars
        FROM lineups l JOIN seasons s USING (season) WHERE s.lineup_ok
        GROUP BY ALL HAVING SUM(l.goals_scored) >= 7
    ) t
    JOIN (SELECT season, player_sk, player, SUM(goals_scored) AS goals FROM lineups GROUP BY 1, 2, 3 HAVING SUM(goals_scored) >= 7) o
      ON o.season = t.season
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.season, t.player_sk ORDER BY o.player_sk = t.player_sk DESC, MD5(t.player || o.player || t.season)) <= 4
),

-- ── Where the answer can be seen ────────────────────────────────────────────
-- The rule of the quiz: a question type that is not in this list is not asked.
answer_pages AS (
    SELECT * FROM (VALUES
        ('club_wins',            '/standings',             'season {season}, Wins, Draws & Losses by Team'),
        ('club_draws',           '/standings',             'season {season}, Wins, Draws & Losses by Team'),
        ('club_losses',          '/standings',             'season {season}, Wins, Draws & Losses by Team'),
        ('club_goals',           '/league-analytics',      'season {season}, Attacking, Goals per Match'),
        ('club_defence',         '/league-analytics',      'season {season}, Defending, Goals Conceded per Match'),
        ('club_clean_sheets',    '/league-analytics',      'season {season}, Winning, Clean Sheet %'),
        ('style_corners',        '/league-analytics',      'season {season}, Attacking, Corners per Match'),
        ('style_possession',     '/league-analytics',      'season {season}, Possession & Control, Average Possession %'),
        ('style_shots',          '/league-analytics',      'season {season}, Attacking, Shots on Goal per Match'),
        ('style_key_passes',     '/league-analytics',      'season {season}, Creativity, Key Passes per Match'),
        ('style_chances',        '/league-analytics',      'season {season}, Creativity, Big Chances Created per Match'),
        ('style_final_third',    '/league-analytics',      'season {season}, Creativity, Passes into Final Third per Match'),
        ('style_fouls_drawn',    '/league-analytics',      'season {season}, Physicality, Fouls Drawn per Match'),
        ('style_passing',        '/league-analytics',      'season {season}, Possession & Control, Pass Accuracy %'),
        ('style_tackling',       '/league-analytics',      'season {season}, Defending, Tackle Success %'),
        ('style_duels',          '/league-analytics',      'season {season}, Physicality, Duel Win %'),
        ('style_aerials',        '/league-analytics',      'season {season}, Physicality, Aerial Success %'),
        ('style_dribbles',       '/league-analytics',      'season {season}, Possession & Control, Dribble Success %'),
        ('player_goals',         '/player-analytics',      'season {season}, Top Players, Goals'),
        ('player_assists',       '/player-analytics',      'season {season}, Top Players, Assists'),
        ('player_shots',         '/player-analytics',      'season {season}, Top Players, Shots on Target'),
        ('player_key_passes',    '/player-analytics',      'season {season}, Top Players, Key Passes'),
        ('player_big_chances',   '/player-analytics',      'season {season}, Top Players, Big Chances Created'),
        ('player_saves',         '/player-analytics',      'season {season}, Top Players, Saves'),
        ('player_interceptions', '/player-analytics',      'season {season}, Top Players, Interceptions'),
        ('player_yellow',        '/player-analytics',      'season {season}, Top Players, Yellow Cards'),
        ('player_penalties',     '/player-analytics',      'season {season}, Top Players, Penalty Scored'),
        ('player_club_goals',    '/player-analytics',      'season {season} and the club, Top Players, Goals'),
        ('odd_woodwork',         '/player-analytics',      'season {season}, Top Players, Woodwork Hits'),
        ('odd_own_goals',        '/player-analytics',      'season {season}, Top Players, Own Goals'),
        ('odd_offsides',         '/player-analytics',      'season {season}, Top Players, Offsides'),
        ('odd_dispossessed',     '/player-analytics',      'season {season}, Top Players, Dispossessed'),
        ('odd_dribbled_past',    '/player-analytics',      'season {season}, Top Players, Times Dribbled Past'),
        ('odd_fouls',            '/player-analytics',      'season {season}, Top Players, Fouls Committed'),
        ('odd_errors',           '/player-analytics',      'season {season}, Top Players, Errors Leading to Goal'),
        ('odd_chances_missed',   '/player-analytics',      'season {season}, Top Players, Big Chances Missed'),
        ('odd_punches',          '/player-analytics',      'season {season}, Top Players, GK Punches'),
        ('referee_yellow',       '/referee-analytics',     'season {season}, Season Leaderboard, YC'),
        ('referee_matches',      '/referee-analytics',     'season {season}, Season Leaderboard, Games'),
        ('referee_red',          '/referee-analytics',     'season {season}, Season Leaderboard, RC'),
        ('odd_var',              '/referee-analytics',     'season {season}, Season Leaderboard, VAR Reviews'),
        ('odd_goals_disallowed', '/referee-analytics',     'season {season}, Season Leaderboard, Goals Disallowed'),
        ('stadium_away_wins',    '/stadium-analytics',     'season {season}, Full Fortress Ranking, L'),
        ('stadium_draws',        '/stadium-analytics',     'season {season}, Full Fortress Ranking, D'),
        ('stadium_fortress',     '/stadium-analytics',     'season {season}, Full Fortress Ranking, Win %'),
        ('transfer_spent',       '/transfer-intelligence', 'year {year}, Transfer Volume by Team'),
        ('transfer_received',    '/transfer-intelligence', 'year {year}, Transfer Volume by Team'),
        ('transfer_signing',     '/transfer-intelligence', 'year {year}, Transfer Ledger'),
        ('transfer_sale',        '/transfer-intelligence', 'year {year}, Transfer Ledger, Outgoing'),
        ('transfer_club_signing','/transfer-intelligence', 'year {year} and the club, Transfer Ledger'),
        ('round_goals',          '/match-results',         '{scope}, Goals'),
        ('round_chances',        '/match-results',         '{scope}, Big Chances'),
        ('round_possession',     '/league-analytics',      '{scope}, Possession & Control, Average Possession %'),
        ('round_shots',          '/league-analytics',      '{scope}, Attacking, Shots on Goal per Match'),
        ('round_passing',        '/league-analytics',      '{scope}, Possession & Control, Pass Accuracy %'),
        ('round_key_passes',     '/league-analytics',      '{scope}, Creativity, Key Passes per Match'),
        ('day_score',            '/match-analysis',        ''),
        ('day_rating',           '/match-analysis',        ''),
        ('day_first_goal',       '/match-analysis',        ''),
        ('chart_results',        '/team-analytics',        'season {season} and the club, Match Log'),
        ('chart_minutes',        '/team-analytics',        'season {season} and the club, When Goals Happen'),
        ('chart_scorer',         '/player-analytics',      'season {season} and the player, Performance Timeline')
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
            / ABS(MAX(value) FILTER (WHERE place = 1)) AS lead
    FROM ranked
    WHERE place <= 4
    GROUP BY 1, 2
    HAVING COUNT(DISTINCT entity) = 4
       AND MAX(value) FILTER (WHERE place = 1) > MAX(value) FILTER (WHERE place = 2)
       -- the options have to differ on screen too, after rounding
       AND MAX(detail) FILTER (WHERE place = 1) <> MAX(detail) FILTER (WHERE place = 2)
),

-- ── Pick today's five ───────────────────────────────────────────────────────
themes AS (
    SELECT * FROM (VALUES
        (1, 'last round'), (2, 'clubs'), (3, 'players'), (4, 'playing style'),
        (5, 'transfers'), (6, 'referees and stadiums'), (7, 'on this day')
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
    REPLACE(REPLACE(REPLACE(w.where_to_look,
        '{season}', LEFT(t.scope, 7)), '{year}', LEFT(t.scope, 4)), '{scope}', t.scope) AS where_to_look,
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
        WHEN 'chart_scorer'  THEN 'Goals in each match played, from the first to the last'
    END                                                                             AS chart_title,
    r.chart_labels
FROM todays t
JOIN ranked r USING (question_type, scope)
JOIN answer_pages w USING (question_type), settings s
WHERE r.place <= 4
ORDER BY t.question_number, option_number
