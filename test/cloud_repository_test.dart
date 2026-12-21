import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/repositories/cloud_expense_repository.dart';

void main() {
  test(
    'offline writes survive stale replies, restore and local removal',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final db = DatabaseHelper.forTesting(databasePath: ':memory:');
      addTearDown(db.close);
      final repo = CloudExpenseRepository(db);
      const u = 'cloud:test';
      await repo.prepare('local', 'local', null);
      await repo.add(
        'local',
        Expense(
          id: '1',
          description: 'Tea',
          amountMad: 5,
          date: DateTime(2026),
          category: 'Food',
        ),
      );
      expect(await repo.pending('local'), isEmpty);
      await repo.prepare(u, 'test', 'local');
      final first = await repo.pending(u);
      expect(first, hasLength(1));
      await repo.delete(u, '1');
      await repo.merge(u, first, first);
      expect(await repo.getAll(u), isEmpty);
      final deleted = await repo.pending(u);
      expect(deleted.single['deleted'], true);
      await repo.merge(u, deleted, deleted);
      expect(await repo.pending(u), isEmpty);
      await repo.discard(u);
      await repo.prepare(u, 'test', null);
      await repo.merge(u, [], first);
      expect((await repo.getAll(u)).single.amountMad, 5);
      expect(await repo.pending(u), isEmpty);
      await repo.delete(u, '1');
      await repo.add(u, (await repo.getAll('local')).single);
      expect((await repo.pending(u)).single['deleted'], false);

      // Discard while tracked rows still exist, as on a populated phone.
      await repo.discard(u);
      expect(await repo.getAll(u), isEmpty);
      expect(await repo.pending(u), isEmpty);
      expect((await repo.getAll('local')).single.amountMad, 5);
      expect(
        await (await db.database).rawQuery('PRAGMA foreign_key_check'),
        isEmpty,
      );
    },
  );
}
