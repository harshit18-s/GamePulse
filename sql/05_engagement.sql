-- ============================================================
-- FILE: 05_engagement.sql
-- PROJECT: GamePulse — WordQuest Analytics
-- PURPOSE: Sessions, duration, and engagement depth analysis
-- ============================================================

-- ── Query 1: Sessions per User per Day ───────────────────────
-- Business question: How engaged are users during active days?

SELECT
    DATE(event_timestamp)                           AS activity_date,
    COUNT(DISTINCT session_id)                      AS total_sessions,
    COUNT(DISTINCT user_id)                         AS active_users,
    ROUND(COUNT(DISTINCT session_id) * 1.0
          / COUNT(DISTINCT user_id), 2)             AS sessions_per_user
FROM events
WHERE event_type = 'app_open'
  AND session_id IS NOT NULL
GROUP BY DATE(event_timestamp)
ORDER BY activity_date;


-- ── Query 2: Average Session Duration ────────────────────────
-- Business question: How long do users play per session?

SELECT
    DATE(event_timestamp)                           AS activity_date,
    ROUND(AVG(session_duration), 0)                 AS avg_session_seconds,
    ROUND(AVG(session_duration) / 60.0, 2)          AS avg_session_minutes,
    COUNT(DISTINCT user_id)                         AS active_users
FROM events
WHERE session_duration IS NOT NULL
GROUP BY DATE(event_timestamp)
ORDER BY activity_date;


-- ── Query 3: Engagement by Country ───────────────────────────
-- Business question: Which markets have the most engaged players?

SELECT
    u.country,
    COUNT(DISTINCT u.user_id)                       AS total_users,
    COUNT(DISTINCT e.session_id)                    AS total_sessions,
    ROUND(COUNT(DISTINCT e.session_id) * 1.0
          / COUNT(DISTINCT u.user_id), 2)           AS sessions_per_user,
    ROUND(AVG(e.session_duration) / 60.0, 2)        AS avg_session_minutes
FROM users u
JOIN events e ON u.user_id = e.user_id
WHERE e.event_type = 'app_open'
  AND e.session_duration IS NOT NULL
GROUP BY u.country
ORDER BY sessions_per_user DESC;
