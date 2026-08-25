# GamePulse — Business Problem & Root-Cause Diagnosis

---

### Q1: DAU went up after ad spend increased. Why might that still be bad news for the business?
**Answer:** A rise in DAU driven purely by paid acquisition is dangerous if Customer Acquisition Cost (CAC) exceeds Lifetime Value (LTV). Acquiring low-intent users via paid campaigns (e.g., Google/Meta Ads) inflates top-line DAU temporarily, but if D7/D30 retention decays rapidly, the business burns marketing capital while diluting Blended ARPU and straining server infrastructure without generating sustainable recurring revenue.

---

### Q2: D7 retention dropped. In plain English — if 100 users installed WordQuest on Monday, what does "D7 retention dropped from 20% to 12%" mean in real numbers?
**Answer:** Out of 100 players who installed WordQuest on Monday:
- Previously, **20 players** returned to play on Day 7 (next Monday).
- Now, only **12 players** return on Day 7.
- This represents a loss of **8 returning players per 100 installs** — an **8 percentage point absolute drop** and a **40% relative collapse** in player retention ($ (20-12)/20 = 40\% $).

---

### Q3: Blended ARPU dropped. You are the Head of Monetization. What is your first hypothesis about why?
**Answer:** Blended ARPU ($ \text{Blended ARPU} = \frac{\text{IAP Revenue} + \text{Ad Revenue}}{\text{Total Installs}} $) dropped due to **player mix dilution**. Scaling paid marketing channels introduced a higher proportion of casual, non-paying users who rarely make in-app purchases (IAP) and view fewer ads. 
- **Validation Approach:** Decompose Blended ARPU ($1.3965) into **IAP ARPU ($0.8656)** and **Ad ARPU ($0.5310)** across acquisition channels and player segments (Champions vs Engaged Non-Payers vs Casuals) to isolate whether payer conversion or ad yield degraded.

---

### Q4: A new onboarding was introduced at the same time DAU went up. Why does that make diagnosing the problem harder?
**Answer:** This creates a **confounding variable / selection bias challenge**. Because two macro events happened simultaneously — (1) scaling ad spend (changing cohort quality) and (2) updating the onboarding tutorial (changing early player UX) — observed shifts in retention or revenue cannot be attributed to either factor in isolation. Without isolating variables via a controlled A/B test (Control vs Treatment), product teams risk misattributing ad channel underperformance to product UX or vice-versa.

---

### Q5: If you could only look at one metric to judge whether the new onboarding is good or bad — which metric and why?
**Answer:** **D7 Cohort Retention Rate for Onboarding Completers**.
- **Why:** Onboarding's fundamental goal is to teach core game loops, drive player activation, and build long-term retention habits. Tutorial completion rate alone is insufficient because users may complete a forced tutorial but churn immediately after. D7 retention measures sustained post-onboarding engagement. 
- **WordQuest Empirical Finding:** In our controlled A/B experiment (`onboarding_v2`), Treatment users achieved **64.28% D7 retention** compared to **56.59% for Control** (+7.70 percentage point lift, $p < 0.0001$), confirming the new onboarding significantly improved early player retention.
