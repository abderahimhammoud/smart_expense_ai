class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.target,
    required this.saved,
  });
  final String id, name;
  // Monetary values use centimes throughout, including progress updates.
  final int target, saved;
  bool get reached => saved >= target;
  int get remaining => reached ? 0 : target - saved;
}
