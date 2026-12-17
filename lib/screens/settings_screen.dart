import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import 'package:smart_expense_ai/coach/settings_screen.dart';

import '../providers/theme_provider.dart';
import '../wallet_capture/ai_labs_provider.dart';
import '../wallet_capture/wallet_capture_screen.dart';
import '../widgets/theme_mode_tile.dart';
import '../widgets/brand.dart';
import '../widgets/section_header.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/theme_mode_tile.dart';
import '../widgets/brand.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../routes.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _budgetController = TextEditingController();

  late String _currentMonth;
  bool _isLoggingOut = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    _currentMonth = monthKey(DateTime.now());

    if (_budgetController.text.isEmpty) {
      final currentBudget = context.read<BudgetProvider>().limitFor(
        _currentMonth,
      );

      _budgetController.text = currentBudget.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  void _saveBudget() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final value = double.parse(
      _budgetController.text.trim().replaceAll(',', '.'),
    );

    context.read<BudgetProvider>().setLimit(_currentMonth, value);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Budget mensuel enregistré avec succès.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text(
          'Voulez-vous vraiment vous déconnecter ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    try {
      await context.read<AuthProvider>().logout();

      if (!mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(
        Routes.login,
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoggingOut = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la déconnexion : $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final budget = context.watch<BudgetProvider>().limitFor(_currentMonth);
    final labs = context.watch<AiLabsProvider?>();
    final photos = context.watch<PhotoExpenseProvider?>() != null;

    return Scaffold(
      appBar: brandBar(context, 'Paramètres'),
      body: ListView(
        padding: pageInsets(context),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.account_balance_wallet_outlined),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Budget mensuel',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),
                    Text(
                      monthLabel(_currentMonth),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Reveal(
                      key: ValueKey(budget),
                      child: Text(
                        'Budget actuel : ${formatMad(budget)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _budgetController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Nouveau budget',
                        hintText: 'Exemple : 2500',
                        prefixIcon: Icon(Icons.savings_outlined),
                        suffixText: 'MAD',
                      ),
                      validator: Validators.validateAmount,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _saveBudget,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Enregistrer'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (photos || labs?.walletCapture == true || labs?.coach == true)
            const SectionHeader('Outils de gestion'),
          if (photos) const PhotoSettings(),
          if (labs?.walletCapture == true)
            Card(
              child: ListTile(
                leading: const Icon(Icons.wallet_outlined),
                title: const Text('Capture des paiements Wallet'),
                subtitle: const Text('Accès, applications et synchronisation'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const WalletCaptureScreen(),
                  ),
                ),
              ),
            ),
          if (labs?.coach == true)
            Card(
              child: ListTile(
                trailing: const Icon(Icons.chevron_right),
                subtitle: const Text('Charges fixes et préférences'),
                leading: const Icon(Icons.insights),
                title: const Text('Coach budgétaire'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CoachSettingsScreen(),
                  ),
                ),
              ),
            ),
          if (context.watch<ThemeProvider?>() != null) ...[
            const SizedBox(height: 16),
            const ThemeModeTile(),
          ],
        ],
      ),
    );
  }
}
