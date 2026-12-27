-- Today's quiz: five questions with four options each.
-- Grain: one row per question and option.
--
-- HOW TO ADD A QUESTION: copy a line in question_list, change it, done.
-- To remove a question, delete its line. The columns are:
--   category   which of the five daily questions it can be
--   seasons    'any' = every season since 2020/21, 'recent' = this and last season
--   about      who the answer is: 'club', 'home club', 'away club', 'player', ...
--   number     what to rank them by. For clubs: any measure of fct_team_matches, by its
--              name in gold (an average per match). Other numbers are calculated
--              below, in "The numbers".
--   best       'most' or 'fewest'
--   question   without the season and the question mark, they are added
--   shown      how the number looks after answering: {:.0f} = 12, {:.2f} = 12.34
--   page       where the visitor can find the answer. Only ask what a page shows.
--   where_to_look  what to choose on that page, without the season
--
-- HOW THE DAY IS MADE
--   * Every day has one question from each category. On Tuesday all five are about
--     the last round, made from the Clubs questions and the match questions.
--   * Every category is a shuffled list that moves on every day, so a question
--     only comes back when the list is through. The date decides, not chance: a
--     second build on the same day and data gives the same quiz.
--   * The right answer is first in the ranking, the wrong ones are the next three.
--     A tie for first place: the question sits out.
WITH settings AS (
    SELECT 223746 AS league_id, CURRENT_DATE AS today, ISODOW(CURRENT_DATE) = 2 AS is_round_day
),
question_list AS (
    SELECT * FROM (VALUES
    -- 1. Season highlights
    ('Season highlights', 'any', 'player',        'goals',                  'most', 'Who scored the most goals',                                             '',                    '/league-analytics', 'Season Awards, Top Scorer'),
    ('Season highlights', 'any', 'club',          'points',                 'most', 'Which club won the most regular season points',                                        '{:.0f} points',       '/standings', 'column Pts'),
    ('Season highlights', 'any', 'club',          'wins',                   'most', 'Which club won the most regular season matches',                                       '{:.0f} wins',         '/standings', 'column W'),
    ('Season highlights', 'any', 'club',          'losses',                 'most', 'Which club lost the most regular season matches',                                      '{:.0f} defeats',      '/standings', 'column L'),
    ('Season highlights', 'any', 'club',          'goal_difference',        'most', 'Which club had the best regular season goal difference',                               '{:+.0f}',             '/standings', 'column GD'),
    ('Season highlights', 'any', 'club',          'goals_scored',           'most', 'Which club scored the most goals per match',                            '{:.2f} per match',    '/league-analytics', 'Attacking, Goals per Match'),
    ('Season highlights', 'any', 'club',          'goals_conceded',         'fewest', 'Which club conceded the fewest goals per match',                        '{:.2f} per match',    '/league-analytics', 'Defending, Goals Conceded per Match'),
    ('Season highlights', 'any', 'club',          'clean_sheet_pct',        'most', 'Which club kept a clean sheet most often',                              '{:.0f}% of matches',  '/league-analytics', 'Winning, Clean Sheet %'),

    -- 2. Clubs. These are also the questions about the last round on Tuesday.
    ('Clubs', 'recent', 'club',          'ball_possession_pct',    'most', 'Which club had the most possession',                                    '{:.1f}%',             '/league-analytics', 'Possession & Control, Average Possession %'),
    ('Clubs', 'recent', 'club',          'pass_pct',               'most', 'Which club had the best pass accuracy',                                 '{:.1f}%',             '/league-analytics', 'Possession & Control, Pass Accuracy %'),
    ('Clubs', 'recent', 'club',          'dribble_pct',            'most', 'Which club completed the largest share of its dribbles',                '{:.1f}%',             '/league-analytics', 'Possession & Control, Dribble Success %'),
    ('Clubs', 'recent', 'club',          'shots_on_target',        'most', 'Which club had the most shots on goal per match',                       '{:.2f} per match',    '/league-analytics', 'Attacking, Shots on Goal per Match'),
    ('Clubs', 'recent', 'club',          'shot_accuracy_pct',      'most', 'Which club was the most accurate with its shots',                       '{:.1f}% on goal',     '/league-analytics', 'Attacking, Shot Accuracy %'),
    ('Clubs', 'recent', 'club',          'corner_kicks',           'most', 'Which club won the most corners per match',                             '{:.2f} per match',    '/league-analytics', 'Attacking, Corners per Match'),
    ('Clubs', 'recent', 'club',          'expected_assists',       'most', 'Which club had the most expected assists per match',                    '{:.2f} expected assists per match', '/league-analytics', 'Creativity, Expected Assists per Match'),
    ('Clubs', 'recent', 'club',          'big_chances_created',    'most', 'Which club created the most big chances per match',                     '{:.2f} per match',    '/league-analytics', 'Creativity, Big Chances Created per Match'),
    ('Clubs', 'recent', 'club',          'key_passes',             'most', 'Which club played the most key passes per match',                       '{:.2f} per match',    '/league-analytics', 'Creativity, Key Passes per Match'),
    ('Clubs', 'recent', 'club',          'cross_pct',              'most', 'Which club was the most accurate with its crosses',                     '{:.1f}%',             '/league-analytics', 'Creativity, Cross Accuracy %'),
    ('Clubs', 'recent', 'club',          'passes_final_third',     'most', 'Which club played the most passes into the final third per match',      '{:.2f} per match',    '/league-analytics', 'Creativity, Passes into Final Third per Match'),
    ('Clubs', 'recent', 'club',          'tackle_pct',             'most', 'Which club won the largest share of its tackles',                       '{:.1f}%',             '/league-analytics', 'Defending, Tackle Success %'),
    ('Clubs', 'recent', 'club',          'interceptions',          'most', 'Which club made the most interceptions per match',                      '{:.2f} per match',    '/league-analytics', 'Defending, Interceptions per Match'),
    ('Clubs', 'recent', 'club',          'clearances',             'most', 'Which club made the most clearances per match',                         '{:.2f} per match',    '/league-analytics', 'Defending, Clearances per Match'),
    ('Clubs', 'recent', 'club',          'goalkeeper_saves',       'most', 'Which club made the most saves per match',                              '{:.2f} per match',    '/league-analytics', 'Defending, Saves per Match'),
    ('Clubs', 'recent', 'club',          'aerial_pct',             'most', 'Which club won the largest share of its aerial duels',                  '{:.1f}%',             '/league-analytics', 'Physicality, Aerial Success %'),
    ('Clubs', 'recent', 'club',          'aerial_duels',           'most', 'Which club had the most aerial duels per match',                        '{:.2f} per match',    '/league-analytics', 'Physicality, Aerial Duels per Match'),
    ('Clubs', 'recent', 'club',          'fouls',                  'most', 'Which club committed the most fouls per match',                         '{:.2f} per match',    '/league-analytics', 'Physicality, Fouls per Match'),

    -- 3. Hidden chart: the club behind the bars
    ('Hidden chart', 'recent', 'chart',         'results',                'most', 'Which club had these results',                                          '',                    '/team-analytics', 'the club, Match Log'),
    ('Hidden chart', 'recent', 'chart',         'minutes',                'most', 'Which club scored its goals like this',                                 '',                    '/team-analytics', 'the club, When Goals Happen'),
    ('Hidden chart', 'recent', 'chart',         'conceded',               'most', 'Which club conceded its goals like this',                               '',                    '/team-analytics', 'the club, When Goals Happen'),

    -- 4. Goalscorers. {subject} is a club.
    ('Goalscorers', 'recent', 'player',        'home_goals',             'most', 'Who scored the most goals at home',                                     '',                    '/league-analytics', 'Home, Season Awards, Top Scorer'),
    ('Goalscorers', 'recent', 'player',        'away_goals',             'most', 'Who scored the most goals away from home',                              '',                    '/league-analytics', 'Away, Season Awards, Top Scorer'),
    ('Goalscorers', 'recent', 'player',        'goals_in_wins',          'most', 'Who scored the most goals in matches the team won',                     '',                    '/league-analytics', 'Result Win, Season Awards, Top Scorer'),
    ('Goalscorers', 'recent', 'player',        'goals_in_draws',         'most', 'Who scored the most goals in draws',                                    '',                    '/league-analytics', 'Result Draw, Season Awards, Top Scorer'),
    ('Goalscorers', 'recent', 'player',        'goals_in_defeats',       'most', 'Who scored the most goals in matches the team lost',                    '',                    '/league-analytics', 'Result Loss, Season Awards, Top Scorer'),
    ('Goalscorers', 'any', 'club player',   'goals',                  'most', 'Who scored the most goals for {subject}',                               '',                    '/league-analytics', 'the club, Season Awards, Top Scorer'),
    ('Goalscorers', 'recent', 'opponent player', 'goals',                  'most', 'Who scored the most goals against {subject}',                           '',                    '/league-analytics', 'the club as Opponent, Season Awards, Top Scorer'),

    -- 5. Around the game. A 'home club' or 'away club' can use every number of a club.
    ('Around the game', 'recent', 'home club',     'win_pct',                'most', 'Which club won the largest share of its home matches',                  '{:.0f}%',             '/league-analytics', 'Home, Winning, Win Rate %'),
    ('Around the game', 'recent', 'home club',     'goals_scored',           'most', 'Which club scored the most goals per match at home',                    '{:.2f} per match',    '/league-analytics', 'Home, Attacking, Goals per Match'),
    ('Around the game', 'recent', 'home club',     'goals_conceded',         'fewest', 'Which club conceded the fewest goals per match at home',                '{:.2f} per match',    '/league-analytics', 'Home, Defending, Goals Conceded per Match'),
    ('Around the game', 'recent', 'away club',     'win_pct',                'most', 'Which club won the largest share of its away matches',                  '{:.0f}%',             '/league-analytics', 'Away, Winning, Win Rate %'),
    ('Around the game', 'recent', 'away club',     'goals_scored',           'most', 'Which club scored the most goals per match away from home',             '{:.2f} per match',    '/league-analytics', 'Away, Attacking, Goals per Match'),
    ('Around the game', 'recent', 'away club',     'goals_conceded',         'fewest', 'Which club conceded the fewest goals per match away from home',         '{:.2f} per match',    '/league-analytics', 'Away, Defending, Goals Conceded per Match'),
    ('Around the game', 'recent', 'this day',      'score',                  'most', '{subject} What was the score',                                          '',                    '/match-analysis', ''),
    ('Around the game', 'recent', 'this day',      'first_goal',             'most', '{subject} Who scored the first goal',                                   '',                    '/match-analysis', ''),

    -- Only on Tuesday, together with the Clubs questions
    ('Last round', 'recent', 'match',         'goals',                  'most', 'Which match had the most goals',                                        '{:.0f} goals',        '/match-results', 'Goals'),
    ('Last round', 'recent', 'match',         'big_chances_created',    'most', 'Which match had the most big chances',                                  '{:.0f} big chances',  '/match-results', 'Big Chances')
    ) t(category, seasons, about, number, best, question, shown, page, where_to_look)
),

