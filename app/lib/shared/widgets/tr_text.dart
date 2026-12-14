import 'package:flutter/widgets.dart' as w;
import 'package:hisaab/features/localization/domain/language.dart';

/// `Text` that shows its string in the active language when the catalogue
/// has it (FR-29-16): every English label, category name and sentence shown
/// through it is replaced by its translation, with no change at the call
/// site. A string the catalogue does not hold is shown as written (a payee's
/// name, an amount). Same parameters as Flutter's `Text`.
class Text extends w.StatelessWidget {
  /// Creates a text of [data].
  const Text(
    String this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  }) : textSpan = null;

  /// Creates a text from a span; spans are shown as written.
  const Text.rich(
    w.InlineSpan this.textSpan, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  }) : data = null;

  /// The string, in English.
  final String? data;

  /// The span of [Text.rich].
  final w.InlineSpan? textSpan;

  /// See Flutter's `Text.style`.
  final w.TextStyle? style;

  /// See Flutter's `Text.strutStyle`.
  final w.StrutStyle? strutStyle;

  /// See Flutter's `Text.textAlign`.
  final w.TextAlign? textAlign;

  /// See Flutter's `Text.textDirection`.
  final w.TextDirection? textDirection;

  /// See Flutter's `Text.locale`.
  final w.Locale? locale;

  /// See Flutter's `Text.softWrap`.
  final bool? softWrap;

  /// See Flutter's `Text.overflow`.
  final w.TextOverflow? overflow;

  /// See Flutter's `Text.textScaler`.
  final w.TextScaler? textScaler;

  /// See Flutter's `Text.maxLines`.
  final int? maxLines;

  /// See Flutter's `Text.semanticsLabel`.
  final String? semanticsLabel;

  /// See Flutter's `Text.textWidthBasis`.
  final w.TextWidthBasis? textWidthBasis;

  /// See Flutter's `Text.textHeightBehavior`.
  final w.TextHeightBehavior? textHeightBehavior;

  /// See Flutter's `Text.selectionColor`.
  final w.Color? selectionColor;

  @override
  w.Widget build(w.BuildContext context) {
    final span = textSpan;
    if (span != null) {
      return w.Text.rich(
        span,
        style: style,
        strutStyle: strutStyle,
        textAlign: textAlign,
        textDirection: textDirection,
        locale: locale,
        softWrap: softWrap,
        overflow: overflow,
        textScaler: textScaler,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel,
        textWidthBasis: textWidthBasis,
        textHeightBehavior: textHeightBehavior,
        selectionColor: selectionColor,
      );
    }
    return w.Text(
      I18n.current.lookup(data!),
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}
