# Wallet capture

## Plan and assumptions

0. Record the existing interfaces and baseline checks.
1. Parse fictional notifications with local templates and typed models.
2. Connect a serialized import and review pipeline to Provider and local storage.
3. Gate the French screens, lifecycle sync and list badge on Android.
4. Add the Kotlin listener, temporary queue and platform channel.
5. Verify the build, document consent, device checks and limitations.

The package is smart_expense_ai and the Android namespace is com.example.smart_expense_ai.
There is no AiLabsProvider, AiBadge or parseExpenseText. Add a configurable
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

## Setup

Build Android with `flutter run`. The settings entry is available by default. A full rebuild
with `--dart-define=WALLET_CAPTURE=false` hides the tile and disables the listener and channel.
Before switching back, pause capture, clear the data and revoke notification
access if you no longer need it. Reinstalling over an existing app can retain preferences.

In Paramètres → Capture des paiements Wallet, read the explanation before opening
the Android notification access screen. Grant access to FinFloussi only on a
trusted test device. Return and enable capture. Access and activation are separate.
If Android 13+ blocks a sideloaded app, check the source and read
[Android's restricted settings guidance](https://support.google.com/android/answer/12623953).
Some OEMs restrict background work. Inspect battery optimization if the listener
stays disconnected. Reopening the capture page refreshes its state.

## Privacy and storage

Android grants the [listener](https://developer.android.com/reference/android/service/notification/NotificationListenerService)
broad access. Normal processing checks package names before extras. Ongoing
notifications and group summaries are skipped. No SMS, wallet API, analytics or
network calls are added. Only debug builds additionally accept com.android.shell.
The optional learning session is the exception to filtering. Start it explicitly
on your own test device. All apps can appear. Do not use real data or take
screenshots. The last 30 previews live in memory for up to five minutes, cleared
on stop or backgrounding. Use the button beside a trusted package or enter its
exact identifier manually, then check its box. Disable unneeded sources.

The Android queue uses private SharedPreferences excluded from Android backup.
It is not encrypted by this feature. The queue holds up to 500 raw entries,
pruned on access at seven days. No background timer deletes idle preferences.
Flutter drains and clears the queue under the same lock at launch, on resume,
every ten seconds on the capture page, or on manual sync. Parsed metadata in
wallet_capture_v1 is capped at 500 events and pruned after 30 days on sync.
Normal app preferences and created expenses still follow the MVP backup policy.
Clearing capture data forgets the queue, previews and metadata, not settings or
created expenses. Ordinary expense persistence and capture metadata are separate
writes. A crash between draining and saving can lose an import.

## Review and templates

The key is a digest of Android's key plus notification time and source. Replays
are skipped. Matching amounts within one cent and ten minutes are possible
duplicates, including legitimate repeat purchases. Review them before accepting.
Rates are local illustrative MAD estimates. Edit them before accepting a foreign
payment. Refunds and withdrawals are never auto-added. Accepting creates a
positive expense. Reject a refund if that representation would distort totals.
Undo removes an automatic expense. Clearing metadata cannot undo prior expenses.

Add a WalletTemplate in lib/wallet_capture/wallet_templates.dart with a stable
ID and named amount, currency and merchant groups. Use a narrow action or card
prefix and add fictional positive and negative examples in
test/fixtures/wallet_notifications.dart. Unknown text is ignored. Run
`flutter test test/wallet_parser_test.dart`. Do not paste actual notifications.

## Manual checks

1. Install the opt-in debug build. Check that capture starts disabled and that
   denying access leaves the switch disabled. Grant access and activate capture.
2. Confirm candidate package names with learning and fictional notifications
   only. Stop the session and verify no previews remain. Repeat with a timeout.
3. Verify the command format via `adb shell cmd notification help` and
   `adb shell cmd notification post --help`. In PowerShell run

   ```powershell
   adb shell 'cmd notification post -S bigtext -t "Wallet" tag1 "Paid 25.00 MAD to Marjane"'
   ```

4. Synchronize. Check one expense, a Wallet chip and the unreviewed indicator.
   Verify, then repeat with a different tag and same amount to test duplicates.
   Try foreign payments, refunds, disabled auto-add, draft cancellation and undo.
5. Swipe the UI away, verify the listener remains connected and post a different
   amount with a new tag. Reopen and verify import. A settings force-stop can
   disable delivery until the next launch. Also test process recreation after
   enqueueing but before draining.
6. Revoke access, pause, clear, and check that existing expenses survive.
   Verify a release build ignores shell and an ordinary build hides the feature.
   Validate package names and actual formats with a controlled wallet test setup.