-- ── The matches ─────────────────────────────────────────────────────────────
-- One row per club and match, with every measure by its name in gold
played AS (
    SELECT
        f.* EXCLUDE (date_sk, time_sk, opponent_team_sk, league_sk, stadium_sk, referee_sk, coach_sk, formation_sk, team_side_sk, match_result_sk),
        m.match_id, d.date, m.match_name,
        d.season_mexico         AS season,
        m.match_round_number    AS round,
        t.team_name             AS club,
        o.opponent_team_name    AS opponent,
        ts.team_side            AS side,
        r.match_result          AS result
    FROM superligaen.gold.fct_team_matches       f
    JOIN superligaen.gold.dim_league        l  ON l.league_sk         = f.league_sk
    JOIN superligaen.gold.dim_date          d  ON d.date_sk           = f.date_sk
    JOIN superligaen.gold.dim_match         m  ON m.match_sk          = f.match_sk
    JOIN superligaen.gold.dim_team          t  ON t.team_sk           = f.team_sk
    JOIN superligaen.gold.dim_opponent_team o  ON o.opponent_team_sk  = f.opponent_team_sk
    JOIN superligaen.gold.dim_team_side     ts ON ts.team_side_sk     = f.team_side_sk
    JOIN superligaen.gold.dim_match_result  r  ON r.match_result_sk   = f.match_result_sk
    CROSS JOIN settings s
    WHERE l.league_id = s.league_id
      AND r.match_result IN ('Win', 'Draw', 'Loss')
      AND d.season_mexico >= '2020/21'
      AND d.date < s.today
),
-- The latest round that at least half of the clubs have played
last_round AS (
    SELECT season, round
    FROM played
    WHERE season = (SELECT MAX(season) FROM played)
    GROUP BY season, round
    HAVING COUNT(DISTINCT team_sk) * 2 >= (SELECT COUNT(DISTINCT team_sk) FROM played WHERE season = (SELECT MAX(season) FROM played))
    ORDER BY round DESC
    LIMIT 1
),
goals AS (
    SELECT p.season, p.match_sk, p.match_id, p.date, p.club, p.opponent, p.side, p.result,
           pl.player_name AS player, pl.player_id IS NOT NULL AS has_player,
           mm.minute_bucket, mm.minute_bucket_sort, mm.minute_of_match, mm.stoppage_offset,
           et.event_type_name NOT IN ('Goal', 'Penalty') AS is_own_goal
    FROM superligaen.gold.fct_match_events          e
    JOIN superligaen.gold.dim_match_event_type et ON et.match_event_type_sk = e.match_event_type_sk
    JOIN superligaen.gold.dim_match_minute     mm ON mm.match_minute_sk     = e.match_minute_sk
    JOIN superligaen.gold.dim_player           pl ON pl.player_sk           = e.player_sk
    JOIN played                                p  ON p.match_sk = e.match_sk AND p.team_sk = e.team_sk
    WHERE et.event_group = 'Goal'
),

