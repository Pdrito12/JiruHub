import 'package:get/get.dart';
import 'package:jiruhub/models/index.dart';
import 'package:jiruhub/data/services/database_service.dart';
import 'package:jiruhub/utils/extension.dart';

class HomePageController extends GetxController {
  final RxList<History> resents = <History>[].obs;
  final RxMap<ExtensionType, List<Favorite>> favorites =
      <ExtensionType, List<Favorite>>{}.obs;

  @override
  void onInit() {
    onRefresh();
    super.onInit();
  }

  // En el inicio nunca se muestra contenido +18: ni el catálogo ADLT aparte ni
  // obras +18 que hayan quedado guardadas con el paquete general de ZonaTMO.
  Future<bool> _isAdultContent(String package, String url) async {
    if (ExtensionUtils.isAdultCatalogPackage(package)) return true;
    if (package == 'zonatmo') {
      final cached = await DatabaseService.getJiruHubDetail(package, url);
      return ExtensionUtils.isAdultDetailCache(cached?.data);
    }
    return false;
  }

  refreshHistory() async {
    resents.clear();
    final history = await DatabaseService.getHistorysByType();
    final visible = <History>[];
    for (final item in history) {
      if (await _isAdultContent(item.package, item.url)) continue;
      visible.add(item);
    }
    resents.addAll(visible);
  }

  Future<List<Favorite>> _visibleFavorites(ExtensionType type) async {
    final items = await DatabaseService.getFavoritesByType(
      type: type,
      limit: 20,
    );
    final visible = <Favorite>[];
    for (final item in items) {
      if (await _isAdultContent(item.package, item.url)) continue;
      visible.add(item);
    }
    return visible;
  }

  onRefresh() async {
    favorites.clear();
    await refreshHistory();
    favorites.addAll({
      ExtensionType.bangumi: await _visibleFavorites(ExtensionType.bangumi),
      ExtensionType.manga: await _visibleFavorites(ExtensionType.manga),
      ExtensionType.fikushon: await _visibleFavorites(ExtensionType.fikushon),
    });
  }
}
