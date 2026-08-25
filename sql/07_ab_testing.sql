-- ============================================================
-- FILE: 07_ab_testing.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: A/B test analysis — onboarding_v2 experiment
-- ============================================================

-- ── Query 1: Experiment Overview ─────────────────────────────
-- Business question: How balanced is the experiment?

SELECT
    variant,
    COUNT(DISTINCT user_id)                         AS users_in_group,
    MIN(assignment_date)                            AS experiment_start,
    MAX(assignment_date)                            AS experiment_end
FROM experiments
GROUP BY variant;


-- ── Query 2: Primary Metric — D7 Retention by Variant ────────
-- Business question: Did the new onboarding improve D7 retention?

WITH experiment_users AS (
    SELECT
        e.user_id,
        e.variant,
        u.install_date
    FROM experiments e
    JOIN users u ON e.user_id = u.user_id
),
retention AS (
    SELECT
        eu.user_id,
        eu.variant,
        MAX(CASE
            WHEN CAST(JULIANDAY(DATE(ev.event_timestamp))
                 - JULIANDAY(DATE(eu.install_date)) AS INTEGER) = 7
            THEN 1 ELSE 0
        END)                                        AS retained_d7
    FROM experiment_users eu
    LEFT JOIN events ev ON eu.user_id = ev.user_id
              AND ev.event_type = 'app_open'
    GROUP BY eu.user_id, eu.variant
)
SELECT
    variant,
    COUNT(user_id)                                  AS total_users,
    SUM(retained_d7)                                AS retained_users,
    ROUND(SUM(retained_d7) * 100.0
          / COUNT(user_id), 4)                      AS d7_retention_pct
FROM retention
GROUP BY variant
ORDER BY d7_retention_pct DESC;


-- ── Query 3: Secondary Metrics by Variant ────────────────────
-- Business question: Are secondary metrics also improving?

WITH exp_users AS (
    SELECT e.user_id, e.variant, u.install_date
    FROM experiments e JOIN users u ON e.user_id = u.user_id
),
tutorial AS (
    SELECT eu.variant,
           COUNT(DISTINCT eu.user_id)                           AS total,
           COUNT(DISTINCT CASE WHEN ev.event_type = 'tutorial_complete'
                               THEN ev.user_id END)             AS completed_tutorial
    FROM exp_users eu
    LEFT JOIN events ev ON eu.user_id = ev.user_id
    GROUP BY eu.variant
),
payers AS (
    SELECT ex.variant,
           COUNT(DISTINCT p.user_id)                            AS paying_users
    FROM experiments ex
    LEFT JOIN purchases p ON ex.user_id = p.user_id
    GROUP BY ex.variant
),
revenue AS (
    SELECT ex.variant,
           COALESCE(SUM(p.revenue), 0)                          AS iap_rev
    FROM experiments ex
    LEFT JOIN purchases p ON ex.user_id = p.user_id
    GROUP BY ex.variant
)
SELECT
    t.variant,
    t.total                                                     AS users,
    t.completed_tutorial,
    ROUND(t.completed_tutorial * 100.0 / t.total, 2)           AS tutorial_completion_pct,
    p.paying_users,
    ROUND(p.paying_users * 100.0 / t.total, 2)                 AS payer_conversion_pct,
    ROUND(r.iap_rev, 2)                                         AS total_iap_revenue,
    ROUND(r.iap_rev / t.total, 4)                               AS iap_arpu
FROM tutorial t
JOIN payers  p ON t.variant = p.variant
JOIN revenue r ON t.variant = r.variant
ORDER BY tutorial_completion_pct DESC;


-- ── Query 4: Guardrail — Ad Impressions by Variant ───────────
-- Business question: Did the new onboarding hurt ad revenue?
-- (We must ensure Treatment didn't reduce early ad exposure)

SELECT
    ex.variant,
    COUNT(DISTINCT ex.user_id)                          AS users,
    COALESCE(SUM(a.impressions), 0)                     AS total_impressions,
    ROUND(COALESCE(SUM(a.impressions), 0) * 1.0
          / COUNT(DISTINCT ex.user_id), 2)              AS impressions_per_user,
    ROUND(COALESCE(SUM(a.revenue), 0), 2)               AS total_ad_revenue,
    ROUND(COALESCE(SUM(a.revenue), 0)
          / COUNT(DISTINCT ex.user_id), 4)              AS ad_arpu
FROM experiments ex
LEFT JOIN ad_revenue a ON ex.user_id = a.user_id
GROUP BY ex.variant
ORDER BY ad_arpu DESC;