-- ── The numbers ─────────────────────────────────────────────────────────────
-- A season has two tournaments, the Apertura and the Clausura. Each one is a period.
periods AS (
    SELECT season AS period, 'season' AS kind, DENSE_RANK() OVER (ORDER BY LEFT(season, 7) DESC) <= 2 AS is_recent, 'season ' || season AS label,
           ' in the ' || REPLACE(season, ' - ', ' ') AS when_text
    FROM (SELECT DISTINCT season FROM played)
    UNION ALL
    SELECT 'round ' || round, 'round', TRUE, 'round ' || round, ' in round ' || round FROM last_round
    UNION ALL
    SELECT 'today', 'day', TRUE, '', ''
),
club_games AS (
    SELECT 'club' AS about, season AS period, * FROM played
    UNION ALL
    SELECT LOWER(side) || ' club', season, * FROM played
    UNION ALL
    SELECT 'club', 'round ' || round, * FROM played WHERE (season, round) IN (SELECT (season, round) FROM last_round)
),
-- Liguilla matches give no points, so they do not count for the regular season numbers.
-- One row per club and period. Every column can be used in question_list.
clubs AS (
    SELECT about, period, club AS name,
           SUM(COLUMNS(c.* EXCLUDE (about, period, match_sk, team_sk, match_id, date, match_name, season, round, club, opponent, side, result,
                                    ball_possession_pct))) / COUNT(*),
           AVG(c.ball_possession_pct)                                     AS ball_possession_pct,
           SUM(c.points_earned)                                           AS points,
           COUNT(*) FILTER (WHERE result = 'Win'  AND c.points_earned IS NOT NULL) AS wins,
           COUNT(*) FILTER (WHERE result = 'Loss' AND c.points_earned IS NOT NULL) AS losses,
           SUM(c.goals_scored - c.goals_conceded) FILTER (WHERE c.points_earned IS NOT NULL) AS goal_difference,
           100.0 * COUNT(*) FILTER (WHERE result = 'Win') / COUNT(*)      AS win_pct,
           100.0 * COUNT(*) FILTER (WHERE c.goals_conceded = 0) / COUNT(*) AS clean_sheet_pct,
           100.0 * SUM(c.shots_on_target)         / NULLIF(SUM(c.shots_on_target) + COALESCE(SUM(c.shots_off_target), 0) + COALESCE(SUM(c.shots_blocked), 0), 0) AS shot_accuracy_pct,
           100.0 * SUM(c.crosses_successful)      / NULLIF(SUM(c.crosses), 0)      AS cross_pct,
           100.0 * SUM(c.passes_successful)       / NULLIF(SUM(c.passes_total), 0) AS pass_pct,
           100.0 * SUM(c.dribbles_successful)     / NULLIF(SUM(c.dribbles), 0)     AS dribble_pct,
           100.0 * SUM(c.tackles_successful)      / NULLIF(SUM(c.tackles), 0)      AS tackle_pct,
           100.0 * SUM(c.aerial_duels_successful) / NULLIF(SUM(c.aerial_duels), 0) AS aerial_pct
    FROM club_games c
    GROUP BY 1, 2, 3
),
-- Goals per player and club, as on the page
scorers AS (
    SELECT season AS period, player AS name, club,
           COUNT(*)                                  AS goals,
           COUNT(*) FILTER (WHERE side = 'Home')     AS home_goals,
           COUNT(*) FILTER (WHERE side = 'Away')     AS away_goals,
           COUNT(*) FILTER (WHERE result = 'Win')    AS goals_in_wins,
           COUNT(*) FILTER (WHERE result = 'Draw')   AS goals_in_draws,
           COUNT(*) FILTER (WHERE result = 'Loss')   AS goals_in_defeats
    FROM goals
    WHERE has_player AND NOT is_own_goal
    GROUP BY 1, 2, 3
),
-- Matches played on this day in earlier years
this_day AS (
    SELECT p.*, 'On this day in ' || YEAR(p.date) || ', ' || p.club || ' played ' || p.opponent || ' at home.' AS intro,
           goals_scored || '-' || goals_conceded AS score
    FROM played p, settings
    WHERE p.side = 'Home' AND MONTH(p.date) = MONTH(today) AND DAY(p.date) = DAY(today)
),
-- All numbers under each other: one row per possible answer.
-- subject is the club or match the question is about, if there is one.
numbers AS (
    SELECT about, period, '' AS subject, name, number, value::DOUBLE AS value, NULL::VARCHAR AS detail,
           NULL::VARCHAR AS chart, NULL::VARCHAR AS chart_labels, NULL::VARCHAR AS match_id
    FROM (UNPIVOT clubs ON COLUMNS(* EXCLUDE (about, period, name)) INTO NAME number VALUE value)
    UNION ALL
    SELECT 'player', period, '', name, number, value, value || ' goals for ' || club, NULL, NULL, NULL
    FROM (UNPIVOT scorers ON COLUMNS(* EXCLUDE (period, name, club)) INTO NAME number VALUE value) WHERE value > 0
    UNION ALL
    SELECT 'club player', period, club, name, 'goals', goals, goals || ' goals', NULL, NULL, NULL FROM scorers
    UNION ALL
    SELECT 'opponent player', season, opponent, player, 'goals', COUNT(*), COUNT(*) || ' goals for ' || club, NULL, NULL, NULL
    FROM goals WHERE has_player AND NOT is_own_goal GROUP BY season, opponent, player, club

    UNION ALL
    SELECT 'match', period, '', match_name, 'goals', SUM(goals_scored), NULL, NULL, NULL, NULL FROM club_games WHERE about = 'club' GROUP BY ALL
    UNION ALL
    SELECT 'match', period, '', match_name, 'big_chances_created', SUM(big_chances_created), NULL, NULL, NULL, NULL FROM club_games WHERE about = 'club' GROUP BY ALL

    -- On this day. The wrong scores are real scores with the same outcome.
    UNION ALL
    SELECT 'this day', 'today', h.intro, o.score, 'score', (o.score = h.score)::INT,
           CASE WHEN o.score = h.score THEN 'the final score' ELSE '' END, NULL, NULL, h.match_id::VARCHAR
    FROM this_day h
    JOIN (SELECT goals_scored || '-' || goals_conceded AS score, result, goals_scored + goals_conceded AS goals, COUNT(*) AS times
          FROM played WHERE side = 'Home' GROUP BY ALL) o ON o.result = h.result
    QUALIFY ROW_NUMBER() OVER (PARTITION BY h.match_id
        ORDER BY o.score = h.score DESC, ABS(o.goals - h.goals_scored - h.goals_conceded), o.times DESC, o.score) <= 4
    UNION ALL
    -- the first scorer against the top scorers of the two clubs; every goal has to be there, with its minute
    SELECT 'this day', 'today', h.intro, o.name, 'first_goal', (o.name = f.player AND o.club = f.club)::INT,
           CASE WHEN o.name = f.player AND o.club = f.club THEN 'minute ' || f.minute_of_match ELSE '' END, NULL, NULL, h.match_id::VARCHAR
    FROM this_day h
    JOIN (SELECT *, COUNT(*) OVER (PARTITION BY match_sk) AS goals_in_match FROM goals
          QUALIFY RANK()   OVER (PARTITION BY match_sk ORDER BY minute_of_match, stoppage_offset) = 1
              AND COUNT(*) OVER (PARTITION BY match_sk, minute_of_match, stoppage_offset) = 1
              AND BOOL_AND(minute_bucket_sort IS NOT NULL) OVER (PARTITION BY match_sk)) f
      ON f.match_id = h.match_id AND f.has_player AND NOT f.is_own_goal AND f.goals_in_match = h.goals_scored + h.goals_conceded
    JOIN scorers o ON o.period = h.season AND o.club IN (h.club, h.opponent)
    QUALIFY ROW_NUMBER() OVER (PARTITION BY h.match_id ORDER BY o.name = f.player AND o.club = f.club DESC, o.goals DESC, o.name) <= 4

    -- Hidden charts. The wrong answers are the clubs closest in points or goals.
    UNION ALL
    SELECT 'chart', t.period, t.club, o.name, 'results', (o.name = t.club)::INT, o.points || ' points', t.bars, NULL, NULL
    FROM (SELECT season AS period, club, SUM(points_earned) AS points, STRING_AGG(goals_scored - goals_conceded, ',' ORDER BY date, match_id) AS bars
          FROM played GROUP BY 1, 2 HAVING COUNT(*) >= 8) t
    JOIN clubs o ON o.about = 'club' AND o.period = t.period
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.period, t.club ORDER BY o.name = t.club DESC, ABS(o.points - t.points), o.name) <= 4
    UNION ALL
    SELECT 'chart', t.period, t.club, o.club, t.number, (o.club = t.club)::INT, o.goals || ' goals', t.bars, t.labels, NULL
    FROM (
        SELECT c.number, c.period, c.club, SUM(COALESCE(g.goals, 0)) AS goals,
               STRING_AGG(COALESCE(g.goals, 0), ',' ORDER BY b.minute_bucket_sort) AS bars,
               STRING_AGG(b.minute_bucket, ',' ORDER BY b.minute_bucket_sort)      AS labels
        FROM (SELECT DISTINCT season AS period, club, UNNEST(['minutes', 'conceded']) AS number FROM played) c
        CROSS JOIN (SELECT DISTINCT minute_bucket, minute_bucket_sort FROM goals WHERE minute_bucket_sort <= 8) b
        LEFT JOIN (SELECT 'minutes' AS number, season AS period, club, minute_bucket, COUNT(*) AS goals FROM goals GROUP BY ALL
                   UNION ALL
                   SELECT 'conceded', season, opponent, minute_bucket, COUNT(*) FROM goals GROUP BY ALL) g
               USING (number, period, club, minute_bucket)
        GROUP BY 1, 2, 3 HAVING SUM(COALESCE(g.goals, 0)) >= 12
    ) t
    JOIN (SELECT 'minutes' AS number, season AS period, club, SUM(goals_scored) AS goals FROM played GROUP BY ALL
          UNION ALL
          SELECT 'conceded', season, club, SUM(goals_conceded) FROM played GROUP BY ALL) o ON o.number = t.number AND o.period = t.period
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.number, t.period, t.club ORDER BY o.club = t.club DESC, ABS(o.goals - t.goals), o.club) <= 4
),

