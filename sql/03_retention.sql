-- ============================================================
-- FILE: 03_retention.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: D1/D7/D30 Cohort Retention Matrix
-- ============================================================

-- ── Query 1: Full Cohort Retention Matrix (D0–D30) ───────────
-- Business question: How does retention decay over time by cohort?

WITH base_cohort AS (
    SELECT
        user_id,
        DATE(install_date)  AS cohort_date
    FROM users
),
activity AS (
    SELECT
        u.user_id,
        DATE(u.install_date)                                           AS cohort_date,
        CAST(
            JULIANDAY(DATE(e.event_timestamp))
            - JULIANDAY(DATE(u.install_date))
        AS INTEGER)                                                    AS day_number
    FROM users u
    JOIN events e ON u.user_id = e.user_id
    WHERE e.event_type = 'app_open'
      AND CAST(
            JULIANDAY(DATE(e.event_timestamp))
            - JULIANDAY(DATE(u.install_date))
          AS INTEGER) BETWEEN 0 AND 30
)
SELECT
    cohort_date,
    COUNT(DISTINCT user_id)                                              AS cohort_size,
    COUNT(DISTINCT CASE WHEN day_number = 0  THEN user_id END)          AS d0,
    COUNT(DISTINCT CASE WHEN day_number = 1  THEN user_id END)          AS d1,
    COUNT(DISTINCT CASE WHEN day_number = 3  THEN user_id END)          AS d3,
    COUNT(DISTINCT CASE WHEN day_number = 7  THEN user_id END)          AS d7,
    COUNT(DISTINCT CASE WHEN day_number = 14 THEN user_id END)          AS d14,
    COUNT(DISTINCT CASE WHEN day_number = 30 THEN user_id END)          AS d30,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 1  THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d1_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 7  THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d7_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 30 THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d30_pct
FROM activity
GROUP BY cohort_date
ORDER BY cohort_date;


-- ── Query 2: Retention by Acquisition Channel ─────────────────
-- Business question: Which channel retains users best over time?

WITH activity AS (
    SELECT
        u.user_id,
        u.acquisition_channel,
        CAST(
            JULIANDAY(DATE(e.event_timestamp))
            - JULIANDAY(DATE(u.install_date))
        AS INTEGER)   AS day_number
    FROM users u
    JOIN events e ON u.user_id = e.user_id
    WHERE e.event_type = 'app_open'
)
SELECT
    acquisition_channel,
    COUNT(DISTINCT user_id)                                              AS cohort_size,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 1  THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d1_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 7  THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d7_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 14 THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d14_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 30 THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d30_pct
FROM activity
GROUP BY acquisition_channel
ORDER BY d7_pct DESC;


-- ── Query 3: Retention by Experiment Group ────────────────────
-- Business question: Did the new onboarding improve D7 retention?

WITH activity AS (
    SELECT
        u.user_id,
        COALESCE(ex.variant, 'Not in Experiment')  AS variant,
        CAST(
            JULIANDAY(DATE(e.event_timestamp))
            - JULIANDAY(DATE(u.install_date))
        AS INTEGER)                                AS day_number
    FROM users u
    JOIN events e        ON u.user_id = e.user_id
    LEFT JOIN experiments ex ON u.user_id = ex.user_id
    WHERE e.event_type = 'app_open'
)
SELECT
    variant,
    COUNT(DISTINCT user_id)                                              AS cohort_size,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 1  THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d1_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 7  THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d7_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 30 THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                         AS d30_pct
FROM activity
GROUP BY variant
ORDER BY d7_pct DESC;
