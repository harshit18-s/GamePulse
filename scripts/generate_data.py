import pandas as pd
import numpy as np
from datetime import datetime, timedelta
import random
import os
# ── Reproducibility ──
np.random.seed(42)
random.seed(42)
# ── Config 
NUM_USERS        = 75000
START_DATE       = datetime(2024, 1, 1)
END_DATE         = datetime(2024, 3, 31)
OUTPUT_DIR       = "data/raw"
os.makedirs(OUTPUT_DIR, exist_ok=True)
print("Config loaded. Starting data generation...")

# ── Table 1: USERS ────────────────────────────────────────
print("Generating users table...")

# Define possible values for each column
countries          = ['India', 'USA', 'Brazil', 'UK', 'Germany', 'Indonesia']
country_weights    = [0.35, 0.25, 0.15, 0.10, 0.08, 0.07]

platforms          = ['Android', 'iOS']
platform_weights   = [0.65, 0.35]

channels           = ['Organic', 'Google_Ads', 'Meta_Ads', 'Influencer', 'ASO']
channel_weights    = [0.20, 0.30, 0.25, 0.15, 0.10]

# Generate install dates — spread across our date range
date_range = (END_DATE - START_DATE).days
install_dates = [
    START_DATE + timedelta(days=random.randint(0, date_range))
    for _ in range(NUM_USERS)
]

# Build the users DataFrame
users = pd.DataFrame({
    'user_id'       : range(1, NUM_USERS + 1),
    'install_date'  : install_dates,
    'country'       : np.random.choice(countries, NUM_USERS, p=country_weights),
    'platform'      : np.random.choice(platforms, NUM_USERS, p=platform_weights),
    'acquisition_channel' : np.random.choice(channels, NUM_USERS, p=channel_weights),
})

print(f"Users table: {len(users)} rows")
print(users.head())

# ── Table 2: EXPERIMENTS ─────────────────────────────────
print("\nGenerating experiments table...")

# Experiment started Jan 15 — only users who installed after that date
experiment_start = datetime(2024, 1, 15)
eligible_users = users[users['install_date'] >= experiment_start].copy()

# Randomly assign 50% of eligible users to the experiment
in_experiment = eligible_users.sample(frac=0.5, random_state=42)

experiments = pd.DataFrame({
    'user_id'         : in_experiment['user_id'].values,
    'experiment_name' : 'onboarding_v2',
    'variant'         : np.random.choice(
                            ['Control', 'Treatment'],
                            size=len(in_experiment),
                            p=[0.5, 0.5]
                        ),
    'assignment_date' : in_experiment['install_date'].values
})

print(f"Experiments table: {len(experiments)} rows")
print(f"Control  : {(experiments['variant']=='Control').sum()}")
print(f"Treatment: {(experiments['variant']=='Treatment').sum()}")
print(experiments.head())

# ── Table 3: EVENTS ──────────────────────────────────────
print("\nGenerating events table...")

# Retention curve — probability user is active on day N after install
def retention_probability(day, variant=None):
    base = np.exp(-0.08 * day)          # exponential decay
    if variant == 'Treatment' and day <= 7:
        base *= 1.12                     # Treatment group 12% better early
    return min(base, 1.0)

# Level failure rates — Level 8-10 deliberately hard
def failure_rate(level):
    if 8 <= level <= 10:
        return 0.65                      # 65% fail rate at these levels
    elif level >= 21:
        return 0.30 + (level - 21) * 0.02
    else:
        return 0.20                      # normal failure rate

event_rows = []
experiment_lookup = experiments.set_index('user_id')['variant'].to_dict()

for _, user in users.iterrows():
    uid          = user['user_id']
    install_date = user['install_date']
    variant      = experiment_lookup.get(uid, None)

    # Day 0 — everyone opens app and starts tutorial
    event_rows.append({
        'user_id'          : uid,
        'event_type'       : 'app_open',
        'event_timestamp'  : install_date + timedelta(hours=random.uniform(0, 4)),
        'session_id'       : f"{uid}_0",
        'level'            : None,
        'session_duration' : random.randint(180, 600),
        'game_version'     : '2.1.0'
    })
    event_rows.append({
        'user_id'          : uid,
        'event_type'       : 'tutorial_start',
        'event_timestamp'  : install_date + timedelta(hours=random.uniform(0, 5)),
        'session_id'       : f"{uid}_0",
        'level'            : None,
        'session_duration' : None,
        'game_version'     : '2.1.0'
    })

    # Tutorial completion — Treatment group completes more
    tutorial_complete_prob = 0.75 if variant == 'Treatment' else 0.60
    if random.random() < tutorial_complete_prob:
        event_rows.append({
            'user_id'          : uid,
            'event_type'       : 'tutorial_complete',
            'event_timestamp'  : install_date + timedelta(hours=random.uniform(1, 6)),
            'session_id'       : f"{uid}_0",
            'level'            : None,
            'session_duration' : None,
            'game_version'     : '2.1.0'
        })

        # Generate level progression up to level 30
        for lvl in range(1, 31):
            if random.random() < failure_rate(lvl):
                event_rows.append({
                    'user_id'          : uid,
                    'event_type'       : 'level_failed',
                    'event_timestamp'  : install_date + timedelta(days=lvl * 0.3),
                    'session_id'       : f"{uid}_{lvl}",
                    'level'            : lvl,
                    'session_duration' : random.randint(60, 300),
                    'game_version'     : '2.1.0'
                })
                break                    # user stops progressing after fail
            else:
                event_rows.append({
                    'user_id'          : uid,
                    'event_type'       : 'level_complete',
                    'event_timestamp'  : install_date + timedelta(days=lvl * 0.3),
                    'session_id'       : f"{uid}_{lvl}",
                    'level'            : lvl,
                    'session_duration' : random.randint(60, 300),
                    'game_version'     : '2.1.0'
                })

    # Daily return sessions — D1 through D30
    for day in range(1, 31):
        if random.random() < retention_probability(day, variant):
            event_rows.append({
                'user_id'          : uid,
                'event_type'       : 'app_open',
                'event_timestamp'  : install_date + timedelta(days=day,
                                        hours=random.uniform(0, 23)),
                'session_id'       : f"{uid}_{day}",
                'level'            : None,
                'session_duration' : random.randint(120, 900),
                'game_version'     : '2.1.0'
            })

