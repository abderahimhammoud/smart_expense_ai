/// Estime le total mensuel en multipliant la moyenne journalière, jour
/// actuel inclus, par le nombre de jours du mois. Un mois clos garde son total.
/// Renvoie null pour un mois vide ou futur et pour des données invalides.
double? projectedEndOfMonth({
  required double spent,
  required DateTime today,
  required String monthKey,
}) {
  if (!spent.isFinite || spent <= 0) return null;
  if (!RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(monthKey)) {
    return null;
  }

  final year = int.parse(monthKey.substring(0, 4));
  final month = int.parse(monthKey.substring(5));
  final selected = year * 12 + month;
  final current = today.year * 12 + today.month;
  if (selected < current) return spent;
  if (selected > current) return null;

  final days = DateTime(year, month + 1, 0).day;
  if (today.day == days) return spent;
  final projection = (spent / today.day) * days;
  return projection.isFinite ? projection : null;
}
