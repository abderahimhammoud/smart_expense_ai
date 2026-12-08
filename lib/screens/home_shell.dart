import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    // vérifier que ExpenseProvider est accessible depuis un écran.
    final expenseCount = context.watch<ExpenseProvider>().all.length;
    return Scaffold(body: Center(child: Text('Nombre de dépenses : $expenseCount')));
  }
}
