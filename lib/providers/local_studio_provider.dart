import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/local_studio_store.dart';
import '../services/template_gallery_repository.dart';

final localStudioStoreProvider = Provider<LocalStudioStore>(
  (ref) => LocalStudioStore(),
);

final templateGalleryRepositoryProvider = Provider<TemplateGalleryRepository>(
  (ref) => const TemplateGalleryRepository(),
);
