"""
GamePulse — SQL Query Runner
Run all SQL analyses and print results to console.
Usage: python scripts/run_sql.py
"""

import sqlite3
import pandas as pd

pd.set_option('display.max_columns', None)
pd.set_option('display.width', 120)
pd.set_option('display.float_format', '{:.4f}'.format)

DB_PATH = 'GamePulse.db'

def run_query(conn, title, sql):
    print(f"\n{'='*70}")
    print(f"  {title}")
    print(f"{'='*70}")
    df = pd.read_sql_query(sql, conn)
    print(df.to_string(index=False))
    print(f"\n  >> {len(df)} rows returned")
    return df

conn = sqlite3.connect(DB_PATH)

# ── KPI ANALYSIS ─────────────────────────────────────────────

run_query(conn, "MAU by Month", """
    SELECT STRFTIME('%Y-%m', event_timestamp) AS month,
           COUNT(DISTINCT user_id) AS mau
    FROM events WHERE event_type = 'app_open'
    GROUP BY month ORDER BY month
""")

run_query(conn, "Stickiness Ratio (DAU/MAU) by Month", """
    WITH daily AS (
        SELECT STRFTIME('%Y-%m', event_timestamp) AS month,
               DATE(event_timestamp) AS day,
               COUNT(DISTINCT user_id) AS dau
        FROM events WHERE event_type = 'app_open'
        GROUP BY month, day
    ),
    monthly AS (
        SELECT STRFTIME('%Y-%m', event_timestamp) AS month,
               COUNT(DISTINCT user_id) AS mau
        FROM events WHERE event_type = 'app_open'
        GROUP BY month
    )
    SELECT d.month, ROUND(AVG(d.dau),0) AS avg_dau, m.mau,
           ROUND(AVG(d.dau)*100.0/m.mau,2) AS stickiness_pct
    FROM daily d JOIN monthly m ON d.month=m.month
    GROUP BY d.month, m.mau ORDER BY d.month
""")

# ── ACQUISITION ──────────────────────────────────────────────

run_query(conn, "Installs by Channel", """
    SELECT acquisition_channel, COUNT(user_id) AS installs
    FROM users GROUP BY acquisition_channel ORDER BY installs DESC
""")

run_query(conn, "D7 Retention by Acquisition Channel", """
    WITH cohort AS (
        SELECT u.user_id, u.acquisition_channel,
               CAST(JULIANDAY(DATE(e.event_timestamp))
                    - JULIANDAY(DATE(u.install_date)) AS INTEGER) AS day_num
        FROM users u JOIN events e ON u.user_id=e.user_id
        WHERE e.event_type='app_open'
    )
    SELECT acquisition_channel,
           COUNT(DISTINCT user_id) AS cohort_size,
           ROUND(COUNT(DISTINCT CASE WHEN day_num=1 THEN user_id END)*100.0
                 /COUNT(DISTINCT user_id),2) AS d1_pct,
           ROUND(COUNT(DISTINCT CASE WHEN day_num=7 THEN user_id END)*100.0
                 /COUNT(DISTINCT user_id),2) AS d7_pct
    FROM cohort GROUP BY acquisition_channel ORDER BY d7_pct DESC
""")

# ── FUNNEL ───────────────────────────────────────────────────

run_query(conn, "Onboarding Funnel", """
    SELECT 'Install' AS stage, 1 AS ord, COUNT(DISTINCT user_id) AS users FROM users
    UNION ALL
    SELECT 'Tutorial Start',2, COUNT(DISTINCT user_id) FROM events WHERE event_type='tutorial_start'
    UNION ALL
    SELECT 'Tutorial Complete',3, COUNT(DISTINCT user_id) FROM events WHERE event_type='tutorial_complete'
    UNION ALL
    SELECT 'Level 5 Complete',4, COUNT(DISTINCT user_id) FROM events WHERE event_type='level_complete' AND level=5
    UNION ALL
    SELECT 'Level 10 Complete',5, COUNT(DISTINCT user_id) FROM events WHERE event_type='level_complete' AND level=10
    ORDER BY ord
""")

run_query(conn, "Level Failure Rates (Levels 1-15)", """
    WITH lv AS (
        SELECT level,
               COUNT(CASE WHEN event_type='level_complete' THEN 1 END) AS completions,
               COUNT(CASE WHEN event_type='level_failed'   THEN 1 END) AS failures
        FROM events WHERE event_type IN ('level_complete','level_failed') AND level IS NOT NULL
        GROUP BY level
    )
    SELECT level, completions, failures,
           ROUND(failures*100.0/(completions+failures),2) AS failure_rate_pct,
           CASE WHEN failures*100.0/(completions+failures)>=50 THEN 'HIGH FRICTION'
                WHEN failures*100.0/(completions+failures)>=30 THEN 'Medium Friction'
                ELSE 'Normal' END AS label
    FROM lv WHERE level<=15 ORDER BY level
""")

