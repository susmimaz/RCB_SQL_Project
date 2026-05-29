use ipl;
show tables;
-- 1. List the different dtypes of columns in table “ball_by_ball” (using information schema)

SELECT DISTINCT DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'ball_by_ball';

-- 2. What is the total number of runs scored in 1st season by RCB (bonus: also include the extra runs using the extra runs table)

USE ipl;

-- Part 1: Normal Runs
SELECT SUM(Runs_Scored) AS Normal_Runs
FROM Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
WHERE (m.Team_1 = 2 OR m.Team_2 = 2)
AND m.Season_Id = 6;

-- Part 2: Bonus Extra Runs
SELECT SUM(Extra_Runs) AS Extra_Runs
FROM Extra_Runs e
JOIN Matches m ON e.Match_Id = m.Match_Id
WHERE (m.Team_1 = 2 OR m.Team_2 = 2)
AND m.Season_Id = 6;

-- 3. How many players were more than the age of 25 during season 2014?

use ipl;
select count(distinct p.Player_Id) as Players_Over_25 
from Player p 
join Season s ON s.Season_Year = 2014 
where timestampdiff(YEAR, p.DOB, '2014-01-01') > 25; 



-- 4. How many matches did RCB win in 2013?
use ipl;
SELECT COUNT(*) AS rcb_wins_2013
FROM Matches m
JOIN Season s ON m.Season_Id = s.Season_Id
JOIN Team t ON m.Match_Winner = t.Team_Id
WHERE s.Season_Year = 2013 AND t.Team_Name = 'Royal Challengers Bangalore';


-- 5. List the top 10 players according to their strike rate in the last 4 seasons

use ipl;
SELECT 
    p.Player_Name,
    SUM(b.Runs_Scored) AS total_runs,
    COUNT(*) AS balls_faced,
    ROUND(SUM(b.Runs_Scored) * 100.0 / COUNT(*), 2) AS strike_rate
FROM Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Season s ON m.Season_Id = s.Season_Id
JOIN Player p ON b.Striker = p.Player_Id
WHERE s.Season_Year >= (
    SELECT MAX(Season_Year) - 3 FROM Season
)
GROUP BY p.Player_Id, p.Player_Name
HAVING COUNT(*) >=30
ORDER BY strike_rate DESC
LIMIT 10;

-- 6. What are the average runs scored by each batsman considering all the seasons?
use ipl;

SELECT 
    p.Player_Id,
    p.Player_Name,
    ROUND(AVG(b.Runs_Scored),2) AS avg_runs
FROM Ball_by_Ball b
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY p.Player_Id, p.Player_Name
ORDER BY avg_runs DESC;




-- 7. What are the average wickets taken by each bowler considering all the seasons?
use ipl;


WITH bowler_season_wickets AS (
  SELECT 
    b.Bowler,
    s.Season_Year,
    COUNT(*) AS wickets
  FROM Wicket_Taken w
  JOIN Ball_by_Ball b ON 
      w.Match_Id = b.Match_Id AND 
      w.Over_Id = b.Over_Id AND 
      w.Ball_Id = b.Ball_Id AND 
      w.Innings_No = b.Innings_No
  JOIN Matches m ON w.Match_Id = m.Match_Id
  JOIN Season s ON m.Season_Id = s.Season_Id
  GROUP BY b.Bowler, s.Season_Year
)
SELECT 
    p.Player_Name,
    ROUND(AVG(w.wickets), 2) AS Avg_Wickets
FROM bowler_season_wickets w
JOIN Player p ON w.Bowler = p.Player_Id
GROUP BY p.Player_Name
ORDER BY Avg_Wickets DESC;


-- 8. List all the players who have average runs scored greater than the overall average and who have taken wickets greater than the overall average

