import 'package:flutter/material.dart';
import 'package:html/parser.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

/// Shared visual language for the public education verification experience.
class Common {
  static const primaryColor = Color(0xFF16563D);
  static const deepGreen = Color(0xFF103D2F);
  static const paleGreen = Color(0xFFE7F2EB);
  static const background = Color(0xFFF5F7F5);
  static const ink = Color(0xFF152D26);
  static const grey = Color(0xFF5B6D65);
  static const dividerGreyColor = Color(0xFFDBE4DE);
  static const accent = Color(0xFFF4B65E);
  static const danger = Color(0xFFB42318);
  static const radius = 16.0;
  static const heading = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w700,
    color: ink,
    letterSpacing: -.3,
    height: 1.25,
  );
  static const body = TextStyle(fontSize: 14, color: grey, height: 1.5);
  static const label = TextStyle(
    fontSize: 12,
    color: grey,
    fontWeight: FontWeight.w600,
  );

  static ThemeData get theme {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      primary: primaryColor,
      secondary: accent,
      surface: Colors.white,
      error: danger,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'DefaultFont',
      scaffoldBackgroundColor: background,
      textTheme: const TextTheme(bodyMedium: body, titleLarge: heading),
      appBarTheme: const AppBarTheme(
        backgroundColor: deepGreen,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: dividerGreyColor),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: dividerGreyColor,
        thickness: 1,
        space: 24,
      ),
      inputDecorationTheme: InputDecorationTheme(
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 14,
        ),
        filled: true,
        fillColor: Colors.white,
        border: _border(dividerGreyColor),
        enabledBorder: _border(dividerGreyColor),
        focusedBorder: _border(primaryColor, 2),
        errorBorder: _border(danger),
        focusedErrorBorder: _border(danger, 2),
        labelStyle: const TextStyle(color: grey, fontSize: 14),
        floatingLabelStyle: const TextStyle(
          color: primaryColor,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: const TextStyle(color: grey, fontSize: 14),
        errorStyle: const TextStyle(color: danger, fontSize: 12),
        errorMaxLines: 3,
        prefixIconColor: primaryColor,
        suffixIconColor: primaryColor,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: getButtonStyle()),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          side: const BorderSide(color: primaryColor),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: primaryColor,
        collapsedIconColor: primaryColor,
        textColor: ink,
        collapsedTextColor: ink,
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        shape: Border.all(color: Colors.transparent),
        collapsedShape: Border.all(color: Colors.transparent),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
    );
  }

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  static ButtonStyle getButtonStyle() => ElevatedButton.styleFrom(
    foregroundColor: Colors.white,
    backgroundColor: primaryColor,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    minimumSize: const Size(0, 48),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );

  static ButtonStyle getWizardButtonStyle() => ElevatedButton.styleFrom(
    foregroundColor: primaryColor,
    backgroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    minimumSize: const Size(100, 48),
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: primaryColor),
    ),
  );

  static ButtonStyle getWizardSubmitButtonStyle() => getButtonStyle();
  static TextStyle getButtonTextStyle() => const TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: .25,
    color: Colors.white,
  );
  static TextStyle getWizardButtonTextStyle() => const TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: .25,
    color: primaryColor,
  );
  static TextStyle getWizardSubmitButtonTextStyle() => getButtonTextStyle();
  static InputDecoration buildInputDecoration(String label, String hint) =>
      InputDecoration(labelText: label, hintText: hint);

  static InputDecoration searchDecoration(String hint, {Widget? suffixIcon}) =>
      InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: suffixIcon,
      );

  static Widget iconBadge(
    IconData icon, {
    Color foreground = primaryColor,
    Color background = paleGreen,
    double size = 46,
  }) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Icon(icon, color: foreground, size: size * .51),
  );

  static Widget thumbnail(
    String image, {
    double size = 52,
    bool course = false,
  }) {
    final fallback = iconBadge(
      course ? Icons.school_outlined : Icons.account_balance_outlined,
      size: size,
    );
    if (image.trim().isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: paleGreen,
        padding: const EdgeInsets.all(4),
        child: image.startsWith('assets/images/')
            ? Image.asset(
                image,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => fallback,
              )
            : Image.network(
                image,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }

  static Widget chip(String value, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: paleGreen,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: primaryColor),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            value,
            style: const TextStyle(
              color: primaryColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  static Widget dataItem(String labelText, String value, {IconData? icon}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: primaryColor),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(labelText, style: label),
                  const SizedBox(height: 3),
                  Text(
                    value.trim().isEmpty ? 'Not available' : value.trim(),
                    style: const TextStyle(
                      color: ink,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  static Widget surface({
    required Widget child,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
  }) => Card(
    margin: margin ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Padding(padding: padding ?? const EdgeInsets.all(16), child: child),
  );

  static Widget header(String title, String subTitle, String imagePath) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: deepGreen,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        subTitle,
                        style: const TextStyle(
                          color: Color(0xFFD5E9DF),
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.all(7),
                  child: Image.asset(imagePath, fit: BoxFit.contain),
                ),
              ],
            ),
          ),
        ),
      );

  static Column buildHomeCard(
    String title,
    String subTitle,
    String imagePath,
  ) => Column(children: [header(title, subTitle, imagePath)]);
  static Column buildFormCardHeader(
    String title,
    String subTitle,
    String imagePath,
  ) => Column(children: [header(title, subTitle, imagePath)]);

  static Widget resultsCount(int count, String singular) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 3),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        '$count ${count == 1 ? singular : '${singular}s'} found',
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: grey,
          fontSize: 13,
        ),
      ),
    ),
  );

  static Widget emptyState(
    String title,
    String description, {
    IconData icon = Icons.search_off_rounded,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          iconBadge(icon, size: 58),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: heading),
          const SizedBox(height: 8),
          Text(description, textAlign: TextAlign.center, style: body),
        ],
      ),
    ),
  );

  static Widget stepProgress(int current, int total) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'STEP ${current + 1} OF $total',
          style: const TextStyle(
            color: primaryColor,
            fontSize: 11,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: List.generate(
            total,
            (index) => Expanded(
              child: Container(
                height: 5,
                margin: EdgeInsets.only(right: index == total - 1 ? 0 : 5),
                decoration: BoxDecoration(
                  color: index <= current ? primaryColor : dividerGreyColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  static BottomAppBar get buildFooter => BottomAppBar(
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    height: 66,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      children: [
        SizedBox(
          width: 86,
          height: 40,
          child: Image.asset('assets/images/dheat.png', fit: BoxFit.contain),
        ),
        const SizedBox(width: 14),
        const VerticalDivider(width: 1),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            '© ${DateTime.now().year} Mashita Technologies (Pty) Ltd. All rights reserved.',
            style: const TextStyle(fontSize: 10, color: grey, height: 1.4),
          ),
        ),
      ],
    ),
  );

  static AppBar buildHomeAppBar(BuildContext context) =>
      _appBar(context, home: true);
  static AppBar buildAppBar(
    BuildContext context, {
    bool navigationEnabled = true,
  }) => _appBar(context, home: false, navigationEnabled: navigationEnabled);

  /// Reuse the existing home route instead of stacking another copy of it.
  static void goHome(BuildContext context) {
    final navigator = Navigator.of(context);
    var found = false;
    navigator.popUntil((route) {
      found = route.settings.name == 'home';
      return found || route.isFirst;
    });
    if (!found) navigator.pushNamed('home');
  }

  static AppBar _appBar(
    BuildContext context, {
    required bool home,
    bool navigationEnabled = true,
  }) => AppBar(
    titleSpacing: 0,
    title: const Text(
      'Tertiary Verify',
      style: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    centerTitle: false,
    leading: home
        ? const Icon(Icons.school_rounded, color: Colors.white)
        : IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: navigationEnabled ? () => Navigator.pop(context) : null,
          ),
    actions: [
      IconButton(
        tooltip: 'Home',
        onPressed: navigationEnabled ? () => goHome(context) : null,
        icon: const Icon(Icons.home_outlined),
      ),
      const SizedBox(width: 4),
    ],
  );

  static Widget buildLoadError(VoidCallback retry) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          iconBadge(Icons.cloud_off_outlined, size: 58),
          const SizedBox(height: 14),
          const Text(
            'Unable to load data. Please try again.',
            textAlign: TextAlign.center,
            style: heading,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: retry,
            icon: const Icon(Icons.refresh),
            label: const Text('RETRY'),
          ),
        ],
      ),
    ),
  );

  static Column buildProgressBar() => const Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      SizedBox(
        width: 38,
        height: 38,
        child: CircularProgressIndicator(strokeWidth: 3),
      ),
      SizedBox(height: 16),
      Text('Loading...', style: body),
    ],
  );

  static String parseHtmlString(String htmlString) =>
      parse(parse(htmlString).body?.text).documentElement?.text ?? htmlString;

  static void closeResult(
    BuildContext context,
    String navTo,
    String title,
    String eventDesc,
  ) {
    final session = Provider.of<SessionProvider>(context, listen: false);
    TertiaryVerifyService.saveStatistic(
      title: title,
      description: eventDesc,
      sessionId: session.sessionId,
    );
    final navigator = Navigator.of(context);
    if (navTo == 'home') {
      goHome(context);
    } else {
      navigator.pop();
      if (navTo.isNotEmpty) navigator.pushNamed(navTo);
    }
  }

  static OutlinedButton buildCloseOutlinedButton(
    BuildContext context,
    String navTo,
    String title,
    String eventDesc,
  ) => OutlinedButton(
    onPressed: () => closeResult(context, navTo, title, eventDesc),
    child: const Text('CLOSE'),
  );

  /// RawAutocomplete constrains its overlay to the measured input width.
  /// Keep the full width, cap its height and show compact, selectable rows.
  static Widget autocompleteOptions<T extends Object>({
    required String field,
    required Iterable<T> options,
    required AutocompleteOnSelected<T> onSelected,
    required String Function(T) title,
    Widget? Function(T)? leading,
    Widget? Function(T)? subtitle,
  }) {
    final items = options.toList(growable: false);
    return Material(
      key: ValueKey('autocomplete-options-$field'),
      color: Colors.white,
      elevation: 5,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: dividerGreyColor),
      ),
      child: SizedBox(
        width: double.infinity,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: ListView.separated(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: items.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, indent: 12, endIndent: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                minLeadingWidth: 32,
                horizontalTitleGap: 10,
                tileColor: AutocompleteHighlightedOption.of(context) == index
                    ? paleGreen.withValues(alpha: .65)
                    : Colors.white,
                leading: leading?.call(item),
                title: Text(
                  title(item),
                  style: const TextStyle(
                    color: ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                subtitle: subtitle?.call(item),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: primaryColor,
                  size: 20,
                ),
                onTap: () => onSelected(item),
              );
            },
          ),
        ),
      ),
    );
  }

  static Future<void> infoDialog(
    BuildContext context, {
    required String title,
    required String message,
    VoidCallback? onClose,
  }) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 400),
      iconPadding: const EdgeInsets.only(top: 26, bottom: 14),
      icon: const Center(
        child: CircleAvatar(
          key: ValueKey('information-dialog-icon'),
          radius: 30,
          backgroundColor: paleGreen,
          foregroundColor: primaryColor,
          child: Icon(Icons.info_outline_rounded, size: 32),
        ),
      ),
      titlePadding: const EdgeInsets.symmetric(horizontal: 24),
      title: Text(title, style: heading, textAlign: TextAlign.center),
      contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      content: Text(message, style: body),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      actions: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () {
              onClose?.call();
              Navigator.pop(dialogContext);
            },
            child: const Text('OK'),
          ),
        ),
      ],
    ),
  );
}
