import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kalaartha/design_tokens.dart';

/// Padding isi halaman: ringkas di ponsel, lega di desktop.
/// Navigasi bawah sudah di luar area gulir (Scaffold), jadi padding
/// bawah ponsel tidak perlu besar — cukup ruang napas terakhir.
EdgeInsets pagePadding(BuildContext context) {
  final double width = MediaQuery.sizeOf(context).width;
  if (width < 600) return const EdgeInsets.fromLTRB(16, 6, 16, 32);
  return const EdgeInsets.fromLTRB(28, 12, 28, 28);
}

/// Kepala halaman: judul besar + subjudul + aksi di kanan.
/// Di ponsel aksi turun ke bawah judul agar tidak berebut lebar.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool phone = MediaQuery.sizeOf(context).width < 600;
    final List<Widget> visibleActions =
        actions.where((Widget action) => action is! SizedBox).toList();
    final Widget heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            title,
            style: phone
                ? theme.textTheme.headlineSmall?.copyWith(fontSize: 22)
                : theme.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style:
              (phone ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium)
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(16, 12, 16, 4)
          : const EdgeInsets.fromLTRB(32, 28, 32, 8),
      child: phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                heading,
                if (visibleActions.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  _phoneActions(visibleActions),
                ],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: heading),
                Flexible(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 10,
                    children: visibleActions,
                  ),
                ),
              ],
            ),
    );
  }

  /// Aksi header di ponsel dibuat rata lebar agar enak dijangkau
  /// jempol dan tidak terlihat timpang: 1 aksi selebar layar,
  /// 2 aksi berdampingan sama lebar, 3 aksi menjadi 2 + 1 selebar
  /// layar (aksi utama terakhir), 4 aksi menjadi grid 2×2.
  /// Pengecualian: aksi ikon kecil (mis. lonceng diskusi) tetap
  /// ukuran alami, dan SegmentedButton selalu selebar layar.
  Widget _phoneActions(List<Widget> actions) {
    if (actions.any((Widget action) => action is IconButton)) {
      return Wrap(spacing: 10, runSpacing: 10, children: actions);
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double full = constraints.maxWidth;
        final double half = (full - 10) / 2;
        final bool hasSegmented = actions.any(
          (Widget action) => action is SegmentedButton,
        );
        double widthFor(int index) {
          if (actions[index] is SegmentedButton || hasSegmented) return full;
          if (actions.length == 1) return full;
          if (actions.length == 3 && index == 2) return full;
          return half;
        }

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (int i = 0; i < actions.length; i++)
              SizedBox(width: widthFor(i), child: actions[i]),
          ],
        );
      },
    );
  }
}

/// Kartu dengan efek hover desktop (terangkat + bayangan) dan animasi halus.
class HoverCard extends StatefulWidget {
  const HoverCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  State<HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<HoverCard> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool highlighted = _hovered || _focused;
    final Widget card = AnimatedContainer(
      duration: motionDuration(context, 180),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(
        0,
        highlighted && !reducedMotion(context) ? -2 : 0,
        0,
      ),
      padding: MediaQuery.sizeOf(context).width < 600 &&
              widget.padding == const EdgeInsets.all(20)
          ? const EdgeInsets.all(14)
          : widget.padding,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: _focused
              ? theme.colorScheme.primary
              : highlighted
                  ? theme.colorScheme.primary.withOpacity(0.45)
                  : theme.colorScheme.outlineVariant,
          width: _focused ? 2 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color:
                const Color(0xFF0F172A).withOpacity(highlighted ? 0.12 : 0.04),
            blurRadius: highlighted ? 20 : 8,
            offset: Offset(0, highlighted ? 8 : 2),
          ),
        ],
      ),
      child: Material(color: Colors.transparent, child: widget.child),
    );
    if (widget.onTap == null) {
      return MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: card,
      );
    }
    return Semantics(
      button: true,
      child: Focus(
        onFocusChange: (bool focused) {
          setState(() => _focused = focused);
        },
        onKeyEvent: (FocusNode node, KeyEvent event) {
          if (event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.enter ||
                  event.logicalKey == LogicalKeyboardKey.space)) {
            widget.onTap?.call();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(onTap: widget.onTap, child: card),
        ),
      ),
    );
  }
}

