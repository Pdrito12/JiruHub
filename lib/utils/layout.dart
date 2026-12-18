import 'package:flutter/material.dart';
import 'package:jiruhub/router/router.dart';
import 'package:jiruhub/utils/phone_preview.dart';

class LayoutUtils {
  static bool? _isTablet;

  // 获取当前宽度
  static double get width {
    return MediaQuery.of(currentContext).size.width;
  }

  // 获取当前高度
  static double get height {
    return MediaQuery.of(currentContext).size.height;
  }

  // 是否是平板
  static bool get isTablet {
    // En la vista previa de teléfono siempre se usa el diseño de móvil.
    if (kPhonePreview) return false;
    return _isTablet ??= width > 800;
  }
}
