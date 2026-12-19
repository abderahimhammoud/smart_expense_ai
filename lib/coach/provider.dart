import 'dart:async';

import 'online.dart';
import '../models/expense.dart';

import 'package:flutter/foundation.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/advice.dart';
import 'package:smart_expense_ai/coach/allowance.dart';
import 'package:smart_expense_ai/coach/intent.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/services/stats_service.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

String dailyText(AllowanceInfo a, {String Function(String)? translate}) {
  String tr(String key) => translate?.call(key) ?? key;
  if (a.limit == null) {
    return tr('Définissez un budget mensuel.');
  }
  if (a.mode == CoachMode.overBudget) {
    return tr(
      'Budget épuisé : dépassement de {amount}. Limitez les achats au nécessaire.',
    ).replaceAll('{amount}', (formatMad(a.excess)).toString());
  }
  if (a.leftToday < 0) {
    return tr('Aujourd’hui : dépassement de {amount}')
        .replaceAll('{amount}', (formatMad(-a.leftToday)).toString());
  }
  return tr('Aujourd’hui : ≈ {amount} MAD disponibles')
      .replaceAll('{amount}', (a.leftToday.floor()).toString());
}

String purchaseText(AllowanceInfo a, double amount) {
  final p = AffordChecker(a).canAfford(amount);
  final verdict = switch (p.verdict) {
    Verdict.ok => 'Possible',
    Verdict.tight => 'Budget serré',
    Verdict.notRecommended => 'Déconseillé',
    Verdict.noBudget => 'Sans budget',
  };
  if (a.limit == null) return p.text;
  return '$verdict · Solde du jour après achat : ${formatMad(p.leftToday)}. ${p.text}';
}

class CoachProvider extends ChangeNotifier {
  final OnlineCoach? remote;
  String? _code;
  int _generation = 0;
  Object _conversation = Object();
  ChatMessage? _pending;

  void _forgetChat() {
    _conversation = Object();
    _messages.clear();
    setOnline(_code);
  }

  bool get online => _code != null;
  bool sending = false;
  String? networkNotice;

  void setOnline(String? code) {
    _generation++;
    _pending = null;
    _code = remote == null ? null : code;
    sending = false;
    networkNotice = null;
    notifyListeners();
  }

