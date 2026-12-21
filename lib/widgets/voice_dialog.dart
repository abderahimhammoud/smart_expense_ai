import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../language.dart';
import '../services/cloud_session.dart';

bool get supportsVoice =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<String?> listenForSpeech(
  BuildContext context, {
  required bool noteOnly,
}) {
  FocusScope.of(context).unfocus();
  final session = context.read<CloudSession?>();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _VoiceDialog(
      locale: context.appLocale,
      noteOnly: noteOnly,
      session: session?.token == null ? null : session,
    ),
  );
}

class _VoiceDialog extends StatefulWidget {
  const _VoiceDialog({
    required this.locale,
    required this.noteOnly,
    required this.session,
  });
  final AppLocale locale;
  final bool noteOnly;
  final CloudSession? session;

  @override
  State<_VoiceDialog> createState() => _VoiceDialogState();
}

class _VoiceDialogState extends State<_VoiceDialog> {
  static const channel = MethodChannel('finfloussi/voice');
  String? error;
  bool listening = false;
  bool stopping = false;
  bool sending = false;
  Uint8List? clip;
  late final String? bearer;
  Timer? ticker;
  int seconds = 0;

  @override
  void initState() {
    super.initState();
    bearer = widget.session?.token;
    _listen();
  }

  Future<void> _cancel() async {
    try {
      await channel.invokeMethod<void>('cancel');
    } on PlatformException {
      // The Android activity may already be gone.
    } on MissingPluginException {
      // No recognizer was started.
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    if (listening) unawaited(_cancel());
    super.dispose();
  }

  Future<void> _listen() async {
    if (listening || sending) return;
    listening = true;
    stopping = false;
    seconds = 0;
    ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => seconds = timer.tick);
      if (timer.tick >= 20) timer.cancel();
    });
    final language = switch (widget.locale.code) {
      'ar' => 'ar-MA',
      'en' => 'en-US',
      _ => 'fr-FR',
    };
    String? text;
    Uint8List? audio;
    String? problem;
    try {
      if (bearer != null) {
        audio = await channel
            .invokeMethod<Uint8List>('record')
            .timeout(const Duration(seconds: 45));
      } else {
        text = await channel
            .invokeMethod<String>('dictate', {'language': language})
            .timeout(const Duration(seconds: 45));
      }
    } on PlatformException catch (e) {
      problem = e.code;
    } on TimeoutException {
      await _cancel();
      problem = 'no_match';
    } on MissingPluginException {
      problem = 'unavailable';
    }
    ticker?.cancel();
    listening = false;
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (audio != null && audio.isNotEmpty) {
      setState(() {
        clip = audio;
        seconds = audio!.length ~/ 32000;
      });
      return;
    }
    if (text != null && text.trim().isNotEmpty) {
      Navigator.pop(context, text.trim());
      return;
    }
    setState(
      () => error = switch (problem) {
        'permission' =>
          'Autorisez le microphone dans les paramètres de FinFloussi.',
        'language' => 'Installez la langue de reconnaissance hors ligne dans les paramètres Android.',
        'no_match' => 'Je n’ai pas compris. Réessayez en parlant clairement.',
        _ when bearer != null =>
          'Enregistrement impossible. Vérifiez le microphone.',
        _ => 'La dictée nécessite Android 12 ou plus et la reconnaissance vocale hors ligne.',
      },
    );
  }

  Future<void> _stop() async {
    if (!listening || stopping) return;
    ticker?.cancel();
    setState(() => stopping = true);
    try {
      await channel.invokeMethod<void>('stop');
    } on PlatformException {
      await _cancel();
    }
  }

  Future<void> _send() async {
    final session = widget.session;
    final audio = clip;
    if (sending ||
        session == null ||
        audio == null ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (session.token != bearer) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final text = await session.transcribeVoice(audio, widget.locale.code);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (session.token != bearer || text.isNotEmpty) {
        Navigator.pop(context, session.token == bearer ? text : null);
        return;
      }
      setState(() {
        clip = null;
        sending = false;
        error = 'Je n’ai pas compris. Réessayez en parlant clairement.';
      });
    } catch (_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (session.token != bearer) {
        Navigator.pop(context);
        return;
      }
      setState(() {
        sending = false;
        error = 'Transcription indisponible. Vérifiez votre connexion et réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.tr(
                error != null
                    ? 'Dictée indisponible'
                    : sending
                    ? 'Transcription en cours…'
                    : clip != null
                    ? 'Dictée Premium'
                    : 'Parlez… (20 s maximum)',
              ),
            ),
            const SizedBox(height: 12),
            if (error == null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Row(
                  children: [
                    Icon(
                      listening ? Icons.mic_rounded : Icons.graphic_eq,
                      color: listening ? colors.error : colors.onSurface,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '0:${seconds.toString().padLeft(2, '0')}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 28,
                        child: LayoutBuilder(
                          builder: (_, box) => Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(box.maxWidth ~/ 6, (i) {
                              const heights = [
                                6,
                                12,
                                20,
                                10,
                                26,
                                16,
                                8,
                                14,
                                22,
                                8,
                                4,
                              ];
                              return Container(
                                width: 3,
                                height: heights[(i + seconds) % heights.length]
                                    .toDouble(),
                                decoration: BoxDecoration(
                                  color: colors.onSurfaceVariant,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (listening && error == null) ...[
                    Text(
                      context.tr(
                        bearer == null
                            ? 'Dictée hors ligne · Sur cet appareil'
                            : 'Premium · Vous décidez ensuite si vous envoyez cet enregistrement.',
                      ),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    context.tr(
                      error ??
                          (sending
                              ? 'Votre enregistrement a été envoyé.'
                              : clip != null
                              ? 'Envoyer cet enregistrement au serveur du Coach et à OpenAI pour le transcrire ?'
                              : widget.noteOnly
                              ? 'Dictez votre note.'
                              : 'Dites par exemple « Taxi 25 dirhams hier ». Vous pourrez vérifier avant d’enregistrer.'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => Navigator.pop(context),
                  label: Text(context.tr('Annuler')),
                ),
                if (clip != null && !sending) ...[
                  TextButton(
                    onPressed: () {
                      if (widget.session?.token != bearer) {
                        Navigator.pop(context);
                        return;
                      }
                      setState(() {
                        clip = null;
                        error = null;
                      });
                      _listen();
                    },
                    child: Text(context.tr('Dictez à nouveau')),
                  ),
                  FilledButton.icon(
                    onPressed: _send,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xff007961),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.send_rounded),
                    label: Text(context.tr('Envoyer')),
                  ),
                ] else if (listening)
                  FilledButton.icon(
                    onPressed: stopping ? null : _stop,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    ),
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: Text(context.tr('Arrêter')),
                  )
                else if (error != null)
                  FilledButton(
                    onPressed: () {
                      setState(() => error = null);
                      _listen();
                    },
                    child: Text(context.tr('Réessayer')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
