import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/pages/ai_proposals_page.dart';
import 'package:kalaartha/pages/committee_page.dart';
import 'package:kalaartha/pages/dashboard_page.dart';
import 'package:kalaartha/pages/discussion_page.dart';
import 'package:kalaartha/pages/help_page.dart';
import 'package:kalaartha/pages/login_page.dart';
import 'package:kalaartha/pages/finance_page.dart';
import 'package:kalaartha/pages/notifications_settings_page.dart';
import 'package:kalaartha/pages/onboarding_page.dart';
import 'package:kalaartha/pages/profile_page.dart';
import 'package:kalaartha/pages/schedule_tasks_page.dart';
import 'package:kalaartha/pages/team_methods_page.dart';
import 'package:kalaartha/services/connectivity_service.dart';
import 'package:kalaartha/widgets/avatar.dart';
import 'package:kalaartha/widgets/logo.dart';
import 'package:kalaartha/widgets/realtime_status_indicator.dart';
import 'package:kalaartha/state.dart';

/// KalaArtha — Jadwal, Keuangan & Manajemen Proyek Tim dalam Satu
/// Aplikasi Desktop.
///
/// Ditulis dengan Dart & Flutter. Data tersimpan lokal di perangkat
/// pengguna; server MCP Rust opsional dijalankan sendiri oleh pengguna.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KalaArthaApp());
}

class KalaArthaApp extends StatefulWidget {
  const KalaArthaApp({super.key, this.connectivityChecker});

  /// Pemeriksa konektivitas khusus (mis. untuk test); bawaan memakai
  /// lookup DNS ringan.
  final ConnectivityChecker? connectivityChecker;

  @override
  State<KalaArthaApp> createState() => _KalaArthaAppState();
}

class _KalaArthaAppState extends State<KalaArthaApp> {
  late final AppStore _store = AppStore(
    connectivityChecker:
        widget.connectivityChecker ?? defaultConnectivityChecker,
  );

