# GamePulse — Power BI Data Modeling & DAX Measure Architecture Guide

This document serves as the complete technical blueprint for building the **GamePulse Power BI Analytics Solution**. It details the Star-Schema Data Model, table relationships, DAX measure codebase, calculated columns, and visual layout specifications for all Power BI report pages.

---

## 1. Power BI Data Model Architecture (Star Schema)

The dataset is structured as a normalized **Star Schema** to optimize Power BI DAX engine performance (VertiPaq storage engine) and ensure fast calculation response times.

```mermaid
erDiagram
    dim_users ||--o{ fact_events : "1-to-Many (user_id)"
    dim_users ||--o{ fact_purchases : "1-to-Many (user_id)"
    dim_users ||--o{ fact_ad_revenue : "1-to-Many (user_id)"
    dim_users ||--o{ dim_experiments : "1-to-1/Many (user_id)"
    dim_dates ||--o{ fact_events : "1-to-Many (date_key)"
    dim_dates ||--o{ fact_purchases : "1-to-Many (date_key)"
    dim_dates ||--o{ fact_ad_revenue : "1-to-Many (date_key)"
    dim_levels ||--o{ fact_events : "1-to-Many (level_id)"

    dim_users {
        int user_id PK
        date install_date
        string acquisition_channel
        string country
        string device_os
        string cohort_month
        int install_date_key FK
    }

    dim_dates {
        int date_key PK
        date full_date
        int year
        int month
        string month_name
        string month_year
        string quarter
        int week_of_year
        string day_of_week
    }

    dim_levels {
        int level_id PK
        int level_number
        string level_name
        string difficulty_tier
    }

    dim_experiments {
        int user_id FK
        string experiment_name
        string variant
        date assignment_date
    }

    fact_events {
        int event_id PK
        int user_id FK
        int date_key FK
        datetime event_timestamp
        string event_type
        int level FK
        string session_id
        int duration_seconds
    }

    fact_purchases {
        int purchase_id PK
        int user_id FK
        int date_key FK
        datetime purchase_timestamp
        string item_id
        string item_category
        decimal revenue
    }

    fact_ad_revenue {
        int ad_id PK
        int user_id FK
        int date_key FK
        datetime ad_timestamp
        string ad_type
        int impressions
        decimal revenue
    }
```

### Relationship Cardinality & Cross-Filter Settings
| Left Table (Dimension) | Right Table (Fact) | Primary Key -> Foreign Key | Cardinality | Cross-Filter Direction |
| :--- | :--- | :--- | :--- | :--- |
| `dim_users` | `fact_events` | `user_id` -> `user_id` | 1 to Many | Single (`dim_users` filters `fact_events`) |
| `dim_users` | `fact_purchases` | `user_id` -> `user_id` | 1 to Many | Single (`dim_users` filters `fact_purchases`) |
| `dim_users` | `fact_ad_revenue` | `user_id` -> `user_id` | 1 to Many | Single (`dim_users` filters `fact_ad_revenue`) |
| `dim_users` | `dim_experiments` | `user_id` -> `user_id` | 1 to 1 | Single (`dim_users` filters `dim_experiments`) |
| `dim_dates` | `fact_events` | `date_key` -> `date_key` | 1 to Many | Single (`dim_dates` filters `fact_events`) |
| `dim_dates` | `fact_purchases` | `date_key` -> `date_key` | 1 to Many | Single (`dim_dates` filters `fact_purchases`) |
| `dim_dates` | `fact_ad_revenue` | `date_key` -> `date_key` | 1 to Many | Single (`dim_dates` filters `fact_ad_revenue`) |
| `dim_levels` | `fact_events` | `level_id` -> `level` | 1 to Many | Single (`dim_levels` filters `fact_events`) |

---

## 2. Complete DAX Measure Library

Below is the production DAX measure codebase for Power BI. Copy-paste these DAX formulas into your Power BI `.pbix` model measure table (`_Measures`).

### A. Core Gaming Activity KPIs (DAU, MAU, Stickiness)

```dax
// 1. Daily Active Users (DAU)
DAU = 
CALCULATE(
    DISTINCTCOUNT(fact_events[user_id]),
    fact_events[event_type] = "app_open"
)

// 2. Monthly Active Users (MAU - 30-Day Rolling Window)
MAU = 
CALCULATE(
    DISTINCTCOUNT(fact_events[user_id]),
    fact_events[event_type] = "app_open",
    DATESINPERIOD(
        dim_dates[full_date],
        MAX(dim_dates[full_date]),
        -30,
        DAY
    )
)

// 3. Stickiness Ratio (DAU / MAU %)
Stickiness_Ratio_Pct = 
VAR _dau = [DAU]
VAR _mau = [MAU]
RETURN
    DIVIDE(_dau, _mau, 0) * 100

// 4. Total Installs (User Count)
Total_Installs = 
DISTINCTCOUNT(dim_users[user_id])
```

