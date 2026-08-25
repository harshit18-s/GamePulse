-- ============================================================
-- FILE: 06_monetization.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: IAP, Ad Revenue, Blended ARPU, ARPPU, Payer Conversion
-- ============================================================

-- ── Query 1: Overall Monetization Summary ────────────────────
-- Business question: What is our total revenue split and per-user value?

WITH user_count AS (SELECT COUNT(DISTINCT user_id) AS total_users FROM users),
iap_total      AS (SELECT SUM(revenue) AS iap_rev FROM purchases),
ad_total       AS (SELECT SUM(revenue) AS ad_rev  FROM ad_revenue),
payers         AS (SELECT COUNT(DISTINCT user_id) AS paying_users FROM purchases)
SELECT
    uc.total_users,
    p.paying_users,
    ROUND(p.paying_users * 100.0 / uc.total_users, 2)              AS payer_conversion_pct,
    ROUND(it.iap_rev, 2)                                            AS total_iap_revenue,
    ROUND(at.ad_rev,  2)                                            AS total_ad_revenue,
    ROUND(it.iap_rev + at.ad_rev, 2)                                AS blended_revenue,
    ROUND(it.iap_rev / uc.total_users, 4)                           AS iap_arpu,
    ROUND(at.ad_rev  / uc.total_users, 4)                           AS ad_arpu,
    ROUND((it.iap_rev + at.ad_rev) / uc.total_users, 4)            AS blended_arpu,
    ROUND(it.iap_rev / p.paying_users, 4)                           AS arppu
FROM user_count uc, iap_total it, ad_total at, payers p;


-- ── Query 2: Blended ARPU by Acquisition Channel ─────────────
-- Business question: Which channel generates most revenue per user?

WITH iap AS (
    SELECT u.acquisition_channel, SUM(p.revenue) AS iap_rev
    FROM purchases p JOIN users u ON p.user_id = u.user_id
    GROUP BY u.acquisition_channel
),
ad AS (
    SELECT u.acquisition_channel, SUM(a.revenue) AS ad_rev
    FROM ad_revenue a JOIN users u ON a.user_id = u.user_id
    GROUP BY u.acquisition_channel
),
base AS (
    SELECT acquisition_channel, COUNT(user_id) AS total_users,
           COUNT(DISTINCT user_id) AS unique_users
    FROM users GROUP BY acquisition_channel
)
SELECT
    b.acquisition_channel,
    b.total_users,
    ROUND(COALESCE(i.iap_rev, 0), 2)                                AS iap_revenue,
    ROUND(COALESCE(a.ad_rev, 0), 2)                                 AS ad_revenue,
    ROUND(COALESCE(i.iap_rev,0) + COALESCE(a.ad_rev,0), 2)         AS blended_revenue,
    ROUND(COALESCE(i.iap_rev,0) / b.total_users, 4)                AS iap_arpu,
    ROUND(COALESCE(a.ad_rev,0)  / b.total_users, 4)                AS ad_arpu,
    ROUND((COALESCE(i.iap_rev,0)+COALESCE(a.ad_rev,0))
          / b.total_users, 4)                                       AS blended_arpu
FROM base b
LEFT JOIN iap i ON b.acquisition_channel = i.acquisition_channel
LEFT JOIN ad  a ON b.acquisition_channel = a.acquisition_channel
ORDER BY blended_arpu DESC;


-- ── Query 3: Revenue by Ad Type ──────────────────────────────
-- Business question: Which ad format drives most revenue?

SELECT
    ad_type,
    COUNT(*)                                AS ad_events,
    SUM(impressions)                        AS total_impressions,
    ROUND(SUM(revenue), 2)                  AS total_revenue,
    ROUND(SUM(revenue) / SUM(impressions)
          * 1000, 4)                        AS effective_cpm,
    ROUND(SUM(revenue) * 100.0
          / SUM(SUM(revenue)) OVER(), 2)    AS revenue_share_pct
FROM ad_revenue
GROUP BY ad_type
ORDER BY total_revenue DESC;


-- ── Query 4: Monthly Monetization Trend ──────────────────────
-- Business question: Is monetization improving or declining over time?

WITH monthly_iap AS (
    SELECT STRFTIME('%Y-%m', purchase_timestamp) AS month,
           SUM(revenue) AS iap_rev
    FROM purchases
    GROUP BY month
),
monthly_ad AS (
    SELECT STRFTIME('%Y-%m', event_timestamp) AS month,
           SUM(revenue) AS ad_rev
    FROM ad_revenue
    GROUP BY month
),
monthly_users AS (
    SELECT STRFTIME('%Y-%m', install_date) AS month,
           COUNT(user_id) AS new_users
    FROM users
    GROUP BY month
)
SELECT
    mu.month,
    mu.new_users,
    ROUND(COALESCE(mi.iap_rev, 0), 2)                               AS iap_revenue,
    ROUND(COALESCE(ma.ad_rev, 0), 2)                                AS ad_revenue,
    ROUND(COALESCE(mi.iap_rev,0) + COALESCE(ma.ad_rev,0), 2)       AS blended_revenue,
    ROUND((COALESCE(mi.iap_rev,0) + COALESCE(ma.ad_rev,0))
          / mu.new_users, 4)                                        AS blended_arpu
FROM monthly_users mu
LEFT JOIN monthly_iap mi ON mu.month = mi.month
LEFT JOIN monthly_ad  ma ON mu.month = ma.month
ORDER BY mu.month;
