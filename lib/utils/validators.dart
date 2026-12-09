
class Validators {
  static String? validateDescription(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'La description est obligatoire';
    }

    // Les espaces de bord ne comptent pas, car ils sont retirés à l'enregistrement.
    final length = value.trim().length;

    if (length < 3) {
      return 'La description doit contenir au moins 3 caractères';
    }

    if (length > 100) {
      return 'La description ne peut pas dépasser 100 caractères';
    }

    return null;
  }

  static String? validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Le montant est obligatoire';
    }

    // Normalise la virgule décimale avant l'analyse du montant.
    final amount = double.tryParse(value.trim().replaceAll(',', '.'));

    if (amount == null || !amount.isFinite) {
      return 'Veuillez saisir un montant valide';
    }

    if (amount <= 0) {
      return 'Le montant doit être strictement positif';
    }

    if (amount > 100000) {
      return 'Le montant ne peut pas dépasser 100 000 DH';
    }

    return null;
  }

  static String? validateDate(DateTime? value) {
    if (value == null) {
      return 'Veuillez sélectionner une date';
    }

    final today = DateTime.now();

    // Compare les jours calendaires, sans rendre aujourd'hui invalide selon l'heure.
    final selectedDate = DateTime(
      value.year,
      value.month,
      value.day,
    );

    final currentDate = DateTime(
      today.year,
      today.month,
      today.day,
    );

    if (selectedDate.isAfter(currentDate)) {
      return 'La date ne peut pas être dans le futur';
    }

    return null;
  }
}