use ipl;
WITH player_runs AS (
    SELECT 
        Striker AS Player_Id,
        SUM(Runs_Scored) AS Total_Runs,
        COUNT(DISTINCT CONCAT(Match_Id, '-', Innings_No)) AS Innings_Played
    FROM 
        Ball_by_Ball
    GROUP BY 
        Striker
),
player_avg_runs AS (
    SELECT 
        Player_Id,
        ROUND(Total_Runs  / Innings_Played, 2) AS Avg_Runs
    FROM 
        player_runs
    WHERE Innings_Played > 0
),
overall_avg_runs AS (
    SELECT 
        ROUND(AVG(Total_Runs  / Innings_Played), 2) AS Overall_Avg_Runs
    FROM 
        player_runs
    WHERE Innings_Played > 0
),
player_wickets AS (
    SELECT 
        b.Bowler AS Player_Id,
        COUNT(w.Player_Out) AS Total_Wickets
    FROM 
        Ball_by_Ball b
    JOIN 
        Wicket_Taken w ON b.Match_Id = w.Match_Id 
                      AND b.Over_Id = w.Over_Id 
                      AND b.Ball_Id = w.Ball_Id 
                      AND b.Innings_No = w.Innings_No
    GROUP BY 
        b.Bowler
),
overall_avg_wickets AS (
    SELECT 
        ROUND(AVG(Total_Wickets), 2) AS Overall_Wickets
    FROM 
        player_wickets
)
SELECT 
    p.Player_Name,
    r.Avg_Runs,
    w.Total_Wickets
FROM 
    player_avg_runs r
JOIN 
    overall_avg_runs oar ON 1=1
JOIN 
    player_wickets w ON r.Player_Id = w.Player_Id
JOIN 
    overall_avg_wickets oaw ON 1=1
JOIN 
    Player p ON p.Player_Id = r.Player_Id
WHERE 
    r.Avg_Runs > oar.Overall_Avg_Runs
    AND w.Total_Wickets > oaw.Overall_Wickets;



-- 9. Create a table rcb_record table that shows the wins and losses of RCB in an individual venue.
DROP TABLE IF EXISTS rcb_record; 

CREATE TABLE rcb_record AS
SELECT 
    v.Venue_Name,
    SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS wins,
    SUM(CASE 
        WHEN m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id 
        THEN CASE WHEN m.Match_Winner != t.Team_Id THEN 1 ELSE 0 END
        ELSE 0 
    END) AS losses
FROM Matches m
JOIN Team t ON t.Team_Name = 'Royal Challengers Bangalore'
JOIN Venue v ON m.Venue_Id = v.Venue_Id
GROUP BY v.Venue_Name;

select * from rcb_record;



-- 10. What is the impact of bowling style on wickets taken?

use ipl;
SELECT 
    bs.Bowling_skill AS Bowling_Style,
    COUNT(w.Player_Out) AS Total_Wickets
FROM 
    Wicket_Taken w
JOIN 
    Ball_by_Ball b ON w.Match_Id = b.Match_Id 
                  AND w.Over_Id = b.Over_Id 
                  AND w.Ball_Id = b.Ball_Id 
                  AND w.Innings_No = b.Innings_No
JOIN 
    Player p ON b.Bowler = p.Player_Id
JOIN 
    Bowling_Style bs ON p.Bowling_skill = bs.Bowling_Id
GROUP BY 
    bs.Bowling_skill
ORDER BY 
    Total_Wickets DESC;



-- 11. Write the SQL query to provide a status of whether the performance of the team is better than the 
-- previous year's performance on the basis of the number of runs scored by the team in the season and the number of wickets taken