  @override
  void initState() {
    super.initState();
    // Muat preferensi persisten (onboarding, profil, tema) lebih dulu.
    _store.loadPreferences();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  ThemeData _theme(Brightness brightness) {
    final bool light = brightness == Brightness.light;
    // Skema semantik dari token desain: trust blue + teal + oranye aksi,
    // latar terang #F8FAFC / navy gelap #0F172A, teks kontras >= 4.5:1.
    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: _store.accent,
          brightness: brightness,
        ).copyWith(
          primary: _store.accent,
          onPrimary:
              ThemeData.estimateBrightnessForColor(_store.accent) ==
                  Brightness.dark
              ? Colors.white
              : const Color(0xFF0F172A),
          secondary: AppColors.secondary,
          tertiary: AppColors.accent,
          error: light ? AppColors.destructive : AppColors.darkDestructive,
          surface: light ? Colors.white : AppColors.darkCard,
          onSurface: light ? AppColors.foreground : AppColors.darkForeground,
          surfaceContainerHighest: light
              ? AppColors.muted
              : AppColors.darkMuted,
          onSurfaceVariant: light
              ? AppColors.mutedForeground
              : AppColors.darkMutedForeground,
          outline: light ? AppColors.outline : AppColors.darkOutline,
          outlineVariant: light ? AppColors.border : AppColors.darkBorder,
        );
    final TextTheme textTheme = _textTheme(scheme);
    final RoundedRectangleBorder buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // Plus Jakarta Sans (Friendly/Enterprise SaaS); jatuh ke font
      // sistem bila font tidak terpasang di perangkat pengguna.
      fontFamily: 'Plus Jakarta Sans',
      fontFamilyFallback: const <String>[
        'Inter',
        'Segoe UI',
        'Roboto',
        'Helvetica Neue',
        'Arial',
        'sans-serif',
      ],
      textTheme: textTheme,
      scaffoldBackgroundColor: light
          ? AppColors.background
          : AppColors.darkBackground,
      canvasColor: scheme.surface,
      dividerColor: scheme.outlineVariant,
      focusColor: scheme.primary.withOpacity(0.14),
      hoverColor: scheme.primary.withOpacity(0.06),
      highlightColor: scheme.primary.withOpacity(0.08),
      splashColor: scheme.primary.withOpacity(0.10),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: textTheme.bodyMedium,
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: scheme.outline),
        ),
        // Cincin fokus 2px yang jelas untuk navigasi keyboard.
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: buttonShape,
          side: BorderSide(color: scheme.outline),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 48,
        iconColor: scheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        // Di ponsel dialog hampir selebar layar (jarak tepi 16px),
        // bukan terjepit jarak bawaan 40px; isi dialog yang lebar
        // tetap dibatasi lebar maksimumnya sendiri di desktop.
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withOpacity(0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            height: 1.15,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final bool selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12.5),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(
          scheme.onSurfaceVariant.withOpacity(0.45),
        ),
        radius: const Radius.circular(999),
        thickness: WidgetStateProperty.all(8),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return scheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.surfaceContainerHighest;
        }),
      ),
    );
  }

  TextTheme _textTheme(ColorScheme scheme) {
    final Color fg = scheme.onSurface;
    final Color muted = scheme.onSurfaceVariant;
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 34,
        height: 1.15,
        letterSpacing: -0.5,
        fontWeight: FontWeight.w800,
        color: fg,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 28,
        height: 1.2,
        letterSpacing: -0.4,
        fontWeight: FontWeight.w800,
        color: fg,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 23,
        height: 1.25,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w800,
        color: fg,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: fg,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: fg,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 14,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: fg,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 16,
        height: 1.5,
        color: fg,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 14,
        height: 1.5,
        color: fg,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12.5,
        height: 1.45,
        color: muted,
      ),
      labelLarge: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 14,
        height: 1.3,
        fontWeight: FontWeight.w700,
        // Label tombol panjang memotong halus di layar sempit/font
        // besar, bukan overflow.
        overflow: TextOverflow.ellipsis,
        color: fg,
      ),
      labelMedium: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12.5,
        height: 1.3,
        fontWeight: FontWeight.w600,
        overflow: TextOverflow.ellipsis,
        color: fg,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 11.5,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: muted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (BuildContext context, Widget? child) {
        return MaterialApp(
          title: 'KalaArtha',
          debugShowCheckedModeBanner: false,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: _store.themeMode,
          // Font sistem yang sangat besar tetap dihormati sampai
          // 1,3×; di atas itu tata letak ponsel mulai tumpah.
          builder: (BuildContext context, Widget? child) {
            return MediaQuery.withClampedTextScaling(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
              child: child ?? const SizedBox.shrink(),
            );
          },
          locale: _store.language.locale,
          supportedLocales: const <Locale>[Locale('id'), Locale('en')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: !_store.prefsLoaded
              ? const _SplashPage()
              : _store.showOnboarding
              ? OnboardingPage(
                  store: _store,
                  onLocalLogin: _store.finishOnboardingToLogin,
                )
              : _store.loggedIn
              ? AppShell(store: _store)
              : LoginPage(store: _store),
        );
      },
    );
  }
}

/// Layar pembuka singkat selagi preferensi lokal dimuat.
class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            KalaArthaLogo(size: 96),
            SizedBox(height: 20),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _Destination {
  const _Destination(this.icon, this.selectedIcon);

  final IconData icon;
  final IconData selectedIcon;
}

// Ikon Material konsisten: outline saat tidak aktif, filled saat aktif.
// Label mengikuti pilihan Bahasa Indonesia/English di Pengaturan.
const List<_Destination> _destinations = <_Destination>[
  _Destination(Icons.dashboard_outlined, Icons.dashboard),
  _Destination(Icons.event_outlined, Icons.event),
  _Destination(Icons.view_kanban_outlined, Icons.view_kanban),
  _Destination(
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet,
  ),
  _Destination(Icons.groups_outlined, Icons.groups),
  _Destination(Icons.account_tree_outlined, Icons.account_tree),
  _Destination(Icons.forum_outlined, Icons.forum),
  _Destination(Icons.auto_awesome_outlined, Icons.auto_awesome),
  _Destination(Icons.notifications_outlined, Icons.notifications),
  _Destination(Icons.settings_outlined, Icons.settings),
  _Destination(Icons.person_outline, Icons.person),
  _Destination(Icons.help_outline, Icons.help),
];

