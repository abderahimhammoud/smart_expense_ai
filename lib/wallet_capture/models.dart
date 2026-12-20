class RawNotification {
  const RawNotification({
    required this.key,
    required this.package,
    required this.postTimeMs,
    this.title = '',
    this.text = '',
    this.bigText = '',
  });
  final String key, package, title, text, bigText;
  final int postTimeMs;
  factory RawNotification.fromMap(Map<Object?, Object?> m) => RawNotification(
    key: m['key'] as String,
    package: m['package'] as String,
    postTimeMs: m['postTimeMs'] as int,
    title: m['title'] as String? ?? '',
    text: m['text'] as String? ?? '',
    bigText: m['bigText'] as String? ?? '',
  );
}

enum PaymentEventType { payment, refund, withdrawal }

enum CaptureStatus { autoAdded, pendingReview, accepted, rejected, duplicate }

class PaymentEvent {
  const PaymentEvent({
    required this.eventKey,
    required this.type,
    required this.amount,
    required this.currency,
    required this.merchant,
    required this.time,
    required this.sourcePackage,
    required this.templateId,
  });
  final String eventKey, currency, merchant, sourcePackage, templateId;
  final PaymentEventType type;
  final double amount;
  final DateTime time;
  Map<String, dynamic> toJson() => {
    'key': eventKey,
    'currency': currency,
    'merchant': merchant,
    'package': sourcePackage,
    'template': templateId,
    'type': type.name,
    'amount': amount,
    'time': time.millisecondsSinceEpoch,
  };
  factory PaymentEvent.fromJson(Map<String, dynamic> m) => PaymentEvent(
    eventKey: m['key'],
    type: PaymentEventType.values.byName(m['type']),
    amount: (m['amount'] as num).toDouble(),
    currency: m['currency'],
    merchant: m['merchant'],
    time: DateTime.fromMillisecondsSinceEpoch(m['time']),
    sourcePackage: m['package'],
    templateId: m['template'],
  );
}

class CapturedPayment {
  const CapturedPayment(
    this.event,
    this.status,
    this.capturedAt, {
    this.expenseId,
    this.reviewed = false,
  });
  String get eventKey => event.eventKey;
  final PaymentEvent event;
  final CaptureStatus status;
  final DateTime capturedAt;
  final String? expenseId;
  final bool reviewed;
  Map<String, dynamic> toJson() => {
    'event': event.toJson(),
    'status': status.name,
    'at': capturedAt.millisecondsSinceEpoch,
    'id': expenseId,
    'reviewed': reviewed,
  };
  factory CapturedPayment.fromJson(Map<String, dynamic> m) => CapturedPayment(
    PaymentEvent.fromJson(m['event']),
    CaptureStatus.values.byName(m['status']),
    DateTime.fromMillisecondsSinceEpoch(m['at']),
    expenseId: m['id'],
    reviewed: m['reviewed'],
  );
}
