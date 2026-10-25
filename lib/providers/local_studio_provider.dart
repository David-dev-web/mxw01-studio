import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/local_studio_store.dart';

final localStudioStoreProvider = Provider<LocalStudioStore>(
  (ref) => LocalStudioStore(),
);
