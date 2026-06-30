import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/record_type.dart';

class RecordFormState {
  final bool isOpen;
  final RecordType defaultType;
  final dynamic editRecord;
  final RecordType? editType;

  const RecordFormState({
    this.isOpen = false,
    this.defaultType = RecordType.weight,
    this.editRecord,
    this.editType,
  });

  bool get isEditing => editRecord != null;

  RecordFormState copyWith({
    bool? isOpen,
    RecordType? defaultType,
    dynamic editRecord,
    RecordType? editType,
    bool clearEdit = false,
  }) {
    return RecordFormState(
      isOpen: isOpen ?? this.isOpen,
      defaultType: defaultType ?? this.defaultType,
      editRecord: clearEdit ? null : (editRecord ?? this.editRecord),
      editType: clearEdit ? null : (editType ?? this.editType),
    );
  }
}

class RecordFormNotifier extends StateNotifier<RecordFormState> {
  RecordFormNotifier() : super(const RecordFormState());

  void openForm([RecordType type = RecordType.weight]) {
    state = state.copyWith(
      isOpen: true,
      defaultType: type,
      clearEdit: true,
    );
  }

  void openEdit(dynamic record, RecordType type) {
    state = state.copyWith(
      isOpen: true,
      defaultType: type,
      editRecord: record,
      editType: type,
    );
  }

  void closeForm() {
    state = state.copyWith(isOpen: false, clearEdit: true);
  }
}

final StateNotifierProvider<RecordFormNotifier, RecordFormState>
    recordFormProvider =
    StateNotifierProvider<RecordFormNotifier, RecordFormState>(
        (ref) => RecordFormNotifier());