events = pd.DataFrame(event_rows)
events.insert(0, 'event_id', range(1, len(events) + 1))

print(f"Events table: {len(events):,} rows")
print(events['event_type'].value_counts())
print(events.head())

# ── Table 4: PURCHASES ────────────────────────────────────
print("\nGenerating purchases table...")

products = {
    'coins_small'   : 0.99,
    'coins_medium'  : 2.99,
    'coins_large'   : 4.99,
    'remove_ads'    : 1.99,
    'starter_pack'  : 3.49
}

# Only 10% of users are payers
payer_ids = users['user_id'].sample(frac=0.10, random_state=42).values

purchase_rows = []
for uid in payer_ids:
    user_install = users.loc[users['user_id'] == uid, 'install_date'].values[0]
    num_purchases = random.randint(1, 5)

    for _ in range(num_purchases):
        product  = random.choice(list(products.keys()))
        revenue  = products[product] * random.uniform(0.9, 1.1)  # slight variance
        days_after_install = random.randint(0, 30)

        purchase_rows.append({
            'user_id'            : uid,
            'purchase_timestamp' : pd.Timestamp(user_install) + timedelta(days=days_after_install),
            'product_id'         : product,
            'product_type'       : 'consumable' if 'coins' in product else 'non_consumable',
            'revenue'            : round(revenue, 2)
        })

purchases = pd.DataFrame(purchase_rows)
purchases.insert(0, 'purchase_id', range(1, len(purchases) + 1))

print(f"Purchases table: {len(purchases):,} rows")
print(f"Unique payers  : {purchases['user_id'].nunique():,}")
print(f"Total IAP revenue: ${purchases['revenue'].sum():,.2f}")
print(purchases.head())

# ── Table 5: AD REVENUE ───────────────────────────────────
print("\nGenerating ad_revenue table...")

ad_types = {
    'rewarded'     : {'cpm': 0.012, 'freq': 3},   # high value, user-initiated
    'interstitial' : {'cpm': 0.006, 'freq': 5},   # mid value, auto-shown
    'banner'       : {'cpm': 0.001, 'freq': 10},  # low value, always visible
}

# 90% of users see ads
ad_user_ids = users['user_id'].sample(frac=0.90, random_state=99).values

ad_rows = []
for uid in ad_user_ids:
    user_install = users.loc[users['user_id'] == uid, 'install_date'].values[0]
    active_days  = random.randint(1, 30)

    for day in range(active_days):
        for ad_type, params in ad_types.items():
            impressions = random.randint(0, params['freq'])
            if impressions > 0:
                ad_rows.append({
                    'user_id'         : uid,
                    'event_timestamp' : pd.Timestamp(user_install) + timedelta(days=day),
                    'ad_type'         : ad_type,
                    'impressions'     : impressions,
                    'revenue'         : round(impressions * params['cpm'] *
                                            random.uniform(0.8, 1.2), 5)
                })

ad_revenue = pd.DataFrame(ad_rows)
ad_revenue.insert(0, 'ad_event_id', range(1, len(ad_revenue) + 1))

print(f"Ad revenue table : {len(ad_revenue):,} rows")
print(f"Total ad revenue : ${ad_revenue['revenue'].sum():,.2f}")
print(f"Ad ARPU          : ${ad_revenue['revenue'].sum() / NUM_USERS:.4f}")
print(ad_revenue.head())

# ── Save All Tables ───────────────────────────────────────
print("\nSaving all tables to CSV...")

users.to_csv(f"{OUTPUT_DIR}/users.csv", index=False)
experiments.to_csv(f"{OUTPUT_DIR}/experiments.csv", index=False)
events.to_csv(f"{OUTPUT_DIR}/events.csv", index=False)
purchases.to_csv(f"{OUTPUT_DIR}/purchases.csv", index=False)
ad_revenue.to_csv(f"{OUTPUT_DIR}/ad_revenue.csv", index=False)

print("\n✅ All tables saved to data/raw/")
print(f"   users.csv         → {len(users):,} rows")
print(f"   experiments.csv   → {len(experiments):,} rows")
print(f"   events.csv        → {len(events):,} rows")
print(f"   purchases.csv     → {len(purchases):,} rows")
print(f"   ad_revenue.csv    → {len(ad_revenue):,} rows")
print("\n🎮 GamePulse dataset generation complete!")