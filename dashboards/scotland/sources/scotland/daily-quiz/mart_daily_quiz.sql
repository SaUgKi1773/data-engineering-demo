-- Today's quiz: five questions with four options each.
-- Grain: one row per question and option.
--
-- HOW TO ADD A QUESTION: copy a line in question_list, change it, done.
-- To remove a question, delete its line. The columns are:
--   category   which of the five daily questions it can be
--   seasons    'any' = every season since 2020/21, 'recent' = this and last season,
--              'last week' = the last game week, only asked on Tuesday
--   about      who the answer is: 'player', 'club', 'referee', 'stadium', ...
--   number     what to rank them by. For players and clubs: any measure of
--              fct_player_appearances, by its name in gold (a season total for a
--              player, an average per match for a club). Other numbers are
--              calculated below, in "The numbers".
--   best       'most' or 'fewest'
--   question   without the season and the question mark, they are added
--   shown      how the number looks after answering: {:.0f} = 12, {:.2f} = 12.34
--   page       where the visitor can find the answer. Only ask what a page shows.
--   where_to_look  what to choose on that page, without the season
--
-- HOW THE DAY IS MADE
--   * Every day has one question from each category. Tuesday is about the last game
--     week and has its own categories: Scores, Clubs, Goals, Players and Matches.
--   * Every category is a shuffled list that moves on every day, so a question
--     only comes back when the list is through. The date decides, not chance: a
--     second build on the same day and data gives the same quiz.
--   * The right answer is first in the ranking, the wrong ones are the next three.
--     A tie for first place: the question sits out.
WITH settings AS (
    SELECT 501 AS league_id, CURRENT_DATE AS today, ISODOW(CURRENT_DATE) = 2 AS is_round_day
),
question_list AS (
    SELECT * FROM (VALUES
    -- 1. Season highlights
    ('Season highlights', 'any', 'player', 'goals_scored',    'most',   'Who scored the most goals',                      '{:.0f} goals',           '/player-analytics', 'Top Players, Goals'),
    ('Season highlights', 'any', 'player', 'assists',         'most',   'Who set up the most goals',                      '{:.0f} assists',         '/player-analytics', 'Top Players, Assists'),
    ('Season highlights', 'any', 'club',   'points',          'most',   'Which club won the most points',                 '{:.0f} points',          '/standings',        'Points by Team'),
    ('Season highlights', 'any', 'club',   'wins',            'most',   'Which club won the most matches',                '{:.0f} wins',            '/standings',        'Wins, Draws & Losses by Team'),
    ('Season highlights', 'any', 'club',   'losses',          'most',   'Which club lost the most matches',               '{:.0f} defeats',         '/standings',        'Wins, Draws & Losses by Team'),
    ('Season highlights', 'any', 'club',   'goal_difference', 'most',   'Which club had the best goal difference',        '{:+.0f}',                '/standings',        'column GD'),
    ('Season highlights', 'any', 'club',   'goals_scored',    'most',   'Which club scored the most goals per match',     '{:.2f} per match',       '/league-analytics', 'Attacking, Goals per Match'),
    ('Season highlights', 'any', 'club',   'goals_against',   'fewest', 'Which club conceded the fewest goals per match', '{:.2f} per match',       '/league-analytics', 'Defending, Goals Conceded per Match'),
    ('Season highlights', 'any', 'club',   'clean_sheet_pct', 'most',   'Which club kept a clean sheet most often',       '{:.0f}% of matches',     '/league-analytics', 'Winning, Clean Sheet %'),
    ('Season highlights', 'any', 'transfer player', 'signing_fee', 'most', 'Who was the most expensive signing',          '€{:.1f}m',               '/transfer-intelligence', 'Transfer Ledger'),
    ('Season highlights', 'any', 'transfer player', 'sale_fee',    'most', 'Who was the most expensive sale',             '€{:.1f}m',               '/transfer-intelligence', 'Transfer Ledger, Outgoing'),
    ('Season highlights', 'any', 'transfer club',   'spent',       'most', 'Which club spent the most on transfers',      '€{:.0f}m',               '/transfer-intelligence', 'Transfer Volume by Team'),
    ('Season highlights', 'any', 'transfer club',   'received',    'most', 'Which club received the most for players',    '€{:.0f}m',               '/transfer-intelligence', 'Transfer Volume by Team'),

    -- 2. Clubs. Tuesday asks the same questions about the last game week.
    ('Clubs', 'recent', 'club', 'possession',             'most', 'Which club had the most possession',                       '{:.1f}%',          '/league-analytics', 'Possession & Control, Average Possession %'),
    ('Clubs', 'recent', 'club', 'pass_pct',               'most', 'Which club had the best pass accuracy',                    '{:.1f}%',          '/league-analytics', 'Possession & Control, Pass Accuracy %'),
    ('Clubs', 'recent', 'club', 'dribble_pct',            'most', 'Which club completed the largest share of its dribbles',   '{:.1f}%',          '/league-analytics', 'Possession & Control, Dribble Success %'),
    ('Clubs', 'recent', 'club', 'shots_on_target',        'most', 'Which club had the most shots on goal per match',          '{:.2f} per match', '/league-analytics', 'Attacking, Shots on Goal per Match'),
    ('Clubs', 'recent', 'club', 'shot_accuracy_pct',      'most', 'Which club was the most accurate with its shots',          '{:.1f}% on goal',  '/league-analytics', 'Attacking, Shot Accuracy %'),
    ('Clubs', 'recent', 'club', 'corners',                'most', 'Which club won the most corners per match',                '{:.2f} per match', '/league-analytics', 'Attacking, Corners per Match'),
    ('Clubs', 'recent', 'club', 'chances_created',        'most', 'Which club created the most chances per match',            '{:.2f} per match', '/league-analytics', 'Creativity, Chances Created per Match'),
    ('Clubs', 'recent', 'club', 'big_chances_created',    'most', 'Which club created the most big chances per match',        '{:.2f} per match', '/league-analytics', 'Creativity, Big Chances Created per Match'),
    ('Clubs', 'recent', 'club', 'key_passes',             'most', 'Which club played the most key passes per match',          '{:.2f} per match', '/league-analytics', 'Creativity, Key Passes per Match'),
    ('Clubs', 'recent', 'club', 'cross_pct',              'most', 'Which club was the most accurate with its crosses',        '{:.1f}%',          '/league-analytics', 'Creativity, Cross Accuracy %'),
    ('Clubs', 'recent', 'club', 'passes_final_third',     'most', 'Which club played the most passes into the final third per match', '{:.2f} per match', '/league-analytics', 'Creativity, Passes into Final Third per Match'),
    ('Clubs', 'recent', 'club', 'tackle_pct',             'most', 'Which club won the largest share of its tackles',          '{:.1f}%',          '/league-analytics', 'Defending, Tackle Success %'),
    ('Clubs', 'recent', 'club', 'balls_recovered',        'most', 'Which club won the ball back most often per match',        '{:.2f} per match', '/league-analytics', 'Defending, Balls Recovered per Match'),
    ('Clubs', 'recent', 'club', 'times_dribbled_past',    'most', 'Which club was dribbled past most often per match',        '{:.2f} per match', '/league-analytics', 'Defending, Times Dribbled Past per Match'),
    ('Clubs', 'recent', 'club', 'errors_leading_to_goal', 'most', 'Which club made the most errors leading to a goal per match', '{:.2f} per match', '/league-analytics', 'Defending, Errors Leading to Goal per Match'),
    ('Clubs', 'recent', 'club', 'duel_pct',               'most', 'Which club won the largest share of its duels',            '{:.1f}%',          '/league-analytics', 'Physicality, Duel Win %'),
    ('Clubs', 'recent', 'club', 'aerial_pct',             'most', 'Which club won the largest share of its aerial duels',     '{:.1f}%',          '/league-analytics', 'Physicality, Aerial Success %'),
    ('Clubs', 'recent', 'club', 'fouls_drawn',            'most', 'Which club was fouled most often per match',               '{:.2f} per match', '/league-analytics', 'Physicality, Fouls Drawn per Match'),

    -- 3. Hidden chart: the club or player behind the bars
    ('Hidden chart', 'recent', 'chart', 'results',      'most', 'Which club had these results',            '', '/team-analytics',   'the club, Match Log'),
    ('Hidden chart', 'recent', 'chart', 'minutes',      'most', 'Which club scored its goals like this',   '', '/team-analytics',   'the club, When Goals Happen'),
    ('Hidden chart', 'recent', 'chart', 'scorer',       'most', 'Which player scored these goals',         '', '/player-analytics', 'the player, Performance Timeline'),

    -- 4. Players
    ('Players', 'recent', 'player', 'shots_total',            'most', 'Who had the most shots',                          '{:.0f} shots',               '/player-analytics', 'Top Players, Total Shots'),
    ('Players', 'recent', 'player', 'shots_on_target',        'most', 'Who had the most shots on target',                '{:.0f} shots on target',     '/player-analytics', 'Top Players, Shots on Target'),
    ('Players', 'recent', 'player', 'big_chances_created',    'most', 'Who created the most big chances',                '{:.0f} big chances',         '/player-analytics', 'Top Players, Big Chances Created'),
    ('Players', 'recent', 'player', 'big_chances_missed',     'most', 'Who missed the most big chances',                 '{:.0f} big chances missed',  '/player-analytics', 'Top Players, Big Chances Missed'),
    ('Players', 'recent', 'player', 'key_passes',             'most', 'Who played the most key passes',                  '{:.0f} key passes',          '/player-analytics', 'Top Players, Key Passes'),
    ('Players', 'recent', 'player', 'crosses_accurate',       'most', 'Who played the most accurate crosses',            '{:.0f} accurate crosses',    '/player-analytics', 'Top Players, Crosses Accurate'),
    ('Players', 'recent', 'player', 'passes_final_third',     'most', 'Who played the most passes into the final third', '{:.0f} passes',              '/player-analytics', 'Top Players, Passes Final Third'),
    ('Players', 'recent', 'player', 'dribbles_completed',     'most', 'Who completed the most dribbles',                 '{:.0f} dribbles',            '/player-analytics', 'Top Players, Dribbles Completed'),
    ('Players', 'recent', 'player', 'fouls_drawn',            'most', 'Who was fouled most often',                       '{:.0f} times',               '/player-analytics', 'Top Players, Fouls Drawn'),
    ('Players', 'recent', 'player', 'offsides',               'most', 'Who was caught offside most often',               '{:.0f} times',               '/player-analytics', 'Top Players, Offsides'),
    ('Players', 'recent', 'player', 'woodwork_hits',          'most', 'Who hit the post or the bar most often',          '{:.0f} times',               '/player-analytics', 'Top Players, Woodwork Hits'),
    ('Players', 'recent', 'player', 'penalty_scored',         'most', 'Who scored the most penalties',                   '{:.0f} penalties',           '/player-analytics', 'Top Players, Penalty Scored'),
    ('Players', 'recent', 'player', 'tackles',                'most', 'Who made the most tackles',                       '{:.0f} tackles',             '/player-analytics', 'Top Players, Tackles'),
    ('Players', 'recent', 'player', 'interceptions',          'most', 'Who made the most interceptions',                 '{:.0f} interceptions',       '/player-analytics', 'Top Players, Interceptions'),
    ('Players', 'recent', 'player', 'blocks',                 'most', 'Who made the most blocks',                        '{:.0f} blocks',              '/player-analytics', 'Top Players, Blocks'),
    ('Players', 'recent', 'player', 'clearances',             'most', 'Who made the most clearances',                    '{:.0f} clearances',          '/player-analytics', 'Top Players, Clearances'),
    ('Players', 'recent', 'player', 'balls_recovered',        'most', 'Who won the ball back most often',                '{:.0f} times',               '/player-analytics', 'Top Players, Balls Recovered'),
    ('Players', 'recent', 'player', 'duels_won',              'most', 'Who won the most duels',                          '{:.0f} duels',               '/player-analytics', 'Top Players, Duels Won'),
    ('Players', 'recent', 'player', 'aerials_won',            'most', 'Who won the most aerial duels',                   '{:.0f} aerial duels',        '/player-analytics', 'Top Players, Aerials Won'),
    ('Players', 'recent', 'player', 'saves',                  'most', 'Which goalkeeper made the most saves',            '{:.0f} saves',               '/player-analytics', 'Top Players, Saves'),
    ('Players', 'recent', 'player', 'penalty_saved',          'most', 'Which goalkeeper saved the most penalties',       '{:.0f} penalties',           '/player-analytics', 'Top Players, Penalty Saved'),
    ('Players', 'recent', 'player', 'high_ball_claims',       'most', 'Which goalkeeper caught the most high balls',     '{:.0f} high balls',          '/player-analytics', 'Top Players, High Ball Claims'),
    ('Players', 'recent', 'player', 'goalkeeper_punches',     'most', 'Which goalkeeper punched the ball away most often', '{:.0f} times',             '/player-analytics', 'Top Players, GK Punches'),
    ('Players', 'recent', 'player', 'yellow_cards',           'most', 'Who collected the most yellow cards',             '{:.0f} yellow cards',        '/player-analytics', 'Top Players, Yellow Cards'),
    ('Players', 'recent', 'player', 'fouls_committed',        'most', 'Who committed the most fouls',                    '{:.0f} fouls',               '/player-analytics', 'Top Players, Fouls Committed'),
    ('Players', 'recent', 'player', 'errors_leading_to_goal', 'most', 'Who made the most errors leading to a goal',      '{:.0f} errors',              '/player-analytics', 'Top Players, Errors Leading to Goal'),
    ('Players', 'recent', 'player', 'times_dribbled_past',    'most', 'Who was dribbled past most often',                '{:.0f} times',               '/player-analytics', 'Top Players, Times Dribbled Past'),
    ('Players', 'recent', 'player', 'dispossessed',           'most', 'Who had the ball taken away most often',          '{:.0f} times',               '/player-analytics', 'Top Players, Dispossessed'),
    ('Players', 'recent', 'player', 'average_rating',         'most', 'Who had the best average rating',                 'rating {:.2f}',              '/player-analytics', 'Top Players, Avg Rating'),

    -- 5. Around the game. {subject} is a club, or a match on this day.
    ('Around the game', 'recent', 'referee', 'matches',          'most', 'Which referee took charge of the most matches',           '{:.0f} matches',      '/referee-analytics', 'Season Leaderboard, Games'),
    ('Around the game', 'recent', 'referee', 'yellow_cards',     'most', 'Which referee showed the most yellow cards',              '{:.0f} yellow cards', '/referee-analytics', 'Season Leaderboard, YC'),
    ('Around the game', 'recent', 'referee', 'red_cards',        'most', 'Which referee showed the most red cards',                 '{:.0f} red cards',    '/referee-analytics', 'Season Leaderboard, RC'),
    ('Around the game', 'recent', 'referee', 'var_reviews',      'most', 'Which referee had the most VAR reviews',                  '{:.0f} reviews',      '/referee-analytics', 'Season Leaderboard, VAR Reviews'),
    ('Around the game', 'recent', 'referee', 'goals_disallowed', 'most', 'Which referee had the most goals disallowed by VAR',      '{:.0f} goals',        '/referee-analytics', 'Season Leaderboard, Goals Disallowed'),
    ('Around the game', 'recent', 'stadium', 'home_win_pct',     'most', 'At which stadium did the home side win most often',       '{:.0f}% home wins',   '/stadium-analytics', 'Full Fortress Ranking, Win %'),
    ('Around the game', 'recent', 'stadium', 'draws',            'most', 'Which stadium saw the most draws',                        '{:.0f} draws',        '/stadium-analytics', 'Full Fortress Ranking, D'),
    ('Around the game', 'recent', 'stadium', 'home_losses',      'most', 'At which stadium did the home side lose the most matches', '{:.0f} defeats',     '/stadium-analytics', 'Full Fortress Ranking, L'),
    ('Around the game', 'recent', 'stadium', 'capacity',         'most', 'Which stadium had the most seats',                        '{:,.0f} seats',       '/stadium-analytics', 'Full Fortress Ranking, Capacity'),
    ('Around the game', 'recent', 'club player', 'goals_scored', 'most', 'Who scored the most goals for {subject}',                 '{:.0f} goals',        '/player-analytics',  'the club, Top Players, Goals'),
    ('Around the game', 'recent', 'club signing', 'signing_fee', 'most', 'Who was the most expensive signing of {subject}',         '€{:.1f}m',            '/transfer-intelligence', 'the club, Transfer Ledger'),
    ('Around the game', 'recent', 'this day', 'score',           'most', '{subject} What was the score',                            '',                    '/match-analysis',    ''),
    ('Around the game', 'recent', 'this day', 'first_goal',      'most', '{subject} Who scored the first goal',                     '',                    '/match-analysis',    ''),
    ('Around the game', 'recent', 'this day', 'rating',          'most', '{subject} Who got the best rating',                       'rating {:.2f}',       '/match-analysis',    ''),

    -- Only on Tuesday, about the last game week. {subject} is a match, a club, a player or a score.
    ('Scores',  'last week', 'this week', 'score',           'most',   'What was the score of {subject}',        '',              '/match-analysis',   ''),
    ('Scores',  'last week', 'this week', 'winner',          'most',   'Which club beat {subject}',              '',              '/match-analysis',   ''),
    ('Scores',  'last week', 'this week', 'match_by_score',  'most',   'Which match ended {subject}',            '',              '/match-analysis',   ''),
    ('Scores',  'last week', 'club',      'goal_difference', 'most',   'Which club had the biggest win',         '{:+.0f} goals', '/match-results',    'Score'),
    ('Clubs',   'last week', 'club',      'winner_possession', 'fewest', 'Which club won with the least possession', '{:.0f}% of the ball', '/league-analytics', 'Result Win, Possession & Control, Average Possession %'),
    ('Goals',   'last week', 'this week', 'first_goal',      'most',   'Who scored the first goal of {subject}', '',              '/match-analysis',   ''),
    ('Goals',   'last week', 'this week', 'last_goal',       'most',   'Who scored the last goal of {subject}',  '',              '/match-analysis',   ''),
    ('Goals',   'last week', 'this week', 'earliest_goal',   'fewest', 'Who scored the earliest goal',           '',              '/match-analysis',   ''),
    ('Goals',   'last week', 'this week', 'latest_goal',     'most',   'Who scored the latest goal',             '',              '/match-analysis',   ''),
    ('Goals',   'last week', 'this week', 'match_by_goals',  'most',   'Which match had its goals in minutes {subject}', '',      '/match-analysis',   ''),
    ('Players', 'last week', 'player',    'goals_scored',      'most', 'Who scored the most goals',                 '{:.0f} goals',   '/league-analytics', 'Season Awards, Top Scorer'),
    ('Players', 'last week', 'player',    'assists',           'most', 'Who set up the most goals',                 '{:.0f} assists', '/league-analytics', 'Season Awards, Top Assister'),
    ('Players', 'last week', 'player',    'average_rating',    'most', 'Who got the best rating',                   'rating {:.2f}',  '/match-results',    'Players of the Week, MVP'),
    ('Players', 'last week', 'player',    'attacker_rating',   'most', 'Which attacker got the best rating',        'rating {:.2f}',  '/match-results',    'Players of the Week, Best Attacker'),
    ('Players', 'last week', 'player',    'midfielder_rating', 'most', 'Which midfielder got the best rating',      'rating {:.2f}',  '/match-results',    'Players of the Week, Best Midfielder'),
    ('Players', 'last week', 'player',    'defender_rating',   'most', 'Which defender got the best rating',        'rating {:.2f}',  '/match-results',    'Players of the Week, Best Defender'),
    ('Players', 'last week', 'player',    'goalkeeper_rating', 'most', 'Which goalkeeper got the best rating',      'rating {:.2f}',  '/match-results',    'Players of the Week, Best GK'),
    ('Players', 'last week', 'this week', 'rating',            'most', 'Who was the best rated player of {subject}', 'rating {:.2f}', '/match-analysis',   ''),
    ('Players', 'last week', 'this week', 'scored_twice',   'most',   'Who scored more than one goal',          '',              '/match-analysis',   ''),
    ('Players', 'last week', 'this week', 'scored_for',     'most',   'Who scored for {subject}',               '',              '/match-analysis',   ''),
    ('Players', 'last week', 'this week', 'club_of_scorer', 'most',   'For which club did {subject} score',     '',              '/match-analysis',   ''),
    ('Matches', 'last week', 'match',     'goals',               'most', 'Which match had the most goals',       '{:.0f} goals',       '/match-results', 'Goals'),
    ('Matches', 'last week', 'match',     'big_chances_created', 'most', 'Which match had the most big chances', '{:.0f} big chances', '/match-results', 'Big Chances'),
    ('Matches', 'last week', 'match',     'shot_accuracy',       'most', 'Which match had the most accurate shots', '{:.1f}% on goal', '/match-results', 'Shot Acc %'),
    ('Matches', 'last week', 'match',     'shot_conversion',     'most', 'Which match had the best shot conversion', '{:.1f}% of the shots went in', '/match-results', 'Shot Conv %'),
    ('Matches', 'last week', 'match',     'red_cards',           'most', 'Which match had the most red cards',   '{:.0f} red cards',   '/match-results', 'RC'),
    ('Matches', 'last week', 'this week', 'referee',             'most', 'Who was the referee of {subject}',     '',                   '/match-results', 'Referee')
    ) t(category, seasons, about, number, best, question, shown, page, where_to_look)
),

