"""
GamePulse — Power BI Star-Schema Data Exporter & ETL Script
Extracts SQLite database tables into normalized Fact and Dimension CSV files
optimized for Power BI Data Modeling & DAX Measures.
"""

import sqlite3
import pandas as pd
import os

DB_PATH = 'GamePulse.db'
OUTPUT_DIR = os.path.join('data', 'processed')

def export_star_schema():
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    print("=" * 60)
    print("  GamePulse Power BI ETL — Exporting Star-Schema Datasets")
    print("=" * 60)

    # 1. Dimension: Users (dim_users)
    print("[1/7] Processing dim_users...")
    users_df = pd.read_sql_query("""
        SELECT 
            user_id,
            install_date,
            acquisition_channel,
            country,
            platform AS device_os,
            STRFTIME('%Y-%m', install_date) AS cohort_month,
            CAST(STRFTIME('%Y%m%d', install_date) AS INTEGER) AS install_date_key
        FROM users
    """, conn)
    users_df.to_csv(os.path.join(OUTPUT_DIR, 'dim_users.csv'), index=False)
    print(f"   -> dim_users.csv exported ({len(users_df)} rows)")

    # 2. Dimension: Dates (dim_dates)
    print("[2/7] Processing dim_dates...")
    dates_df = pd.read_sql_query("""
        SELECT DISTINCT DATE(event_timestamp) AS full_date
        FROM events
        ORDER BY full_date
    """, conn)
    dates_df['full_date'] = pd.to_datetime(dates_df['full_date'])
    dates_df['date_key'] = dates_df['full_date'].dt.strftime('%Y%m%d').astype(int)
    dates_df['year'] = dates_df['full_date'].dt.year
    dates_df['month'] = dates_df['full_date'].dt.month
    dates_df['month_name'] = dates_df['full_date'].dt.strftime('%B')
    dates_df['month_year'] = dates_df['full_date'].dt.strftime('%Y-%m')
    dates_df['quarter'] = 'Q' + dates_df['full_date'].dt.quarter.astype(str)
    dates_df['week_of_year'] = dates_df['full_date'].dt.isocalendar().week
    dates_df['day_of_week'] = dates_df['full_date'].dt.strftime('%A')
    dates_df['is_weekend'] = dates_df['full_date'].dt.dayofweek.isin([5, 6]).astype(int)
    dates_df.to_csv(os.path.join(OUTPUT_DIR, 'dim_dates.csv'), index=False)
    print(f"   -> dim_dates.csv exported ({len(dates_df)} rows)")

    # 3. Dimension: Levels (dim_levels)
    print("[3/7] Processing dim_levels...")
    levels_data = []
    for lvl in range(1, 31):
        if lvl in [8, 9, 10]:
            tier = 'High Friction Bottleneck'
        elif lvl <= 5:
            tier = 'Early Onboarding'
        elif lvl <= 15:
            tier = 'Mid-Game Core'
        else:
            tier = 'End-Game Mastery'
        levels_data.append({
            'level_id': lvl,
            'level_number': lvl,
            'level_name': f'Level {lvl}',
            'difficulty_tier': tier
        })
    levels_df = pd.DataFrame(levels_data)
    levels_df.to_csv(os.path.join(OUTPUT_DIR, 'dim_levels.csv'), index=False)
    print(f"   -> dim_levels.csv exported ({len(levels_df)} rows)")

    # 4. Dimension: Experiments (dim_experiments)
    print("[4/7] Processing dim_experiments...")
    exp_df = pd.read_sql_query("""
        SELECT 
            user_id,
            experiment_name,
            variant,
            assignment_date
        FROM experiments
    """, conn)
    exp_df.to_csv(os.path.join(OUTPUT_DIR, 'dim_experiments.csv'), index=False)
    print(f"   -> dim_experiments.csv exported ({len(exp_df)} rows)")

    # 5. Fact: Events (fact_events)
    print("[5/7] Processing fact_events...")
    events_df = pd.read_sql_query("""
        SELECT 
            event_id,
            user_id,
            CAST(STRFTIME('%Y%m%d', event_timestamp) AS INTEGER) AS date_key,
            event_timestamp,
            event_type,
            level,
            session_id,
            session_duration AS duration_seconds
        FROM events
    """, conn)
    events_df.to_csv(os.path.join(OUTPUT_DIR, 'fact_events.csv'), index=False)
    print(f"   -> fact_events.csv exported ({len(events_df)} rows)")

    # 6. Fact: Purchases (fact_purchases)
    print("[6/7] Processing fact_purchases...")
    purchases_df = pd.read_sql_query("""
        SELECT 
            purchase_id,
            user_id,
            CAST(STRFTIME('%Y%m%d', purchase_timestamp) AS INTEGER) AS date_key,
            purchase_timestamp,
            product_id AS item_id,
            product_type AS item_category,
            revenue
        FROM purchases
    """, conn)
    purchases_df.to_csv(os.path.join(OUTPUT_DIR, 'fact_purchases.csv'), index=False)
    print(f"   -> fact_purchases.csv exported ({len(purchases_df)} rows)")

    # 7. Fact: Ad Revenue (fact_ad_revenue)
    print("[7/7] Processing fact_ad_revenue...")
    ad_df = pd.read_sql_query("""
        SELECT 
            ad_event_id AS ad_id,
            user_id,
            CAST(STRFTIME('%Y%m%d', event_timestamp) AS INTEGER) AS date_key,
            event_timestamp AS ad_timestamp,
            ad_type,
            impressions,
            revenue
        FROM ad_revenue
    """, conn)
    ad_df.to_csv(os.path.join(OUTPUT_DIR, 'fact_ad_revenue.csv'), index=False)
    print(f"   -> fact_ad_revenue.csv exported ({len(ad_df)} rows)")

    conn.close()
    print("=" * 60)
    print(f"  [SUCCESS] All Power BI datasets generated in '{OUTPUT_DIR}/'")
    print("=" * 60)

if __name__ == '__main__':
    export_star_schema()
