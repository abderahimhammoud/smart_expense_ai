import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../language.dart';
import '../providers/auth_provider.dart';

Uint8List _thumbnail(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException();
  final square = img.copyResizeCropSquare(
    img.bakeOrientation(decoded),
    size: 256,
  )..exif = img.ExifData();
  return img.encodeJpg(square, quality: 85);
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(this.bytes, {super.key, this.radius = 24});
  final Uint8List? bytes;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      foregroundImage: bytes == null ? null : MemoryImage(bytes!),
      child: Icon(Icons.person_outline, size: radius * 1.15),
    );
  }
}

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key});
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final form = GlobalKey<FormState>();
  late final auth = context.read<AuthProvider>();
  late final owner = auth.userId!;
  late final first = TextEditingController(text: auth.firstName);
  late final last = TextEditingController(text: auth.lastName);
  late final age = TextEditingController(text: auth.age?.toString());
  late Uint8List? avatar = auth.avatar;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    first.dispose();
    last.dispose();
    age.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 768,
        maxHeight: 768,
        requestFullMetadata: false,
      );
      if (file == null) return;
      final bytes = await compute(_thumbnail, await file.readAsBytes());
      if (mounted) setState(() => avatar = bytes);
    } catch (_) {
      if (mounted) setState(() => error = context.tr('Image illisible'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await auth.saveProfile(
        owner,
        first.text,
        last.text,
        int.parse(age.text.trim()),
        avatar,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = context.tr('Impossible d’enregistrer le profil.'),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthProvider>().userId != owner) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Modifier le profil'))),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Center(child: ProfileAvatar(avatar, radius: 46)),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: busy ? null : pick,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(context.tr('Choisir une photo')),
                        ),
                        if (avatar != null)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() => avatar = null),
                            child: Text(context.tr('Avatar par défaut')),
                          ),
                      ],
                    ),
                    for (final field in [
                      (first, 'Prénom'),
                      (last, 'Nom de famille'),
                    ])
                      TextFormField(
                        controller: field.$1,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: context.tr(field.$2),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? context.tr('Champ obligatoire')
                            : null,
                      ),
                    TextFormField(
                      controller: age,
                      enabled: !busy,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: context.tr('Âge')),
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '') ?? 0;
                        return n >= 1 && n <= 120
                            ? null
                            : context.tr('Âge entre 1 et 120 ans');
                      },
                    ),
                    if (error != null)
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    FilledButton(
                      onPressed: busy ? null : save,
                      child: Text(context.tr('Enregistrer')),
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
