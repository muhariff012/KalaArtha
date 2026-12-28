import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('semua data inti tersimpan dan dimuat ulang lokal', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppStore first = AppStore(seedSample: false);
    await first.loadPreferences();
    first.createCommittee(name: 'Panitia Uji', chairName: 'Ketua Uji');
    first.loginLocal(name: 'Ketua Uji', role: CommitteeRole.ketua);
    final Team team = first.addTeam('Tim Lokal');
    first.addMember(team.id, 'Alya');
    expect(
      first.addSchedule(
        title: 'Rapat lokal',
        teamId: team.id,
        date: DateTime(2026, 12, 22),
      ),
      isTrue,
    );
    first.addTask(
      title: 'Tugas lokal',
      teamId: team.id,
      assignee: 'Alya',
      due: DateTime(2026, 12, 23),
      priority: Priority.tinggi,
    );
    first.setTaskStatus(first.tasks.first.id, TaskStatus.doing);
    first.transactions.add(
      TransactionItem(
        id: 'trx-uji',
        title: 'Konsumsi',
        category: 'Konsumsi',
        amount: 125000,
        isIncome: false,
        date: DateTime(2026, 12, 21),
        division: 'Konsumsi',
      ),
    );
    first.aiProposals.add(
      AiProposal(
        id: 'usulan-uji',
        kind: 'tugas',
        title: 'Draft AI lokal',
        division: 'Acara',
        assignee: 'Alya',
        date: DateTime(2026, 12, 24),
        teamId: team.id,
      ),
    );
    first.markAllNotificationsRead();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    first.dispose();

    final AppStore second = AppStore(seedSample: false);
    await second.loadPreferences();
    expect(second.teams.single.name, 'Tim Lokal');
    expect(second.teams.single.members, contains('Alya'));
    expect(second.schedules.single.title, 'Rapat lokal');
    expect(second.tasks.single.title, 'Tugas lokal');
    expect(second.tasks.single.status, TaskStatus.doing);
    expect(second.transactions.single.amount, 125000);
    expect(second.transactions.single.division, 'Konsumsi');
    expect(second.aiProposals.single.title, 'Draft AI lokal');
    expect(second.notifications, isNotEmpty);
    expect(second.notifications.every((n) => n.read), isTrue);
    second.dispose();
  });
}
