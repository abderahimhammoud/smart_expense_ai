import '../language.dart';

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

String purchaseText(
  AllowanceInfo a,
  double amount, {
  AppLocale locale = const AppLocale('fr'),
}) {
  final p = AffordChecker(a).canAfford(amount, locale: locale);
  final verdict = switch (p.verdict) {
    Verdict.ok => 'Possible',
    Verdict.tight => 'Budget serré',
    Verdict.notRecommended => 'Déconseillé',
    Verdict.noBudget => 'Sans budget',
  };
  if (a.limit == null) return p.text;
  return fillMessage(locale.tr('{0} · Solde du jour après achat : {1}. {2}'), [
    locale.tr(verdict),
    formatMad(p.leftToday),
    p.text,
  ]);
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

  List<Tip> localizedTips(AppLocale locale) {
    if (locale.code == 'fr' || tips.isEmpty) return tips;
    final localized = AdviceContext(
      context.now,
      info,
      context.all,
      locale: locale,
    );
    return _engine.suggest(localized, settings.history);
  }

  CoachAnswer answer(String text, {AppLocale locale = const AppLocale('fr')}) {
    final result = _matcher.match(text);
    final a = info;
    final top = StatsService.topCategories(context.current, 3);
    final reply = switch (result.intent) {
      Intent.howMuchToday => dailyText(a, translate: locale.tr),
      Intent.canAfford =>
        result.amount == null
            ? locale.tr('Précisez le montant de l’achat.')
            : purchaseText(a, result.amount!, locale: locale),
      Intent.whereMoneyGoes =>
        top.isEmpty
            ? locale.tr('Aucune dépense ce mois-ci.')
            : top
                  .map((e) => '${locale.tr(e.key)} : ${formatMad(e.value)}')
                  .join('\n'),
      Intent.budgetStatus =>
        a.limit == null
            ? dailyText(a, translate: locale.tr)
            : fillMessage(
                locale.tr('Reste après charges : {0} pour {1} jours.'),
                [formatMad(a.remaining), a.daysLeft],
              ),
      Intent.tipsNow =>
        tips.isEmpty
            ? locale.tr('Aucun conseil pour le moment.')
            : localizedTips(locale).map((t) => t.text).join('\n'),
      Intent.monthEndProjection =>
        a.projectedEndOfMonth == null
            ? locale.tr('Aucune dépense ce mois-ci.')
            : fillMessage(locale.tr('Projection de fin de mois : {0}.'), [
                formatMad(a.projectedEndOfMonth!),
              ]),
      Intent.unknown => locale.tr(
        'Choisissez une question parmi les suggestions.',
      ),
    };
    return CoachAnswer(
      reply,
      tips: result.intent == Intent.tipsNow ? tips : null,
    );
  }

  Future<void> ask(
    String text, {
    AppLocale locale = const AppLocale('fr'),
  }) async {
    text = text.trim();
    if (sending || text.isEmpty) {
      return;
    }
    if (loading) {
      refresh();
    }
    networkNotice = null;
    final code = _code;
    var reply = answer(text, locale: locale);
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
          networkNotice = locale.tr(
            'Accès Cloud expiré. Reconnectez-vous dans les paramètres.',
          );
        } else {
          final reason = switch (error) {
            CoachRateLimit() => locale.tr('Limite de requêtes atteinte.'),
            TimeoutException() => locale.tr('Délai de réponse dépassé.'),
            FormatException() => locale.tr('Réponse distante illisible.'),
            CoachUnavailable() => locale.tr('Serveur indisponible.'),
            _ => locale.tr('Impossible d’obtenir une réponse distante.'),
          };
          networkNotice =
              '$reason ${locale.tr("Réponse locale pour cette question.")}';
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
