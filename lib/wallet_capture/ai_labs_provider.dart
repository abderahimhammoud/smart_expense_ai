import 'package:flutter/foundation.dart';

class AiLabsProvider extends ChangeNotifier {
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get coach => const bool.hasEnvironment('COACH')
      ? const bool.fromEnvironment('COACH')
      : _android;
  bool get coachOnline =>
      coach && const bool.fromEnvironment('COACH_ONLINE', defaultValue: true);

  bool get photoExpense =>
      _android &&
      const bool.fromEnvironment('PHOTO_EXPENSE', defaultValue: true);
  bool get photoExpenseOnline =>
      photoExpense && const bool.fromEnvironment('PHOTO_EXPENSE_ONLINE');

  bool get walletCapture =>
      _android &&
      const bool.fromEnvironment('WALLET_CAPTURE', defaultValue: true);
}
