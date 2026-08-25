-- ============================================================
-- FILE: 08_segmentation.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: Behavioral player segmentation (RFM-style)
-- ============================================================

-- ── Query 1: Build Player Behavioral Scores ───────────────────
-- Business question: How do we group players by behaviour?

WITH last_active AS (
    SELECT
        user_id,
        MAX(DATE(event_timestamp))              AS last_active_date
    FROM events
    WHERE event_type = 'app_open'
    GROUP BY user_id
),
session_stats AS (
    SELECT
        user_id,
        COUNT(DISTINCT DATE(event_timestamp))   AS active_days,
        COUNT(DISTINCT session_id)              AS total_sessions,
        ROUND(AVG(session_duration), 0)         AS avg_session_secs
    FROM events
    WHERE event_type = 'app_open'
    GROUP BY user_id
),
monetization AS (
    SELECT
        u.user_id,
        COALESCE(SUM(p.revenue), 0)             AS iap_revenue,
        COALESCE(SUM(a.revenue), 0)             AS ad_revenue
    FROM users u
    LEFT JOIN purchases  p ON u.user_id = p.user_id
    LEFT JOIN ad_revenue a ON u.user_id = a.user_id
    GROUP BY u.user_id
),
combined AS (
    SELECT
        u.user_id,
        u.acquisition_channel,
        u.country,
        u.platform,
        JULIANDAY('2024-03-31') - JULIANDAY(la.last_active_date) AS days_since_active,
        COALESCE(ss.active_days, 0)             AS active_days,
        COALESCE(ss.total_sessions, 0)          AS total_sessions,
        COALESCE(ss.avg_session_secs, 0)        AS avg_session_secs,
        COALESCE(m.iap_revenue, 0)              AS iap_revenue,
        COALESCE(m.ad_revenue, 0)               AS ad_revenue,
        COALESCE(m.iap_revenue,0)
            + COALESCE(m.ad_revenue, 0)         AS total_revenue
    FROM users u
    LEFT JOIN last_active  la ON u.user_id = la.user_id
    LEFT JOIN session_stats ss ON u.user_id = ss.user_id
    LEFT JOIN monetization  m  ON u.user_id = m.user_id
)
SELECT
    user_id,
    acquisition_channel,
    country,
    platform,
    days_since_active,
    active_days,
    total_sessions,
    avg_session_secs,
    iap_revenue,
    ad_revenue,
    total_revenue,
    -- Segmentation logic
    CASE
        WHEN days_since_active <= 7
             AND active_days >= 10
             AND total_revenue > 5
        THEN 'Champion'

        WHEN days_since_active <= 14
             AND active_days >= 7
             AND total_revenue <= 1
        THEN 'Engaged Non-Payer'

        WHEN days_since_active > 14
             AND days_since_active <= 30
        THEN 'At-Risk'

        WHEN active_days <= 3
        THEN 'Casual'

        ELSE 'Other'
    END                                         AS player_segment
FROM combined
ORDER BY total_revenue DESC;


-- ── Query 2: Segment Summary ──────────────────────────────────
-- Business question: How large is each segment and what is their value?

WITH last_active AS (
    SELECT user_id, MAX(DATE(event_timestamp)) AS last_active_date
    FROM events WHERE event_type = 'app_open' GROUP BY user_id
),
session_stats AS (
    SELECT user_id,
           COUNT(DISTINCT DATE(event_timestamp)) AS active_days,
           COUNT(DISTINCT session_id)            AS total_sessions
    FROM events WHERE event_type = 'app_open' GROUP BY user_id
),
monetization AS (
    SELECT u.user_id,
           COALESCE(SUM(p.revenue),0) + COALESCE(SUM(a.revenue),0) AS total_revenue
    FROM users u
    LEFT JOIN purchases p  ON u.user_id = p.user_id
    LEFT JOIN ad_revenue a ON u.user_id = a.user_id
    GROUP BY u.user_id
),
segments AS (
    SELECT
        u.user_id,
        CASE
            WHEN JULIANDAY('2024-03-31') - JULIANDAY(la.last_active_date) <= 7
                 AND COALESCE(ss.active_days,0) >= 10
                 AND COALESCE(m.total_revenue,0) > 5
            THEN 'Champion'
            WHEN JULIANDAY('2024-03-31') - JULIANDAY(la.last_active_date) <= 14
                 AND COALESCE(ss.active_days,0) >= 7
                 AND COALESCE(m.total_revenue,0) <= 1
            THEN 'Engaged Non-Payer'
            WHEN JULIANDAY('2024-03-31') - JULIANDAY(la.last_active_date) > 14
                 AND JULIANDAY('2024-03-31') - JULIANDAY(la.last_active_date) <= 30
            THEN 'At-Risk'
            WHEN COALESCE(ss.active_days,0) <= 3
            THEN 'Casual'
            ELSE 'Other'
        END                                     AS player_segment,
        COALESCE(m.total_revenue,0)             AS total_revenue
    FROM users u
    LEFT JOIN last_active  la ON u.user_id = la.user_id
    LEFT JOIN session_stats ss ON u.user_id = ss.user_id
    LEFT JOIN monetization  m  ON u.user_id = m.user_id
)
SELECT
    player_segment,
    COUNT(user_id)                                  AS user_count,
    ROUND(COUNT(user_id) * 100.0
          / SUM(COUNT(user_id)) OVER(), 2)          AS share_pct,
    ROUND(SUM(total_revenue), 2)                    AS segment_revenue,
    ROUND(AVG(total_revenue), 4)                    AS avg_revenue_per_user
FROM segments
GROUP BY player_segment
ORDER BY segment_revenue DESC;
