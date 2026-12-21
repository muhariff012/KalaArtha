import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/avatar.dart';
import 'package:kalaartha/widgets/common.dart';

/// Halaman Profil: ganti nama tampil dan foto profil.
///
/// Foto dipilih dari berkas komputer, divalidasi (ekstensi gambar,
/// maksimal 2 MB), lalu disimpan persisten sebagai base64 di
/// shared_preferences lewat [AppStore.updateProfile] — portabel di
/// desktop dan tidak bergantung path berkas asal. Hapus foto untuk
/// kembali ke avatar inisial.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.store});

  final AppStore store;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const int _maxPhotoBytes = 2 * 1024 * 1024;
  static const Set<String> _imageExtensions = <String>{
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'bmp',
  };

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  String? _pendingPhotoBase64;
  bool _photoChanged = false;
  bool _clearPhoto = false;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: widget.store.profileName.isNotEmpty
          ? widget.store.profileName
          : widget.store.currentUserName,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? get _shownPhoto => _clearPhoto
      ? null
      : (_pendingPhotoBase64 ?? widget.store.profilePhotoBase64);

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _pickPhoto() async {
    setState(() => _picking = true);
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        dialogTitle: 'Pilih foto profil',
        type: FileType.image,
      );
      if (file == null) return; // pengguna membatalkan
      final String ext = (file.extension ?? '').toLowerCase();
      if (!_imageExtensions.contains(ext)) {
        _snack('Berkas harus gambar (PNG, JPG, WEBP, GIF, atau BMP).');
        return;
      }
      final int? size = await file.length();
      if (size != null && size > _maxPhotoBytes) {
        _snack('Foto terlalu besar (maksimal 2 MB). '
            'Pilih gambar yang lebih kecil.');
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.length > _maxPhotoBytes) {
        _snack('Foto terlalu besar (maksimal 2 MB). '
            'Pilih gambar yang lebih kecil.');
        return;
      }
      setState(() {
        _pendingPhotoBase64 = base64Encode(bytes);
        _photoChanged = true;
        _clearPhoto = false;
      });
    } on Object {
      _snack('Gagal membaca berkas foto. Coba berkas lain.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.store.updateProfile(
      name: _name.text,
      photoBase64: _photoChanged ? _pendingPhotoBase64 : null,
      clearPhoto: _clearPhoto,
    );
    setState(() {
      _photoChanged = false;
      _clearPhoto = false;
      _pendingPhotoBase64 = null;
    });
    _snack('Profil disimpan.');
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppStore store = widget.store;
    const String mode = 'Mode Lokal';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const PageHeader(
          title: 'Profil',
          subtitle: 'Nama tampil, foto profil, dan peran Anda',
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: HoverCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          ProfileAvatar(
                            name: _name.text.trim().isEmpty
                                ? store.currentUserName
                                : _name.text,
                            photoBase64: _shownPhoto,
                            size: 88,
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  store.currentUserName.isEmpty
                                      ? 'Pengguna'
                                      : store.currentUserName,
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    if (store.actingRole != null)
                                      Chip(
                                        avatar: Icon(
                                          store.actingRole!.icon,
                                          size: 18,
                                        ),
                                        label: Text(
                                          store.actingPosition?.title ??
                                              store.actingRole!.label,
                                        ),
                                      ),
                                    Chip(
                                      avatar: const Icon(
                                        Icons.computer,
                                        size: 18,
                                      ),
                                      label: Text(mode),
                                    ),
                                    Chip(
                                      avatar: Icon(
                                        store.isOnline == true
                                            ? Icons.wifi
                                            : Icons.wifi_off,
                                        size: 18,
                                        color: store.isOnline == true
                                            ? AppColors.success
                                            : theme
                                                .colorScheme.onSurfaceVariant,
                                      ),
                                      label: Text(store.onlineLabel),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: _picking ? null : _pickPhoto,
                            icon: _picking
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_library_outlined),
                            label: const Text('Ganti Foto'),
                          ),
                          if (_shownPhoto != null)
                            OutlinedButton.icon(
                              onPressed: () => setState(() {
                                _clearPhoto = true;
                                _photoChanged = false;
                                _pendingPhotoBase64 = null;
                              }),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Hapus Foto'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Foto gambar maksimal 2 MB, disimpan lokal di '
                        'perangkat ini. Tanpa foto, avatar memakai '
                        'inisial nama.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 22),
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(
                          labelText: 'Nama tampil',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (String? value) =>
                            (value?.trim().isEmpty ?? true)
                                ? 'Nama wajib diisi.'
                                : null,
                        onChanged: (_) => setState(() {}),
                        onFieldSubmitted: (_) => _save(),
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Simpan Profil'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
