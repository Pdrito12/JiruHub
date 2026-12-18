import 'package:get/get.dart';
import 'package:jiruhub/models/extension.dart';
import 'package:jiruhub/utils/extension.dart';
import 'package:jiruhub/data/services/extension_service.dart';
import 'package:jiruhub/utils/jiruhub_storage.dart';

class SearchPageController extends GetxController {
  Rx<ExtensionType?> cuurentExtensionType = Rx(null);
  final search = ''.obs;
  final searchResultList = <SearchResult>[].obs;
  String _randomKey = "";
  int get finishCount =>
      searchResultList.where((element) => element.completed).length;
  bool needRefresh = true;
  bool isPageOpen = false;
  // 是否打开了这个页面

  @override
  void onInit() {
    ever(search, (callback) {
      _randomKey = DateTime.now().millisecondsSinceEpoch.toString();
      getResult(_randomKey);
    });
    super.onInit();
  }

  getRuntime({ExtensionType? type}) {
    _randomKey = DateTime.now().millisecondsSinceEpoch.toString();
    cuurentExtensionType.value = type;
    final exts = ExtensionUtils.runtimes.values.toList();
    if (type != null) {
      exts.removeWhere((element) => element.extension.type != type);
    }
    if (!JiruHubStorage.getSetting(SettingKey.enableNSFW)) {
      exts.removeWhere((element) => element.extension.nsfw);
    }
    // Conservar los resultados anteriores mientras se recarga. Antes se
    // vaciaba la lista, así que al cambiar de pestaña o recargar las tarjetas
    // desaparecían durante unos segundos (y si la extensión fallaba, para
    // siempre). Solo se crea un SearchResult nuevo para extensiones nuevas.
    final previous = <String, SearchResult>{
      for (final result in searchResultList)
        result.runitme.extension.package: result,
    };
    final next = <SearchResult>[];
    for (var element in exts) {
      next.add(previous[element.extension.package] ??
          SearchResult(runitme: element));
    }
    searchResultList
      ..clear()
      ..addAll(next);
    getResult(_randomKey);
    needRefresh = false;
  }

  Future<void> getResult(String key) async {
    final futures = <Future>[];
    // 最后一个有结果的搜索结果索引
    var lastResultIndex = -1;
    for (var i = 0; i < searchResultList.length; i++) {
      final element = searchResultList[i];
      element.completed = false;
      // No borrar `result`: mientras se consulta de nuevo se sigue mostrando
      // la lista anterior. JiruPlus a veces responde tarde o con error 403;
      // antes aquí se ponía null y las tarjetas desaparecían al instante.
      element.error = null;
      Future<List<ExtensionListItem>> resultFuture;

      if (search.value.isEmpty) {
        resultFuture = element.runitme.latest(1);
      } else {
        resultFuture = element.runitme.search(search.value, 1);
      }

      futures.add(
        resultFuture.then((result) {
          if (_randomKey != key) {
            return;
          }
          if (result.isNotEmpty) {
            element.result = result;
            searchResultList.remove(element);
            // 判断是否是第一个,将第一个放到最前面
            if (lastResultIndex == -1) {
              searchResultList.insert(0, element);
              lastResultIndex = 0;
            } else {
              searchResultList.insert(lastResultIndex + 1, element);
              lastResultIndex++;
            }
          } else if (element.result == null) {
            // Primera carga: no hay nada que conservar.
            element.result = result;
          } else {
            // Falló una recarga: avisar, pero dejar los datos anteriores.
            element.error =
                'El sitio no devolvió datos; se conserva la lista anterior';
          }
        }).catchError((e) {
          final message = e.toString();
          element.error = message.contains('403') || message.contains('bloqueó')
              ? 'JiruPlus: el sitio bloqueó la conexión. Inténtalo más tarde.'
              : message;
        }).whenComplete(() {
          element.completed = true;
          searchResultList.refresh();
        }),
      );
    }

    await Future.wait(futures);
  }

  getPackgeByIndex(int index) {
    return searchResultList[index].runitme.extension.package;
  }

  callRefresh() {
    if (isPageOpen) {
      getRuntime();
    } else {
      needRefresh = true;
    }
  }
}

class SearchResult {
  final ExtensionService runitme;
  List<ExtensionListItem>? result;
  String? error;
  bool completed;
  SearchResult({
    required this.runitme,
    this.error,
    this.result,
    this.completed = false,
  });
}
