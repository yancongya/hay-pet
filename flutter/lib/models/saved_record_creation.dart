/// The record and outbox committed, but subsequent sync bookkeeping failed.
/// Callers must retain this identity instead of submitting a new creation.
class SavedRecordCreation<T> implements Exception {
  const SavedRecordCreation(this.record, this.cause);

  final T record;
  final Object cause;
  static const warning = '记录已保存在本机，但同步确认暂时失败。请在云同步中重试，不要重复新增。';

  @override
  String toString() => warning;
}

Future<({T record, String? warning})> recoverSavedRecord<T>(
    Future<T> Function() create) async {
  try {
    return (record: await create(), warning: null);
  } on SavedRecordCreation<T> catch (saved) {
    return (record: saved.record, warning: SavedRecordCreation.warning);
  }
}