/// Kerangka desktop: sidebar navigasi di kiri + area konten di kanan,
/// dengan transisi halaman beranimasi.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.store});

  final AppStore store;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    widget.store.startConnectivityMonitoring();
  }

  @override
  void dispose() {
    widget.store.stopConnectivityMonitoring();
    super.dispose();
  }

  void _goTo(int index) => setState(() => _index = index);

  Widget _page() {
    switch (_index) {
      case 1:
        return SchedulePage(store: widget.store);
      case 2:
        return TasksPage(store: widget.store);
      case 3:
        return FinancePage(store: widget.store);
      case 4:
        return TeamMethodsPage(store: widget.store);
      case 5:
        return CommitteePage(store: widget.store);
      case 6:
        return DiscussionPage(
          store: widget.store,
          onOpenSettings: () => _goTo(9),
        );
      case 7:
        return AiProposalsPage(store: widget.store);
      case 8:
        return NotificationsPage(store: widget.store);
      case 9:
        return SettingsPage(store: widget.store, onOpenHelp: () => _goTo(11));
      case 10:
        return ProfilePage(store: widget.store);
      case 11:
        return const HelpPage();
      default:
        return DashboardPage(store: widget.store, goTo: _goTo);
    }
  }

  Widget _pageSwitcher(BuildContext context) {
    return AnimatedSwitcher(
      duration: motionDuration(context, AppMotion.pageMs),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey<int>(_index), child: _page()),
    );
  }

  int? _badgeFor(int index) {
    if (index == 6 && widget.store.unreadDiscussionNotifications > 0) {
      return widget.store.unreadDiscussionNotifications;
    }
    if (index == 7 && widget.store.pendingAiProposalCount > 0) {
      return widget.store.pendingAiProposalCount;
    }
    if (index == 8 && widget.store.unreadNotifications > 0) {
      return widget.store.unreadNotifications;
    }
    return null;
  }

  Future<void> _showMoreMenu(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final int? selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        final ThemeData theme = Theme.of(sheetContext);
        return SafeArea(
          // Bisa digeser di layar pendek/landscape agar tile dan
          // tombol bawah tidak terpotong.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.store.strings.moreMenu,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: widget.store.strings.t('Tutup', 'Close'),
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  widget.store.strings.moreMenuSubtitle,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    for (int i = 4; i < _destinations.length; i++)
                      SizedBox(
                        width: (MediaQuery.sizeOf(sheetContext).width - 52) / 3,
                        height: 92,
                        child: _MoreMenuTile(
                          icon: i == _index
                              ? _destinations[i].selectedIcon
                              : _destinations[i].icon,
                          label: widget.store.strings.destinations[i],
                          selected: i == _index,
                          badge: _badgeFor(i),
                          onTap: () => Navigator.pop(sheetContext, i),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _toggleTheme();
                        },
                        icon: Icon(
                          widget.store.themeMode == ThemeMode.dark
                              ? Icons.light_mode
                              : Icons.dark_mode,
                        ),
                        label: Text(
                          widget.store.themeMode == ThemeMode.dark
                              ? widget.store.strings.lightMode
                              : widget.store.strings.darkMode,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _logout();
                        },
                        icon: const Icon(Icons.logout),
                        label: Text(widget.store.strings.logout),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) _goTo(selected);
  }

  Widget _phoneShell(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final int bottomIndex = _index < 4 ? _index : 4;
    return Scaffold(
      // AppBar ponsel ringkas: merek saja. Nama halaman tampil sekali
      // sebagai judul besar halaman (tidak dobel), status server tetap
      // berupa pil berlabel teks, dan Profil diakses lewat menu
      // Lainnya agar bar atas tidak berdesakan di layar 360px.
      appBar: AppBar(
        toolbarHeight: 56,
        backgroundColor: theme.colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            const KalaArthaLogo(size: 32),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'KalaArtha',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          RealtimeStatusIndicator(
            store: widget.store,
            compact: true,
            onTap: () => _goTo(9),
          ),
          IconButton(
            tooltip: widget.store.strings.notifications,
            onPressed: () => _goTo(8),
            icon: Badge(
              isLabelVisible: widget.store.unreadNotifications > 0,
              label: Text('${widget.store.unreadNotifications}'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(top: false, child: _pageSwitcher(context)),
      bottomNavigationBar: NavigationBar(
        height: 68,
        selectedIndex: bottomIndex,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (int index) {
          if (index < 4) {
            _goTo(index);
          } else {
            _showMoreMenu(context);
          }
        },
        destinations: <Widget>[
          for (int i = 0; i < 4; i++)
            NavigationDestination(
              icon: Icon(_destinations[i].icon),
              selectedIcon: Icon(_destinations[i].selectedIcon),
              label: widget.store.strings.destinations[i],
            ),
          NavigationDestination(
            icon: Badge(
              // Semua pemberitahuan di balik menu Lainnya ikut terhitung:
              // diskusi + usulan AI + notifikasi.
              isLabelVisible:
                  widget.store.unreadDiscussionNotifications +
                      widget.store.pendingAiProposalCount +
                      widget.store.unreadNotifications >
                  0,
              label: Text(
                '${widget.store.unreadDiscussionNotifications + widget.store.pendingAiProposalCount + widget.store.unreadNotifications}',
              ),
              child: const Icon(Icons.grid_view_outlined),
            ),
            selectedIcon: const Icon(Icons.grid_view),
            label: widget.store.strings.more,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, Widget? child) {
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool phone = constraints.maxWidth < 600;
            final bool compact = constraints.maxWidth < 920;
            final Widget shell = phone
                ? _phoneShell(context)
                : Scaffold(
                    body: Row(
                      children: <Widget>[
                        _sidebar(context, compact: compact),
                        const VerticalDivider(width: 1),
                        Expanded(child: _pageSwitcher(context)),
                      ],
                    ),
                  );
            return PopScope(
              canPop: _index == 0,
              onPopInvokedWithResult: (bool didPop, Object? result) {
                if (!didPop && _index != 0) _goTo(0);
              },
              child: shell,
            );
          },
        );
      },
    );
  }

  Widget _sidebar(BuildContext context, {required bool compact}) {
    final ThemeData theme = Theme.of(context);
    return AnimatedContainer(
      duration: motionDuration(context, 260),
      curve: Curves.easeOutCubic,
      width: compact ? 92 : 252,
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.fromLTRB(compact ? 14 : 22, 14, 14, 8),
              child: Row(
                children: <Widget>[
                  const KalaArthaLogo(size: 40),
                  if (!compact) ...<Widget>[
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'KalaArtha',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            widget.store.strings.t(
                              'Jadwal • Keuangan • Tim',
                              'Schedule • Finance • Teams',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: <Widget>[
                  for (int i = 0; i < _destinations.length; i++)
                    _SidebarItem(
                      icon: i == _index
                          ? _destinations[i].selectedIcon
                          : _destinations[i].icon,
                      label: widget.store.strings.destinations[i],
                      selected: i == _index,
                      compact: compact,
                      badge: _badgeFor(i),
                      onTap: () => _goTo(i),
                    ),
                ],
              ),
            ),
            if (!compact)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Profil: avatar + nama dapat diklik menuju Profil,
                    // lengkap dengan titik status online.
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _goTo(10),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                          child: Row(
                            children: <Widget>[
                              Stack(
                                clipBehavior: Clip.none,
                                children: <Widget>[
                                  ProfileAvatar(
                                    name: widget.store.currentUserName,
                                    photoBase64:
                                        widget.store.profilePhotoBase64,
                                    size: 38,
                                  ),
                                  Positioned(
                                    right: -1,
                                    bottom: -1,
                                    child: Container(
                                      width: 13,
                                      height: 13,
                                      decoration: BoxDecoration(
                                        color: widget.store.isOnline == true
                                            ? AppColors.success
                                            : theme.colorScheme.outline,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: theme.colorScheme.surface,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      widget.store.currentUserName,
                                      style: theme.textTheme.titleSmall,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${widget.store.actingRole?.label ?? ''}'
                                      ' • ${widget.store.onlineLabel}',
                                      style: theme.textTheme.bodySmall,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RealtimeStatusIndicator(
                        store: widget.store,
                        onTap: () => _goTo(9),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _logout,
                      icon: const Icon(Icons.logout),
                      label: Text(widget.store.strings.logout),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: <Widget>[
                  RealtimeStatusIndicator(
                    store: widget.store,
                    iconOnly: true,
                    onTap: () => _goTo(9),
                  ),
                  const SizedBox(height: 6),
                  IconButton(
                    tooltip:
                        '${widget.store.strings.profile} (${widget.store.onlineLabel})',
                    icon: ProfileAvatar(
                      name: widget.store.currentUserName,
                      photoBase64: widget.store.profilePhotoBase64,
                      size: 34,
                    ),
                    onPressed: () => _goTo(10),
                  ),
                  IconButton(
                    tooltip: widget.store.strings.logout,
                    icon: const Icon(Icons.logout),
                    onPressed: _logout,
                  ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: compact
                  ? IconButton(
                      tooltip: widget.store.themeMode == ThemeMode.dark
                          ? widget.store.strings.lightMode
                          : widget.store.strings.darkMode,
                      icon: Icon(
                        widget.store.themeMode == ThemeMode.dark
                            ? Icons.light_mode
                            : Icons.dark_mode,
                      ),
                      onPressed: _toggleTheme,
                    )
                  : OutlinedButton.icon(
                      onPressed: _toggleTheme,
                      icon: Icon(
                        widget.store.themeMode == ThemeMode.dark
                            ? Icons.light_mode
                            : Icons.dark_mode,
                      ),
                      label: Text(
                        widget.store.themeMode == ThemeMode.dark
                            ? widget.store.strings.lightMode
                            : widget.store.strings.darkMode,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    widget.store.logout();
  }

  void _toggleTheme() {
    widget.store.setThemeMode(
      widget.store.themeMode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark,
    );
  }
}

class _SidebarItem extends StatefulWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  final int? badge;

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool active = widget.selected || _hovered;
    final Color foreground = widget.selected
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurface;
    final Widget content = AnimatedContainer(
      duration: motionDuration(context, 180),
      curve: Curves.easeOut,
      margin: const EdgeInsets.only(bottom: 4),
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 0 : 14,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: widget.selected
            ? theme.colorScheme.primary
            : active
            ? theme.colorScheme.primary.withOpacity(0.10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        boxShadow: widget.selected
            ? <BoxShadow>[
                BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: widget.compact
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Badge(
                  isLabelVisible: widget.badge != null,
                  label: Text('${widget.badge ?? 0}'),
                  child: Icon(widget.icon, color: foreground, size: 22),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 10.5,
                    height: 1.1,
                    fontWeight: widget.selected
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
              ],
            )
          : Row(
              children: <Widget>[
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Icon(widget.icon, color: foreground, size: 22),
                    if (widget.badge != null && widget.compact)
                      Positioned(
                        right: -9,
                        top: -7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.error,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${widget.badge}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (!widget.compact) ...<Widget>[
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      widget.label,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: widget.selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                  if (widget.badge != null)
                    TagBadge(count: widget.badge!, selected: widget.selected),
                ],
              ],
            ),
    );
    // Semantik tombol + fokus keyboard terlihat + target minimal 44px.
    final Widget item = Semantics(
      button: true,
      selected: widget.selected,
      label: widget.badge == null
          ? widget.label
          : '${widget.label}, ${widget.badge} belum dibaca',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(14),
          focusColor: theme.colorScheme.primary.withOpacity(0.16),
          hoverColor: Colors.transparent,
          onFocusChange: (bool focused) {
            setState(() => _hovered = focused);
          },
          onHover: (bool hovered) {
            setState(() => _hovered = hovered);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: content,
          ),
        ),
      ),
    );
    return widget.compact ? Tooltip(message: widget.label, child: item) : item;
  }
}

class _MoreMenuTile extends StatelessWidget {
  const _MoreMenuTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHighest.withOpacity(0.55),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Badge(
                isLabelVisible: badge != null,
                label: Text('${badge ?? 0}'),
                child: Icon(
                  icon,
                  size: 27,
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TagBadge extends StatelessWidget {
  const TagBadge({super.key, required this.count, required this.selected});

  final int count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: selected
            ? Colors.white.withOpacity(0.25)
            : theme.colorScheme.error,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