  final ExpenseProvider expenses;
  final BudgetProvider budgets;
  final CoachSettingsProvider settings;
  final DateTime Function() clock;
  final _engine = AdviceEngine();
  final _matcher = CoachIntentMatcher();
  final _messages = <ChatMessage>[];
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  Source get lastSource => _messages.lastOrNull?.source ?? Source.offline;
  bool get loading => _debounce?.isActive ?? false;
  late AdviceContext context;
  AllowanceInfo get info => context.info;
  late List<Tip> tips;
  Timer? _debounce, _midnight;
  late int _count;
  String? _account;
  bool _added = false;
  int alerts = 0;
  CoachProvider(
    this.expenses,
    this.budgets,
    this.settings, {
    this.clock = DateTime.now,
    this.remote,
  }) {
    _account = expenses.userId;
    _count = expenses.all.length;
    _compute();
    expenses.addListener(_expensesChanged);
    budgets.addListener(_schedule);
    settings.addListener(_schedule);
  }
  void _expensesChanged() {
    final count = expenses.all.length;
    // Le Coach survit au HomeShell. Ne jamais transférer la conversation
    // ou le consentement réseau à une autre session.
    if (_account != expenses.userId) {
      _account = expenses.userId;
      _count = count;
      _conversation = Object();
      _messages.clear();
      _added = false;
      _debounce?.cancel();
      // Les budgets peuvent encore appartenir au compte précédent.
      // Publier un contexte neutre avant la première notification.
      _compute(resetSession: true);
      setOnline(null);
      _schedule();
      return;
    }
    _added |= count > _count;
    _count = count;
    _schedule();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), refresh);
  }

  void refresh() {
    _debounce?.cancel();
    final old = context;
    _compute();
    final day = context.now;
    if (_added &&
        old.now == day &&
        info.limit != null &&
        info.leftToday < 0 &&
        old.info.limit != null &&
        old.info.leftToday >= 0 &&
        settings.alertDay != formatDate(day)) {
      alerts++;
      unawaited(settings.markAlert(day));
    }
    _added = false;
    notifyListeners();
  }

  void _compute({bool resetSession = false}) {
    final now = clock();
    final month = monthKey(now);
    final items = resetSession ? const <Expense>[] : expenses.all;
    final limit = resetSession || expenses.userId != budgets.userId
        ? null
        : budgets.all.where((b) => b.month == month).firstOrNull?.limitMad;
    final a = AllowanceCalculator.calculate(
      now: now,
      expenses: items,
      limit: limit,
      costs: resetSession ? const [] : settings.costs,
      paid: resetSession ? const {} : settings.paidFor(month),
    );
    context = AdviceContext(now, a, items);
    tips = resetSession ? const [] : _engine.suggest(context, settings.history);
    _midnight?.cancel();
    final next = now.isUtc
        ? DateTime.utc(now.year, now.month, now.day + 1)
        : DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), refresh);
  }

  CoachAnswer answer(String text) {
    final result = _matcher.match(text);
    final a = info;
    final top = StatsService.topCategories(context.current, 3);
    final reply = switch (result.intent) {
      Intent.howMuchToday => dailyText(a),
      Intent.canAfford =>
        result.amount == null
            ? 'Précisez le montant de l’achat.'
            : purchaseText(a, result.amount!),
      Intent.whereMoneyGoes =>
        top.isEmpty
            ? 'Aucune dépense ce mois-ci.'
            : top.map((e) => '${e.key} : ${formatMad(e.value)}').join('\n'),
      Intent.budgetStatus =>
        a.limit == null
            ? dailyText(a)
            : 'Reste après charges : ${formatMad(a.remaining)} pour ${a.daysLeft} jours.',
      Intent.tipsNow =>
        tips.isEmpty
            ? 'Aucun conseil pour le moment.'
            : tips.map((t) => t.text).join('\n'),
      Intent.monthEndProjection =>
        a.projectedEndOfMonth == null
            ? 'Aucune dépense ce mois-ci.'
            : 'Projection de fin de mois : ${formatMad(a.projectedEndOfMonth!)}.',
      Intent.unknown => 'Choisissez une question parmi les suggestions.',
    };
    return CoachAnswer(
      reply,
      tips: result.intent == Intent.tipsNow ? tips : null,
    );
  }

  Future<void> ask(String text) async {
    text = text.trim();
    if (sending || text.isEmpty) {
      return;
    }
    if (loading) {
      refresh();
    }
    networkNotice = null;
    final code = _code;
    var reply = answer(text);
    if (code != null) {
      final generation = _generation;
      _pending = ChatMessage('user', text);
      sending = true;
      notifyListeners();
      if (generation != _generation) return;
      try {
        final response = await remote!.ask(code, text, context);
        if (generation != _generation) return;
        reply = CoachAnswer(response, source: Source.online);
      } catch (error) {
        if (generation != _generation) return;
        if (error is InvalidCoachCode) {
          _code = null;
          networkNotice =
              'Accès Cloud expiré. Reconnectez-vous dans les paramètres.';
        } else {
          final reason = switch (error) {
            CoachRateLimit() => 'Limite de requêtes atteinte.',
            TimeoutException() => 'Délai de réponse dépassé.',
            FormatException() => 'Réponse distante illisible.',
            CoachUnavailable() => 'Serveur indisponible.',
            _ => 'Impossible d’obtenir une réponse distante.',
          };
          networkNotice = '$reason Réponse locale pour cette question.';
        }
      }
      _pending = null;
      sending = false;
    }
    _messages.addAll([
      ChatMessage('user', text),
      ChatMessage('assistant', reply.text, reply.source),
    ]);
    if (_messages.length > 20) {
      _messages.removeRange(0, _messages.length - 20);
    }
    notifyListeners();
  }

  Future<void> clear() async {
    _conversation = Object();
    _messages.clear();
    setOnline(null);
    _added = false;
    await settings.clear();
    refresh();
  }

  @override
  void dispose() {
    _generation++;
    remote?.close();
    expenses.removeListener(_expensesChanged);
    budgets.removeListener(_schedule);
    settings.removeListener(_schedule);
    _midnight?.cancel();
    _debounce?.cancel();
    super.dispose();
  }
}

// Commandes de présentation sans ajouter de membre au contrat du Provider.
extension CoachConversation on CoachProvider {
  Object get conversationId => _conversation;
  ChatMessage? get pendingQuestion => _pending;
  void resetConversation() => _forgetChat();
}
