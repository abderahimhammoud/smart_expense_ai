import 'package:flutter/foundation.dart';

class AiLabsProvider extends ChangeNotifier {
  bool get walletCapture =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      const bool.fromEnvironment('WALLET_CAPTURE');
}