use ipl;
WITH team_runs AS (
    SELECT 
        m.Season_Id,
        b.Team_Batting AS Team_Id,
        SUM(b.Runs_Scored) AS Total_Runs
    FROM 
        Ball_by_Ball b
    JOIN 
        Matches m ON b.Match_Id = m.Match_Id
    GROUP BY 
        m.Season_Id, b.Team_Batting
),
team_wickets AS (
    SELECT 
        m.Season_Id,
        b.Team_Bowling AS Team_Id,
        COUNT(w.Player_Out) AS Total_Wickets
    FROM 
        Ball_by_Ball b
    JOIN 
        Matches m ON b.Match_Id = m.Match_Id
    JOIN 
        Wicket_Taken w ON b.Match_Id = w.Match_Id 
                    AND b.Over_Id = w.Over_Id 
                    AND b.Ball_Id = w.Ball_Id 
                    AND b.Innings_No = w.Innings_No
    GROUP BY 
        m.Season_Id, b.Team_Bowling
),
combined AS (
    SELECT 
        r.Season_Id,
        r.Team_Id,
        r.Total_Runs,
        w.Total_Wickets
    FROM 
        team_runs r
    JOIN 
        team_wickets w ON r.Season_Id = w.Season_Id AND r.Team_Id = w.Team_Id
),
with_previous AS (
    SELECT 
        c.*,
        s.Season_Year,
        LAG(c.Total_Runs) OVER (PARTITION BY c.Team_Id ORDER BY s.Season_Year) AS Prev_Total_Runs,
        LAG(c.Total_Wickets) OVER (PARTITION BY c.Team_Id ORDER BY s.Season_Year) AS Prev_Total_Wickets
    FROM 
        combined c
    JOIN 
        Season s ON c.Season_Id = s.Season_Id
)
SELECT 
    t.Team_Name,
    wp.Season_Year,
    CASE 
        WHEN wp.Total_Runs > wp.Prev_Total_Runs AND wp.Total_Wickets > wp.Prev_Total_Wickets THEN 'Improved'
        WHEN wp.Total_Runs < wp.Prev_Total_Runs AND wp.Total_Wickets < wp.Prev_Total_Wickets THEN 'Declined'
        ELSE 'Same'
    END AS Performance_Status
FROM 
    with_previous wp
JOIN 
    Team t ON wp.Team_Id = t.Team_Id
WHERE 
    wp.Prev_Total_Runs IS NOT NULL AND wp.Prev_Total_Wickets IS NOT NULL
ORDER BY 
    t.Team_Name, wp.Season_Year;



-- 12. Can you derive more KPIs for the team strategy?
-- This question is analytical. Below are SQL queries for 5 additional KPIs:

use ipl;

-- KPI 1: Bowling Economy Rate (Runs per Over) by bowler
SELECT 
    p.Player_Name,
    ROUND(SUM(b.Runs_Scored) * 6.0 / COUNT(*), 2) AS Economy_Rate,
    COUNT(*) AS Balls_Bowled
FROM Ball_by_Ball b
JOIN Player p ON b.Bowler = p.Player_Id
GROUP BY p.Player_Name
HAVING COUNT(*) >= 30
ORDER BY Economy_Rate ASC
LIMIT 15;

