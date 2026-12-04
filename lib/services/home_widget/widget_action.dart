import 'package:expenser/models/transaction_type.dart';

/// Links the native widgets open the app with, e.g.
/// `xpenser://widget/add?type=expense&homeWidget=1`. The `homeWidget` query
/// parameter is how the iOS plugin recognises a widget link.
abstract final class WidgetAction {
  static const scheme = 'xpenser';
  static const host = 'widget';
  static const addPath = '/add';

  /// The transaction form a widget button asks for, or null for a plain
  /// "open the app" tap or an unrelated link.
  static TransactionType? addTransactionType(Uri? uri) {
    if (uri == null ||
        uri.scheme != scheme ||
        uri.host != host ||
        uri.path != addPath) {
      return null;
    }
    return TransactionType.values.asNameMap()[uri.queryParameters['type']];
  }
}
