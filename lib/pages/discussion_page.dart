import 'package:flutter/material.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/avatar.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/realtime_status_indicator.dart';

/// Halaman Diskusi panitia aktif.
///
/// Lonceng di kepala halaman menunjukkan badge jumlah pemberitahuan
/// diskusi yang belum dibaca; mengetuknya menandai pemberitahuan
/// diskusi sebagai dibaca. Pesan baru dari anggota lain yang tiba
/// lewat sinkronisasi real-time dibuatkan notifikasi oleh
/// [AppStore], jadi badge ini juga tampil di menu Diskusi.
class DiscussionPage extends StatefulWidget {
  const DiscussionPage({super.key, required this.store, this.onOpenSettings});

  final AppStore store;

  /// Buka Pengaturan (panduan server real-time) dari indikator.
  final VoidCallback? onOpenSettings;

  @override
  State<DiscussionPage> createState() => _DiscussionPageState();
}

class _DiscussionPageState extends State<DiscussionPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send() {
    final bool sent = widget.store.addDiscussionMessage(_controller.text);
    if (!sent) return;
    _controller.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, Widget? child) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final AppStore store = widget.store;
    final bool english = store.isEnglish;
    final int unread = store.unreadDiscussionNotifications;
    final List<DiscussionMessage> messages = store.activeDiscussionMessages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: store.strings.discussion,
          subtitle: unread > 0
              ? store.strings.t(
                  '$unread pemberitahuan diskusi belum dibaca',
                  '$unread unread discussion notifications',
                )
              : store.strings.t(
                  'Diskusi panitia acara aktif',
                  'Discussion for the active committee',
                ),
          actions: <Widget>[
            RealtimeStatusIndicator(
              store: store,
              compact: MediaQuery.sizeOf(context).width < 600,
              onTap: widget.onOpenSettings,
            ),
            IconButton.filledTonal(
              key: const ValueKey<String>('discussion-bell'),
              tooltip: unread > 0
                  ? store.strings.t(
                      'Lonceng diskusi: $unread belum dibaca. '
                          'Ketuk untuk menandai dibaca',
                      'Discussion bell: $unread unread. '
                          'Tap to mark as read',
                    )
                  : store.strings.t(
                      'Lonceng diskusi: tidak ada pemberitahuan baru',
                      'Discussion bell: no new notifications',
                    ),
              onPressed: unread == 0
                  ? null
                  // Badge yang hilang adalah umpan baliknya; tanpa
                  // SnackBar agar tidak menutupi kolom/tombol kirim.
                  : store.markDiscussionNotificationsRead,
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: Icon(
                  unread > 0
                      ? Icons.notifications_active
                      : Icons.notifications_outlined,
                ),
              ),
            ),
          ],
        ),
        Expanded(
          child: messages.isEmpty
              ? SingleChildScrollView(
                  padding: pagePadding(context),
                  child: HoverCard(
                    child: EmptyState(
                      icon: Icons.forum_outlined,
                      message: store.strings.t(
                        'Belum ada pesan diskusi. Tulis pesan pertama '
                            'untuk panitia di bawah.',
                        'No discussion messages yet. Write the first '
                            'message for the committee below.',
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: pagePadding(context),
                  itemCount: messages.length,
                  itemBuilder: (BuildContext context, int index) =>
                      _messageBubble(context, messages[index]),
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
              8,
              MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
              16,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const ValueKey<String>('discussion-input'),
                    controller: _controller,
                    enabled: !store.activeEventLocked,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: store.activeEventLocked
                          ? store.strings.t(
                              'Acara ditutup, diskusi terkunci',
                              'Event closed, discussion locked',
                            )
                          : store.strings.t(
                              'Tulis pesan untuk panitia…',
                              'Write a message for the committee…',
                            ),
                      prefixIcon: const Icon(Icons.forum_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Di ponsel tombol kirim ikon saja (target 48px) agar
                // kolom tulis lega; label tetap ada untuk pembaca layar.
                if (MediaQuery.sizeOf(context).width < 600)
                  IconButton.filled(
                    key: const ValueKey<String>('discussion-send'),
                    tooltip: english ? 'Send' : 'Kirim',
                    onPressed: store.activeEventLocked ? null : _send,
                    icon: const Icon(Icons.send),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  )
                else
                  FilledButton.icon(
                    key: const ValueKey<String>('discussion-send'),
                    onPressed: store.activeEventLocked ? null : _send,
                    icon: const Icon(Icons.send),
                    label: Text(english ? 'Send' : 'Kirim'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _messageBubble(BuildContext context, DiscussionMessage message) {
    final ThemeData theme = Theme.of(context);
    final bool mine =
        message.author.trim().toLowerCase() ==
        widget.store.actorName.trim().toLowerCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (!mine) ...<Widget>[
            ProfileAvatar(name: message.author, size: 36),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width < 600
                    ? MediaQuery.sizeOf(context).width * 0.78
                    : 560,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  color: mine
                      ? theme.colorScheme.primaryContainer
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      mine
                          ? widget.store.strings.t('Kamu', 'You')
                          : message.author,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SelectableText(message.body),
                    const SizedBox(height: 5),
                    Text(
                      '${formatTanggalSingkat(message.createdAt)} • '
                      '${labelRelatif(message.createdAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (mine) ...<Widget>[
            const SizedBox(width: 10),
            ProfileAvatar(
              name: message.author,
              photoBase64: widget.store.profilePhotoBase64,
              size: 36,
            ),
          ],
        ],
      ),
    );
  }
}
