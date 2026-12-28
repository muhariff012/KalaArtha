import 'package:flutter/material.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/join_group_dialog.dart';
import 'package:kalaartha/widgets/logo.dart';

/// Halaman masuk akun lokal.
///
/// Cukup nama + peran/jabatan. Data tersimpan di perangkat pengguna;
/// tidak ada akun server atau database pihak ketiga.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.store});

  final AppStore store;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  CommitteeRole _role = CommitteeRole.anggota;

  @override
  void initState() {
    super.initState();
    _name.text = widget.store.profileName;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.store.loginLocal(name: _name.text, role: _role);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool phone = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(phone ? 16 : 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(phone ? 20 : 28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(child: KalaArthaLogo(size: phone ? 54 : 72)),
                      const SizedBox(height: 16),
                      Text(
                        'KalaArtha',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Jadwal dari koordinator, keuangan bendahara, '
                        'struktur panitia yang rapi.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Center(
                        child: Chip(
                          avatar: Icon(Icons.computer, size: 18),
                          label: Text('Mode Lokal • data di perangkat'),
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _name,
                        autofocus: !phone,
                        decoration: const InputDecoration(
                          labelText: 'Nama Anda',
                          hintText: 'mis. Raka',
                          prefixIcon: Icon(Icons.person_outline),
                          helperText:
                              'Tanpa akun server — data hanya di perangkat ini.',
                        ),
                        validator: (String? value) =>
                            (value?.trim().isEmpty ?? true)
                                ? 'Nama wajib diisi.'
                                : null,
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Peran / jabatan',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final CommitteeRole role in CommitteeRole.values)
                            ChoiceChip(
                              avatar: Icon(role.icon, size: 18),
                              label: Text(role.label),
                              selected: _role == role,
                              onSelected: (_) => setState(() => _role = role),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(_role.description, style: theme.textTheme.bodySmall),
                      const SizedBox(height: 6),
                      Text(
                        'Peran bawaan adalah Anggota. Ketua panitia dapat '
                        'mengubah status jabatan anggota di daftar anggota grup.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: _submit,
                        icon: const Icon(Icons.login),
                        label: const Text('Masuk ke Aplikasi'),
                      ),
                      const SizedBox(height: 18),
                      const Row(
                        children: <Widget>[
                          Expanded(child: Divider()),
                          Flexible(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'Punya kode invite?',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final ScaffoldMessengerState messenger =
                              ScaffoldMessenger.of(context);
                          final JoinGroupResult? result =
                              await showJoinGroupDialog(
                            context,
                            store: widget.store,
                            initialName: _name.text,
                          );
                          if (result != null) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(result.message)),
                            );
                          }
                        },
                        icon: const Icon(Icons.key_outlined),
                        label: const Text('Gabung Grup dengan Kode Invite'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