-- ── The matches ─────────────────────────────────────────────────────────────
played AS (
    SELECT
        f.match_sk, f.team_sk, m.match_id, d.date, m.match_name,
        d.season_scotland       AS season,
        m.match_round_number    AS round,
        t.team_name             AS club,
        o.opponent_team_name    AS opponent,
        ts.team_side            AS side,
        r.match_result          AS result,
        rf.referee_common_name  AS referee,
        st.stadium_name         AS stadium,
        st.stadium_capacity     AS capacity,
        f.referee_sk, f.stadium_sk, f.points_earned, f.goals_scored AS goals_for, f.goals_conceded AS goals_against,
        f.yellow_cards AS club_yellow_cards, f.red_cards AS club_red_cards, f.corner_kicks, f.ball_possession_pct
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
    CROSS JOIN settings s
    WHERE l.league_id = s.league_id
      AND m.match_type = 'Regular League'
      AND r.match_result IN ('Win', 'Draw', 'Loss')
      AND d.season_scotland >= '2020/21'
      AND d.date < s.today
),
-- The latest round that at least two thirds of the clubs have played, so there are always four matches to choose from
last_round AS (
    SELECT season, round
    FROM played
    WHERE season = (SELECT MAX(season) FROM played)
    GROUP BY season, round
    HAVING COUNT(DISTINCT team_sk) * 3 >= 2 * (SELECT COUNT(DISTINCT team_sk) FROM played WHERE season = (SELECT MAX(season) FROM played))
    ORDER BY round DESC
    LIMIT 1
),
-- Every measure of a player in a match, by its name in gold
measures AS (
    SELECT * EXCLUDE (date_sk, time_sk, opponent_team_sk, league_sk, stadium_sk, referee_sk, coach_sk, formation_sk,
                      position_sk, team_side_sk, match_result_sk, appearance_type_sk)
    FROM superligaen.gold.fct_player_appearances
    WHERE match_sk IN (SELECT match_sk FROM played)
),
lineups AS (
    SELECT p.season, p.date, p.club, p.match_id, pl.player_name AS player, a.*
    FROM measures a
    JOIN superligaen.gold.dim_player pl ON pl.player_sk = a.player_sk
    JOIN played                      p  ON p.match_sk = a.match_sk AND p.team_sk = a.team_sk
),
events AS (
    SELECT p.season, p.match_sk, p.match_id, p.club, p.referee, e.player_sk, pl.player_id IS NOT NULL AS has_player,
           mm.minute_bucket, mm.minute_bucket_sort, mm.minute_of_match, mm.minute_label, mm.minute_of_match * 100 + COALESCE(mm.stoppage_offset, 0) AS moment,
           p.team_sk, pl.player_name AS player, et.event_group,
           et.event_type_name = 'Own Goal' OR et.event_sub_type_name = 'Own Goal' AS is_own_goal,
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

-- ── The numbers ─────────────────────────────────────────────────────────────
-- One row per period and club, player, ... Every column can be used in question_list.
periods AS (
    SELECT season AS period, 'season' AS kind, DENSE_RANK() OVER (ORDER BY season DESC) <= 2 AS is_recent, 'season ' || season AS label,
           CASE WHEN season = MAX(season) OVER () THEN ' this season' ELSE ' in ' || season END AS when_text
    FROM (SELECT DISTINCT season FROM played)
    UNION ALL
    SELECT year::VARCHAR, 'year', year >= YEAR(today) - 1, 'year ' || year, CASE WHEN year = YEAR(today) THEN ' this year' ELSE ' in ' || year END
    FROM settings, (SELECT UNNEST(RANGE(2021, YEAR(today) + 1)) AS year FROM settings)
    UNION ALL
    SELECT 'round ' || round, 'round', TRUE, 'round ' || round, ' in the last game week (round ' || round || ')' FROM last_round
    UNION ALL
    SELECT 'today', 'day', TRUE, '', ''
),
club_games AS (
    SELECT season AS period, * FROM played
    UNION ALL
    SELECT 'round ' || round, * FROM played WHERE (season, round) IN (SELECT (season, round) FROM last_round)
),
week AS (
    SELECT *, CASE side WHEN 'Home' THEN goals_for || '-' || goals_against ELSE goals_against || '-' || goals_for END AS score FROM club_games WHERE period LIKE 'round %'
),
club_results AS (
    SELECT period, club AS name,
           SUM(points_earned)                                           AS points,
           COUNT(*) FILTER (WHERE result = 'Win')                       AS wins,
           COUNT(*) FILTER (WHERE result = 'Loss')                      AS losses,
           SUM(goals_for - goals_against)                               AS goal_difference,
           AVG(goals_for)                                               AS goals_scored,
           AVG(goals_against)                                           AS goals_against,
           AVG(corner_kicks)                                            AS corners,
           AVG(ball_possession_pct)                                     AS possession,
           AVG(ball_possession_pct) FILTER (WHERE result = 'Win')       AS winner_possession,
           100.0 * COUNT(*) FILTER (WHERE goals_against = 0) / COUNT(*) AS clean_sheet_pct
    FROM club_games
    GROUP BY 1, 2
),
club_measures AS (
    SELECT g.period, g.club AS name,
           SUM(COLUMNS(m.* EXCLUDE (match_sk, team_sk, player_sk, rating, goals_scored, goals_conceded))) / COUNT(DISTINCT g.match_sk),
           100.0 * SUM(m.shots_on_target)    / NULLIF(SUM(m.shots_total), 0)       AS shot_accuracy_pct,
           100.0 * SUM(m.crosses_accurate)   / NULLIF(SUM(m.crosses_total), 0)     AS cross_pct,
           100.0 * SUM(m.passes_accurate)    / NULLIF(SUM(m.passes_total), 0)      AS pass_pct,
           100.0 * SUM(m.dribbles_completed) / NULLIF(SUM(m.dribbles_attempts), 0) AS dribble_pct,
           100.0 * SUM(m.tackles_won)        / NULLIF(SUM(m.tackles), 0)           AS tackle_pct,
           100.0 * SUM(m.duels_won)          / NULLIF(SUM(m.duels_total), 0)       AS duel_pct,
           100.0 * SUM(m.aerials_won)        / NULLIF(SUM(m.aerials_won) + SUM(m.aerials_lost), 0) AS aerial_pct
    FROM club_games g JOIN measures m ON m.match_sk = g.match_sk AND m.team_sk = g.team_sk
    GROUP BY 1, 2
),
players AS (
    -- at least 90 minutes, like Top Players on the page
    SELECT p.season AS period, pl.player_name AS name, m.player_sk,
           SUM(COLUMNS(m.* EXCLUDE (match_sk, team_sk, player_sk, rating))),
           ROUND(AVG(m.rating), 2) AS average_rating
    FROM measures m
    JOIN played                      p  ON p.match_sk = m.match_sk AND p.team_sk = m.team_sk
    JOIN superligaen.gold.dim_player pl ON pl.player_sk = m.player_sk
    GROUP BY 1, 2, 3
    HAVING SUM(m.minutes_played) >= 90
),
referees AS (
    SELECT p.season AS period, p.referee AS name,
           COUNT(DISTINCT p.match_sk) AS matches, SUM(club_yellow_cards) AS yellow_cards, SUM(club_red_cards) AS red_cards,
           ANY_VALUE(v.reviews) AS var_reviews, ANY_VALUE(v.disallowed) AS goals_disallowed
    FROM played p
    LEFT JOIN (SELECT season, referee, COUNT(*) AS reviews, COUNT(*) FILTER (WHERE is_goal_disallowed) AS disallowed
               FROM events WHERE event_group = 'VAR' GROUP BY 1, 2) v ON v.season = p.season AND v.referee = p.referee
    WHERE p.referee_sk > 0
    GROUP BY 1, 2
),
stadiums AS (
    SELECT season AS period, stadium AS name, MAX(capacity) AS capacity,
           COUNT(*) FILTER (WHERE result = 'Draw') AS draws,
           COUNT(*) FILTER (WHERE result = 'Loss') AS home_losses,
           -- a ground with one or two matches is not a fortress
           CASE WHEN COUNT(*) >= 5 THEN 100.0 * COUNT(*) FILTER (WHERE result = 'Win') / COUNT(*) END AS home_win_pct
    FROM played
    WHERE side = 'Home' AND stadium_sk > 0
    GROUP BY 1, 2
),
transfers AS (
    -- Deals of a club count for the years in which it played in this league
    SELECT d.year::VARCHAR AS period, t.team_name AS club, p.player_name AS player,
           tt.transfer_direction AS direction, f.transfer_fee_eur / 1e6 AS fee
    FROM superligaen.gold.fct_team_transfers    f
    JOIN superligaen.gold.dim_date          d  ON d.date_sk           = f.date_sk
    JOIN superligaen.gold.dim_team          t  ON t.team_sk           = f.team_sk
    JOIN superligaen.gold.dim_player        p  ON p.player_sk         = f.player_sk
    JOIN superligaen.gold.dim_transfer_type tt ON tt.transfer_type_sk = f.transfer_type_sk
    CROSS JOIN settings
    WHERE d.year >= 2021 AND d.date < today AND f.transfer_fee_eur > 0
      AND EXISTS (SELECT 1 FROM played m WHERE m.team_sk = f.team_sk AND YEAR(m.date) = d.year)
),
-- Matches a question can be about: played on this day in earlier years, or in the last game week
asked_matches AS (
    SELECT 'this day' AS about, 'today' AS period, p.*, 'On this day in ' || YEAR(p.date) || ', ' || p.club || ' played ' || p.opponent || ' at home.' AS intro,
           goals_for || '-' || goals_against AS score
    FROM played p, settings
    WHERE p.side = 'Home' AND MONTH(p.date) = MONTH(today) AND DAY(p.date) = DAY(today)
    UNION ALL
    SELECT 'this week', * EXCLUDE (score), match_name, score FROM week WHERE side = 'Home'
),
-- One row per match of the last game week. Every column can be used in question_list.
matches AS (
    SELECT g.period, g.match_name AS name,
           SUM(g.goals_for)                                            AS goals,
           SUM(m.big_chances_created)                                  AS big_chances_created,
           100.0 * SUM(m.shots_on_target) / NULLIF(SUM(m.shots_total), 0) AS shot_accuracy,
           100.0 * SUM(g.goals_for)       / NULLIF(SUM(m.shots_total), 0) AS shot_conversion,
           SUM(g.club_red_cards)                                       AS red_cards
    FROM week g
    JOIN (SELECT match_sk, team_sk, SUM(big_chances_created) AS big_chances_created, SUM(shots_on_target) AS shots_on_target, SUM(shots_total) AS shots_total
          FROM measures GROUP BY 1, 2) m USING (match_sk, team_sk)
    GROUP BY 1, 2
),
-- One row per player of the last game week, like Players of the Week: at least 30 minutes for a rating,
-- and no question about the position of the MVP, who has a card of their own
week_players AS (
    SELECT period, name, goals_scored, assists, rating AS average_rating,
           CASE WHEN NOT has_mvp AND position = 'Attacker'   THEN rating END AS attacker_rating,
           CASE WHEN NOT has_mvp AND position = 'Midfielder' THEN rating END AS midfielder_rating,
           CASE WHEN NOT has_mvp AND position = 'Defender'   THEN rating END AS defender_rating,
           CASE WHEN NOT has_mvp AND position = 'Goalkeeper' THEN rating END AS goalkeeper_rating
    FROM (
        SELECT *, MAX(rating) OVER (PARTITION BY position) = MAX(rating) OVER () AS has_mvp
        FROM (
            SELECT w.period, pl.player_name AS name, po.position_group AS position, f.goals_scored, f.assists,
                   CASE WHEN f.minutes_played >= 30 THEN f.rating END AS rating
            FROM superligaen.gold.fct_player_appearances f
            JOIN week                          w  ON w.match_sk     = f.match_sk AND w.team_sk = f.team_sk
            JOIN superligaen.gold.dim_player   pl ON pl.player_sk   = f.player_sk
            JOIN superligaen.gold.dim_position po ON po.position_sk = f.position_sk
        )
    )
),
-- The last game week: who scored, and in which minute
week_goals AS (
    SELECT w.period, w.match_id, w.match_name, g.club, g.player, g.moment, g.minute_label, g.has_player AND NOT g.is_own_goal AS counts
    FROM goals g JOIN week w ON w.match_sk = g.match_sk AND w.team_sk = g.team_sk
),
week_scorers AS (
    SELECT period, match_id, match_name, club, player, COUNT(*) AS goals FROM week_goals WHERE counts GROUP BY ALL
),
-- Questions about the last game week with one right answer: that one and three others from the same week
week_options AS (
    SELECT o.*
    FROM (
        SELECT a.period, 'scored_twice' AS number, a.player AS subject, b.player AS name, b.player = a.player AS is_right,
               b.goals || ' goals for ' || b.club AS detail, a.match_id
        FROM week_scorers a JOIN week_scorers b ON b.player = a.player OR b.goals = 1
        WHERE a.goals > 1
        UNION ALL
        SELECT a.period, 'scored_for', a.club, b.player, b.club = a.club, b.goals || ' goals for ' || b.club, a.match_id
        FROM (SELECT * FROM week_scorers, settings QUALIFY ROW_NUMBER() OVER (PARTITION BY club ORDER BY MD5(player || today)) = 1) a
        JOIN week_scorers b ON b.player = a.player OR b.club <> a.club
        UNION ALL
        SELECT a.period, 'club_of_scorer', a.player, w.club, w.club = a.club, CASE WHEN w.club = a.club THEN a.goals || ' goals' ELSE '' END, a.match_id
        FROM week_scorers a JOIN week w ON TRUE
        UNION ALL
        SELECT a.period, 'winner', a.club, w.club, w.club = a.opponent, w.match_name || ' ' || w.score, a.match_id
        FROM week a JOIN week w ON w.club <> a.club
        WHERE a.result = 'Loss'
        UNION ALL
        SELECT a.period, 'match_by_score', a.score, w.match_name, w.score = a.score, w.score, a.match_id
        FROM week a JOIN week w ON w.side = 'Home'
        WHERE a.side = 'Home'
        UNION ALL
        SELECT a.period, 'referee', a.match_name, w.referee, w.match_id = a.match_id, w.match_name, NULL
        FROM week a JOIN week w ON w.side = 'Home' AND w.referee_sk > 0
        WHERE a.side = 'Home'
        UNION ALL
        -- only when every goal is there, with its minute
        SELECT a.period, 'match_by_goals', a.minutes, w.match_name, w.match_id = a.match_id, w.score, a.match_id
        FROM (SELECT g.period, g.match_id, REGEXP_REPLACE(STRING_AGG(minute_label, ', ' ORDER BY moment), ', ([^,]+)$', ' and \1') AS minutes
              FROM week_goals g JOIN week w ON w.match_id = g.match_id AND w.side = 'Home'
              GROUP BY g.period, g.match_id
              HAVING COUNT(*) >= 2 AND COUNT(moment) = COUNT(*) AND COUNT(*) = MAX(w.goals_for + w.goals_against)) a
        JOIN week w ON w.side = 'Home'
    ) o, settings
    QUALIFY ROW_NUMBER() OVER (PARTITION BY number, subject ORDER BY is_right DESC, MD5(name || today)) <= 4
),
-- All numbers under each other: one row per possible answer.
-- subject is the club, player or match the question is about, if there is one.
numbers AS (
    SELECT 'club' AS about, period, '' AS subject, name, number, value, NULL::VARCHAR AS detail,
           NULL::VARCHAR AS chart, NULL::VARCHAR AS chart_labels, NULL::VARCHAR AS match_id
    FROM (UNPIVOT club_results ON COLUMNS(* EXCLUDE (period, name)) INTO NAME number VALUE value)
    UNION ALL
    SELECT 'club', period, '', name, number, value, NULL, NULL, NULL, NULL
    FROM (UNPIVOT club_measures ON COLUMNS(* EXCLUDE (period, name)) INTO NAME number VALUE value)
    UNION ALL
    SELECT 'player', period, '', name, number, value, NULL, NULL, NULL, NULL
    FROM (UNPIVOT players ON COLUMNS(* EXCLUDE (period, name, player_sk)) INTO NAME number VALUE value)
    UNION ALL
    SELECT 'referee', period, '', name, number, value, NULL, NULL, NULL, NULL
    FROM (UNPIVOT referees ON COLUMNS(* EXCLUDE (period, name)) INTO NAME number VALUE value)
    UNION ALL
    SELECT 'stadium', period, '', name, number, value, NULL, NULL, NULL, NULL
    FROM (UNPIVOT stadiums ON COLUMNS(* EXCLUDE (period, name)) INTO NAME number VALUE value)

    UNION ALL
    SELECT 'transfer player', period, '', player, CASE direction WHEN 'Incoming' THEN 'signing_fee' ELSE 'sale_fee' END, MAX(fee), NULL, NULL, NULL, NULL
    FROM transfers GROUP BY ALL
    UNION ALL
    SELECT 'transfer club', period, '', club, CASE direction WHEN 'Incoming' THEN 'spent' ELSE 'received' END, SUM(fee), NULL, NULL, NULL, NULL
    FROM transfers GROUP BY ALL
    UNION ALL
    SELECT 'club signing', period, club, player, 'signing_fee', MAX(fee), NULL, NULL, NULL, NULL
    FROM transfers WHERE direction = 'Incoming' GROUP BY ALL
    UNION ALL
    -- the page shows a player under one club, so a player with two clubs is no option,
    -- and the question sits out when such a player could be first
    SELECT 'club player', season, club, player, 'goals_scored', goals, NULL, NULL, NULL, NULL
    FROM (SELECT season, player, UNNEST(LIST(DISTINCT club)) AS club, SUM(goals_scored) AS goals, COUNT(DISTINCT club) = 1 AS one_club
          FROM lineups GROUP BY season, player_sk, player)
    QUALIFY one_club AND MAX(goals) FILTER (WHERE one_club) OVER (PARTITION BY season, club)
                       > COALESCE(MAX(goals) FILTER (WHERE NOT one_club) OVER (PARTITION BY season, club), -1)

    UNION ALL
    SELECT 'match', period, '', name, number, value, NULL, NULL, NULL, NULL
    FROM (UNPIVOT matches ON COLUMNS(* EXCLUDE (period, name)) INTO NAME number VALUE value)
    UNION ALL
    SELECT 'player', period, '', name, number, value, NULL, NULL, NULL, NULL
    FROM (UNPIVOT week_players ON COLUMNS(* EXCLUDE (period, name)) INTO NAME number VALUE value)

    -- The last game week
    UNION ALL
    SELECT 'this week', period, subject, name, number, is_right::INT, detail, NULL, NULL, match_id::VARCHAR FROM week_options
    UNION ALL
    -- an own goal is nobody's goal, so the question sits out when that came first or last
    SELECT 'this week', period, '', player, number, CASE number WHEN 'earliest_goal' THEN MIN(moment) ELSE MAX(moment) END,
           CASE number WHEN 'earliest_goal' THEN ARG_MIN('minute ' || minute_label || ', ' || match_name, moment) ELSE ARG_MAX('minute ' || minute_label || ', ' || match_name, moment) END, NULL, NULL,
           CASE number WHEN 'earliest_goal' THEN ARG_MIN(match_id, moment) ELSE ARG_MAX(match_id, moment) END::VARCHAR
    FROM week_goals, (VALUES ('earliest_goal'), ('latest_goal')) t(number)
    WHERE counts AND CASE number WHEN 'earliest_goal' THEN (SELECT ARG_MIN(counts, moment) FROM week_goals) ELSE (SELECT ARG_MAX(counts, moment) FROM week_goals) END
    GROUP BY period, player, number

    -- One match. The wrong scores are real scores with the same outcome.
    UNION ALL
    SELECT h.about, h.period, h.intro, o.score, 'score', (o.score = h.score)::INT,
           CASE WHEN o.score = h.score THEN 'the final score' ELSE '' END, NULL, NULL, h.match_id::VARCHAR
    FROM asked_matches h
    JOIN (SELECT goals_for || '-' || goals_against AS score, result, goals_for + goals_against AS goals, COUNT(*) AS times
          FROM played WHERE side = 'Home' GROUP BY ALL) o ON o.result = h.result
    QUALIFY ROW_NUMBER() OVER (PARTITION BY h.about, h.match_id
        ORDER BY o.score = h.score DESC, ABS(o.goals - h.goals_for - h.goals_against), o.times DESC, o.score) <= 4
    UNION ALL
    SELECT h.about, h.period, h.intro, l.player, 'rating', l.rating, NULL, NULL, NULL, h.match_id::VARCHAR
    FROM asked_matches h JOIN lineups l ON l.match_id = h.match_id
    WHERE l.rating > 0
    UNION ALL
    -- the first or last scorer against the best rated players of the match; every goal needs a known minute
    SELECT h.about, h.period, h.intro, l.player, f.number, (l.player_sk = f.player_sk)::INT,
           CASE WHEN l.player_sk = f.player_sk THEN 'minute ' || f.minute_of_match ELSE '' END, NULL, NULL, h.match_id::VARCHAR
    FROM asked_matches h
    JOIN (SELECT * FROM goals, (VALUES ('first_goal'), ('last_goal')) t(number)
          QUALIFY RANK()   OVER (PARTITION BY match_sk, number ORDER BY CASE number WHEN 'first_goal' THEN moment ELSE -moment END) = 1
              AND COUNT(*) OVER (PARTITION BY match_sk, number, moment) = 1
              AND BOOL_AND(minute_bucket_sort IS NOT NULL) OVER (PARTITION BY match_sk)) f
      ON f.match_id = h.match_id AND f.has_player AND NOT f.is_own_goal
    JOIN lineups l ON l.match_id = h.match_id
    QUALIFY ROW_NUMBER() OVER (PARTITION BY h.about, h.match_id, f.number ORDER BY l.player_sk = f.player_sk DESC, l.goals_scored DESC, l.rating DESC, l.player) <= 4

    -- Hidden charts. The wrong answers are the clubs and players closest in points or goals.
    UNION ALL
    SELECT 'chart', t.period, t.club, o.name, 'results', (o.name = t.club)::INT, o.points || ' points', t.bars, NULL, NULL
    FROM (SELECT season AS period, club, SUM(points_earned) AS points, STRING_AGG(goals_for - goals_against, ',' ORDER BY date) AS bars
          FROM played GROUP BY 1, 2 HAVING COUNT(*) >= 8) t
    JOIN club_results o ON o.period = t.period
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.period, t.club ORDER BY o.name = t.club DESC, ABS(o.points - t.points), o.name) <= 4
    UNION ALL
    SELECT 'chart', t.period, t.club, o.club, 'minutes', (o.club = t.club)::INT, o.goals || ' goals', t.bars, t.labels, NULL
    FROM (
        SELECT c.season AS period, c.club, SUM(COALESCE(g.goals, 0)) AS goals,
               STRING_AGG(COALESCE(g.goals, 0), ',' ORDER BY b.minute_bucket_sort) AS bars,
               STRING_AGG(b.minute_bucket, ',' ORDER BY b.minute_bucket_sort)      AS labels
        FROM (SELECT DISTINCT season, club FROM played) c
        CROSS JOIN (SELECT DISTINCT minute_bucket, minute_bucket_sort FROM goals WHERE minute_bucket_sort <= 8) b
        LEFT JOIN (SELECT season, club, minute_bucket, COUNT(*) AS goals FROM goals GROUP BY 1, 2, 3) g
               ON g.season = c.season AND g.club = c.club AND g.minute_bucket = b.minute_bucket
        GROUP BY 1, 2 HAVING SUM(COALESCE(g.goals, 0)) >= 15
    ) t
    JOIN (SELECT season, club, SUM(goals_for) AS goals FROM played GROUP BY 1, 2) o ON o.season = t.period
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.period, t.club ORDER BY o.club = t.club DESC, ABS(o.goals - t.goals), o.club) <= 4
    UNION ALL
    SELECT 'chart', t.period, t.player, o.name, 'scorer', (o.player_sk = t.player_sk)::INT, o.goals_scored || ' goals', t.bars, NULL, NULL
    FROM (SELECT season AS period, player_sk, player, SUM(goals_scored) AS goals, STRING_AGG(goals_scored, ',' ORDER BY date) AS bars
          FROM lineups GROUP BY 1, 2, 3 HAVING SUM(goals_scored) >= 7) t
    JOIN players o ON o.period = t.period
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.period, t.player_sk ORDER BY o.player_sk = t.player_sk DESC, ABS(o.goals_scored - t.goals), o.name) <= 4
),

