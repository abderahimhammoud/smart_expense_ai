import '../language.dart';
import '../services/cloud_session.dart';

import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.fromProfile = false,
    this.initialEmail = '',
    this.createAccount = false,
  });
  final String initialEmail;
  final bool fromProfile;
  final bool createAccount;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  late bool _register = widget.createAccount;
  bool _submitting = false;
  String? _error;

  Future<bool?> _consent(bool premium) async {
    if (!mounted) return null;
    return showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(context.tr('Importer les données locales ?')),
        content: Text(
          premium
              ? context.tr(
                  'Copier vos dépenses, budgets et règles dans votre compte et les synchroniser avec le serveur ? Le profil local sera conservé.',
                )
              : context.tr(
                  'Copier vos dépenses, budgets et règles dans ce compte gratuit ? Les données restent sur ce téléphone. Le profil local sera conservé.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.tr('Ne pas importer')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.tr('Importer')),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return context.tr('Veuillez saisir votre email.');
    }

    final emailRegex = RegExp(
      r'^[a-zA-Z0-9.!#$%&*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?)+$',
    );

    if (!emailRegex.hasMatch(value.trim())) {
      return context.tr('Veuillez saisir un email valide.');
    }

    return null;
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    if (_submitting) return;
    final auth = context.read<AuthProvider>();
    final session = context.read<CloudSession?>();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final success = session == null
          ? await auth.login(email: email, password: password)
          : await session.connect(
              email,
              password,
              _consent,
              register: _register,
            );
      if (!mounted) return;
      if (success) {
        if (widget.fromProfile) Navigator.pop(context);
      } else if (session == null) {
        _error = auth.errorMessage;
      } else if (_register) {
        _register = false;
        _error = 'Compte créé. Connectez-vous pour continuer.';
      }
    } on LoginRejected {
      _error = 'Adresse e-mail ou mot de passe incorrect. Vérifiez les identifiants du compte FinFloussi.';
    } on ServerUnavailable {
      _error = 'Serveur inaccessible. Vérifiez le Wi-Fi, le serveur du PC et la configuration de l’application.';
    } on StateError catch (e) {
      _error = e.message;
    } catch (_) {
      _error =
          'Impossible d’ouvrir le compte. Vérifiez le serveur et réessayez.';
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final busy = auth.isLoading || _submitting;
    final cached = context.watch<CloudSession?>()?.cached == true;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: widget.fromProfile ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 64,
                      color: colors.primary,
                    ),

                    const SizedBox(height: 20),

                    Text(
                      _register
                          ? context.tr('Créer un compte gratuit')
                          : context.tr('Bienvenue sur FinFloussi'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      _register
                          ? context.tr(
                              'Votre compte commence avec la formule gratuite.',
                            )
                          : context.tr(
                              'Suivez vos dépenses et voyez combien il vous reste chaque mois.',
                            ),
                      textAlign: TextAlign.center,
                    ),
                    if (!widget.fromProfile && !_register) ...[
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: busy ? null : auth.local,
                        icon: const Icon(Icons.phone_android),
                        label: Text(context.tr('Continuer sans compte')),
                      ),
                      Text(
                        context.tr('Vos données restent sur cet appareil.'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Divider(height: 24),
                    ],
                    const SizedBox(height: 24),
                    // Email
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: context.tr('Email'),
                        hintText: 'exemple@email.com',
                        hintMaxLines: 2,
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: _validateEmail,
                    ),

                    const SizedBox(height: 18),

                    // Password
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: _register
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onFieldSubmitted: (_) {
                        if (!busy && !_register) _login();
                      },
                      decoration: InputDecoration(
                        labelText: context.tr('Mot de passe'),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? context.tr('Afficher le mot de passe')
                              : context.tr('Masquer le mot de passe'),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return context.tr(
                            'Veuillez saisir votre mot de passe.',
                          );
                        }

                        if (_register &&
                            (value.length < 12 || value.length > 256)) {
                          return context.tr(
                            'Utilisez entre 12 et 256 caractères.',
                          );
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    if (_register) ...[
                      TextFormField(
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: context.tr('Confirmer le mot de passe'),
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        validator: (value) => value == _passwordController.text
                            ? null
                            : context.tr('Les mots de passe sont différents.'),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            context.tr(_error!),
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 50),
                      child: ElevatedButton(
                        onPressed: busy ? null : _login,
                        child: busy
                            ? AppMotion.reduced(context)
                                  ? Text(context.tr('Chargement…'))
                                  : const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        semanticsLabel: 'Chargement',
                                        strokeWidth: 2,
                                      ),
                                    )
                            : Text(
                                _register
                                    ? context.tr('Créer mon compte')
                                    : context.tr('Se connecter'),
                              ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    if (!cached)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                _register = !_register;
                                _passwordController.clear();
                                _error = null;
                              }),
                        child: Text(
                          _register
                              ? context.tr('Déjà inscrit ? Se connecter')
                              : context.tr('Créer un compte gratuit'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
