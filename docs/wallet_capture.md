# Wallet capture

## Plan and assumptions

0. Record the existing interfaces and baseline checks.
1. Parse fictional notifications with local templates and typed models.
2. Connect a serialized import and review pipeline to Provider and local storage.
3. Gate the French screens, lifecycle sync and list badge on Android.
4. Add the Kotlin listener, temporary queue and platform channel.
5. Verify the build, document consent, device checks and limitations.

The package is smart_expense_ai and the Android namespace is com.example.smart_expense_ai.
There is no AiLabsProvider, AiBadge or parseExpenseText. Add a default-off
WALLET_CAPTURE Dart build flag through a small provider, a local rules badge
and ignore unknown formats. Keep Expense unchanged. ExpenseTile needs an optional
badge. Routes.form currently updates an existing ID for any prefilled expense.
Use a draft-only form result for inbox edits so cancellation never creates a row.
StorageService uses SharedPreferences. ExpenseProvider saves asynchronously.

Google and Samsung package names are candidates. Confirm them on a test phone.
Notification access is broad. Filter sources before reading content except for
explicit, foreground-only learning. Only the bounded native queue may hold raw
wallet notifications on disk, until drain or expiry. Flutter retains parsed fields.
Use fictional data only. Rates are illustrative and never fetched. Refunds and
withdrawals require a decision because the MVP only represents positive expenses.
