import 'package:flutter/material.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/avatar.dart';
import 'package:kalaartha/widgets/common.dart';

/// Halaman Usulan AI: draft tugas/jadwal hasil AI yang menunggu
/// persetujuan manusia. Draft belum tampil di Kanban/jadwal dan
/// pengingat belum berlaku sebelum disetujui Ketua/Koordinator.
/// Ketua divisi dapat menggeser penanggung jawab draft divisinya.
class AiProposalsPage extends StatelessWidget {
  const AiProposalsPage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<AiProposal> pending = store.pendingAiProposals;
    final List<AiProposal> decided = store.aiProposals
        .where((AiProposal p) => !p.isPending)
        .toList()
      ..sort(
        (AiProposal a, AiProposal b) =>
            (b.decidedAt ?? b.createdAt).compareTo(a.decidedAt ?? a.createdAt),
      );
    final Map<String, List<AiProposal>> byDivision =
        <String, List<AiProposal>>{};
    for (final AiProposal proposal in pending) {
      byDivision
          .putIfAbsent(
            proposal.division.isEmpty ? 'Umum' : proposal.division,
            () => <AiProposal>[],
          )
          .add(proposal);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: 'Usulan AI',
          subtitle: 'Draft dari AI belum resmi. Ketua divisi memeriksa '
              'dan dapat menggeser penanggung jawab divisinya; Ketua '
              'Panitia/Koordinator menyetujui atau menolak.',
          actions: <Widget>[
            FilledButton.icon(
              onPressed: pending.isEmpty || !store.canDecideAiProposals
                  ? null
                  : () => _confirmApproveAll(context, pending, byDivision),
              icon: const Icon(Icons.done_all),
              label: Text('Setujui Semua (${pending.length})'),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                HoverCard(
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.auto_awesome,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          store.canDecideAiProposals
                              ? 'Anda berwenang memutuskan usulan. '
                                  'Persetujuan membuat draft menjadi '
                                  'tugas/jadwal resmi; penolakan '
                                  'membuang draft.'
                              : 'Anda dapat melihat draft. Anggota '
                                  'biasa tidak dapat menyetujui; '
                                  'keputusan oleh Ketua Panitia/'
                                  'Koordinator.',
                        ),
                      ),
                      if (MediaQuery.sizeOf(context).width >= 600)
                        TagChip(
                          label: '${pending.length} menunggu persetujuan',
                          color: AppColors.warning,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (pending.isEmpty)
                  const HoverCard(
                    child: EmptyState(
                      icon: Icons.auto_awesome_outlined,
                      message: 'Tidak ada usulan AI yang menunggu. '
                          'Hasil generator AI dan MCP akan masuk ke '
                          'sini sebagai draft.',
                    ),
                  )
                else
                  for (final MapEntry<String, List<AiProposal>> entry
                      in byDivision.entries) ...<Widget>[
                    SectionTitle(
                      title: 'Divisi ${entry.key} (${entry.value.length})',
                      icon: divisionIcon(entry.key),
                    ),
                    const SizedBox(height: 10),
                    for (final AiProposal proposal in entry.value)
                      _proposalCard(context, proposal),
                    const SizedBox(height: 18),
                  ],
                if (decided.isNotEmpty) ...<Widget>[
                  const SectionTitle(
                    title: 'Keputusan Terakhir',
                    icon: Icons.fact_check_outlined,
                  ),
                  const SizedBox(height: 10),
                  HoverCard(
                    child: Column(
                      children: <Widget>[
                        for (final AiProposal proposal in decided.take(10))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              proposal.status == AiProposalStatus.disetujui
                                  ? Icons.check_circle
                                  : Icons.cancel,
                              color:
                                  proposal.status == AiProposalStatus.disetujui
                                      ? AppColors.success
                                      : theme.colorScheme.error,
                            ),
                            title: Text(proposal.title),
                            subtitle: Text(
                              '${proposal.status.label} oleh '
                              '${proposal.decidedBy ?? '-'}'
                              '${proposal.decidedAt == null ? '' : ' • ${formatTanggalSingkat(proposal.decidedAt!)}'}',
                            ),
                          ),
                      ],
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

  /// Konfirmasi ringkasan sebelum menyetujui semua draft sekaligus,
  /// agar satu klik tidak langsung membuat banyak tugas resmi
  /// tanpa sempat memeriksa jumlahnya per divisi.
  Future<void> _confirmApproveAll(
    BuildContext context,
    List<AiProposal> pending,
    Map<String, List<AiProposal>> byDivision,
  ) async {
    final int taskCount = pending.where((AiProposal p) => p.isTask).length;
    final int scheduleCount = pending.length - taskCount;
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: const Text('Setujui semua usulan AI?'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${pending.length} draft akan disetujui dan '
                    'menjadi resmi'
                    '${taskCount > 0 ? ': $taskCount draft tugas' : ''}'
                    '${scheduleCount > 0 ? '${taskCount > 0 ? ' dan' : ':'} '
                        '$scheduleCount draft jadwal' : ''}.',
                  ),
                  const SizedBox(height: 12),
                  for (final MapEntry<String, List<AiProposal>> entry
                      in byDivision.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• Divisi ${entry.key}: '
                        '${entry.value.length} draft',
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sesudah disetujui, draft tampil di Kanban/jadwal '
                    'dan pengingatnya berlaku. Persetujuan tidak '
                    'dapat dibatalkan otomatis; tugas resmi harus '
                    'dihapus manual bila keliru.',
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                icon: const Icon(Icons.done_all),
                label: Text('Setujui Semua (${pending.length})'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;
    final int count = store.approveAllAiProposals();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count < 0
              ? 'Hanya Ketua/Koordinator yang dapat '
                  'menyetujui usulan AI.'
              : '$count usulan AI disetujui dan kini resmi.',
        ),
      ),
    );
  }

  Widget _proposalCard(BuildContext context, AiProposal proposal) {
    final ThemeData theme = Theme.of(context);
    final Committee? committee = store.activeCommittee;
    final Position? head = committee?.positions
        .where(
          (Position p) =>
              p.role == CommitteeRole.koordinator &&
              p.division.trim().toLowerCase() ==
                  proposal.division.trim().toLowerCase(),
        )
        .firstOrNull;
    final GroupMember? headMember = head == null
        ? null
        : committee?.members
            .where((GroupMember m) => m.positionId == head.id)
            .firstOrNull;
    final bool canReassign = store.canReassignAiProposal(proposal);
    final List<GroupMember> candidates =
        (committee?.members ?? const <GroupMember>[])
            .where(
              (GroupMember m) =>
                  proposal.division.isEmpty ||
                  store.actingRole == CommitteeRole.ketua ||
                  m.positionTitle
                      .toLowerCase()
                      .contains(proposal.division.toLowerCase()),
            )
            .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HoverCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  proposal.isTask ? Icons.task_alt : Icons.event_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        proposal.title,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          TagChip(
                            label: 'Usulan AI',
                            color: theme.colorScheme.primary,
                          ),
                          TagChip(
                            label: proposal.status.label,
                            color: AppColors.warning,
                          ),
                          TagChip(
                            label: proposal.isTask
                                ? 'Draft tugas'
                                : 'Draft jadwal',
                            color: AppColors.secondary,
                          ),
                          if (proposal.division.isNotEmpty)
                            TagChip(
                              label: 'Divisi ${proposal.division}',
                              color: AppColors.secondary,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (head != null)
              Row(
                children: <Widget>[
                  ProfileAvatar(
                    name: headMember?.profileName ?? head.personName,
                    photoBase64: headMember?.photoBase64,
                    photoUrl: headMember?.photoUrl,
                    size: 32,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ketua Divisi ${proposal.division}: '
                      '${headMember?.profileName ?? head.personName}',
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Text(
              'Penanggung jawab draft: ${proposal.assignee} • '
              '${proposal.isTask ? 'Tenggat' : 'Tanggal'} '
              '${formatTanggalSingkat(proposal.date)}'
              '${proposal.isTask ? ' • Prioritas ${proposal.priority.label}' : ' • pukul ${proposal.startHour.toString().padLeft(2, '0')}.00'}'
              ' • Sumber: ${proposal.source}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (canReassign && candidates.isNotEmpty)
                  SizedBox(
                    width: MediaQuery.sizeOf(context).width < 600 ? 326 : 280,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: candidates.any(
                        (GroupMember m) => m.profileName == proposal.assignee,
                      )
                          ? proposal.assignee
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Geser penanggung jawab',
                        isDense: true,
                      ),
                      items: <DropdownMenuItem<String>>[
                        for (final GroupMember member in candidates)
                          DropdownMenuItem<String>(
                            value: member.profileName,
                            child: Text(
                              '${member.profileName} '
                              '(${member.jabatanLabel})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (String? value) {
                        if (value == null) return;
                        final GroupMember member = candidates.firstWhere(
                          (GroupMember m) => m.profileName == value,
                        );
                        final String? error = store.reassignAiProposal(
                          proposal.id,
                          assignee: value,
                          positionId: member.positionId,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              error ??
                                  'Penanggung jawab draft digeser ke '
                                      '$value.',
                            ),
                          ),
                        );
                      },
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Geser hanya oleh Ketua Divisi '
                          '${proposal.division}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                FilledButton.icon(
                  onPressed: store.canDecideAiProposals
                      ? () {
                          final String? error =
                              store.approveAiProposal(proposal.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                error ?? 'Usulan disetujui dan kini resmi.',
                              ),
                            ),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.check),
                  label: const Text('Setujui'),
                ),
                OutlinedButton.icon(
                  onPressed: store.canDecideAiProposals
                      ? () {
                          final String? error =
                              store.rejectAiProposal(proposal.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                error ?? 'Usulan ditolak; draft dibuang.',
                              ),
                            ),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.close),
                  label: const Text('Tolak'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
