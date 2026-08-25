-- ============================================================
-- FILE: 04_funnel.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: Level-by-level funnel and friction analysis
-- ============================================================

-- ── Query 1: Onboarding Funnel ────────────────────────────────
-- Business question: Where do users drop off in the tutorial?

SELECT
    'Install'            AS funnel_stage,
    1                    AS stage_order,
    COUNT(DISTINCT user_id) AS users
FROM users

UNION ALL

SELECT 'Tutorial Start', 2,
    COUNT(DISTINCT user_id)
FROM events WHERE event_type = 'tutorial_start'

UNION ALL

SELECT 'Tutorial Complete', 3,
    COUNT(DISTINCT user_id)
FROM events WHERE event_type = 'tutorial_complete'

UNION ALL

SELECT 'Level 5 Complete', 4,
    COUNT(DISTINCT user_id)
FROM events WHERE event_type = 'level_complete' AND level = 5

UNION ALL

SELECT 'Level 10 Complete', 5,
    COUNT(DISTINCT user_id)
FROM events WHERE event_type = 'level_complete' AND level = 10

UNION ALL

SELECT 'Level 20 Complete', 6,
    COUNT(DISTINCT user_id)
FROM events WHERE event_type = 'level_complete' AND level = 20

UNION ALL

SELECT 'Level 30 Complete', 7,
    COUNT(DISTINCT user_id)
FROM events WHERE event_type = 'level_complete' AND level = 30

ORDER BY stage_order;


-- ── Query 2: Level-by-Level Failure Rate ─────────────────────
-- Business question: Which specific levels are causing player friction?

WITH level_events AS (
    SELECT
        level,
        COUNT(CASE WHEN event_type = 'level_complete' THEN 1 END) AS completions,
        COUNT(CASE WHEN event_type = 'level_failed'   THEN 1 END) AS failures
    FROM events
    WHERE event_type IN ('level_complete', 'level_failed')
      AND level IS NOT NULL
    GROUP BY level
)
SELECT
    level,
    completions,
    failures,
    completions + failures                                          AS total_attempts,
    ROUND(failures * 100.0 / (completions + failures), 2)          AS failure_rate_pct,
    CASE
        WHEN failures * 100.0 / (completions + failures) >= 50
        THEN '🔴 High Friction'
        WHEN failures * 100.0 / (completions + failures) >= 30
        THEN '🟡 Medium Friction'
        ELSE '🟢 Normal'
    END                                                             AS friction_label
FROM level_events
ORDER BY level;


-- ── Query 3: Funnel Drop-off by Experiment Group ─────────────
-- Business question: Does new onboarding improve tutorial completion?

WITH funnel AS (
    SELECT
        COALESCE(ex.variant, 'Not in Experiment')  AS variant,
        COUNT(DISTINCT u.user_id)                  AS installs,
        COUNT(DISTINCT CASE WHEN e.event_type = 'tutorial_start'    THEN e.user_id END) AS tut_start,
        COUNT(DISTINCT CASE WHEN e.event_type = 'tutorial_complete' THEN e.user_id END) AS tut_complete,
        COUNT(DISTINCT CASE WHEN e.event_type = 'level_complete'
                             AND e.level = 5      THEN e.user_id END) AS lvl5_complete
    FROM users u
    LEFT JOIN events e      ON u.user_id = e.user_id
    LEFT JOIN experiments ex ON u.user_id = ex.user_id
    GROUP BY variant
)
SELECT
    variant,
    installs,
    tut_start,
    tut_complete,
    lvl5_complete,
    ROUND(tut_complete * 100.0 / NULLIF(tut_start, 0), 2)         AS tutorial_completion_pct,
    ROUND(lvl5_complete * 100.0 / NULLIF(tut_complete, 0), 2)     AS lvl5_from_tutorial_pct
FROM funnel
ORDER BY tutorial_completion_pct DESC;
