import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/remote_pet_deletion_recovery.dart';
import 'remote_pet_deletion_recovery_factory.dart'
    if (dart.library.io) 'remote_pet_deletion_recovery_factory_io.dart';

final remotePetDeletionRecoveryProvider =
    Provider<RemotePetDeletionRecovery>(createRemotePetDeletionRecovery);
