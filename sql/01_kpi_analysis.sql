-- ============================================================
-- FILE: 01_kpi_analysis.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: Calculate core gaming KPIs (DAU, WAU, MAU, Stickiness)
-- ============================================================

-- ── Query 1: DAU (Daily Active Users) ────────────────────────
-- Business question: How many unique users played each day?

SELECT
    DATE(event_timestamp)     AS activity_date,
    COUNT(DISTINCT user_id)   AS dau
FROM events
WHERE event_type = 'app_open'
GROUP BY DATE(event_timestamp)
ORDER BY activity_date;


-- ── Query 2: WAU (Weekly Active Users) ───────────────────────
-- Business question: How many unique users played each week?

SELECT
    STRFTIME('%Y-W%W', event_timestamp)  AS activity_week,
    COUNT(DISTINCT user_id)              AS wau
FROM events
WHERE event_type = 'app_open'
GROUP BY STRFTIME('%Y-W%W', event_timestamp)
ORDER BY activity_week;


-- ── Query 3: MAU (Monthly Active Users) ──────────────────────
-- Business question: How many unique users played each month?

SELECT
    STRFTIME('%Y-%m', event_timestamp)   AS activity_month,
    COUNT(DISTINCT user_id)              AS mau
FROM events
WHERE event_type = 'app_open'
GROUP BY STRFTIME('%Y-%m', event_timestamp)
ORDER BY activity_month;


-- ── Query 4: Stickiness Ratio (DAU/MAU) ──────────────────────
-- Business question: Are users returning daily or just occasionally?

WITH daily AS (
    SELECT
        STRFTIME('%Y-%m', event_timestamp)  AS month,
        DATE(event_timestamp)               AS activity_date,
        COUNT(DISTINCT user_id)             AS dau
    FROM events
    WHERE event_type = 'app_open'
    GROUP BY month, activity_date
),
monthly AS (
    SELECT
        STRFTIME('%Y-%m', event_timestamp)  AS month,
        COUNT(DISTINCT user_id)             AS mau
    FROM events
    WHERE event_type = 'app_open'
    GROUP BY month
)
SELECT
    d.month,
    ROUND(AVG(d.dau), 0)                        AS avg_dau,
    m.mau,
    ROUND(AVG(d.dau) * 1.0 / m.mau * 100, 2)   AS stickiness_pct
FROM daily d
JOIN monthly m ON d.month = m.month
GROUP BY d.month, m.mau
ORDER BY d.month;
