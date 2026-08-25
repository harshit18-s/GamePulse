/* GamePulse — Power BI Dashboard Interactive Logic */

// DAX Code Dictionary for Modal Inspector
const DAX_MEASURES = {
    'Executive Overview': {
        code: `// Complete Executive Measures Table (_Measures)
DAU = CALCULATE(DISTINCTCOUNT(fact_events[user_id]), fact_events[event_type] = "app_open")
MAU = CALCULATE(DISTINCTCOUNT(fact_events[user_id]), fact_events[event_type] = "app_open", DATESINPERIOD(dim_dates[full_date], MAX(dim_dates[full_date]), -30, DAY))
Stickiness % = DIVIDE([DAU], [MAU], 0) * 100
Blended ARPU = DIVIDE([Total Revenue], DISTINCTCOUNT(dim_users[user_id]), 0)`,
        desc: "Core executive KPIs calculating daily active users, 30-day rolling monthly active users, user stickiness ratio %, and blended revenue per user."
    },
    'DAU': {
        code: `DAU = 
CALCULATE(
    DISTINCTCOUNT(fact_events[user_id]),
    fact_events[event_type] = "app_open"
)`,
        desc: "Counts unique users who opened the application on a given day."
    },
    'MAU': {
        code: `MAU = 
CALCULATE(
    DISTINCTCOUNT(fact_events[user_id]),
    fact_events[event_type] = "app_open",
    DATESINPERIOD(dim_dates[full_date], MAX(dim_dates[full_date]), -30, DAY)
)`,
        desc: "Calculates the 30-day rolling unique active player count."
    },
    'Stickiness_Ratio_Pct': {
        code: `Stickiness_Ratio_Pct = 
VAR _dau = [DAU]
VAR _mau = [MAU]
RETURN
    DIVIDE(_dau, _mau, 0) * 100`,
        desc: "Measures engagement density: what percentage of monthly players play on any given day."
    },
    'Total_Revenue': {
        code: `Total_Revenue = 
COALESCE(SUM(fact_purchases[revenue]), 0) + COALESCE(SUM(fact_ad_revenue[revenue]), 0)`,
        desc: "Combines total In-App Purchase (IAP) revenue and Ad monetization revenue."
    },
    'Blended_ARPU': {
        code: `Blended_ARPU = 
DIVIDE([Total_Revenue], [Total_Installs], 0)`,
        desc: "Average Revenue Per User across all installed users (IAP + Ad revenue)."
    },
    'Payer_Conversion_Pct': {
        code: `Payer_Conversion_Pct = 
VAR _payers = DISTINCTCOUNT(fact_purchases[user_id])
VAR _totalUsers = DISTINCTCOUNT(dim_users[user_id])
RETURN
    DIVIDE(_payers, _totalUsers, 0) * 100`,
        desc: "Percentage of total users who have made at least one in-app purchase."
    },
    'Total_Installs': {
        code: `Total_Installs = 
DISTINCTCOUNT(dim_users[user_id])`,
        desc: "Count of total registered player profiles."
    },
    'D7_Retention_Pct': {
        code: `D7_Retention_Pct = 
VAR _retained = 
    CALCULATE(
        DISTINCTCOUNT(fact_events[user_id]),
        fact_events[event_type] = "app_open",
        FILTER(
            fact_events,
            VAR _install = RELATED(dim_users[install_date])
            VAR _evtDate = DATEVALUE(fact_events[event_timestamp])
            RETURN INT(_evtDate - _install) = 7
        )
    )
VAR _cohort = [Total_Installs]
RETURN
    DIVIDE(_retained, _cohort, 0) * 100`,
        desc: "Percentage of cohort users active exactly on Day 7 after installation."
    },
    'Tutorial_Completion_Pct': {
        code: `Tutorial_Completion_Pct = 
VAR _completed = CALCULATE(DISTINCTCOUNT(fact_events[user_id]), fact_events[event_type] = "tutorial_complete")
RETURN DIVIDE(_completed, [Total_Installs], 0) * 100`,
        desc: "Measures onboarding activation efficiency."
    },
    'Level_Failure_Rate_Pct': {
        code: `Level_Failure_Rate_Pct = 
VAR _failures = CALCULATE(COUNT(fact_events[event_id]), fact_events[event_type] = "level_failed")
VAR _totalAttempts = CALCULATE(COUNT(fact_events[event_id]), fact_events[event_type] IN {"level_complete", "level_failed"})
RETURN DIVIDE(_failures, _totalAttempts, 0) * 100`,
        desc: "Percentage of level play attempts resulting in failure."
    },
    'IAP_Revenue': {
        code: `IAP_Revenue = SUM(fact_purchases[revenue])`,
        desc: "Total revenue generated from consumable and non-consumable store purchases."
    },
    'Ad_Revenue': {
        code: `Ad_Revenue = SUM(fact_ad_revenue[revenue])`,
        desc: "Total ad revenue earned from rewarded, interstitial, and banner ads."
    },
    'ARPPU': {
        code: `ARPPU = DIVIDE([IAP_Revenue], DISTINCTCOUNT(fact_purchases[user_id]), 0)`,
        desc: "Average Revenue Per Paying User (monetization yield of converting players)."
    },
    'AB_D7_Retention_Lift': {
        code: `D7_Retention_Treatment = CALCULATE([D7_Retention_Pct], dim_experiments[variant] = "Treatment")
D7_Retention_Control = CALCULATE([D7_Retention_Pct], dim_experiments[variant] = "Control")
D7_Retention_Lift_Pct = [D7_Retention_Treatment] - [D7_Retention_Control]`,
        desc: "Absolute percentage point lift in D7 retention comparing Onboarding v2 against Control."
    },
    'Control_D7_Retention_Pct': {
        code: `Control_D7_Retention_Pct = 
CALCULATE(
    [D7_Retention_Pct],
    dim_experiments[variant] = "Control"
)`,
        desc: "Day 7 retention rate for players in the Control onboarding group (56.59%)."
    },
    'Treatment_D7_Retention_Pct': {
        code: `Treatment_D7_Retention_Pct = 
CALCULATE(
    [D7_Retention_Pct],
    dim_experiments[variant] = "Treatment"
)`,
        desc: "Day 7 retention rate for players in the Treatment onboarding group (64.28%)."
    },
    'Player_Segment': {
        code: `Player_Segment = 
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
    )`,
        desc: "Calculated column categorizing player profiles into RFM behavioral segments."
    },
    'Channel_Quality': {
        code: `Channel_Quality = 
VAR _ret = [D7_Retention_Pct]
VAR _arpu = [Blended_ARPU]
RETURN
    SWITCH(
        TRUE(),
        _ret >= 58.5 && _arpu >= 1.45, "High Value (Tier 1)",
        _ret >= 58.0 && _arpu >= 1.40, "High Retention / Mid ARPU",
        "Volume Channel"
    )`,
        desc: "Categorizes acquisition channels into strategic value tiers based on retention and ARPU."
    }
};

