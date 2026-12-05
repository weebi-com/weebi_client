import 'package:protos_weebi/protos_weebi_io.dart';

/// Till catalog rule: facture-libre rows are [ArticleKindPb.uncountable]
/// and stay out of the article list (`isNotQuickSpend` / `isCountable`).
bool isCatalogCalibre(CalibrePb calibre) {
  if (calibre.kind == ArticleKindPb.uncountable) return false;
  final hasRetail = calibre.articlesRetail.isNotEmpty;
  final hasBasket = calibre.articlesBasket.isNotEmpty;
  if (!hasRetail && !hasBasket && calibre.articlesUncountable.isNotEmpty) {
    return false;
  }
  return true;
}
