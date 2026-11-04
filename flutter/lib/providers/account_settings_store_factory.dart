import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/account_settings_store.dart';
import '../services/account_storage_scope.dart';

AccountSettingsStore createAccountSettingsStore(
        Ref ref, AccountStorageScope scope) =>
    AccountSettingsStore(scope);