// Channel Data Table
const CHANNEL_DATA = [
    { channel: 'Google Ads', installs: 22540, share: 30.05, d1: 93.80, d7: 58.74, arpu: 1.4820, quality: 'High Value' },
    { channel: 'Meta Ads', installs: 18805, share: 25.07, d1: 93.71, d7: 58.11, arpu: 1.3410, quality: 'High Volume / Mid ARPU' },
    { channel: 'Organic', installs: 14962, share: 19.95, d1: 93.78, d7: 58.22, arpu: 1.4150, quality: 'High ROI Organic' },
    { channel: 'Influencer', installs: 11134, share: 14.85, d1: 93.92, d7: 58.34, arpu: 1.3980, quality: 'Engaged Cohort' },
    { channel: 'ASO', installs: 7559, share: 10.08, d1: 93.86, d7: 58.47, arpu: 1.4280, quality: 'High Conversion' }
];

// Initialize Charts & Dropdowns on Load
document.addEventListener('DOMContentLoaded', () => {
    initCharts();
    populateChannelTable(CHANNEL_DATA);
    populateDaxSelect();
});

// Populate DAX Select Dropdown Options
function populateDaxSelect() {
    const select = document.getElementById('daxMeasureSelect');
    if (!select) return;
    select.innerHTML = '';
    Object.keys(DAX_MEASURES).forEach(key => {
        const opt = document.createElement('option');
        opt.value = key;
        opt.innerText = key.replace(/_/g, ' ');
        select.appendChild(opt);
    });
}

// Page Navigation
function switchPage(pageId, evt) {
    document.querySelectorAll('.pbi-page').forEach(page => page.classList.remove('active'));
    document.querySelectorAll('.tab-btn').forEach(btn => btn.classList.remove('active'));
    
    const targetPage = document.getElementById(pageId);
    if (targetPage) targetPage.classList.add('active');

    if (evt && evt.currentTarget) {
        evt.currentTarget.classList.add('active');
    } else if (typeof event !== 'undefined' && event && event.target) {
        event.target.classList.add('active');
    }
}

// Channel Slicer Filter
function filterChannel(channelKey, el) {
    document.querySelectorAll('.slicer-chip').forEach(c => c.classList.remove('active'));
    if (el) el.classList.add('active');

    if (channelKey === 'ALL') {
        populateChannelTable(CHANNEL_DATA);
    } else {
        const filtered = CHANNEL_DATA.filter(c => c.channel.replace(' ', '_') === channelKey);
        populateChannelTable(filtered);
    }
}