-- KPI 2: Win % after winning toss (overall toss impact)
SELECT 
    td.Toss_Name AS Toss_Decision,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) AS Wins_After_Toss,
    ROUND(SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS Win_Percentage
FROM Matches m
JOIN Toss_Decision td ON m.Toss_Decide = td.Toss_Id
GROUP BY td.Toss_Name;

-- KPI 3: Powerplay (Overs 1-6) vs Death Over (Overs 17-20) wickets taken
SELECT 
    CASE 
        WHEN b.Over_Id <= 6 THEN 'Powerplay (1-6)'
        WHEN b.Over_Id >= 17 THEN 'Death Overs (17-20)'
        ELSE 'Middle Overs (7-16)'
    END AS Over_Phase,
    COUNT(w.Player_Out) AS Total_Wickets
FROM Ball_by_Ball b
JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
    AND b.Over_Id = w.Over_Id 
    AND b.Ball_Id = w.Ball_Id 
    AND b.Innings_No = w.Innings_No
GROUP BY Over_Phase
ORDER BY Total_Wickets DESC;

-- KPI 4: Player Consistency Index (Std Dev of season runs — lower = more consistent)
SELECT 
    p.Player_Name,
    COUNT(DISTINCT s.Season_Year) AS Seasons_Played,
    ROUND(AVG(season_runs.Total_Runs),2) AS AVG_Season_Runs,
	ROUND(STDDEV(season_runs.Total_Runs),2) AS Consistency_StdDev
FROM (
    SELECT b.Striker, m.Season_Id, SUM(b.Runs_Scored) AS Total_Runs
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    GROUP BY b.Striker, m.Season_Id
) AS season_runs
JOIN Player p ON season_runs.Striker = p.Player_Id
JOIN Season s ON season_runs.Season_Id = s.Season_Id
GROUP BY p.Player_Name
HAVING Seasons_Played >= 3
ORDER BY Consistency_StdDev ASC
LIMIT 15;

-- KPI 5: Chase vs Defend win rate (batting 1st vs 2nd)
SELECT 
    CASE WHEN b.Innings_No = 1 THEN 'Batting First (Defend)' 
         ELSE 'Batting Second (Chase)' END AS Batting_Order,
    COUNT(DISTINCT m.Match_Id) AS Total_Matches,
    SUM(CASE WHEN m.Match_Winner = b.Team_Batting THEN 1 ELSE 0 END) AS Wins,
    ROUND(SUM(CASE WHEN m.Match_Winner = b.Team_Batting THEN 1 ELSE 0 END) * 100.0 
          / COUNT(DISTINCT m.Match_Id), 2) AS Win_Percentage
FROM Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
GROUP BY Batting_Order;


-- 13. Using SQL, write a query to find out the average wickets taken by each bowler in each venue.
--  Also, rank the gender according to the average value.


USE ipl;

WITH bowler_venue_avg AS (
    SELECT 
        p.Player_Name,
        v.Venue_Name,
        COUNT(w.Player_Out) AS Total_Wickets,
        COUNT(DISTINCT b.Match_Id) AS Matches_Played,
        ROUND(COUNT(w.Player_Out) / COUNT(DISTINCT b.Match_Id), 2) AS Avg_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
                       AND b.Over_Id = w.Over_Id 
                       AND b.Ball_Id = w.Ball_Id 
                       AND b.Innings_No = w.Innings_No
    JOIN Matches m ON b.Match_Id = m.Match_Id
    JOIN Venue v ON m.Venue_Id = v.Venue_Id
    JOIN Player p ON b.Bowler = p.Player_Id
    GROUP BY p.Player_Name, v.Venue_Name
    HAVING COUNT(DISTINCT m.Match_Id) >= 3
)
SELECT 
    Venue_Name,
    Player_Name,
    Total_Wickets,
    Matches_Played,
    Avg_Wickets,
    RANK() OVER (PARTITION BY Venue_Name ORDER BY Avg_Wickets DESC) AS Rank_in_Venue
FROM bowler_venue_avg
ORDER BY Venue_Name, Rank_in_Venue;


-- 14. Which of the given players have consistently performed well in past seasons? 
-- (will you use any visualization to solve the problem)


USE ipl;

WITH season_runs AS (
    SELECT 
        p.Player_Name,
        s.Season_Year,
        SUM(b.Runs_Scored) AS Total_Runs
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    JOIN Season s ON m.Season_Id = s.Season_Id
    JOIN Player p ON b.Striker = p.Player_Id
    GROUP BY p.Player_Name, s.Season_Year
),

lag_analysis AS (
    SELECT 
        Player_Name,
        Season_Year,
        Total_Runs,
        LAG(Total_Runs) OVER (
            PARTITION BY Player_Name 
            ORDER BY Season_Year
        ) AS Prev_Season_Runs
    FROM season_runs
),

valid_players AS (
    SELECT Player_Name
    FROM lag_analysis
    GROUP BY Player_Name
    HAVING 
        COUNT(DISTINCT Season_Year) >= 3
        AND SUM(Total_Runs) > 200
        AND SUM(
            CASE 
                WHEN Prev_Season_Runs IS NOT NULL 
                     AND Total_Runs < Prev_Season_Runs 
                THEN 1 ELSE 0 
            END
        ) = 0
)

SELECT 
    l.Player_Name,
    l.Season_Year,
    l.Total_Runs
FROM lag_analysis l
JOIN valid_players v 
    ON l.Player_Name = v.Player_Name
ORDER BY 
    l.Player_Name, l.Season_Year
    ;


--  Most Wickets taken by bowler in every season
USE ipl;

WITH season_wickets AS (
    SELECT
        p.Player_Name,
        s.Season_Year,
        COUNT(w.Player_Out) AS Total_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken w 
        ON b.Match_Id = w.Match_Id
       AND b.Over_Id = w.Over_Id
       AND b.Ball_Id = w.Ball_Id
       AND b.Innings_No = w.Innings_No
    JOIN Matches m 
        ON b.Match_Id = m.Match_Id
    JOIN Season s 
        ON m.Season_Id = s.Season_Id
    JOIN Player p 
        ON b.Bowler = p.Player_Id
    GROUP BY p.Player_Name, s.Season_Year
),

lag_analysis AS (
    SELECT
        Player_Name,
        Season_Year,
        Total_Wickets,
        LAG(Total_Wickets) OVER (
            PARTITION BY Player_Name
            ORDER BY Season_Year
        ) AS Prev_Season_Wickets
    FROM season_wickets
),

valid_bowlers AS (
    SELECT Player_Name
    FROM lag_analysis
    GROUP BY Player_Name
    HAVING
        COUNT(DISTINCT Season_Year) >= 3
        AND SUM(Total_Wickets) > 15
        AND SUM(
            CASE
                WHEN Prev_Season_Wickets IS NOT NULL
                     AND Total_Wickets < Prev_Season_Wickets
                THEN 1 ELSE 0
            END
        ) = 0
)

SELECT
    l.Player_Name,
    l.Season_Year,
    l.Total_Wickets
FROM lag_analysis l
JOIN valid_bowlers v
    ON l.Player_Name = v.Player_Name
ORDER BY
    l.Player_Name;

-- 15. Are there players whose performance is more suited to specific venues or conditions?
--  (how would you present this using charts?)

-- For Batsmen (Runs per Venue):
use ipl;
SELECT 
    p.Player_Name,
    v.Venue_Name,
    SUM(b.Runs_Scored) AS Total_Runs
FROM 
    Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY 
    p.Player_Name, v.Venue_Name
order by Total_runs desc
limit 15;
    
    -- For Bowlers (Wickets per Venue):
use ipl;
SELECT 
    p.Player_Name,
    v.Venue_Name,
    COUNT(w.Player_Out) AS Total_Wickets
FROM 
    Ball_by_Ball b
JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
                   AND b.Over_Id = w.Over_Id 
                   AND b.Ball_Id = w.Ball_Id 
                   AND b.Innings_No = w.Innings_No
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
JOIN Player p ON b.Bowler = p.Player_Id
GROUP BY 
    p.Player_Name, v.Venue_Name
order by Total_Wickets desc
limit 15;
    
   --  SUBJECTIVE

-- 1. How does the toss decision affect the result of the match?
--  (which visualizations could be used to present your answer better) 
--  And is the impact limited to only specific venues?

use ipl;
SELECT     
    td.Toss_Name AS Toss_Decision,
    v.Venue_Name,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) AS Matches_Won_After_Toss,
    ROUND(SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS Win_Percentage
FROM     
    Matches m
JOIN Toss_Decision td ON m.Toss_Decide = td.Toss_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
GROUP BY     
    td.Toss_Name, v.Venue_Name
ORDER BY     
    v.Venue_Name, Win_Percentage DESC;



-- 2. Suggest some of the players who would be best fit for the team.

-- Top 10 Batsmen with Highest Average Runs:
use ipl;
SELECT 
    p.Player_Name,
    ROUND(SUM(b.Runs_Scored) / COUNT(DISTINCT m.Match_Id), 2) AS Avg_Runs_Per_Match
FROM 
    Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY 
    p.Player_Name
HAVING COUNT(DISTINCT m.Match_Id) >= 5  -- filters out players who played too few matches
ORDER BY Avg_Runs_Per_Match DESC
LIMIT 10;


-- Top 10 Bowlers with Average Wickets:
use ipl;
SELECT 
    p.Player_Name,
    COUNT(w.Player_Out) AS Total_Wickets
FROM 
    Ball_by_Ball b
JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
                   AND b.Over_Id = w.Over_Id 
                   AND b.Ball_Id = w.Ball_Id 
                   AND b.Innings_No = w.Innings_No
JOIN Player p ON b.Bowler = p.Player_Id
GROUP BY 
    p.Player_Name
ORDER BY Total_Wickets DESC
LIMIT 10;

USE ipl;

WITH batting AS (
    SELECT 
        b.Striker AS Player_Id,
        SUM(b.Runs_Scored) AS Total_Runs,
        COUNT(DISTINCT b.Match_Id) AS Matches_Batted
    FROM Ball_by_Ball b
    GROUP BY b.Striker
),

bowling AS (
    SELECT
        b.Bowler AS Player_Id,
        COUNT(w.Player_Out) AS Total_Wickets,
        COUNT(DISTINCT b.Match_Id) AS Matches_Bowled
    FROM Ball_by_Ball b
    LEFT JOIN Wicket_Taken w 
        ON b.Match_Id = w.Match_Id
        AND b.Innings_No = w.Innings_No
        AND b.Over_Id = w.Over_Id
        AND b.Ball_Id = w.Ball_Id
    GROUP BY b.Bowler
),

combined AS (
    SELECT
        p.Player_Id,
        p.Player_Name,
        ROUND(Total_Runs * 1.0 / Matches_Batted, 2) AS Avg_Runs_Per_Match,
        Total_Wickets
    FROM Player p
    JOIN batting bt ON p.Player_Id = bt.Player_Id
    JOIN bowling bw ON p.Player_Id = bw.Player_Id
)

SELECT *
FROM combined
WHERE 
    Avg_Runs_Per_Match > 20
    AND Total_Wickets > 10
ORDER BY 
    Total_Wickets desc,
    Avg_Runs_Per_Match  DESC;


-- 3. What are some of the parameters that should be focused on while selecting the players?

-- For Batsmen: 1.	Total Runs Scored (Top 10 Players)
SELECT 
    p.Player_Name,
    SUM(b.Runs_Scored) AS Total_Runs
FROM 
    Ball_by_Ball b
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY 
    p.Player_Name
ORDER BY Total_Runs DESC
LIMIT 10;

-- For Batsmen: 2.	Average Runs Scored (Top 10 Players)

SELECT 
    p.Player_Name,
    ROUND(SUM(b.Runs_Scored) * 1.0 / COUNT(DISTINCT m.Match_Id), 2) AS Avg_Runs_Per_Match
FROM 
    Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY 
    p.Player_Name
HAVING COUNT(DISTINCT m.Match_Id) >= 5
ORDER BY Avg_Runs_Per_Match DESC
limit 10;



-- For Batsmen: 3.	Best Strike Rate (Top 10 Players)
SELECT 
    p.Player_Name,
    SUM(b.Runs_Scored) AS Total_Runs,
    COUNT(*) AS Balls_Faced,
    ROUND(SUM(b.Runs_Scored) * 100.0 / COUNT(*), 2) AS Strike_Rate
FROM 
    Ball_by_Ball b
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY 
    p.Player_Name
HAVING COUNT(*) >= 20  -- minimum balls faced
ORDER BY Strike_Rate DESC
limit 10;

-- For Bowlers: 1.Total Wickets Taken	
use ipl;
SELECT 
    p.Player_Name,
    COUNT(w.Player_Out) AS Total_Wickets
FROM 
    Ball_by_Ball b
JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
                   AND b.Over_Id = w.Over_Id 
                   AND b.Ball_Id = w.Ball_Id 
                   AND b.Innings_No = w.Innings_No
JOIN Player p ON b.Bowler = p.Player_Id
GROUP BY 
    p.Player_Name
ORDER BY Total_Wickets DESC
LIMIT 10;

-- For Bowlers: 2. Bowling Strike Rate (Balls per Wicket)
use ipl;
SELECT 
    p.Player_Name,
    COUNT(*) AS Balls_Bowled,
    COUNT(w.Player_Out) AS Total_Wickets,
    ROUND(COUNT(*) * 1.0 / COUNT(w.Player_Out), 2) AS Strike_Rate
FROM 
    Ball_by_Ball b
JOIN Player p ON b.Bowler = p.Player_Id
LEFT JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
                         AND b.Over_Id = w.Over_Id 
                         AND b.Ball_Id = w.Ball_Id 
                         AND b.Innings_No = w.Innings_No
GROUP BY 
    p.Player_Name
HAVING Total_Wickets > 0 AND Balls_Bowled >= 30
ORDER BY Strike_Rate ASC limit 10;


-- 4. Which players offer versatility in their skills and can contribute effectively 
-- with both bat and ball? (can you visualize the data for the same)
use ipl;
SELECT 
    p.Player_Name,
    COALESCE(batting.Total_Runs, 0) AS Total_Runs,
    COALESCE(bowling.Total_Wickets, 0) AS Total_Wickets
FROM 
    Player p
JOIN (
    SELECT 
        b.Striker AS Player_Id,
        SUM(b.Runs_Scored) AS Total_Runs
    FROM Ball_by_Ball b
    GROUP BY b.Striker
) AS batting ON p.Player_Id = batting.Player_Id

 JOIN (
    SELECT 
        b.Bowler AS Player_Id,
        COUNT(w.Player_Out) AS Total_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
                       AND b.Over_Id = w.Over_Id 
                       AND b.Ball_Id = w.Ball_Id 
                       AND b.Innings_No = w.Innings_No
    GROUP BY b.Bowler
) AS bowling ON p.Player_Id = bowling.Player_Id

WHERE 
    Total_Runs >= 200 AND Total_Wickets >= 25
ORDER BY 
    Total_Runs DESC, Total_Wickets DESC;




-- 5. Are there players whose presence positively influences the morale and performance of the team? 
-- (justify your answer using visualization)

SELECT 
    Player_Name,
    COUNT(*) AS Matches_Played,
    SUM(CASE WHEN Team_Id = Match_Winner THEN 1 ELSE 0 END) AS Matches_Won,
    ROUND(sum(CASE WHEN Team_Id = Match_Winner THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS Win_Percentage
FROM (
    SELECT DISTINCT 
        m.Match_Id,
        p.Player_Name,
        pb.Team_Batting AS Team_Id,
        m.Match_Winner
    FROM Ball_by_Ball pb
    JOIN Matches m ON pb.Match_Id = m.Match_Id
    JOIN Player p ON pb.Striker = p.Player_Id
) AS player_matches
GROUP BY Player_Name
HAVING Matches_Played >= 10
ORDER BY Win_Percentage DESC
limit 10;



-- 6. What would you suggest to RCB before going to the mega auction?


-- A. Retain existing RCB players with high match impact:
use ipl;
SELECT 
    p.Player_Name,
    COUNT(DISTINCT m.Match_Id) AS Matches_Played,
    COUNT(DISTINCT CASE WHEN m.Match_Winner = b.Team_Batting THEN m.Match_Id END) AS Matches_Won,
    ROUND(
        COUNT(DISTINCT CASE WHEN m.Match_Winner = b.Team_Batting THEN m.Match_Id END) 
        * 100.0 / COUNT(DISTINCT m.Match_Id), 
        2
    ) AS Win_Percentage
FROM Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Player p ON b.Striker = p.Player_Id
WHERE b.Team_Batting = 2
GROUP BY p.Player_Name
HAVING Matches_Played >= 10
ORDER BY Win_Percentage DESC limit 10;


-- B. Pick new players who are good in both batting and bowling
use ipl;
SELECT 
    p.Player_Name,
    COALESCE(batting.Total_Runs, 0) AS Total_Runs,
    COALESCE(bowling.Total_Wickets, 0) AS Total_Wickets
FROM Player p
 JOIN (
    SELECT Striker AS Player_Id, SUM(Runs_Scored) AS Total_Runs
    FROM Ball_by_Ball
    GROUP BY Striker
) AS batting ON p.Player_Id = batting.Player_Id
 JOIN (
    SELECT b.Bowler AS Player_Id, COUNT(*) AS Total_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
                       AND b.Over_Id = w.Over_Id 
                       AND b.Ball_Id = w.Ball_Id 
                       AND b.Innings_No = w.Innings_No
    GROUP BY b.Bowler
) AS bowling ON p.Player_Id = bowling.Player_Id
WHERE COALESCE(batting.Total_Runs, 0) >= 150
  AND COALESCE(bowling.Total_Wickets, 0) >= 10
ORDER BY Total_Runs DESC, Total_Wickets DESC
LIMIT 10;


-- 7. What do you think could be the factors contributing to the high-scoring matches 
-- and the impact on viewership and team strategies

use ipl;
SELECT 
  v.Venue_Name,
  ROUND(AVG(m.Win_Margin),2) AS Avg_Win_Margin,
  ROUND(AVG(bb.Runs_Scored),2) AS Avg_Run_Per_Ball
FROM Ball_by_Ball bb
JOIN Matches m USING(Match_Id)
JOIN Venue v USING(Venue_Id)
GROUP BY v.Venue_Name
ORDER BY Avg_Win_Margin desc;


-- 8. Analyze the impact of home-ground advantage on team performance and identify strategies
--  to maximize this advantage for RCB.

use ipl;
SELECT
t.Team_Name AS Team,
v.Venue_Name AS Home_Venue,
COUNT(*) AS Matches_Played_At_Home,
SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins_At_Home,
ROUND(SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS Win_Percentage_At_Home
FROM Matches m
JOIN Venue v ON m.Venue_Id = v.Venue_Id                                        
JOIN Team t ON m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id
WHERE v.Venue_Name LIKE '%Chinnaswamy%'
AND (m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id)
GROUP BY t.Team_Name, v.Venue_Name
ORDER BY Win_Percentage_At_Home DESC;


-- 9. Come up with a visual and analytical analysis of the RCB's past season's performance 
-- and potential reasons for them not winning a trophy.

-- 1. RCB’s Season-Wise Win Percentage:
use ipl;
SELECT 
    YEAR(m.Match_Date) AS Season,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) AS Matches_Won,
    ROUND(SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
    AS Win_Percentage
FROM Matches m
WHERE m.Team_1 = 2 OR m.Team_2 = 2  
GROUP BY Season
ORDER BY Season;

-- 2. Top RCB Batsmen by Average Runs
use ipl;
SELECT 
    p.Player_Name,
    ROUND(SUM(b.Runs_Scored) * 1.0 / COUNT(DISTINCT m.Match_Id), 2) AS Avg_Runs
FROM Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Player p ON b.Striker = p.Player_Id
WHERE b.Team_Batting = 2
GROUP BY p.Player_Name
HAVING COUNT(DISTINCT m.Match_Id) >= 5
ORDER BY Avg_Runs DESC;

-- 3. RCB Bowlers by Economy Rate:
use ipl;
SELECT 
    p.Player_Name,
    ROUND(SUM(b.Runs_Scored) * 6.0 / COUNT(*), 2) AS Economy_Rate
FROM Ball_by_Ball b
JOIN Player p ON b.Bowler = p.Player_Id
WHERE b.Bowler IN (
    SELECT DISTINCT b1.Bowler
    FROM Ball_by_Ball b1
    WHERE b1.Team_Bowling = 2 
)
GROUP BY p.Player_Name
HAVING COUNT(*) >= 30
ORDER BY Economy_Rate ASC;


-- 11. In the "Match" table, some entries in the "Opponent_Team" column are incorrectly 
-- spelled as "Delhi_Capitals" instead of "Delhi_Daredevils". Write an SQL query to replace all
--  occurrences of "Delhi_Capitals" with "Delhi_Daredevils".
use ipl;
SET SQL_SAFE_UPDATES = 0;
UPDATE Team
SET Team_Name = 'Delhi_Daredevils'
WHERE Team_Name = 'Delhi_Capitals';

select * from team;