-- ── Pick today's five ───────────────────────────────────────────────────────
-- Every question with every period it can be asked for, shuffled per category
decks AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY deck ORDER BY MD5(question || CASE WHEN kind = 'round' THEN '' ELSE period END)) - 1 AS position,
           COUNT(*) OVER (PARTITION BY deck) AS deck_size
    FROM (
        SELECT q.*, p.*, CASE WHEN is_round_day THEN 'Last round' ELSE category END AS deck
        FROM question_list q, periods p, settings
        WHERE CASE WHEN is_round_day THEN p.kind = 'round' AND category IN ('Clubs', 'Last round')
                   ELSE category <> 'Last round' AND (seasons = 'any' OR is_recent)
                        AND p.kind = CASE WHEN about = 'this day' THEN 'day' ELSE 'season' END END
    )
),
answers AS (
    SELECT d.*, n.* EXCLUDE (about, period, number, detail),
           -- one club has one match in a round, so there is no average to show
           COALESCE(n.detail, CASE WHEN kind = 'round' THEN FORMAT(REPLACE(REPLACE(shown, '{:.2f} per match', '{:.0f}'), ' per match', ''), value)
                                   ELSE FORMAT(shown, value) END) AS detail,
           ROW_NUMBER() OVER (PARTITION BY question, period, subject
                              ORDER BY CASE best WHEN 'fewest' THEN value ELSE -value END, name) AS place
    FROM decks d JOIN numbers n USING (about, number, period)
),
-- The questions with one clear answer
ready AS (
    SELECT question, period, subject, deck, ANY_VALUE(position) AS position, ANY_VALUE(deck_size) AS deck_size
    FROM answers
    WHERE place <= 4
    GROUP BY question, period, subject, deck
    HAVING COUNT(DISTINCT name) = 4
       AND MAX(value) FILTER (WHERE place = 1) <> MAX(value) FILTER (WHERE place = 2)
       -- the options have to differ on screen too, after rounding
       AND MAX(detail) FILTER (WHERE place = 1) <> MAX(detail) FILTER (WHERE place = 2)
),
todays AS (
    SELECT *, ROW_NUMBER() OVER (
                  PARTITION BY deck
                  -- today's place in the list; if that question sits out, one from
                  -- far away in the list (odd and even days look in different places)
                  ORDER BY steps < questions_a_day DESC, (steps + deck_size // (2 + turn % 2)) % deck_size) AS pick
    FROM (
        SELECT r.*, questions_a_day, turn, ((position - turn) % deck_size + deck_size) % deck_size AS steps
        FROM ready r, (
            -- counted from Monday 29 December 2025; the other lists stand still on Tuesdays
            SELECT CASE WHEN is_round_day THEN 5 ELSE 1 END AS questions_a_day,
                   CASE WHEN is_round_day THEN days // 7 * 5 ELSE days - (days + 5) // 7 END AS turn
            FROM (SELECT is_round_day, DATE_DIFF('day', DATE '2025-12-29', today) AS days FROM settings)
        )
        -- one club, player or match per question
        QUALIFY ROW_NUMBER() OVER (PARTITION BY question, period ORDER BY MD5(subject || (SELECT today FROM settings))) = 1
    )
    QUALIFY pick <= questions_a_day
)
SELECT
    STRFTIME(s.today, '%Y-%m-%d')                                                   AS quiz_date,
    a.deck                                                                          AS category,
    CASE a.deck WHEN 'Last round' THEN t.pick WHEN 'Season highlights' THEN 1 WHEN 'Clubs' THEN 2
                WHEN 'Hidden chart' THEN 3 WHEN 'Goalscorers' THEN 4 WHEN 'Around the game' THEN 5 END AS question_number,
    ROW_NUMBER() OVER (PARTITION BY a.question, a.period ORDER BY MD5(a.name || s.today)) AS option_number,
    REPLACE(CASE WHEN a.kind = 'round' THEN REPLACE(a.question, ' per match', '') ELSE a.question END, '{subject}', a.subject)
        || a.when_text || '?'                                                       AS question,
    a.page || COALESCE('?match=' || a.match_id, '')                                 AS page,
    a.label || ', ' || a.where_to_look                                              AS where_to_look,
    a.name                                                                          AS option,
    a.place = 1                                                                     AS is_correct,
    -- "1 goals" becomes "1 goal", "1 key passes" becomes "1 key pass"
    REGEXP_REPLACE(REGEXP_REPLACE(REPLACE(a.detail, 'penalties', CASE WHEN a.value = 1 THEN 'penalty' ELSE 'penalties' END),
        '^1 ((?:accurate |key )?)(pass|match|cross)es\b',                  '1 \1\2'),
        '^1 ((?:yellow |red |own |big |high |aerial )?)([a-z]*[a-rt-z])s\b', '1 \1\2') AS detail,
    a.chart,
    CASE a.number WHEN 'results' THEN 'Goal difference per match, from the first match to the last'
                  WHEN 'minutes' THEN 'Goals scored per part of the match'
                  WHEN 'conceded' THEN 'Goals conceded per part of the match' END AS chart_title,
    a.chart_labels
FROM todays t
JOIN answers a USING (question, period, subject), settings s
WHERE a.place <= 4
ORDER BY question_number, option_number