function populateChannelTable(data) {
    const tbody = document.getElementById('channelTableBody');
    if (!tbody) return;
    tbody.innerHTML = '';
    data.forEach(row => {
        const tr = document.createElement('tr');
        tr.innerHTML = `
            <td><strong>${row.channel}</strong></td>
            <td>${row.installs.toLocaleString()}</td>
            <td>${row.share.toFixed(2)}%</td>
            <td>${row.d1.toFixed(2)}%</td>
            <td>${row.d7.toFixed(2)}%</td>
            <td>$${row.arpu.toFixed(4)}</td>
            <td><span class="badge champion">${row.quality}</span></td>
        `;
        tbody.appendChild(tr);
    });
}

// Chart Initializations
function initCharts() {
    Chart.defaults.color = '#C8C6C4';
    Chart.defaults.font.family = "'Segoe UI', sans-serif";

    // 1. MAU / DAU Growth Line Chart
    new Chart(document.getElementById('mauDauChart'), {
        type: 'line',
        data: {
            labels: ['2024-01', '2024-02', '2024-03', '2024-04'],
            datasets: [
                {
                    label: 'MAU (Monthly Active)',
                    data: [25392, 43396, 45388, 19708],
                    borderColor: '#F2C811',
                    backgroundColor: 'rgba(242, 200, 17, 0.1)',
                    fill: true,
                    tension: 0.3
                },
                {
                    label: 'Avg DAU (Daily Active)',
                    data: [6947, 9893, 9968, 3039],
                    borderColor: '#00B7C3',
                    backgroundColor: 'transparent',
                    borderDash: [5, 5],
                    tension: 0.3
                }
            ]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { position: 'top' } },
            scales: {
                y: { grid: { color: '#323130' } },
                x: { grid: { color: '#323130' } }
            }
        }
    });

    // 2. Stickiness Ratio Chart
    new Chart(document.getElementById('stickinessChart'), {
        type: 'bar',
        data: {
            labels: ['2024-01', '2024-02', '2024-03', '2024-04'],
            datasets: [{
                label: 'Stickiness % (DAU/MAU)',
                data: [27.36, 22.80, 21.96, 15.42],
                backgroundColor: ['#107C41', '#00B7C3', '#F2C811', '#E74C3C'],
                borderRadius: 4
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: {
                y: { max: 35, grid: { color: '#323130' } },
                x: { grid: { display: false } }
            }
        }
    });

    // 3. Channel Installs Chart
    new Chart(document.getElementById('channelInstallsChart'), {
        type: 'bar',
        data: {
            labels: ['Google Ads', 'Meta Ads', 'Organic', 'Influencer', 'ASO'],
            datasets: [{
                label: 'Installs',
                data: [22540, 18805, 14962, 11134, 7559],
                backgroundColor: '#118DFF',
                borderRadius: 4
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            indexAxis: 'y',
            plugins: { legend: { display: false } },
            scales: { x: { grid: { color: '#323130' } } }
        }
    });

    // 4. Channel Retention Chart
    new Chart(document.getElementById('channelRetentionChart'), {
        type: 'bar',
        data: {
            labels: ['Google Ads', 'ASO', 'Influencer', 'Organic', 'Meta Ads'],
            datasets: [{
                label: 'D7 Retention %',
                data: [58.74, 58.47, 58.34, 58.22, 58.11],
                backgroundColor: '#00B7C3',
                borderRadius: 4
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: { y: { min: 50, max: 65, grid: { color: '#323130' } } }
        }
    });

    // 5. Onboarding Funnel Chart
    new Chart(document.getElementById('funnelChart'), {
        type: 'bar',
        data: {
            labels: ['Install (100%)', 'Tutorial Start (100%)', 'Tutorial Complete (63.1%)', 'Level 5 Complete (20.6%)', 'Level 10 Complete (0.6%)'],
            datasets: [{
                label: 'Users Reached',
                data: [75000, 75000, 47321, 15444, 443],
                backgroundColor: ['#118DFF', '#00B7C3', '#F2C811', '#B146C2', '#E74C3C'],
                borderRadius: 4
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            indexAxis: 'y',
            plugins: { legend: { display: false } },
            scales: { x: { grid: { color: '#323130' } } }
        }
    });

    // 6. Level Failure Rate Heatmap Chart
    new Chart(document.getElementById('levelFrictionChart'), {
        type: 'bar',
        data: {
            labels: ['L1', 'L2', 'L3', 'L4', 'L5', 'L6', 'L7', 'L8 (⚠️)', 'L9 (⚠️)', 'L10 (⚠️)', 'L11', 'L12', 'L13', 'L14', 'L15'],
            datasets: [{
                label: 'Failure Rate %',
                data: [19.79, 19.96, 20.03, 20.28, 20.25, 19.84, 20.19, 64.99, 64.09, 64.33, 20.09, 21.47, 15.11, 19.92, 21.69],
                backgroundColor: [
                    '#00B7C3','#00B7C3','#00B7C3','#00B7C3','#00B7C3','#00B7C3','#00B7C3',
                    '#E74C3C','#E74C3C','#E74C3C',
                    '#00B7C3','#00B7C3','#00B7C3','#00B7C3','#00B7C3'
                ],
                borderRadius: 4
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: { y: { max: 80, grid: { color: '#323130' } } }
        }
    });

    // 7. Monetization Mix Doughnut Chart
    new Chart(document.getElementById('monetizationMixChart'), {
        type: 'doughnut',
        data: {
            labels: ['In-App Purchases (62.0%)', 'Ad Revenue (38.0%)'],
            datasets: [{
                data: [64917.65, 39822.08],
                backgroundColor: ['#F2C811', '#00B7C3'],
                borderWidth: 0
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { position: 'right' } }
        }
    });

    // 8. A/B Test Variant Comparison Chart
    new Chart(document.getElementById('abTestChart'), {
        type: 'bar',
        data: {
            labels: ['Control (Old Onboarding)', 'Treatment (Onboarding v2)'],
            datasets: [{
                label: 'D7 Retention Rate %',
                data: [56.5882, 64.2839],
                backgroundColor: ['#118DFF', '#52D88A'],
                borderRadius: 6
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: { y: { min: 40, max: 75, grid: { color: '#323130' } } }
        }
    });

    // 9. Player Segment Share Pie Chart
    new Chart(document.getElementById('segmentPieChart'), {
        type: 'pie',
        data: {
            labels: ['At-Risk (57.1%)', 'Engaged Non-Payer (33.8%)', 'Casual / Other (6.0%)', 'Champion (3.05%)'],
            datasets: [{
                data: [42855, 25352, 4507, 2286],
                backgroundColor: ['#E74C3C', '#00B7C3', '#8A8886', '#F2C811'],
                borderWidth: 0
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { position: 'bottom' } }
        }
    });

    // 10. Segment ARPU Comparison Bar Chart
    new Chart(document.getElementById('segmentArpuChart'), {
        type: 'bar',
        data: {
            labels: ['Champions (Whales)', 'Casual / Other', 'At-Risk Players', 'Engaged Non-Payers'],
            datasets: [{
                label: 'Avg Revenue / User ($)',
                data: [317.55, 56.54, 30.91, 0.45],
                backgroundColor: ['#F2C811', '#8A8886', '#E74C3C', '#00B7C3'],
                borderRadius: 4
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: { y: { type: 'logarithmic', grid: { color: '#323130' } } }
        }
    });
}

// DAX Modal Inspector Functions
function openDaxModal(measureName) {
    const data = DAX_MEASURES[measureName] || {
        code: `// DAX Measure: [${measureName}]\n${measureName} = [Calculation Expression]`,
        desc: "Custom VertiPaq DAX Measure calculation."
    };

    const titleEl = document.getElementById('daxModalTitle');
    const codeEl = document.getElementById('daxCodeSnippet');
    const descEl = document.getElementById('daxExplanation');
    const selectEl = document.getElementById('daxMeasureSelect');

    if (titleEl) titleEl.innerText = `DAX Inspector — ${measureName.replace(/_/g, ' ')}`;
    if (codeEl) codeEl.innerText = data.code;
    if (descEl) descEl.innerText = data.desc;
    if (selectEl && selectEl.value !== measureName) selectEl.value = measureName;

    const modal = document.getElementById('daxModal');
    if (modal) modal.classList.add('active');
}

function closeDaxModal(e) {
    const modal = document.getElementById('daxModal');
    if (modal) modal.classList.remove('active');
}

function copyDaxCode() {
    const codeEl = document.getElementById('daxCodeSnippet');
    if (!codeEl) return;

    navigator.clipboard.writeText(codeEl.innerText).then(() => {
        showToast("DAX Code Copied to Clipboard! 📋");
    }).catch(err => {
        console.error("Clipboard copy failed: ", err);
    });
}

function showToast(message) {
    const toast = document.getElementById('toastNotification');
    if (!toast) return;
    toast.innerText = message;
    toast.classList.add('show');
    setTimeout(() => {
        toast.classList.remove('show');
    }, 2500);
}
