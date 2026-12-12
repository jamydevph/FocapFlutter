import 'package:flutter/foundation.dart';
import 'package:focapflutter/data/services/link_service.dart';

class PrivacyPolicyRepository {
  PrivacyPolicyRepository(this._links);

  static final url = Uri.parse('https://jamydevph.github.io/FocapFlutter/');

  final LinkService _links;

  Future<bool> open() async {
    try {
      return await _links.openInBrowser(url);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'privacy policy',
          context: ErrorDescription('while opening the privacy policy'),
        ),
      );
      return false;
    }
  }
}
