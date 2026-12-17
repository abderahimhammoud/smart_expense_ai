# Budget Coach (AI-30)

## Online coach

For the Android debug build, connect one phone over USB with debugging enabled. Run `.\server\start.cmd` from the project root on Windows with Node.js 22+ installed. Enter a fresh OpenAI API key at the hidden prompt. Keep the terminal open. On the phone open **Coach → Coach en ligne · OpenAI**, read the sharing notice and enter the eight-digit code printed by the server. Ask a question in the Questions section. Stop the service with Ctrl+C. Restart the launcher after disconnecting USB. Each server restart changes the pairing code.

The service listens only on 127.0.0.1:8787 and uses ADB reverse. The phone stores the pairing code in memory. No API key belongs in the app, Git, or Dart defines. The service calls the OpenAI Responses API with GPT-5 mini and store=false. On a model_not_found 404, it tries GPT-5.4 nano and GPT-5 nano and remembers the first successful model until restart. Other HTTP errors do not trigger another request. Restart the launcher after server changes and pair again with the new code. API usage can incur charges. Each request is independent and contains only the typed question, monthly limit, spend totals, remaining fixed costs, balances, days left, projection and predefined category totals. Do not include sensitive details in questions. The service does not log request bodies. The coach cannot change expenses or budgets. Offline advice remains available when requests fail.

For standalone use, host the service behind an authenticated HTTPS gateway with per-user access controls and quotas. Configure the full endpoint with `--dart-define=COACH_URL=https://your-host.example/coach`. The local pairing launcher is for personal testing only. Release builds have no default server. Disable the integration with `--dart-define=COACH_ONLINE=false`.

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
