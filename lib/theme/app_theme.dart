import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/theme/product.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// Kalkar Kompakt is a Horizont product with its own accent, Backstein,
/// the brick of the town hall. Defined in `product.dart`.
const HorizontProduct appProduct = kalkarKompakt;

/// Horizont's theme, and on top the look shared with Tourenfuchs,
/// Morgenausgabe and Busclear: lifted cards instead of outlined ones,
/// capsules for buttons, sheets on the tint of the page.
ThemeData appTheme(Brightness brightness) {
  final base = buildHorizontTheme(appProduct, brightness);
  final c = base.extension<HorizontTheme>()!.colors;
  final floating = LiftedBorder(
    borderRadius: Radii.card,
    side: surfaceEdge(c, brightness),
  );
  ButtonStyle? capsule(ButtonStyle? style) =>
      style?.copyWith(shape: const WidgetStatePropertyAll(StadiumBorder()));
  InputBorder? field(InputBorder? border) => border is OutlineInputBorder
      ? border.copyWith(borderRadius: Radii.tile)
      : border;
  final input = base.inputDecorationTheme;
  final fields = input.copyWith(
    border: field(input.border),
    enabledBorder: field(input.enabledBorder),
    focusedBorder: field(input.focusedBorder),
    errorBorder: field(input.errorBorder),
    focusedErrorBorder: field(input.focusedErrorBorder),
    disabledBorder: field(input.disabledBorder),
  );
  return base.copyWith(
    cardTheme: base.cardTheme.copyWith(shape: floating),
    popupMenuTheme: base.popupMenuTheme.copyWith(shape: floating),
    dialogTheme: base.dialogTheme.copyWith(shape: floating),
    filledButtonTheme: FilledButtonThemeData(
      style: capsule(base.filledButtonTheme.style),
    ),
    textButtonTheme: TextButtonThemeData(
      style: capsule(base.textButtonTheme.style),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: capsule(base.segmentedButtonTheme.style),
    ),
    // The quiet button is a tinted capsule.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: capsule(base.outlinedButtonTheme.style)?.copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? c.sunken
              : c.accentText.withValues(alpha: 0.10),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? c.textFaint : c.text,
        ),
        side: const WidgetStatePropertyAll(BorderSide.none),
      ),
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      shape: const RoundedRectangleBorder(borderRadius: Radii.tile),
    ),
    inputDecorationTheme: fields,
    dropdownMenuTheme: base.dropdownMenuTheme.copyWith(
      inputDecorationTheme: fields,
    ),
    // The tint of the page, so cards lift off here as well.
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: Radii.sheet),
    ),
  );
}
