
import '../models/expense.dart';

/// Jeu de données fictives utilisé pour tester SmartExpense AI.
/// 30 dépenses : 11 en octobre, 15 en novembre et 4 en décembre 2026.

final List<Expense> sampleExpenses = [

  // ==========================================
  // OCTOBRE 2026 — Total : 1 450 MAD
  // ==========================================

  Expense(
    id: 'oct1/1',
    description: 'Loyer chambre',
    amountMad: 600,
    date: DateTime(2026, 10, 1),
    category: 'Logement',
  ),

  Expense(
    id: 'oct1/2',
    description: 'Taxi',
    amountMad: 100,
    date: DateTime(2026, 10, 3),
    category: 'Transport',
  ),

  Expense(
    id: 'oct1/3',
    description: 'Bus vers ENIAD',
    amountMad: 8,
    date: DateTime(2026, 10, 4),
    category: 'Transport',
  ),

  Expense(
    id: 'oct1/4',
    description: 'Courses Marjane',
    amountMad: 80,
    date: DateTime(2026, 10, 5),
    category: 'Alimentation',
  ),

  Expense(
    id: 'oct1/5',
    description: 'Livre informatique',
    amountMad: 150,
    date: DateTime(2026, 10, 7),
    category: 'Études',
  ),

  Expense(
    id: 'oct1/6',
    description: 'Recharge Inwi',
    amountMad: 35,
    date: DateTime(2026, 10, 9),
    category: 'Communication',
  ),

  Expense(
    id: 'oct1/7',
    description: 'Pharmacie',
    amountMad: 50,
    date: DateTime(2026, 10, 11),
    category: 'Santé',
  ),

  Expense(
    id: 'oct1/8',
    description: 'Cinéma',
    amountMad: 75,
    date: DateTime(2026, 10, 14),
    category: 'Loisirs',
  ),

  Expense(
    id: 'oct1/9',
    description: 'Restaurant',
    amountMad: 120,
    date: DateTime(2026, 10, 17),
    category: 'Alimentation',
  ),

  Expense(
    id: 'oct1/10',
    description: 'Café',
    amountMad: 42,
    date: DateTime(2026, 10, 21),
    category: 'Alimentation',
  ),

  Expense(
    id: 'oct1/11',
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
    id: 'nov1/1',
    description: 'Loyer chambre',
    amountMad: 800,
    date: DateTime(2026, 11, 1),
    category: 'Logement',
  ),

  Expense(
    id: 'nov1/2',
    description: 'Taxi',
    amountMad: 25,
    date: DateTime(2026, 11, 3),
    category: 'Transport',
  ),

  Expense(
    id: 'nov1/3',
    description: 'Bus vers ENIAD',
    amountMad: 6,
    date: DateTime(2026, 11, 4),
    category: 'Transport',
  ),

  Expense(
    id: 'nov1/4',
    description: 'Restaurant',
    amountMad: 55,
    date: DateTime(2026, 11, 5),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov1/5',
    description: 'Livre de Flutter',
    amountMad: 120,
    date: DateTime(2026, 11, 7),
    category: 'Études',
  ),

  Expense(
    id: 'nov1/6',
    description: 'Recharge Inwi',
    amountMad: 30,
    date: DateTime(2026, 11, 8),
    category: 'Communication',
  ),

  Expense(
    id: 'nov1/7',
    description: 'Pharmacie',
    amountMad: 45,
    date: DateTime(2026, 11, 10),
    category: 'Santé',
  ),

  Expense(
    id: 'nov1/8',
    description: 'Cinéma',
    amountMad: 50,
    date: DateTime(2026, 11, 12),
    category: 'Loisirs',
  ),

  Expense(
    id: 'nov1/9',
    description: 'Café',
    amountMad: 12,
    date: DateTime(2026, 11, 13),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov1/10',
    description: 'Sandwich',
    amountMad: 20,
    date: DateTime(2026, 11, 14),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov1/11',
    description: 'Photocopies',
    amountMad: 15,
    date: DateTime(2026, 11, 15),
    category: 'Études',
  ),

  Expense(
    id: 'nov1/12',
    description: 'Train vers Oujda',
    amountMad: 60,
    date: DateTime(2026, 11, 18),
    category: 'Transport',
  ),

  Expense(
    id: 'nov1/13',
    description: 'Courses Marjane',
    amountMad: 210,
    date: DateTime(2026, 11, 20),
    category: 'Alimentation',
  ),

  Expense(
    id: 'nov1/14',
    description: 'Abonnement Netflix',
    amountMad: 70,
    date: DateTime(2026, 11, 22),
    category: 'Loisirs',
  ),

  Expense(
    id: 'nov1/15',
    description: 'Médecin',
    amountMad: 150,
    date: DateTime(2026, 11, 25),
    category: 'Santé',
  ),

  // ==========================================
  // DÉCEMBRE 2026 — 4 dépenses
  // ==========================================

  Expense(
    id: 'dec1/1',
    description: 'Bus vers ENIAD',
    amountMad: 8,
    date: DateTime(2026, 12, 2),
    category: 'Transport',
  ),

  Expense(
    id: 'dec1/2',
    description: 'Restaurant',
    amountMad: 65,
    date: DateTime(2026, 12, 3),
    category: 'Alimentation',
  ),

  Expense(
    id: 'dec1/3',
    description: 'Cahier et stylos',
    amountMad: 35,
    date: DateTime(2026, 12, 4),
    category: 'Études',
  ),

  Expense(
    id: 'dec1/4',
    description: 'Recharge Inwi',
    amountMad: 30,
    date: DateTime(2026, 12, 5),
    category: 'Communication',
  ),
];
