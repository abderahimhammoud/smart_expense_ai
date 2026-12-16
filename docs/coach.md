# Budget Coach (AI-30)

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
