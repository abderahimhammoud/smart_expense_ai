import 'package:flutter/foundation.dart';

class AiLabsProvider extends ChangeNotifier {
  bool get photoExpense =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      const bool.fromEnvironment('PHOTO_EXPENSE');
  bool get photoExpenseOnline =>
      photoExpense && const bool.fromEnvironment('PHOTO_EXPENSE_ONLINE');

  bool get walletCapture =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      const bool.fromEnvironment('WALLET_CAPTURE');
}