# ── MONETIZATION ─────────────────────────────────────────────

run_query(conn, "Overall Monetization Summary", """
    WITH uc AS (SELECT COUNT(DISTINCT user_id) AS n FROM users),
         ir AS (SELECT SUM(revenue) AS v FROM purchases),
         ar AS (SELECT SUM(revenue) AS v FROM ad_revenue),
         py AS (SELECT COUNT(DISTINCT user_id) AS n FROM purchases)
    SELECT uc.n AS total_users, py.n AS payers,
           ROUND(py.n*100.0/uc.n,2) AS payer_pct,
           ROUND(ir.v,2) AS iap_rev, ROUND(ar.v,2) AS ad_rev,
           ROUND(ir.v+ar.v,2) AS blended_rev,
           ROUND(ir.v/uc.n,4) AS iap_arpu, ROUND(ar.v/uc.n,4) AS ad_arpu,
           ROUND((ir.v+ar.v)/uc.n,4) AS blended_arpu,
           ROUND(ir.v/py.n,4) AS arppu
    FROM uc,ir,ar,py
""")

# ── A/B TEST ─────────────────────────────────────────────────

run_query(conn, "A/B Test — D7 Retention (Control vs Treatment)", """
    WITH eu AS (
        SELECT e.user_id, e.variant, u.install_date
        FROM experiments e JOIN users u ON e.user_id=u.user_id
    ),
    ret AS (
        SELECT eu.user_id, eu.variant,
               MAX(CASE WHEN CAST(JULIANDAY(DATE(ev.event_timestamp))
                              -JULIANDAY(DATE(eu.install_date)) AS INTEGER)=7
                        THEN 1 ELSE 0 END) AS retained
        FROM eu LEFT JOIN events ev ON eu.user_id=ev.user_id AND ev.event_type='app_open'
        GROUP BY eu.user_id, eu.variant
    )
    SELECT variant, COUNT(*) AS users, SUM(retained) AS retained_d7,
           ROUND(SUM(retained)*100.0/COUNT(*),4) AS d7_retention_pct
    FROM ret GROUP BY variant ORDER BY d7_retention_pct DESC
""")

# ── SEGMENTATION ─────────────────────────────────────────────

run_query(conn, "Player Segment Distribution", """
    WITH la AS (SELECT user_id, MAX(DATE(event_timestamp)) AS last_date
                FROM events WHERE event_type='app_open' GROUP BY user_id),
         ss AS (SELECT user_id, COUNT(DISTINCT DATE(event_timestamp)) AS active_days
                FROM events WHERE event_type='app_open' GROUP BY user_id),
         mo AS (SELECT u.user_id,
                       COALESCE(SUM(p.revenue),0)+COALESCE(SUM(a.revenue),0) AS rev
                FROM users u
                LEFT JOIN purchases p ON u.user_id=p.user_id
                LEFT JOIN ad_revenue a ON u.user_id=a.user_id
                GROUP BY u.user_id),
         seg AS (
            SELECT u.user_id,
                   CASE
                     WHEN JULIANDAY('2024-03-31')-JULIANDAY(la.last_date)<=7
                          AND COALESCE(ss.active_days,0)>=10
                          AND COALESCE(mo.rev,0)>5        THEN 'Champion'
                     WHEN JULIANDAY('2024-03-31')-JULIANDAY(la.last_date)<=14
                          AND COALESCE(ss.active_days,0)>=7
                          AND COALESCE(mo.rev,0)<=1       THEN 'Engaged Non-Payer'
                     WHEN JULIANDAY('2024-03-31')-JULIANDAY(la.last_date)>14 THEN 'At-Risk'
                     WHEN COALESCE(ss.active_days,0)<=3   THEN 'Casual'
                     ELSE 'Other'
                   END AS segment,
                   COALESCE(mo.rev,0) AS revenue
            FROM users u
            LEFT JOIN la ON u.user_id=la.user_id
            LEFT JOIN ss ON u.user_id=ss.user_id
            LEFT JOIN mo ON u.user_id=mo.user_id
         )
    SELECT segment, COUNT(*) AS users,
           ROUND(COUNT(*)*100.0/SUM(COUNT(*)) OVER(),2) AS share_pct,
           ROUND(SUM(revenue),2) AS total_revenue,
           ROUND(AVG(revenue),4) AS avg_rev_per_user
    FROM seg GROUP BY segment ORDER BY total_revenue DESC
""")

conn.close()
print(f"\n{'='*70}")
print("  [DONE] All SQL analyses complete - GamePulse")
print(f"{'='*70}\n")