---

### B. Cohort Retention DAX Measures (D1, D7, D30)

```dax
// 1. Day 1 Retained Users
Retained_D1_Users = 
CALCULATE(
    DISTINCTCOUNT(fact_events[user_id]),
    fact_events[event_type] = "app_open",
    FILTER(
        fact_events,
        VAR _installDate = RELATED(dim_users[install_date])
        VAR _eventDate = DATEVALUE(fact_events[event_timestamp])
        RETURN INT(_eventDate - _installDate) = 1
    )
)

// 2. Day 7 Retained Users
Retained_D7_Users = 
CALCULATE(
    DISTINCTCOUNT(fact_events[user_id]),
    fact_events[event_type] = "app_open",
    FILTER(
        fact_events,
        VAR _installDate = RELATED(dim_users[install_date])
        VAR _eventDate = DATEVALUE(fact_events[event_timestamp])
        RETURN INT(_eventDate - _installDate) = 7
    )
)

// 3. Day 7 Retention Rate %
D7_Retention_Pct = 
VAR _retained = [Retained_D7_Users]
VAR _totalCohort = [Total_Installs]
RETURN
    DIVIDE(_retained, _totalCohort, 0) * 100

// 4. Day 30 Retention Rate %
D30_Retention_Pct = 
VAR _retained = 
    CALCULATE(
        DISTINCTCOUNT(fact_events[user_id]),
        fact_events[event_type] = "app_open",
        FILTER(
            fact_events,
            VAR _installDate = RELATED(dim_users[install_date])
            VAR _eventDate = DATEVALUE(fact_events[event_timestamp])
            RETURN INT(_eventDate - _installDate) = 30
        )
    )
VAR _totalCohort = [Total_Installs]
RETURN
    DIVIDE(_retained, _totalCohort, 0) * 100
```

---

### C. Monetization & ARPU / ARPPU Measures

```dax
// 1. In-App Purchase (IAP) Revenue
IAP_Revenue = 
SUM(fact_purchases[revenue])

// 2. Ad Revenue
Ad_Revenue = 
SUM(fact_ad_revenue[revenue])

// 3. Blended Total Revenue
Total_Revenue = 
COALESCE([IAP_Revenue], 0) + COALESCE([Ad_Revenue], 0)

// 4. Blended ARPU (Average Revenue Per User)
Blended_ARPU = 
DIVIDE([Total_Revenue], [Total_Installs], 0)

// 5. IAP ARPU
IAP_ARPU = 
DIVIDE([IAP_Revenue], [Total_Installs], 0)

// 6. Ad ARPU
Ad_ARPU = 
DIVIDE([Ad_Revenue], [Total_Installs], 0)

// 7. Unique Payers Count
Unique_Payers = 
DISTINCTCOUNT(fact_purchases[user_id])

// 8. Payer Conversion Rate %
Payer_Conversion_Pct = 
DIVIDE([Unique_Payers], [Total_Installs], 0) * 100

// 9. ARPPU (Average Revenue Per Paying User)
ARPPU = 
DIVIDE([IAP_Revenue], [Unique_Payers], 0)
```

---

### D. Funnel & Level Friction DAX Measures

```dax
// 1. Tutorial Completion Rate %
Tutorial_Completion_Pct = 
VAR _completed = 
    CALCULATE(
        DISTINCTCOUNT(fact_events[user_id]),
        fact_events[event_type] = "tutorial_complete"
    )
RETURN
    DIVIDE(_completed, [Total_Installs], 0) * 100

// 2. Level Failure Rate % (Dynamic by Level Slicer)
Level_Failure_Rate_Pct = 
VAR _failures = 
    CALCULATE(
        COUNT(fact_events[event_id]),
        fact_events[event_type] = "level_failed"
    )
VAR _totalAttempts = 
    CALCULATE(
        COUNT(fact_events[event_id]),
        fact_events[event_type] IN {"level_complete", "level_failed"}
    )
RETURN
    DIVIDE(_failures, _totalAttempts, 0) * 100

// 3. High Friction Alert Label
Friction_Status = 
IF(
    [Level_Failure_Rate_Pct] >= 50,
    "HIGH FRICTION BOTTLENECK ⚠️",
    "Normal"
)
```