-- ── Pick today's five ───────────────────────────────────────────────────────
-- Every question with every period it can be asked for, shuffled per category
decks AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY deck ORDER BY MD5(question || CASE WHEN kind = 'round' THEN '' ELSE period END)) - 1 AS position,
           COUNT(*) OVER (PARTITION BY deck) AS deck_size
    FROM (
        SELECT q.*, p.*, category AS deck
        FROM question_list q, periods p, settings
        WHERE CASE WHEN is_round_day THEN p.kind = 'round' AND (seasons = 'last week' OR category = 'Clubs')
                   ELSE (seasons = 'any' OR seasons = 'recent' AND is_recent)
                        AND p.kind = CASE WHEN about IN ('transfer player', 'transfer club', 'club signing') THEN 'year'
                                          WHEN about = 'this day' THEN 'day' ELSE 'season' END END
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
                  ORDER BY steps = 0 DESC, (steps + deck_size // (2 + turn % 2)) % deck_size) AS pick
    FROM (
        SELECT r.*, turn, ((position - turn) % deck_size + deck_size) % deck_size AS steps
        FROM ready r, (
            -- counted from Monday 29 December 2025; Tuesday's lists move once a week, the others stand still that day
            SELECT CASE WHEN is_round_day THEN days // 7 ELSE days - (days + 5) // 7 END AS turn
            FROM (SELECT is_round_day, DATE_DIFF('day', DATE '2025-12-29', today) AS days FROM settings)
        )
        -- one club, player or match per question
        QUALIFY ROW_NUMBER() OVER (PARTITION BY question, period ORDER BY MD5(subject || (SELECT today || CASE WHEN is_round_day THEN deck ELSE '' END FROM settings))) = 1
    )
    QUALIFY pick = 1
)
SELECT
    STRFTIME(s.today, '%Y-%m-%d')                                                   AS quiz_date,
    CASE WHEN s.is_round_day THEN 'Last game week · ' ELSE '' END || a.deck          AS category,
    CASE WHEN a.deck IN ('Season highlights', 'Scores') THEN 1 WHEN a.deck = 'Clubs' THEN 2 WHEN a.deck IN ('Hidden chart', 'Goals') THEN 3
         WHEN a.deck = 'Players' THEN 4 ELSE 5 END AS question_number,
    ROW_NUMBER() OVER (PARTITION BY a.question, a.period ORDER BY MD5(a.name || s.today)) AS option_number,
    REPLACE(CASE WHEN a.kind = 'round' THEN REPLACE(a.question, ' per match', '') ELSE a.question END, '{subject}', a.subject)
        || a.when_text || '?'                                                       AS question,
    a.page || COALESCE('?match=' || MAX(a.match_id) FILTER (WHERE a.place = 1) OVER (PARTITION BY a.question, a.period), '') AS page,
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
                  WHEN 'scorer'  THEN 'Goals in each match played, from the first to the last' END AS chart_title,
    a.chart_labels
FROM todays t
JOIN answers a USING (question, period, subject), settings s
WHERE a.place <= 4
ORDER BY question_number, option_number
