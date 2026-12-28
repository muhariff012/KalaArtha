import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/services/ai_team_service.dart';
import 'package:kalaartha/services/excel_export.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/avatar.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/join_group_dialog.dart';

/// Halaman Panitia: pohon struktur jabatan, pembagian tugas, pemberian
/// penunjukan Bendahara oleh Ketua, pembuatan panitia baru, dan AI.
class CommitteePage extends StatelessWidget {
  CommitteePage({super.key, required this.store});

  final AppStore store;
  final GlobalKey _treeKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final Committee? committee = store.activeCommittee;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: 'Struktur Panitia',
          subtitle: committee == null
              ? 'Belum ada panitia. Buat panitia baru atau gunakan AI.'
              : '${committee.name}'
                  '${committee.eventName.isEmpty ? '' : ' • ${committee.eventName}'}'
                  ' • acara ${formatTanggalSingkat(committee.eventDate)}'
                  ' • ${committee.eventStatus.label}'
                  '${committee.isSample ? ' • DATA CONTOH' : ''}',
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: () => _showJoinGroup(context),
              icon: const Icon(Icons.key_outlined),
              label: const Text('Gabung Grup'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () => _showCreateCommittee(context),
              icon: const Icon(Icons.group_add),
              label: const Text('Buat Panitia'),
            ),
            const SizedBox(width: 10),
            if (committee != null) ...<Widget>[
              OutlinedButton.icon(
                onPressed: () => _showDownloadStructure(context, committee),
                icon: const Icon(Icons.download),
                label: const Text('Unduh Struktur'),
              ),
              const SizedBox(width: 10),
            ],
            FilledButton.icon(
              onPressed: () => _showAiDialog(context),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Buat dengan AI'),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (store.committees.length > 1) ...<Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final Committee c in store.committees)
                        ChoiceChip(
                          avatar: const Icon(Icons.groups, size: 18),
                          label: Text(c.name),
                          selected: c.id == committee?.id,
                          onSelected: (_) => store.setActiveCommittee(c.id),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (committee == null)
                  const HoverCard(
                    child: EmptyState(
                      icon: Icons.account_tree_outlined,
                      message: 'Belum ada panitia. Setiap orang dapat membuat '
                          'panitia baru; struktur jabatan awal dibuat otomatis.',
                    ),
                  )
                else ...<Widget>[
                  const ConceptBanner(
                    icon: Icons.account_tree_outlined,
                    message: 'Panitia adalah struktur orang dan jabatan '
                        'untuk satu acara (Ketua, Bendahara, Koordinator, '
                        'Anggota) — di sinilah peran dan akses ditentukan. '
                        'Beda dengan menu Tim & Metode, yang berisi '
                        'kelompok kerja dan teori manajemen proyek untuk '
                        'membuat jadwal serta tugas.',
                  ),
                  const SizedBox(height: 18),
                  _inviteCard(context, committee),
                  const SizedBox(height: 18),
                  _eventLifecycleCard(context, committee),
                  const SizedBox(height: 18),
                  _membersCard(context, committee),
                  const SizedBox(height: 18),
                  _actingCard(context, committee),
                  const SizedBox(height: 18),
                  if (store
                      .divisionsWithoutHead(committee)
                      .isNotEmpty) ...<Widget>[
                    _missingHeadBanner(context, committee),
                    const SizedBox(height: 18),
                  ],
                  RepaintBoundary(
                    key: _treeKey,
                    child: HoverCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          SectionTitle(
                            title: 'Pohon Jabatan',
                            icon: Icons.account_tree,
                            trailing: TextButton.icon(
                              onPressed: () => _showAddPosition(context, null),
                              icon: const Icon(Icons.add),
                              label: const Text('Tambah Jabatan'),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Arahkan kursor ke jabatan/divisi (ikon info '
                            'di kanan node) untuk melihat '
                            'ringkasan tugasnya. Klik jabatan untuk penjelasan '
                            'tugas, pembagian tugas, dan pengaturan akses.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 14),
                          for (final ({Position position, int depth}) node
                              in committee.flattenedTree())
                            _positionNode(context, node.position, node.depth),
                          if (committee.members.any(
                            (GroupMember m) =>
                                m.role == CommitteeRole.anggota &&
                                m.division.trim().isEmpty,
                          )) ...<Widget>[
                            const SizedBox(height: 10),
                            const SectionTitle(
                              title: 'Belum Ada Divisi',
                              icon: Icons.help_outline,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Akun berikut sudah bergabung tetapi belum '
                              'diberi divisi oleh Ketua. Mereka tetap '
                              'tampil di pohon di bawah Ketua sampai '
                              'ditempatkan ke divisi.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                for (final GroupMember member
                                    in committee.members.where(
                                  (GroupMember m) =>
                                      m.role == CommitteeRole.anggota &&
                                      m.division.trim().isEmpty,
                                ))
                                  Chip(
                                    avatar: ProfileAvatar(
                                      name: member.profileName,
                                      photoBase64: member.photoBase64,
                                      photoUrl: member.photoUrl,
                                      size: 24,
                                    ),
                                    label: Text(
                                      '${member.profileName} • '
                                      'belum ada divisi',
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Satu tombol unduh struktur; format dipilih di dialog agar
  /// kepala halaman tidak padat (temuan heuristik: 5 tombol aksi).
  Future<void> _showDownloadStructure(
    BuildContext context,
    Committee committee,
  ) async {
    final String? format = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Unduh Struktur'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.table_view_outlined),
                title: const Text('Excel (.xlsx)'),
                subtitle: const Text(
                  'Struktur organisasi, anggota, dan tugas '
                  'dalam bentuk tabel.',
                ),
                onTap: () => Navigator.of(dialogContext).pop('excel'),
              ),
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: const Text('Gambar PNG'),
                subtitle: const Text(
                  'Gambar pohon jabatan seperti yang tampil '
                  'di halaman ini.',
                ),
                onTap: () => Navigator.of(dialogContext).pop('png'),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (!context.mounted || format == null) return;
    if (format == 'excel') {
      await _downloadStructureExcel(context, committee);
    } else {
      await _downloadStructurePng(context, committee);
    }
  }

  Future<void> _downloadStructureExcel(
    BuildContext context,
    Committee committee,
  ) async {
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: 'Unduh struktur organisasi Excel',
      fileName: structureExcelFileName(committee, DateTime.now()),
      bytes: buildStructureWorkbook(
        committee: committee,
        tasks: store.tasks
            .where((TaskItem t) => t.committeeId == committee.id)
            .toList(),
      ),
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    if (context.mounted && saved != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Struktur organisasi Excel diunduh.')),
      );
    }
  }

  Future<void> _downloadStructurePng(
    BuildContext context,
    Committee committee,
  ) async {
    final BuildContext? treeContext = _treeKey.currentContext;
    if (treeContext == null) return;
    final RenderRepaintBoundary boundary =
        treeContext.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return;
    final String base = structureExcelFileName(committee, DateTime.now())
        .replaceAll('.xlsx', '.png');
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: 'Unduh gambar pohon struktur',
      fileName: base,
      bytes: byteData.buffer.asUint8List(),
      mimeType: 'image/png',
    );
    if (context.mounted && saved != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gambar pohon struktur diunduh.')),
      );
    }
  }

  Future<void> _showJoinGroup(BuildContext context) async {
    final JoinGroupResult? result = await showJoinGroupDialog(
      context,
      store: store,
    );
    if (result != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
    }
  }

  Widget _eventLifecycleCard(BuildContext context, Committee committee) {
    final ThemeData theme = Theme.of(context);
    final bool isChair = store.actingRole == CommitteeRole.ketua;
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Status Acara, LPJ & Penutupan',
            icon: Icons.flag_outlined,
            trailing: TagChip(
              label: committee.eventStatus.label,
              color: committee.isClosed
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            committee.isClosed
                ? 'Acara ditutup ${committee.closedBy.isEmpty ? '' : 'oleh ${committee.closedBy}'} '
                    'dan datanya terkunci read-only. LPJ tetap dapat '
                    'diunduh dari halaman Keuangan.'
                : 'Alur: Persiapan → Berjalan → Selesai → Pelaporan LPJ '
                    '→ Ditutup. Isi narasi, peserta, evaluasi, sisa '
                    'dana, dan serah terima sebelum menutup acara.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final EventStatus status in EventStatus.values)
                if (status != EventStatus.ditutup)
                  ChoiceChip(
                    label: Text(status.label),
                    selected: committee.eventStatus == status,
                    onSelected: isChair && !committee.isClosed
                        ? (_) => store.setEventStatus(status)
                        : null,
                  ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: committee.isClosed
                    ? null
                    : () => _showEventReportDialog(context, committee),
                icon: const Icon(Icons.description_outlined),
                label: const Text('Isi Data LPJ & Evaluasi'),
              ),
              OutlinedButton.icon(
                onPressed: () => _exportBackup(context, committee),
                icon: const Icon(Icons.backup_outlined),
                label: const Text('Backup Acara'),
              ),
              OutlinedButton.icon(
                onPressed: () => _importBackup(context),
                icon: const Icon(Icons.restore_outlined),
                label: const Text('Restore Backup'),
              ),
              if (!committee.isClosed)
                FilledButton.icon(
                  onPressed: isChair
                      ? () => _confirmCloseEvent(context, committee)
                      : null,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Tutup Acara (Kunci Data)'),
                )
              else
                FilledButton.icon(
                  onPressed: isChair ? store.reopenEvent : null,
                  icon: const Icon(Icons.lock_open_outlined),
                  label: const Text('Buka Kembali untuk Revisi'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmCloseEvent(
    BuildContext context,
    Committee committee,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Tutup acara dan kunci data?'),
        content: const Text(
          'Setelah ditutup, transaksi, tugas, jadwal, jabatan, dan '
          'pagu acara ini tidak dapat diubah. LPJ tetap dapat '
          'diunduh. Ketua dapat membuka kembali untuk revisi resmi '
          'dan tindakan itu tercatat di audit.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Tutup & Kunci'),
          ),
        ],
      ),
    );
    if (confirmed == true) store.closeEvent();
  }

  Future<void> _showEventReportDialog(
    BuildContext context,
    Committee committee,
  ) async {
    final TextEditingController location =
        TextEditingController(text: committee.eventLocation);
    final TextEditingController institution =
        TextEditingController(text: committee.institution);
    final TextEditingController supervisor =
        TextEditingController(text: committee.supervisorName);
    final TextEditingController target = TextEditingController(
      text: committee.targetParticipants == 0
          ? ''
          : committee.targetParticipants.toString(),
    );
    final TextEditingController actual = TextEditingController(
      text: committee.actualParticipants == 0
          ? ''
          : committee.actualParticipants.toString(),
    );
    final TextEditingController narrative =
        TextEditingController(text: committee.narrative);
    final TextEditingController evaluation =
        TextEditingController(text: committee.evaluation);
    final TextEditingController handover =
        TextEditingController(text: committee.handoverNote);
    final TextEditingController remaining =
        TextEditingController(text: committee.remainingFundDecision);
    Widget field(TextEditingController c, String label, {int lines = 1}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            maxLines: lines,
            decoration: InputDecoration(labelText: label),
          ),
        );
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Data LPJ, Evaluasi & Serah Terima'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                field(location, 'Lokasi acara'),
                field(institution, 'Institusi penyelenggara'),
                field(supervisor, 'Nama pembina (pengesahan LPJ)'),
                Row(
                  children: <Widget>[
                    Expanded(child: field(target, 'Target peserta')),
                    const SizedBox(width: 12),
                    Expanded(child: field(actual, 'Peserta hadir')),
                  ],
                ),
                field(narrative, 'Narasi kegiatan', lines: 4),
                field(evaluation, 'Evaluasi & rekomendasi', lines: 3),
                field(
                  remaining,
                  'Tindak lanjut sisa dana',
                  lines: 2,
                ),
                field(handover, 'Catatan serah terima', lines: 2),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final bool ok = store.updateEventReport(
                eventLocation: location.text,
                institution: institution.text,
                supervisorName: supervisor.text,
                targetParticipants: int.tryParse(target.text) ?? 0,
                actualParticipants: int.tryParse(actual.text) ?? 0,
                narrative: narrative.text,
                evaluation: evaluation.text,
                handoverNote: handover.text,
                remainingFundDecision: remaining.text,
              );
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Data LPJ tersimpan.'
                        : 'Hanya Ketua/Sekretaris/Bendahara yang dapat '
                            'mengisi data LPJ.',
                  ),
                ),
              );
            },
            child: const Text('Simpan Data LPJ'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportBackup(
    BuildContext context,
    Committee committee,
  ) async {
    final String? encoded = store.exportEventBackup();
    if (encoded == null) return;
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: 'Backup satu acara KalaArtha',
      fileName: 'Backup-${committee.name.replaceAll(' ', '-')}.json',
      bytes: Uint8List.fromList(utf8.encode(encoded)),
      mimeType: 'application/json',
    );
    if (context.mounted && saved != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Backup acara tersimpan (tanpa password keuangan).',
          ),
        ),
      );
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final PlatformFile? file = await FilePicker.pickFile(
      dialogTitle: 'Pilih berkas backup acara KalaArtha',
      type: FileType.custom,
      allowedExtensions: <String>['json'],
    );
    if (file == null) return;
    final String text = utf8.decode(await file.readAsBytes());
    Committee? restored;
    try {
      restored = store.importEventBackup(text);
    } on Object {
      restored = null;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            restored == null
                ? 'Berkas backup tidak valid.'
                : 'Backup "${restored.name}" dipulihkan sebagai '
                    'acara terpisah.',
          ),
        ),
      );
    }
  }

  Widget _inviteCard(BuildContext context, Committee committee) {
    final ThemeData theme = Theme.of(context);
    final bool isChair = store.actingRole == CommitteeRole.ketua ||
        store.memberForCommittee(committee)?.role == CommitteeRole.ketua;
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionTitle(
            title: 'Kode Invite Grup',
            icon: Icons.key_outlined,
          ),
          const SizedBox(height: 8),
          Text(
            'Bagikan kode ini kepada orang yang ingin bergabung ke '
            '${committee.name}. Mereka memilih Gabung Grup, memasukkan '
            'kode, lalu masuk sebagai Anggota dengan nama dari profil '
            'mereka.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.45),
                  ),
                ),
                child: SelectableText(
                  committee.inviteCode,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: committee.inviteCode),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Kode invite ${committee.inviteCode} disalin.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Salin Kode'),
              ),
              OutlinedButton.icon(
                onPressed: isChair
                    ? () => _confirmResetInviteCode(context, committee)
                    : null,
                icon: const Icon(Icons.refresh),
                label: const Text('Buat Kode Baru'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isChair
                ? 'Sebagai Ketua, Anda dapat membuat kode baru. Kode '
                    'lama langsung tidak berlaku setelah diganti.'
                : 'Hanya Ketua yang dapat membuat kode baru. Kode lama '
                    'langsung tidak berlaku setelah diganti.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmResetInviteCode(
    BuildContext context,
    Committee committee,
  ) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: const Text('Buat kode invite baru?'),
            content: Text(
              'Kode ${committee.inviteCode} akan langsung tidak berlaku. '
              'Anggota yang sudah bergabung tetap menjadi anggota; '
              'orang yang belum bergabung harus memakai kode baru.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                icon: const Icon(Icons.refresh),
                label: const Text('Buat Kode Baru'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;
    try {
      final String? code = store.resetInviteCode(committee.id);
      if (code == null) {
        throw StateError('Hanya Ketua yang dapat membuat kode baru.');
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kode invite baru: $code')),
        );
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Kode baru belum dapat dibuat. Periksa status jabatan Anda, lalu coba lagi.',
            ),
          ),
        );
      }
    }
  }

  Widget _membersCard(BuildContext context, Committee committee) {
    final ThemeData theme = Theme.of(context);
    final List<GroupMember> members = committee.sortedMembers;
    final bool isChair = store.actingRole == CommitteeRole.ketua;
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Anggota Grup (${members.length})',
            icon: Icons.groups_outlined,
            trailing: null,
          ),
          const SizedBox(height: 6),
          Text(
            'Semua pengguna yang sudah bergabung, dengan nama dari '
            'profil dan status jabatannya.'
            '${isChair ? ' Sebagai Ketua, Anda menunjuk Bendahara dari anggota; Bendahara memilih editor keuangan.' : ''}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (members.isEmpty)
            const EmptyState(
              icon: Icons.group_outlined,
              message: 'Belum ada anggota yang bergabung. Bagikan kode '
                  'invite di atas agar pengguna lain dapat masuk.',
            )
          else
            for (final GroupMember member in members)
              _memberRow(context, committee, member, isChair: isChair),
        ],
      ),
    );
  }

  Widget _memberRow(
    BuildContext context,
    Committee committee,
    GroupMember member, {
    required bool isChair,
  }) {
    final ThemeData theme = Theme.of(context);
    final bool isSelf = store.isCurrentMember(committee, member);
    final bool online =
        isSelf ? (store.isOnline ?? member.isOnline) : member.isOnline;
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isSelf
            ? theme.colorScheme.primary.withValues(alpha: 0.07)
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isSelf
              ? theme.colorScheme.primary.withValues(alpha: 0.55)
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              ProfileAvatar(
                name: member.profileName,
                photoBase64:
                    isSelf ? store.profilePhotoBase64 : member.photoBase64,
                photoUrl: member.photoUrl,
                size: 48,
              ),
              Positioned(
                right: -1,
                bottom: -1,
                child: Semantics(
                  label: online ? 'Online' : 'Offline',
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: online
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
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      member.profileName,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (isSelf)
                      TagChip(
                        label: 'Anda',
                        color: theme.colorScheme.primary,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${member.jabatanLabel} • ${online ? 'Online' : 'Offline'}',
                  style: theme.textTheme.bodySmall,
                ),
                if (MediaQuery.sizeOf(context).width < 600) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      TagChip(
                        label: member.role.label,
                        color: theme.colorScheme.primary,
                      ),
                      if (member.mayEditFinance)
                        const TagChip(
                          label: 'Akses keuangan',
                          color: AppColors.success,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (MediaQuery.sizeOf(context).width >= 600)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                TagChip(
                  label: member.role.label,
                  color: theme.colorScheme.primary,
                ),
                if (member.mayEditFinance)
                  const TagChip(
                    label: 'Akses keuangan',
                    color: AppColors.success,
                  ),
              ],
            ),
          if (isChair)
            IconButton(
              tooltip: 'Ubah jabatan ${member.profileName}',
              onPressed: () => _showEditMember(context, committee, member),
              icon: const Icon(Icons.manage_accounts_outlined),
            ),
        ],
      ),
    );
  }

  Future<void> _showEditMember(
    BuildContext context,
    Committee committee,
    GroupMember member,
  ) async {
    CommitteeRole role = member.role;
    final TextEditingController divisionController =
        TextEditingController(text: member.division);
    bool saving = false;
    final bool isSelf = store.isCurrentMember(committee, member);
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            final ThemeData theme = Theme.of(context);
            return AlertDialog(
              title: Text('Jabatan ${member.profileName}'),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        ProfileAvatar(
                          name: member.profileName,
                          photoBase64: isSelf
                              ? store.profilePhotoBase64
                              : member.photoBase64,
                          photoUrl: member.photoUrl,
                          size: 48,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Nama diambil dari profil anggota. Status '
                            'saat ini: ${member.jabatanLabel}.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<CommitteeRole>(
                      initialValue: role,
                      decoration: const InputDecoration(
                        labelText: 'Status jabatan',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                      items: <DropdownMenuItem<CommitteeRole>>[
                        for (final CommitteeRole value in CommitteeRole.values)
                          DropdownMenuItem<CommitteeRole>(
                            value: value,
                            enabled: !(isSelf &&
                                member.role == CommitteeRole.ketua &&
                                value != CommitteeRole.ketua),
                            child: Row(
                              children: <Widget>[
                                Icon(value.icon, size: 20),
                                const SizedBox(width: 8),
                                Text(value.label),
                              ],
                            ),
                          ),
                      ],
                      onChanged: saving
                          ? null
                          : (CommitteeRole? value) {
                              if (value != null) {
                                setState(() => role = value);
                              }
                            },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: divisionController,
                      decoration: const InputDecoration(
                        labelText: 'Divisi (kosong = belum ada divisi)',
                        helperText: 'Pohon otomatis memindahkan akun ini ke '
                            'cabang divisi tersebut, di bawah ketua '
                            'divisinya.',
                        helperMaxLines: 3,
                        prefixIcon: Icon(Icons.groups_outlined),
                      ),
                    ),
                    if (isSelf &&
                        member.role == CommitteeRole.ketua) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        'Anda tidak dapat menurunkan jabatan sendiri. '
                        'Untuk menyerahkan Ketua, ubah anggota lain '
                        'menjadi Ketua.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    if (role == CommitteeRole.ketua &&
                        member.role != CommitteeRole.ketua) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        'Ketua lama akan menjadi Wakil Ketua.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color:
                            theme.colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            Icons.account_balance_wallet_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              role == CommitteeRole.bendahara
                                  ? 'Bendahara adalah pemilik utama '
                                      'keuangan dan memilih sendiri siapa '
                                      'editor keuangan lainnya.'
                                  : 'Editor keuangan dipilih oleh '
                                      'Bendahara dari menu Keuangan, '
                                      'bukan oleh Ketua.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          setState(() => saving = true);
                          try {
                            final bool updated = store.updateGroupMember(
                              memberId: member.id,
                              role: role,
                              division: divisionController.text,
                            );
                            if (!updated) {
                              throw StateError(
                                'Hanya Ketua yang dapat mengubah jabatan.',
                              );
                            }
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${member.profileName} kini berstatus '
                                    '${member.jabatanLabel}.',
                                  ),
                                ),
                              );
                            }
                          } on Object {
                            if (dialogContext.mounted) {
                              setState(() => saving = false);
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Jabatan belum dapat diubah. Periksa '
                                    'koneksi dan status Ketua Anda.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Simpan Jabatan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Banner alert divisi yang belum ada ketua divisinya, dengan
  /// tombol langsung menunjuk ketua divisi (khusus Ketua Panitia).

  Widget _missingHeadBanner(BuildContext context, Committee committee) {
    final ThemeData theme = Theme.of(context);
    final List<String> missing = store.divisionsWithoutHead(committee);
    final bool isChair = store.actingRole == CommitteeRole.ketua;
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.warning_amber, color: theme.colorScheme.error),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Alert: belum ada ketua divisi',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Divisi ${missing.join(', ')} mempunyai anggota/tugas '
            'tetapi belum ada ketua divisinya. '
            '${isChair ? 'Tunjuk ketua divisi dari anggota divisi itu agar pembagian tugas dan foto profil ketua tampil di pohon.' : 'Ketua Panitia perlu menunjuk ketua divisi tersebut.'}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final String division in missing)
                FilledButton.icon(
                  onPressed: isChair
                      ? () => _showAppointHead(context, committee, division)
                      : null,
                  icon: const Icon(Icons.person_add_alt),
                  label: Text('Tunjuk Ketua Divisi $division'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showAppointHead(
    BuildContext context,
    Committee committee,
    String division,
  ) async {
    List<GroupMember> candidates = committee.members
        .where(
          (GroupMember m) =>
              m.division.trim().toLowerCase() == division.toLowerCase(),
        )
        .toList();
    if (candidates.isEmpty) {
      candidates = committee.members
          .where((GroupMember m) => m.role == CommitteeRole.anggota)
          .toList();
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text('Tunjuk Ketua Divisi $division'),
          content: SizedBox(
            width: 420,
            child: candidates.isEmpty
                ? const Text(
                    'Belum ada anggota yang dapat ditunjuk. Undang '
                    'anggota dengan kode invite dulu.',
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (final GroupMember member in candidates)
                        ListTile(
                          leading: ProfileAvatar(
                            name: member.profileName,
                            photoBase64: member.photoBase64,
                            photoUrl: member.photoUrl,
                            size: 38,
                          ),
                          title: Text(member.profileName),
                          subtitle: Text(member.jabatanLabel),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            final bool ok = store.appointDivisionHead(
                              memberId: member.id,
                              division: division,
                            );
                            Navigator.of(dialogContext).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? '${member.profileName} kini '
                                          'Ketua Divisi $division. '
                                          'Alert hilang.'
                                      : 'Hanya Ketua Panitia yang '
                                          'dapat menunjuk ketua divisi.',
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
          ],
        );
      },
    );
  }

  Widget _actingCard(BuildContext context, Committee committee) {
    final ThemeData theme = Theme.of(context);
    final Position? acting = store.actingPosition;
    return HoverCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CircleAvatar(
            radius: 24,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
            child: Icon(
              acting?.icon ?? Icons.person,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Bertindak sebagai: ${acting?.personName ?? '-'} '
                  '(${acting?.title ?? '-'})',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    TagChip(
                      label: store.canEditFinance
                          ? 'Bisa mengubah keuangan'
                          : 'Keuangan terkunci',
                      color: store.canEditFinance
                          ? AppColors.success
                          : theme.colorScheme.error,
                    ),
                    TagChip(
                      label: store.canEditSchedule
                          ? 'Bisa mengubah jadwal'
                          : 'Jadwal hanya dilihat',
                      color: store.canEditSchedule
                          ? AppColors.success
                          : theme.colorScheme.error,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (store.localMode)
            SizedBox(
              width: MediaQuery.sizeOf(context).width < 600 ? 168 : 300,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                key: ValueKey<String?>(acting?.id),
                initialValue: acting?.id,
                decoration: const InputDecoration(
                  labelText: 'Ganti peran (coba akses)',
                  helperText:
                      'Jabatan sebenarnya ditentukan Ketua; pilihan ini hanya untuk mencoba kunci akses.',
                  helperMaxLines: 3,
                ),
                items: <DropdownMenuItem<String>>[
                  for (final Position p in committee.positions)
                    DropdownMenuItem<String>(
                      value: p.id,
                      child: Text(
                        '${p.title} — ${p.personName}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (String? v) {
                  if (v != null) store.setActingPosition(v);
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Anggota yang menjabat node ini; nama/foto ketua divisi pada
  /// hover diambil dari profil anggota tersebut.
  GroupMember? _headMember(Position position) {
    for (final GroupMember member
        in store.activeCommittee?.members ?? const <GroupMember>[]) {
      if (member.positionId == position.id) return member;
    }
    return null;
  }

  bool _isDivisionHead(Position position) =>
      position.division.trim().isNotEmpty &&
      position.role == CommitteeRole.koordinator;

  /// Foto profil ketua divisi/penanggung jawab node ini. Foto hanya
  /// berasal dari profil orangnya; tidak ada upload foto divisi.
  ({String? base64, String? url}) _headPhoto(Position position) {
    final GroupMember? member = _headMember(position);
    final bool isSelf = member != null && store.currentMember?.id == member.id;
    final bool isActing = store.actingPosition?.id == position.id;
    return (
      base64: isSelf || (member == null && isActing)
          ? store.profilePhotoBase64
          : member?.photoBase64,
      url: member?.photoUrl,
    );
  }

  String _headName(Position position) {
    final GroupMember? member = _headMember(position);
    final String name = member?.profileName.trim() ?? '';
    return name.isNotEmpty ? name : position.personName;
  }

  Widget _headAvatar(Position position, {double size = 34}) {
    final GroupMember? member = _headMember(position);
    final bool isSelf = member != null && store.currentMember?.id == member.id;
    return ProfileAvatar(
      name: _headName(position),
      photoBase64: isSelf ? store.profilePhotoBase64 : member?.photoBase64,
      photoUrl: member?.photoUrl,
      size: size,
    );
  }

  /// Thumbnail foto profil ketua divisi untuk hover; null bila
  /// profilnya belum punya foto (hover memakai inisial berwarna).
  Widget? _headPhotoThumb(
    Position position, {
    double width = 96,
    double height = 96,
  }) {
    final String? data = _headPhoto(position).base64;
    if (data != null && data.isNotEmpty) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(
            base64Decode(data),
            width: width,
            height: height,
            fit: BoxFit.cover,
            semanticLabel: 'Foto profil ${_headName(position)}',
          ),
        );
      } on FormatException {
        return null;
      }
    }
    final String? url = _headPhoto(position).url?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          width: width,
          height: height,
          fit: BoxFit.cover,
          semanticLabel: 'Foto profil ${_headName(position)}',
        ),
      );
    }
    return null;
  }

  Widget _positionNode(BuildContext context, Position position, int depth) {
    final List<TaskItem> tasks = store.tasksForPosition(position);
    return _PositionTreeNode(
      position: position,
      depth: depth,
      tasks: tasks,
      isActing: store.actingPosition?.id == position.id,
      tooltip: _positionHoverDetail(position, tasks),
      richTooltip: _positionHoverRich(context, position, tasks),
      headName: _headName(position),
      headPhotoBase64: _headPhoto(position).base64,
      headPhotoUrl: _headPhoto(position).url,
      missingDivisionHead: position.division.trim().isNotEmpty &&
          (store.activeCommittee == null
              ? false
              : store
                  .divisionsWithoutHead(store.activeCommittee!)
                  .map((String d) => d.toLowerCase())
                  .contains(position.division.trim().toLowerCase())),
      onTap: () => _showPositionDetail(context, position),
    );
  }

  /// Hover kaya node divisi: foto divisi, nama divisi, ketua divisi
  /// (nama profil + foto/inisial), progres, dan tugas divisi.
  InlineSpan _positionHoverRich(
    BuildContext context,
    Position position,
    List<TaskItem> tasks,
  ) {
    final Widget? photo = _headPhotoThumb(position);
    return TextSpan(
      children: <InlineSpan>[
        if (photo != null) ...<InlineSpan>[
          WidgetSpan(child: photo),
          const TextSpan(text: '\n'),
        ],
        TextSpan(
          text: _isDivisionHead(position)
              ? 'Divisi ${position.division} — ${position.title}\n'
              : '${position.title}\n',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _headAvatar(position, size: 28),
        ),
        TextSpan(
          text: _isDivisionHead(position)
              ? '  Ketua Divisi: ${_headName(position)}\n'
              : '  Penanggung jawab: ${_headName(position)}\n',
        ),
        TextSpan(text: _positionHoverDetail(position, tasks, header: false)),
      ],
    );
  }

  /// Ringkasan yang muncul saat kursor diarahkan (hover) ke node
  /// jabatan/divisi pada pohon struktur.
  String _positionHoverDetail(
    Position position,
    List<TaskItem> tasks, {
    bool header = true,
  }) {
    final int done =
        tasks.where((TaskItem t) => t.status == TaskStatus.done).length;
    final List<TaskItem> open = tasks
        .where((TaskItem t) => t.status != TaskStatus.done)
        .toList()
      ..sort((TaskItem a, TaskItem b) => a.due.compareTo(b.due));
    final int progress =
        tasks.isEmpty ? 0 : (done * 100 / tasks.length).round();
    final StringBuffer buffer = StringBuffer();
    if (header) {
      buffer
        ..writeln(
          _isDivisionHead(position)
              ? 'Divisi ${position.division} — ${position.title}'
              : position.title,
        )
        ..writeln(
          _isDivisionHead(position)
              ? 'Ketua Divisi: ${_headName(position)}'
              : 'Penanggung jawab: ${_headName(position)}',
        );
    }
    final Committee? committee = store.activeCommittee;
    if (position.division.trim().isNotEmpty &&
        committee != null &&
        store
            .divisionsWithoutHead(committee)
            .map((String d) => d.toLowerCase())
            .contains(position.division.trim().toLowerCase())) {
      buffer.writeln(
        'PERINGATAN: Divisi ${position.division} belum ada '
        'ketua divisinya. Ketua Panitia perlu menunjuknya.',
      );
    }
    if (_isDivisionHead(position)) {
      final photo = _headPhoto(position);
      buffer.writeln(
        (photo.base64 != null && photo.base64!.isNotEmpty) ||
                (photo.url != null && photo.url!.trim().isNotEmpty)
            ? 'Foto ketua divisi: dari foto profilnya'
            : 'Foto ketua divisi: belum ada di profil (inisial)',
      );
    }
    buffer
      ..writeln(
        'Peran: ${position.role.label}'
        '${position.division.isEmpty ? '' : ' • Divisi ${position.division}'}',
      )
      ..writeln(
        tasks.isEmpty
            ? 'Tugas divisi: belum ada tugas'
            : 'Tugas divisi: $done/${tasks.length} selesai ($progress%)',
      );
    if (open.isNotEmpty) {
      buffer.writeln(
        'Tenggat terdekat: ${open.first.title} '
        '(${formatTanggalSingkat(open.first.due)})',
      );
    }
    for (final TaskItem task in tasks.take(4)) {
      buffer.writeln(
        '• ${task.title} — ${task.status.label}, '
        'tenggat ${formatTanggalSingkat(task.due)}',
      );
    }
    if (tasks.length > 4) {
      buffer
          .writeln('• …dan ${tasks.length - 4} tugas lain (klik untuk detail)');
    }
    return buffer.toString().trimRight();
  }

  Future<void> _showPositionDetail(
    BuildContext context,
    Position position,
  ) async {
    final List<TaskItem> tasks = store.tasksForPosition(position);
    final bool actingIsTreasurer = store.isActingTreasurer;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            final ThemeData theme = Theme.of(context);
            return AlertDialog(
              title: Row(
                children: <Widget>[
                  Icon(position.icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(position.title)),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        position.personName,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        'Peran: ${position.role.label}'
                        '${position.division.isEmpty ? '' : ' • Bidang ${position.division}'}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        position.description.isEmpty
                            ? position.role.description
                            : position.description,
                      ),
                      if (_isDivisionHead(position)) ...<Widget>[
                        Row(
                          children: <Widget>[
                            _headAvatar(position, size: 44),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Ketua Divisi: ${_headName(position)}',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    'Foto pada pohon dan hover diambil '
                                    'dari foto profil ketua divisi. '
                                    'Ganti foto lewat halaman Profil '
                                    'masing-masing; tampilan otomatis '
                                    'mengikuti. Belum ada foto profil '
                                    'berarti tampil inisial berwarna.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        'Pembagian tugas (${tasks.length})',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      if (tasks.isEmpty)
                        Text(
                          'Belum ada tugas untuk jabatan ini.',
                          style: theme.textTheme.bodySmall,
                        )
                      else
                        for (final TaskItem task in tasks)
                          Tooltip(
                            richMessage: TextSpan(
                              children: <InlineSpan>[
                                if (_headPhotoThumb(position) !=
                                    null) ...<InlineSpan>[
                                  WidgetSpan(
                                    child: _headPhotoThumb(position)!,
                                  ),
                                  const TextSpan(text: '\n'),
                                ],
                                TextSpan(
                                  text: '${task.title}\n',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (_isDivisionHead(position)) ...<InlineSpan>[
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: _headAvatar(position, size: 26),
                                  ),
                                  TextSpan(
                                    text: '  Ketua Divisi '
                                        '${position.division}: '
                                        '${_headName(position)}\n',
                                  ),
                                ],
                                TextSpan(
                                  text: 'Penanggung jawab tugas: '
                                      '${task.assignee}\n'
                                      'Status: ${task.status.label}'
                                      '${task.isOverdue ? ' (terlambat)' : ''}\n'
                                      'Prioritas: ${task.priority.name}\n'
                                      'Tenggat: '
                                      '${formatTanggalSingkat(task.due)}',
                                ),
                              ],
                            ),
                            waitDuration: const Duration(milliseconds: 350),
                            showDuration: const Duration(seconds: 8),
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              hoverColor: theme.colorScheme.primary
                                  .withValues(alpha: 0.06),
                              leading: Icon(
                                task.status == TaskStatus.done
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                size: 20,
                              ),
                              title: Text(task.title),
                              subtitle: Text(
                                '${task.status.label} • tenggat '
                                '${formatTanggalSingkat(task.due)}',
                              ),
                            ),
                          ),
                      const Divider(height: 28),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Editor keuangan pilihan Bendahara'),
                        subtitle: Text(
                          position.role == CommitteeRole.bendahara
                              ? 'Bendahara adalah pemilik utama keuangan.'
                              : actingIsTreasurer
                                  ? 'Sebagai Bendahara, Anda dapat memilih '
                                      'jabatan ini sebagai editor keuangan.'
                                  : 'Hanya Bendahara yang dapat memilih '
                                      'editor keuangan.',
                        ),
                        value: position.mayEditFinance,
                        onChanged: actingIsTreasurer &&
                                position.role != CommitteeRole.bendahara
                            ? (bool value) {
                                store.setFinanceAccess(
                                  position.id,
                                  value,
                                );
                                setState(() {});
                              }
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    _showRename(context, position);
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text('Ganti Nama'),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    _showAddPosition(context, position);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Bawahan'),
                ),
                if (position.role != CommitteeRole.ketua)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      _deletePosition(context, position);
                    },
                    icon: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    label: const Text('Hapus'),
                  ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deletePosition(
    BuildContext context,
    Position position,
  ) async {
    final Committee? committee = store.activeCommittee;
    if (committee == null) return;
    final int index = committee.positions.indexOf(position);
    final List<String> childIds = <String>[
      for (final Position p in committee.positions)
        if (p.parentId == position.id) p.id,
    ];
    final bool confirmed = await confirmDelete(
      context,
      title: 'Hapus jabatan?',
      itemName: '${position.title} — ${position.personName}',
      detail: childIds.isEmpty
          ? null
          : '${childIds.length} bawahan akan dipindah ke atasan '
              'jabatan ini.',
    );
    if (!confirmed || !context.mounted) return;
    if (store.deletePosition(position.id)) {
      showUndoSnackBar(
        context,
        message: 'Jabatan "${position.title}" dihapus.',
        onUndo: () =>
            store.restorePosition(position, index, childIds: childIds),
      );
    }
  }

  Future<void> _showRename(BuildContext context, Position position) async {
    final TextEditingController controller =
        TextEditingController(text: position.personName);
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text('Nama ${position.title}'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nama orang'),
              validator: (String? v) =>
                  (v?.trim().isEmpty ?? true) ? 'Nama wajib diisi.' : null,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  store.renamePositionPerson(position.id, controller.text);
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showAddPosition(
    BuildContext context,
    Position? parent,
  ) async {
    final TextEditingController title = TextEditingController();
    final TextEditingController person = TextEditingController();
    final TextEditingController division = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    CommitteeRole role = CommitteeRole.anggota;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return AlertDialog(
              title: Text(
                parent == null
                    ? 'Tambah Jabatan'
                    : 'Tambah Bawahan ${parent.title}',
              ),
              content: SizedBox(
                width: 420,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextFormField(
                        controller: title,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Nama jabatan',
                          hintText: 'mis. Koordinator Keamanan',
                        ),
                        validator: (String? v) => (v?.trim().isEmpty ?? true)
                            ? 'Jabatan wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: person,
                        decoration: const InputDecoration(
                          labelText: 'Nama orang',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: division,
                        decoration: const InputDecoration(
                          labelText: 'Bidang (opsional)',
                          hintText: 'mis. Keamanan',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<CommitteeRole>(
                        initialValue: role,
                        decoration: const InputDecoration(labelText: 'Peran'),
                        items: <DropdownMenuItem<CommitteeRole>>[
                          for (final CommitteeRole r in CommitteeRole.values)
                            if (r != CommitteeRole.ketua)
                              DropdownMenuItem<CommitteeRole>(
                                value: r,
                                child: Text(r.label),
                              ),
                        ],
                        onChanged: (CommitteeRole? v) {
                          if (v != null) setState(() => role = v);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      store.addPosition(
                        title: title.text,
                        personName: person.text,
                        role: role,
                        division: division.text,
                        parentId: parent?.id,
                      );
                      Navigator.of(dialogContext).pop();
                    }
                  },
                  child: const Text('Tambah'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showCreateCommittee(BuildContext context) async {
    final TextEditingController name = TextEditingController();
    final TextEditingController event = TextEditingController();
    final TextEditingController financePassword = TextEditingController();
    final TextEditingController financeConfirm = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    DateTime eventDate = DateTime.now().add(const Duration(days: 30));
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return AlertDialog(
              title: const Text('Buat Panitia Baru'),
              content: SizedBox(
                width: 440,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextFormField(
                        controller: name,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Nama panitia',
                          hintText: 'mis. Panitia Seminar Teknologi',
                        ),
                        validator: (String? v) => (v?.trim().isEmpty ?? true)
                            ? 'Nama panitia wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: event,
                        decoration: const InputDecoration(
                          labelText: 'Nama acara',
                          hintText: 'mis. Seminar Teknologi 2026',
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: eventDate,
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 365)),
                            lastDate: DateTime.now()
                                .add(const Duration(days: 365 * 3)),
                          );
                          if (picked != null) {
                            setState(() => eventDate = picked);
                          }
                        },
                        icon: const Icon(Icons.event),
                        label: Text(
                          'Tanggal acara: ${formatTanggalSingkat(eventDate)}',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: financePassword,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password keuangan (dibuat Ketua)',
                          helperText: 'Minimal 8 karakter, huruf dan '
                              'angka. Untuk Bendahara/tim keuangan.',
                          prefixIcon: Icon(Icons.password_outlined),
                        ),
                        validator: (String? v) {
                          final String value = v ?? '';
                          if (value.length < 8 ||
                              !RegExp(r'[A-Za-z]').hasMatch(value) ||
                              !RegExp(r'[0-9]').hasMatch(value)) {
                            return 'Password keuangan minimal 8 '
                                'karakter, memuat huruf dan angka.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: financeConfirm,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Ulangi password keuangan',
                          prefixIcon: Icon(Icons.password_outlined),
                        ),
                        validator: (String? v) => v != financePassword.text
                            ? 'Konfirmasi password tidak sama.'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Struktur awal (Ketua, Wakil, Sekretaris, Bendahara, '
                        'dan koordinator bidang) dibuat otomatis. Anda '
                        'menjadi Ketua, dan kode invite grup dibuat agar '
                        'pengguna lain dapat bergabung.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () async {
                    if (formKey.currentState?.validate() ?? false) {
                      final Committee created = store.createCommittee(
                        name: name.text,
                        eventName: event.text,
                        eventDate: eventDate,
                        chairName: store.currentUserName.isEmpty
                            ? 'Ketua Panitia'
                            : store.currentUserName,
                        financePassword: financePassword.text,
                      );
                      Navigator.of(dialogContext).pop();
                      if (context.mounted) {
                        await showFinancePasswordAlert(context);
                      }
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${created.name} dibuat. Kode invite: '
                            '${created.inviteCode}',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Buat Panitia'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showAiDialog(BuildContext context) async {
    final TextEditingController event = TextEditingController();
    final TextEditingController count = TextEditingController(text: '20');
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    String type = AiTeamService.eventTypes.first;
    DateTime eventDate = DateTime.now().add(const Duration(days: 30));
    bool loading = false;
    final AiTeamService service = AiTeamService();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return AlertDialog(
              title: const Row(
                children: <Widget>[
                  Icon(Icons.auto_awesome),
                  SizedBox(width: 10),
                  Text('Buat dengan AI'),
                ],
              ),
              content: SizedBox(
                width: 460,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        service.hasApiKey
                            ? 'AI terhubung lewat API; bila gagal, generator '
                                'lokal dipakai otomatis.'
                            : 'Tanpa API key: memakai generator lokal '
                                'berbasis template (offline, langsung jadi).',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: event,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Nama acara',
                          hintText: 'mis. Seminar Teknologi 2026',
                        ),
                        validator: (String? v) => (v?.trim().isEmpty ?? true)
                            ? 'Nama acara wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: type,
                        decoration:
                            const InputDecoration(labelText: 'Jenis acara'),
                        items: <DropdownMenuItem<String>>[
                          for (final String t in AiTeamService.eventTypes)
                            DropdownMenuItem<String>(
                              value: t,
                              child: Text(t),
                            ),
                        ],
                        onChanged: (String? v) {
                          if (v != null) setState(() => type = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: count,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Perkiraan jumlah anggota',
                        ),
                        validator: (String? v) {
                          final int? parsed = int.tryParse(v ?? '');
                          if (parsed == null || parsed < 4 || parsed > 500) {
                            return 'Isi angka 4–500.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: eventDate,
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 365)),
                            lastDate: DateTime.now()
                                .add(const Duration(days: 365 * 3)),
                          );
                          if (picked != null) {
                            setState(() => eventDate = picked);
                          }
                        },
                        icon: const Icon(Icons.event),
                        label: Text(
                          'Tanggal acara: ${formatTanggalSingkat(eventDate)}',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed:
                      loading ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton.icon(
                  onPressed: loading
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setState(() => loading = true);
                          final AiPlan plan = await service.generate(
                            AiRequest(
                              eventName: event.text.trim(),
                              eventType: type,
                              memberCount: int.parse(count.text),
                              eventDate: eventDate,
                            ),
                          );
                          store.applyAiPlan(plan, eventDate: eventDate);
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${plan.source}: ${plan.positions.length} '
                                  'jabatan, ${plan.tasks.length} tugas, '
                                  '${plan.schedules.length} jadwal dibuat.',
                                ),
                              ),
                            );
                          }
                        },
                  icon: loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome),
                  label: const Text('Hasilkan Struktur'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Satu node jabatan/divisi pada pohon struktur panitia.
///
/// Arahkan kursor (hover) atau fokus keyboard ke node ini untuk efek
/// visual yang jelas (terangkat, garis tepi menebal) dan tooltip berisi
/// ringkasan divisi: penanggung jawab, jumlah tugas, tenggat terdekat,
/// dan progres. Klik/Enter membuka detail jabatan.
class _PositionTreeNode extends StatefulWidget {
  const _PositionTreeNode({
    required this.position,
    required this.depth,
    required this.tasks,
    required this.isActing,
    required this.tooltip,
    required this.richTooltip,
    required this.headName,
    required this.headPhotoBase64,
    required this.headPhotoUrl,
    required this.missingDivisionHead,
    required this.onTap,
  });

  final Position position;
  final int depth;
  final List<TaskItem> tasks;
  final bool isActing;
  final String tooltip;

  /// Hover kaya: foto profil ketua divisi + detail tugas.
  final InlineSpan richTooltip;

  /// Nama dan foto profil ketua divisi/penanggung jawab node.
  final String headName;
  final String? headPhotoBase64;
  final String? headPhotoUrl;

  /// Divisi node ini belum mempunyai ketua divisi (alert).
  final bool missingDivisionHead;
  final VoidCallback onTap;

  @override
  State<_PositionTreeNode> createState() => _PositionTreeNodeState();
}

class _PositionTreeNodeState extends State<_PositionTreeNode> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Position position = widget.position;
    final int done =
        widget.tasks.where((TaskItem t) => t.status == TaskStatus.done).length;
    final bool highlighted = _hovered || _focused;
    return Padding(
      padding: EdgeInsets.only(
        left: widget.depth *
            (MediaQuery.sizeOf(context).width < 600 ? 14.0 : 34.0),
        bottom: 8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (widget.depth > 0) ...<Widget>[
            Container(
              width: 22,
              height: 2,
              color: theme.colorScheme.outlineVariant,
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Tooltip(
              richMessage: widget.richTooltip,
              waitDuration: const Duration(milliseconds: 350),
              showDuration: const Duration(seconds: 8),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hovered = true),
                onExit: (_) => setState(() => _hovered = false),
                child: AnimatedContainer(
                  duration: motionDuration(context, 160),
                  transform: Matrix4.translationValues(
                    0,
                    highlighted ? -2 : 0,
                    0,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isActing || highlighted
                        ? theme.colorScheme.primary.withValues(alpha: 0.08)
                        : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: widget.isActing || highlighted
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outlineVariant,
                      width: widget.isActing || highlighted ? 2 : 1,
                    ),
                    boxShadow: highlighted
                        ? <BoxShadow>[
                            BoxShadow(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.18),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : const <BoxShadow>[],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      hoverColor:
                          theme.colorScheme.primary.withValues(alpha: 0.05),
                      onFocusChange: (bool value) =>
                          setState(() => _focused = value),
                      onTap: widget.onTap,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: <Widget>[
                            ProfileAvatar(
                              name: widget.headName,
                              photoBase64: widget.headPhotoBase64,
                              photoUrl: widget.headPhotoUrl,
                              size: 44,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    position.title,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    position.division.isEmpty
                                        ? position.personName
                                        : '${position.personName} • '
                                            'Divisi ${position.division}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (widget.missingDivisionHead)
                              Tooltip(
                                message: 'Belum ada ketua divisi',
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Icon(
                                      Icons.warning_amber,
                                      size: 18,
                                      color: Colors.redAccent,
                                    ),
                                    const SizedBox(width: 4),
                                    if (MediaQuery.sizeOf(context).width >= 600)
                                      Text(
                                        'Belum ada ketua divisi',
                                        style: TextStyle(
                                          color: Colors.redAccent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    const SizedBox(width: 8),
                                  ],
                                ),
                              ),
                            if (position.mayEditFinance)
                              const Tooltip(
                                message: 'Berhak mengubah keuangan',
                                child: Icon(
                                  Icons.account_balance_wallet,
                                  size: 18,
                                ),
                              ),
                            if (position.mayEditSchedule)
                              const Tooltip(
                                message: 'Berhak mengubah jadwal',
                                child: Icon(Icons.event, size: 18),
                              ),
                            const SizedBox(width: 8),
                            if (MediaQuery.sizeOf(context).width >= 600)
                              TagChip(
                                label: widget.tasks.isEmpty
                                    ? '0 tugas'
                                    : '$done/${widget.tasks.length} '
                                        'tugas selesai',
                                color: theme.colorScheme.primary,
                              ),
                            const SizedBox(width: 6),
                            // Isyarat permanen bahwa detail bisa
                            // dilihat (hover/klik), bukan hanya
                            // teks bantuan kecil di atas pohon.
                            Tooltip(
                              message: 'Arahkan kursor atau klik '
                                  'untuk melihat detail',
                              child: Semantics(
                                label: 'Lihat detail '
                                    '${position.title}',
                                child: Icon(
                                  Icons.info_outline,
                                  size: 18,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
