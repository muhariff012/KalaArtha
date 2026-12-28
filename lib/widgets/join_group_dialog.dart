import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/avatar.dart';

/// Dialog Gabung Grup dengan kode invite.
///
/// Nama anggota diambil dari profil. Kolom nama hanya muncul bila
/// profil belum mempunyai nama. Kode divalidasi terhadap grup yang
/// tersimpan di perangkat ini.
Future<JoinGroupResult?> showJoinGroupDialog(
  BuildContext context, {
  required AppStore store,
  String? initialName,
}) {
  return showDialog<JoinGroupResult>(
    context: context,
    builder: (BuildContext dialogContext) => JoinGroupDialog(
      store: store,
      initialName: initialName,
    ),
  );
}

class JoinGroupDialog extends StatefulWidget {
  const JoinGroupDialog({
    super.key,
    required this.store,
    this.initialName,
  });

  final AppStore store;
  final String? initialName;

  @override
  State<JoinGroupDialog> createState() => _JoinGroupDialogState();
}

class _JoinGroupDialogState extends State<JoinGroupDialog> {
  final TextEditingController _code = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final FocusNode _codeFocus = FocusNode();
  String? _error;
  bool _loading = false;

  String get _profileName {
    final String initial = widget.initialName?.trim() ?? '';
    if (initial.isNotEmpty) return initial;
    if (widget.store.profileName.trim().isNotEmpty) {
      return widget.store.profileName.trim();
    }
    return widget.store.currentUserName.trim();
  }

  bool get _needsName => _profileName.isEmpty;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String name = _needsName ? _name.text.trim() : _profileName;
    if (name.isEmpty) {
      setState(() {
        _error = 'Isi nama profil Anda dulu agar anggota grup tahu '
            'siapa yang bergabung.';
      });
      return;
    }
    if (!isValidInviteCode(_code.text)) {
      setState(() {
        _error = 'Format kode belum tepat. Contoh kode: KALA-7K2QX9AB. '
            'Periksa kembali huruf dan angkanya.';
      });
      _codeFocus.requestFocus();
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final JoinGroupResult result =
          widget.store.joinGroupWithCode(_code.text, name: name);
      if (!mounted) return;
      if (!result.isSuccess) {
        setState(() {
          _error = result.message;
          _loading = false;
        });
        _codeFocus.requestFocus();
        return;
      }
      Navigator.of(context).pop(result);
    } on Object catch (error) {
      if (!mounted) return;
      final String text = error.toString().toLowerCase();
      setState(() {
        _loading = false;
        _error = text.contains('invite') || text.contains('tidak ditemukan')
            ? 'Kode invite tidak ditemukan. Periksa kembali huruf dan '
                'angkanya, lalu coba lagi.'
            : 'Belum dapat bergabung. Periksa kode invite, lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      title: const Row(
        children: <Widget>[
          Icon(Icons.group_add_outlined),
          SizedBox(width: 10),
          Expanded(child: Text('Gabung Grup')),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Masukkan kode invite dari Ketua grup. Anda akan '
                'bergabung sebagai Anggota; Ketua dapat mengubah '
                'status jabatan Anda sesudahnya.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              if (_needsName) ...<Widget>[
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nama profil Anda',
                    hintText: 'mis. Alya',
                    prefixIcon: Icon(Icons.person_outline),
                    helperText: 'Nama ini tampil di daftar anggota grup.',
                  ),
                ),
                const SizedBox(height: 14),
              ] else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      ProfileAvatar(
                        name: _profileName,
                        photoBase64: widget.store.profilePhotoBase64,
                        size: 44,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _profileName,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              'Nama diambil dari profil Anda.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.verified_user_outlined),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _code,
                focusNode: _codeFocus,
                autofocus: !_needsName,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(
                    RegExp(r'[A-Za-z0-9\- ]'),
                  ),
                  TextInputFormatter.withFunction(
                    (TextEditingValue oldValue, TextEditingValue newValue) =>
                        newValue.copyWith(
                      text: newValue.text.toUpperCase(),
                    ),
                  ),
                  LengthLimitingTextInputFormatter(16),
                ],
                decoration: const InputDecoration(
                  labelText: 'Kode invite grup',
                  hintText: 'KALA-7K2QX9AB',
                  prefixIcon: Icon(Icons.key_outlined),
                  helperText: 'Huruf kapital otomatis; spasi dan strip boleh '
                      'dilewati.',
                ),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.computer,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Kode grup tersimpan di perangkat ini. Untuk '
                      'perangkat lain, bagikan ekspor/backup grup atau '
                      'jalankan server Anda sendiri sesuai panduan deploy.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.error_outline,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : _submit,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.group_add),
          label: const Text('Gabung Grup'),
        ),
      ],
    );
  }
}
