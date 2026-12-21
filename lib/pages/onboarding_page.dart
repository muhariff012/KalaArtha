import 'package:flutter/material.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/join_group_dialog.dart';
import 'package:kalaartha/widgets/logo.dart';

/// Onboarding pertama kali: 3 slide pengenalan, ditutup formulir
/// nama + peran. Tanpa login/password — langsung masuk mode lokal.
/// Pilihan sekunder menuju halaman masuk akun lokal.
///
/// Hanya tampil pertama kali (flag persisten di [AppStore]); dapat
/// dibuka lagi dari Pengaturan. Animasi menghormati reduced-motion.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.store,
    required this.onLocalLogin,
  });

  final AppStore store;

  /// Tandai onboarding selesai lalu tampilkan halaman login.
  final VoidCallback onLocalLogin;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  // Default peran paling aman: Anggota. Pengguna baru tidak langsung
  // memegang peran paling berkuasa (Ketua) tanpa memilihnya sendiri.
  CommitteeRole _role = CommitteeRole.anggota;
  final FocusNode _nameFocus = FocusNode();
  bool _attempted = false;
  int _page = 0;

  static const int _pageCount = 3;

  @override
  void initState() {
    super.initState();
    _name.text = widget.store.profileName;
  }

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _controller.animateToPage(
      page,
      duration: motionDuration(context, 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _finish() {
    setState(() => _attempted = true);
    if (!(_formKey.currentState?.validate() ?? false)) {
      // Error harus terlihat: pesan merah di bawah kolom + fokus
      // langsung diarahkan ke kolom nama yang kosong.
      _nameFocus.requestFocus();
      return;
    }
    widget.store.completeOnboarding(name: _name.text, role: _role);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool last = _page == _pageCount - 1;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              children: <Widget>[
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: last ? null : () => _goTo(_pageCount - 1),
                    child: const Text('Lewati'),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (int page) => setState(() => _page = page),
                    children: <Widget>[
                      _slide(
                        context,
                        visual: const KalaArthaLogo(size: 128),
                        title: 'Selamat datang di KalaArtha',
                        body: 'Jadwal, keuangan, dan struktur panitia '
                            'dalam satu aplikasi desktop. Kala berarti '
                            'waktu, artha berarti nilai — keduanya '
                            'dikelola rapi di sini.',
                      ),
                      _slide(
                        context,
                        visual: _iconVisual(
                          context,
                          Icons.account_tree,
                        ),
                        title: 'Struktur panitia & peran',
                        body: 'Ketua, Wakil, Sekretaris, Bendahara, '
                            'Koordinator, dan Anggota tersusun seperti '
                            'pohon jabatan. Bagikan kode invite grup '
                            'agar pengguna lain bergabung, lalu lihat '
                            'nama profil dan status jabatan mereka di '
                            'daftar anggota.',
                      ),
                      _finalSlide(context),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Semantics(
                  label: 'Slide ${_page + 1} dari $_pageCount',
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (int i = 0; i < _pageCount; i++)
                        AnimatedContainer(
                          duration: motionDuration(context, 240),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _page ? 28 : 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    if (_page > 0)
                      OutlinedButton.icon(
                        onPressed: () => _goTo(_page - 1),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Kembali'),
                      ),
                    const Spacer(),
                    if (!last)
                      FilledButton.icon(
                        onPressed: () => _goTo(_page + 1),
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Lanjut'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconVisual(BuildContext context, IconData icon, {double size = 128}) {
    final ThemeData theme = Theme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.12),
        borderRadius: BorderRadius.circular(36),
      ),
      child: Icon(icon, size: size / 2, color: theme.colorScheme.primary),
    );
  }

  Widget _slide(
    BuildContext context, {
    required Widget visual,
    required String title,
    required String body,
  }) {
    final ThemeData theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 24),
          visual,
          const SizedBox(height: 32),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 14),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _finalSlide(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Form(
        key: _formKey,
        autovalidateMode: _attempted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(child: _iconVisual(context, Icons.lock_person, size: 44)),
            const SizedBox(height: 6),
            Text(
              'Terkunci per peran, diingatkan otomatis',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Jadwal hanya dibuat Koordinator, keuangan hanya diubah '
              'Bendahara dan editor pilihan Bendahara, sesudah password keuangan dibuka. Pengingat '
              'jadwal dan tugas bisa dikirim ke Telegram/Discord.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _name,
              focusNode: _nameFocus,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Nama Anda',
                hintText: 'mis. Alya',
                prefixIcon: Icon(Icons.person_outline),
                helperText: 'Cukup nama — tanpa login dan password.',
              ),
              validator: (String? value) => (value?.trim().isEmpty ?? true)
                  ? 'Nama wajib diisi — isi nama Anda dulu, ya.'
                  : null,
              onFieldSubmitted: (_) => _finish(),
            ),
            const SizedBox(height: 8),
            Text('Peran Anda', style: theme.textTheme.titleSmall),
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
            const SizedBox(height: 6),
            Text(_role.description, style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(
              'Peran bawaan adalah Anggota. Di Mode Lokal peran bisa '
              'diganti-ganti hanya untuk mencoba kunci akses. Ketua panitia '
              'menentukan status jabatan anggota di daftar anggota.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.rocket_launch),
              label: const Text('Mulai'),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ScaffoldMessengerState messenger =
                          ScaffoldMessenger.of(context);
                      final JoinGroupResult? result = await showJoinGroupDialog(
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
                    label: const Text('Gabung Grup'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.onLocalLogin,
                    icon: const Icon(Icons.computer_outlined),
                    label: const Text('Akun Lokal'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
