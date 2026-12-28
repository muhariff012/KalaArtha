import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:kalaartha/design_tokens.dart';

/// Avatar profil: foto pengguna bila ada, jika tidak inisial nama
/// di atas gradasi biru-teal. Foto disimpan sebagai base64 di
/// shared_preferences (lihat AppStore.updateProfile).
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.photoBase64,
    this.photoUrl,
    this.size = 44,
  });

  final String name;
  final String? photoBase64;

  /// Foto profil dari URL, bila tersedia.
  final String? photoUrl;
  final double size;

  String get _initials {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Uint8List? get _photoBytes {
    final String? data = photoBase64;
    if (data == null || data.isEmpty) return null;
    try {
      return base64Decode(data);
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = _photoBytes;
    final String? url = photoUrl?.trim();
    final ImageProvider<Object>? image = bytes != null
        ? MemoryImage(bytes)
        : (url != null && url.isNotEmpty ? NetworkImage(url) : null);
    return Semantics(
      image: true,
      label: 'Foto profil $name',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: image == null
              ? const LinearGradient(
                  colors: <Color>[AppColors.primary, AppColors.secondary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          image: image == null
              ? null
              : DecorationImage(image: image, fit: BoxFit.cover),
        ),
        alignment: Alignment.center,
        child: image == null
            ? Text(
                _initials,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.38,
                  fontWeight: FontWeight.w800,
                ),
              )
            : null,
      ),
    );
  }
}