/// Judul seksi di dalam kartu.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.icon,
    this.trailing,
  });

  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Widget heading = Row(
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
    if (trailing == null) return heading;
    // Di ponsel, tombol aksi berlabel panjang turun selebar kartu di
    // bawah judul (enak dijangkau, judul tidak terjepit); tautan teks
    // dan label status tetap sebaris dengan judul.
    if (MediaQuery.sizeOf(context).width < 600 &&
        (trailing is FilledButton ||
            trailing is OutlinedButton ||
            trailing is ElevatedButton)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          heading,
          const SizedBox(height: 10),
          // Label tombol sangat panjang/font besar menyusut halus
          // mengikuti lebar kartu, bukan overflow.
          FittedBox(fit: BoxFit.scaleDown, child: trailing!),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: heading),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: trailing!,
          ),
        ),
      ],
    );
  }
}

/// Angka yang beranimasi menghitung naik saat pertama tampil / berubah.
class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
  });

  final int value;
  final String Function(int value) formatter;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: formatter(value),
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: value.toDouble()),
          duration: motionDuration(context, 900),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double animated, Widget? child) {
            return Text(formatter(animated.round()), style: style);
          },
        ),
      ),
    );
  }
}

/// Label kecil berwarna (mis. nama tim / metode / prioritas).
class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.40)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 30,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Progress bar beranimasi implisit.
class AnimatedProgress extends StatelessWidget {
  const AnimatedProgress({super.key, required this.value, this.height = 10});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.clamp(0, 1).toDouble()),
      duration: motionDuration(context, 800),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double animated, Widget? child) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: animated,
            minHeight: height,
            backgroundColor: theme.colorScheme.onSurface.withOpacity(0.08),
            color: theme.colorScheme.primary,
          ),
        );
      },
    );
  }
}

/// Banner penjelasan akses terkunci (peran tidak berhak mengubah data).
class LockBanner extends StatelessWidget {
  const LockBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.lock_outline, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// Banner penjelasan konsep (mis. beda Panitia vs Tim & Metode),
/// agar pengguna baru tidak perlu menebak-nebak istilah.
class ConceptBanner extends StatelessWidget {
  const ConceptBanner({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.07),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.primary.withOpacity(0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// Dialog konfirmasi penghapusan yang konsisten di seluruh aplikasi:
/// menyebut nama item, tombol Batal selalu tersedia, dan penghapusan
/// tetap bisa diurungkan lewat SnackBar setelahnya.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String itemName,
  String? detail,
}) async {
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      final ThemeData theme = Theme.of(dialogContext);
      return AlertDialog(
        icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
        title: Text(title),
        content: SizedBox(
          width: 420,
          child: Text(
            '"$itemName" akan dihapus.'
            '${detail == null ? '' : ' $detail'} '
            'Setelah dihapus, Anda masih bisa mengurungkannya '
            'lewat tombol Urungkan yang muncul di bawah layar.',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Hapus'),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}

/// SnackBar hasil penghapusan dengan aksi Urungkan yang benar-benar
/// mengembalikan data (pola yang sama untuk jadwal/tugas/transaksi/
/// jabatan).
void showUndoSnackBar(
  BuildContext context, {
  required String message,
  required VoidCallback onUndo,
}) {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 8),
      action: SnackBarAction(label: 'Urungkan', onPressed: onUndo),
    ),
  );
}

/// Alert wajib sesudah Ketua membuat/mengganti password keuangan.
/// Password tidak pernah ditampilkan di alert ini.
Future<void> showFinancePasswordAlert(BuildContext context) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) => AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded, size: 36),
      title: const Text('Password untuk Tim Keuangan'),
      content: const Text(
        'Password ini digunakan untuk tim keuangan (Bendahara). '
        'Berikan password ini hanya kepada Bendahara/tim keuangan, '
        'jangan dibagikan ke anggota lain. AI tidak dapat mengakses '
        'keuangan.',
      ),
      actions: <Widget>[
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(
              const ClipboardData(
                text: 'Pengingat: password keuangan KalaArtha hanya untuk '
                    'Bendahara/tim keuangan, jangan dibagikan ke anggota '
                    'lain.',
              ),
            );
            if (dialogContext.mounted) {
              ScaffoldMessenger.of(dialogContext).showSnackBar(
                const SnackBar(content: Text('Pengingat disalin.')),
              );
            }
          },
          icon: const Icon(Icons.copy),
          label: const Text('Salin Pengingat'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );
}
