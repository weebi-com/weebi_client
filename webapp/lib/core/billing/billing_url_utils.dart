/// Pure functions for billing URL manipulation, safe for unit testing.
library;

/// Removes checkout-related query parameters from a Flutter web hash fragment.
///
/// Example: `https://app.weebi.com/#/billing?success=true&checkout_id=123`
/// becomes `https://app.weebi.com/#/billing`.
String clearCheckoutQueryParams(String currentUrl) {
  final uri = Uri.parse(currentUrl);
  final fragment = uri.fragment;
  final qIndex = fragment.indexOf('?');
  if (qIndex < 0) return currentUrl;

  final path = fragment.substring(0, qIndex);
  final cleaned = Map<String, String>.from(
    Uri.splitQueryString(fragment.substring(qIndex + 1)),
  );

  cleaned.remove('success');
  cleaned.remove('provider');
  cleaned.remove('checkout_id');
  cleaned.remove('session_id');

  final newFragment = cleaned.isEmpty
      ? path
      : '$path?${Uri(queryParameters: cleaned).query}';

  return '${uri.origin}${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}#$newFragment';
}

/// Removes App->Web magic-link bridge query parameters (`t`, `product`, `year`)
/// from the document URL while preserving the hash fragment and unrelated query params.
///
/// Example: `https://cloud.weebi.com/?t=abc&product=premium#/billing?product=premium`
/// becomes `https://cloud.weebi.com/#/billing?product=premium`.
String clearBridgeQueryParams(String currentUrl) {
  final uri = Uri.parse(currentUrl);
  if (!uri.hasQuery) return currentUrl;

  final cleaned = Map<String, String>.from(uri.queryParameters)
    ..remove('t')
    ..remove('product')
    ..remove('year');

  final queryPart =
      cleaned.isEmpty ? '' : '?${Uri(queryParameters: cleaned).query}';
  final fragmentPart = uri.hasFragment ? '#${uri.fragment}' : '';
  return '${uri.origin}${uri.path}$queryPart$fragmentPart';
}
