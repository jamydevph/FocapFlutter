import 'package:url_launcher/url_launcher.dart';

class LinkService {
  Future<bool> openInBrowser(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
