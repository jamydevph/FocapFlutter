import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/privacy_policy_repository.dart';
import 'package:focapflutter/data/services/link_service.dart';

final privacyPolicyRepositoryProvider = Provider<PrivacyPolicyRepository>(
  (ref) => PrivacyPolicyRepository(LinkService()),
);
