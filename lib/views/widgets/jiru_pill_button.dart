import 'package:flutter/material.dart';
import 'package:jiruhub/utils/theme.dart';

/// Botón tipo píldora del diseño de JiruHub:
/// seleccionado = relleno amarillo con texto negro;
/// no seleccionado = fondo oscuro con borde amarillo y texto blanco.
class JiruPillButton extends StatelessWidget {
  const JiruPillButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? JiruColors.yellow
                  : JiruColors.black.withValues(alpha: 0.55),
              borderRadius: radius,
              border: Border.all(
                color: selected
                    ? JiruColors.yellow
                    : JiruColors.yellow.withValues(alpha: 0.7),
                width: 1.6,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: JiruColors.yellow.withValues(alpha: 0.35),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.black : Colors.white,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
