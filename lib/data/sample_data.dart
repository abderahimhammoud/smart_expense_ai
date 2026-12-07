
import '../models/expense.dart';

/// Jeu de données fictives utilisé pour tester SmartExpense AI.
/// 30 dépenses : 11 en octobre, 15 en novembre et 4 en décembre 2026.

final List<Expense> sampleExpenses = [

  // ==========================================
  // OCTOBRE 2026 — Total : 1 450 MAD
  // ==========================================

  Expense(
    id: 'oct_01',
    description: 'Loyer chambre',
    amountMad: 600,
    date: DateTime(2026, 10, 1),
    category: 'Logement',
  ),

  Expense(
    id: 'oct_02',
    description: 'Taxi',
    amountMad: 100,
    date: DateTime(2026, 10, 3),
    category: 'Transport',
  ),

  Expense(
    id: 'oct_03',
    description: 'Bus vers ENIAD',
    amountMad: 8,
    date: DateTime(2026, 10, 4),
    category: 'Transport',
  ),

  Expense(
    id: 'oct_04',
    description: 'Courses Marjane',
    amountMad: 80,
    date: DateTime(2026, 10, 5),
    category: 'Alimentation',
  ),

  Expense(
    id: 'oct_05',
    description: 'Livre informatique',
    amountMad: 150,
    date: DateTime(2026, 10, 7),
    category: 'Études',
  ),

  Expense(
    id: 'oct_06',
    description: 'Recharge Inwi',
    amountMad: 35,
    date: DateTime(2026, 10, 9),
    category: 'Communication',
  ),

  Expense(
    id: 'oct_07',
    description: 'Pharmacie',
    amountMad: 50,
    date: DateTime(2026, 10, 11),
    category: 'Santé',
  ),

  Expense(
    id: 'oct_08',
    description: 'Cinéma',
    amountMad: 75,
    date: DateTime(2026, 10, 14),
    category: 'Loisirs',
  ),

  Expense(
    id: 'oct_09',
    description: 'Restaurant',
    amountMad: 120,
    date: DateTime(2026, 10, 17),
    category: 'Alimentation',
  ),

  Expense(
    id: 'oct_10',
    description: 'Café',
    amountMad: 42,
    date: DateTime(2026, 10, 21),
    category: 'Alimentation',
  ),

  Expense(
    id: 'oct_11',
    description: 'Courses alimentaires',
    amountMad: 190,
    date: DateTime(2026, 10, 25),
    category: 'Alimentation',
  ),

  // ==========================================
  // NOVEMBRE 2026 — Total : 1 668 MAD
  // Données de l'Annexe B du Plan de projet
  // ==========================================

  Expense(
    id: 'nov_01',
    description: 'Loyer chambre',
    amountMad: 800,
    date: DateTime(2026, 11, 1),
    category: 'Logement',
  ),

  Expense(
    id: 'nov_02',
    description: 'Taxi',
    amountMad: 25,
    date: DateTime(2026, 11, 3),
    category: 'Transport',
  ),

  Expense(
    id: 'nov_03',
    description: 'Bus vers ENIAD',
    amountMad: 6,
    date: DateTime(2026, 11, 4),
    category: 'Transport',
  ),

  Expense(
    id: 'nov_04',
    description: 'Restaurant',
    amountMad: 55,
    date: DateTime(2026, 11, 5),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov_05',
    description: 'Livre de Flutter',
    amountMad: 120,
    date: DateTime(2026, 11, 7),
    category: 'Études',
  ),

  Expense(
    id: 'nov_06',
    description: 'Recharge Inwi',
    amountMad: 30,
    date: DateTime(2026, 11, 8),
    category: 'Communication',
  ),

  Expense(
    id: 'nov_07',
    description: 'Pharmacie',
    amountMad: 45,
    date: DateTime(2026, 11, 10),
    category: 'Santé',
  ),

  Expense(
    id: 'nov_08',
    description: 'Cinéma',
    amountMad: 50,
    date: DateTime(2026, 11, 12),
    category: 'Loisirs',
  ),

  Expense(
    id: 'nov_09',
    description: 'Café',
    amountMad: 12,
    date: DateTime(2026, 11, 13),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov_10',
    description: 'Sandwich',
    amountMad: 20,
    date: DateTime(2026, 11, 14),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov_11',
    description: 'Photocopies',
    amountMad: 15,
    date: DateTime(2026, 11, 15),
    category: 'Études',
  ),

  Expense(
    id: 'nov_12',
    description: 'Train vers Oujda',
    amountMad: 60,
    date: DateTime(2026, 11, 18),
    category: 'Transport',
  ),

  Expense(
    id: 'nov_13',
    description: 'Courses Marjane',
    amountMad: 210,
    date: DateTime(2026, 11, 20),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov_14',
    description: 'Abonnement Netflix',
    amountMad: 70,
    date: DateTime(2026, 11, 22),
    category: 'Loisirs',
  ),

  Expense(
    id: 'nov_15',
    description: 'Médecin',
    amountMad: 150,
    date: DateTime(2026, 11, 25),
    category: 'Santé',
  ),

  // ==========================================
  // DÉCEMBRE 2026 — 4 dépenses
  // ==========================================

  Expense(
    id: 'dec_01',
    description: 'Bus vers ENIAD',
    amountMad: 8,
    date: DateTime(2026, 12, 2),
    category: 'Transport',
  ),

  Expense(
    id: 'dec_02',
    description: 'Restaurant',
    amountMad: 65,
    date: DateTime(2026, 12, 3),
    category: 'Alimentation',
  ),

  Expense(
    id: 'dec_03',
    description: 'Cahier et stylos',
    amountMad: 35,
    date: DateTime(2026, 12, 4),
    category: 'Études',
  ),

  Expense(
    id: 'dec_04',
    description: 'Recharge Inwi',
    amountMad: 30,
    date: DateTime(2026, 12, 5),
    category: 'Communication',
  ),
];
