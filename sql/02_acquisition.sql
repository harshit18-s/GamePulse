-- ============================================================
-- FILE: 02_acquisition.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: Acquisition quality — which channel brings best users?
-- ============================================================

-- ── Query 1: Installs by Channel ─────────────────────────────
-- Business question: Where are our users coming from?

SELECT
    acquisition_channel,
    COUNT(user_id)                                      AS total_installs,
    ROUND(COUNT(user_id) * 100.0 / SUM(COUNT(user_id))
          OVER(), 2)                                    AS install_share_pct
FROM users
GROUP BY acquisition_channel
ORDER BY total_installs DESC;


-- ── Query 2: D7 Retention by Channel ─────────────────────────
-- Business question: Which channel acquires users who actually return?

WITH cohort AS (
    SELECT
        u.user_id,
        u.acquisition_channel,
        DATE(u.install_date)                                       AS install_date,
        CAST(
            JULIANDAY(DATE(e.event_timestamp))
            - JULIANDAY(DATE(u.install_date))
        AS INTEGER)                                                AS day_number
    FROM users u
    JOIN events e ON u.user_id = e.user_id
    WHERE e.event_type = 'app_open'
)
SELECT
    acquisition_channel,
    COUNT(DISTINCT user_id)                                        AS cohort_size,
    COUNT(DISTINCT CASE WHEN day_number = 1 THEN user_id END)      AS retained_d1,
    COUNT(DISTINCT CASE WHEN day_number = 7 THEN user_id END)      AS retained_d7,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 1 THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                    AS d1_retention_pct,
    ROUND(COUNT(DISTINCT CASE WHEN day_number = 7 THEN user_id END)
          * 100.0 / COUNT(DISTINCT user_id), 2)                    AS d7_retention_pct
FROM cohort
GROUP BY acquisition_channel
ORDER BY d7_retention_pct DESC;


-- ── Query 3: Blended ARPU by Channel ─────────────────────────
-- Business question: Which channel brings the highest revenue per user?

WITH iap AS (
    SELECT
        u.acquisition_channel,
        SUM(p.revenue)      AS iap_revenue
    FROM purchases p
    JOIN users u ON p.user_id = u.user_id
    GROUP BY u.acquisition_channel
),
ad AS (
    SELECT
        u.acquisition_channel,
        SUM(a.revenue)      AS ad_rev
    FROM ad_revenue a
    JOIN users u ON a.user_id = u.user_id
    GROUP BY u.acquisition_channel
),
base AS (
    SELECT
        acquisition_channel,
        COUNT(user_id)      AS total_users
    FROM users
    GROUP BY acquisition_channel
)
SELECT
    b.acquisition_channel,
    b.total_users,
    ROUND(COALESCE(i.iap_revenue, 0), 2)                            AS iap_revenue,
    ROUND(COALESCE(a.ad_rev, 0), 2)                                 AS ad_revenue,
    ROUND(COALESCE(i.iap_revenue,0) + COALESCE(a.ad_rev,0), 2)     AS blended_revenue,
    ROUND((COALESCE(i.iap_revenue,0) + COALESCE(a.ad_rev,0))
          / b.total_users, 4)                                       AS blended_arpu
FROM base b
LEFT JOIN iap i ON b.acquisition_channel = i.acquisition_channel
LEFT JOIN ad  a ON b.acquisition_channel = a.acquisition_channel
ORDER BY blended_arpu DESC;


-- ── Query 4: Acquisition Quality Matrix ──────────────────────
-- Business question: Volume vs Value — are we acquiring the RIGHT users?

WITH iap AS (
    SELECT u.acquisition_channel, SUM(p.revenue) AS iap_revenue
    FROM purchases p JOIN users u ON p.user_id = u.user_id
    GROUP BY u.acquisition_channel
),
ad AS (
    SELECT u.acquisition_channel, SUM(a.revenue) AS ad_rev
    FROM ad_revenue a JOIN users u ON a.user_id = u.user_id
    GROUP BY u.acquisition_channel
),
ret AS (
    SELECT
        u.acquisition_channel,
        COUNT(DISTINCT u.user_id)                                          AS total_users,
        COUNT(DISTINCT CASE
            WHEN CAST(JULIANDAY(DATE(e.event_timestamp))
                 - JULIANDAY(DATE(u.install_date)) AS INTEGER) = 7
            THEN u.user_id END)                                            AS retained_d7
    FROM users u
    JOIN events e ON u.user_id = e.user_id
    WHERE e.event_type = 'app_open'
    GROUP BY u.acquisition_channel
)
SELECT
    r.acquisition_channel,
    r.total_users,
    ROUND(r.retained_d7 * 100.0 / r.total_users, 2)                AS d7_retention_pct,
    ROUND((COALESCE(i.iap_revenue,0) + COALESCE(a.ad_rev,0))
          / r.total_users, 4)                                       AS blended_arpu,
    ROUND((COALESCE(i.iap_revenue,0) + COALESCE(a.ad_rev,0)), 2)   AS total_revenue,
    CASE
        WHEN r.retained_d7 * 100.0 / r.total_users >= 20
             AND (COALESCE(i.iap_revenue,0) + COALESCE(a.ad_rev,0))
                 / r.total_users >= 1.5
        THEN 'High Value'
        WHEN r.retained_d7 * 100.0 / r.total_users >= 20
        THEN 'High Retention / Low Revenue'
        WHEN (COALESCE(i.iap_revenue,0) + COALESCE(a.ad_rev,0))
             / r.total_users >= 1.5
        THEN 'High Revenue / Low Retention'
        ELSE 'Low Value'
    END                                                             AS channel_quality
FROM ret r
LEFT JOIN iap i ON r.acquisition_channel = i.acquisition_channel
LEFT JOIN ad  a ON r.acquisition_channel = a.acquisition_channel
ORDER BY blended_arpu DESC;