---

### E. A/B Testing & Player Segment DAX Measures

```dax
// 1. Control Group D7 Retention %
Control_D7_Retention_Pct = 
CALCULATE(
    [D7_Retention_Pct],
    dim_experiments[variant] = "Control"
)

// 2. Treatment Group D7 Retention %
Treatment_D7_Retention_Pct = 
CALCULATE(
    [D7_Retention_Pct],
    dim_experiments[variant] = "Treatment"
)

// 3. Onboarding D7 Retention Absolute Lift
D7_Retention_Lift_Pct = 
[Treatment_D7_Retention_Pct] - [Control_D7_Retention_Pct]
```

### Calculated Column: Player Segment Classification (`dim_users`)

```dax
Player_Segment = 
VAR _uid = dim_users[user_id]
VAR _iapRev = CALCULATE(SUM(fact_purchases[revenue]), fact_purchases[user_id] = _uid)
VAR _adRev = CALCULATE(SUM(fact_ad_revenue[revenue]), fact_ad_revenue[user_id] = _uid)
VAR _totalRev = COALESCE(_iapRev, 0) + COALESCE(_adRev, 0)
VAR _activeDays = CALCULATE(DISTINCTCOUNT(fact_events[date_key]), fact_events[user_id] = _uid)

RETURN
    SWITCH(
        TRUE(),
        _totalRev >= 100, "Champion (Whale)",
        _activeDays >= 10 && _totalRev <= 1, "Engaged Non-Payer",
        _activeDays < 5 && _totalRev == 0, "At-Risk / Churned",
        "Casual Player"
    )
```

---

## 3. Power BI Report Page Layout Specifications

### Page 1: Executive KPI Overview
- **Header Ribbon**: GamePulse WordQuest Executive Summary, Date Slicer.
- **Top Metric Cards**: DAU (9,968), MAU (45.3k), Stickiness % (21.96%), Total Revenue ($104.7k), Blended ARPU ($1.40), Payer Conversion % (10.0%).
- **Visual 1 (Area Chart)**: Monthly DAU & MAU trend over time (Jan - Apr 2024).
- **Visual 2 (Column Chart)**: Stickiness ratio % decline.
- **Visual 3 (Donut Chart)**: Revenue Breakdown (IAP $64.9k / 62% vs Ad $39.8k / 38%).

### Page 2: Acquisition & Retention Quality Matrix
- **Slicers**: Acquisition Channel (`Google_Ads`, `Meta_Ads`, `Organic`, `Influencer`, `ASO`), Country.
- **Visual 1 (Matrix / Heatmap)**: D1, D7, D14, D30 Retention % by Channel & Cohort Month.
- **Visual 2 (Scatter Plot)**: Channel Quality Quadrant (X-axis: Installs Volume, Y-axis: Blended ARPU, Size: D7 Retention %).

### Page 3: Onboarding & Level Friction Funnel
- **Visual 1 (Funnel Chart)**: Install (75k) -> Tutorial Start (75k) -> Tutorial Complete (47.3k) -> Level 5 Complete (15.4k) -> Level 10 Complete (443).
- **Visual 2 (Clustered Column & Line)**: Level 1-15 Failure Rates highlighting Level 8 (64.99%), Level 9 (64.09%), Level 10 (64.33%) Friction Churn Wall.

### Page 4: Monetization & Player LTV Breakdown
- **Visual 1 (Stacked Bar Chart)**: Revenue mix by acquisition channel and device OS (Android vs iOS).
- **Visual 2 (Table Visual)**: Product Item Performance (`coins_small`, `coins_medium`, `coins_large`, `remove_ads`, `starter_pack`) by revenue and purchaser count.
- **Visual 3 (KPI Card)**: ARPPU ($8.66 per paying user).

### Page 5: Onboarding A/B Experiment Teardown
- **Visual 1 (Card Pair)**: Control D7 Retention (56.59%) vs Treatment D7 Retention (64.28%).
- **Visual 2 (Gauge Visual)**: Retention Lift (+7.70% points vs Target +5.0%).
- **Visual 3 (Clustered Bar Chart)**: Tutorial Completion Rate & Level 5 Conversion by Variant.

### Page 6: Player Segmentation RFM Matrix
- **Visual 1 (Treemap / Pie Chart)**: Segment user share (At-Risk 57.1%, Engaged Non-Payer 33.8%, Champion 3.05%).
- **Visual 2 (Bar Chart)**: Average Revenue Per User by Segment (Champions: $317.55/user vs Engaged Non-Payers: $0.45/user).
