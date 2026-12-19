# Budget Coach (AI-30)

## Online coach

Follow the [Cloud setup](cloud.md). Sign in through Settings and enable **Coach en ligne · OpenAI** after reading the sharing notice. The server checks the session and premium flag on each request and allows ten coach questions per account per minute. The API key stays on the server. Each OpenAI request uses store=false and sends the current question and budget aggregates. Avoid sensitive details. Offline advice remains available if a request fails.

## Implementation plan

0. Inspect the MVP and establish the analysis and test baseline.
1. Implement calendar arithmetic and purchase simulation with deterministic fixtures.
2. Implement eight independent advice rules, ranking and persisted suppression.
3. Add bilingual intent matching, opt-in flags, settings and reactive state.
4. Ship the local dashboard, coach, settings and daily alert with widget coverage.
5. Optional extension for consent-gated rewriting and validated chat.
6. Document setup, limits and verification.

## Repository findings and decisions

The package is smart_expense_ai. StorageService already supports strings and classifier_service exposes normalize. There is no AI Labs provider, AI badge, recurring detector, parseExpenseText or anomaly service. Use a new opt-in settings entry and local implementations. Expense stays unchanged. Wallet capture work is untracked and separate. Observe ExpenseProvider so any accepted wallet payment uses the same path as manual additions.

BudgetProvider.limitFor supplies a default even without a saved budget. Use the explicit current month record as in infoFor. Calendar dates use their stored year, month and day. Ignore future days. Paid overrides apply only to their month and assume the payment was accounted for elsewhere.

The specified 150 MAD purchase reduces 54.545 to 45, a 17.5% reduction. To honor the explicit notRecommended example as well as the 20% rule, also discourage purchases larger than twice today's allowance. A month with no budget takes precedence over other modes.

## Offline release (phases 0–4)

Android builds include the coach by default. Other platforms can opt in with `--dart-define=COACH=true`. COACH_ONLINE defaults to true for availability. The user must explicitly enable online questions each session. With `--dart-define=COACH=false` the app creates no coach state, timers, cards or settings entries. The wallet implementation introduced AiLabsProvider during development. The coach follows its compile-time flag convention. The current-month dashboard opens the coach. Set an explicit monthly budget in Paramètres, then add fixed costs in Coach budgétaire. A checkbox overrides matching for this month only. Names are matched by normalized substring, so use specific names and avoid duplicates.

### Calculations

Use calendar components, ignoring future days. For day d in a month of D days, N = D − d + 1. With a saved limit L, earlier spending B, today's spending T and unpaid fixed costs F, the available amount A = L − B − F. The daily allowance is max(0, A) / N and today's balance subtracts T. Only displayed daily allowances are floored. Negative balances are red, below 30% is orange, otherwise green. Daily amounts reset at midnight. An exhausted allocation takes priority over last-day and empty-month messages.

With at least one transaction, project (B + T) × D / d. The predicted day of reaching the limit is ceil(L / daily rate) if in the month. The required daily cut is max(0, projection − L) / N. This extrapolates recorded spending and excludes unpaid reserves. The purchase simulator subtracts the price P from today's balance and uses max(0, A − T − P) / (N − 1) for subsequent days. No division on the last day. A purchase that exceeds available funds is discouraged. Within today's balance it is acceptable. Otherwise a drop of at least 20% or the large-purchase exception above is discouraged, and smaller drops are tight.

### Advice

| Rule | Trigger and estimated saving |
| --- | --- |
| R1 | Projection over budget. Estimate the projected excess. |
| R2 | Category rises by at least 25% and 50 MAD against the previous month through the same day. Require a positive baseline. Estimate the increase. |
| R3 | At least five purchases up to 30 MAD in one category over 14 days including today. Estimate 30% of the sum. |
| R4 | Category exceeds 40% of month-to-date spending. Estimate the excess over that share of the current total. |
| R5 | At least five purchases in a category this month. Flag the largest if 0.67448975 × (peak − median) > 3.5 × median absolute deviation. With zero deviation any peak above the median qualifies. Estimate the difference from the median. |
| R6 | Three rolling seven-day blocks with activity and at least 21 calendar days of history. Weekend daily mean exceeds 1.5 times weekday mean, including zero days. Estimate the six weekend days' excess. |
| R7 | Prior three complete days this month under their recalculated allowances, using today's unpaid reserve. Report the sum of the gaps. |
| R8 | No explicit budget. Link to settings, with zero saving assumed. |

Estimates are heuristics and can overlap. Never add them together. Implement AdviceRule in lib/coach/advice.dart, give it a stable rule ID and category, numeric evidence and named thresholds. Register it in AdviceEngine and add positive and negative cases to test/coach/advice_test.dart. Severity then estimated saving determine the first three visible tips. Dismissal lasts until next month and snooze lasts three calendar days.

### Privacy and limits

StorageService stores fixed costs, override months, suppression dates and the last alert day under coach_v1 in local preferences. Clear these from coach settings. Chat keeps ten exchanges in RAM, latest first on screen. The app listens to ExpenseProvider, including accepted wallet entries. Only a new addition crossing below zero can trigger a SnackBar, once per day. Online questions are optional. See the setup below.

### Device checks

Use fictional data. Compare a standard Android build with a coach-disabled build. Verify French labels, dark and light contrast, larger text, keyboard scrolling, edits and restart persistence. Try a manual purchase and an accepted wallet purchase crossing the daily limit on separate days. Verify no repeat after deletion and re-entry, resume across midnight, month rollover and clearing coach data without changing expenses or budgets.
