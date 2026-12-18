import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';

extension Localized on BuildContext {
  AppLocalizations get l => AppLocalizations.of(this);
  TextTheme get type => Theme.of(this).textTheme;
}

const ink = Color(0xff112e42);
const teal = Color(0xff006c68);
const muted = Color(0xff486477);
const mist = Color(0xffdef4ef);
const stroke = Color(0xffdbe6eb);
const canvas = Color(0xfff4f8fa);

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: teal,
    primary: teal,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: ink,
    onSurfaceVariant: muted,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: "Roboto",
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14));
  const label = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  return base.copyWith(
    scaffoldBackgroundColor: canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: ink,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: "Roboto",
        fontWeight: FontWeight.w700,
        fontSize: 20,
        color: ink,
      ),
      centerTitle: false,
    ),
    textTheme: base.textTheme.copyWith(
      titleLarge: const TextStyle(
        fontFamily: "Roboto",
        fontSize: 22,
        height: 1.25,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleMedium: const TextStyle(
        fontFamily: "Roboto",
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyMedium: const TextStyle(
        fontFamily: "Roboto",
        fontSize: 15,
        height: 1.4,
        color: muted,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      border: border,
      errorMaxLines: 3,
      enabledBorder: border.copyWith(
        borderSide: const BorderSide(color: Color(0xffb9cdd4)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(0, 56),
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(0, 56),
        textStyle: label,
        side: const BorderSide(color: Color(0xff8ab6b4)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: stroke, thickness: 1),
  );
}

const gap = SizedBox(height: 16);
const smallGap = SizedBox(height: 8);

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.color = Colors.white,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      side: BorderSide(
        color: color == Colors.white ? stroke : Colors.transparent,
      ),
      borderRadius: BorderRadius.circular(20),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    ),
  );
}

class Stage extends StatelessWidget {
  const Stage(this.step, {super.key});
  final int step;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        context.l.step(step),
        style: const TextStyle(color: teal, fontWeight: FontWeight.bold),
      ),
      const SizedBox(width: 16),
      for (int i = 0; i < 4; i++)
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(left: 4),
            height: 5,
            decoration: BoxDecoration(
              color: i < step ? teal : stroke,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
    ],
  );
}

class Notice extends StatelessWidget {
  const Notice(this.title, this.body, {super.key});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    const dark = Color(0xff704308);
    return Panel(
      color: const Color(0xfffff2d9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: dark, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.type.titleMedium?.copyWith(color: dark),
                ),
                const SizedBox(height: 3),
                Text(body, style: const TextStyle(color: dark, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Disclaimer extends StatelessWidget {
  const Disclaimer({super.key});
  @override
  Widget build(BuildContext context) {
    // Keep the mandated English text visible alongside the translation.
    final english = lookupAppLocalizations(const Locale('en')).disclaimer;
    final local = context.l.disclaimer;
    return Text(
      local == english ? english : '$local\n$english',
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: muted,
        height: 1.5,
      ),
    );
  }
}

Future<void> showInfo(BuildContext context, String title, String content) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l.close),
          ),
        ],
      ),
    );

// Share a bounded preview across capture, quality and saved records.
class RetinalPhoto extends StatelessWidget {
  const RetinalPhoto(this.bytes, {super.key, this.height});
  final Uint8List bytes;
  final double? height;

  @override
  Widget build(BuildContext context) => Image(
    image: ResizeImage(
      MemoryImage(bytes),
      width: 720,
      height: 720,
      policy: ResizeImagePolicy.fit,
    ),
    fit: BoxFit.contain,
    height: height,
    semanticLabel: context.l.savedImage,
    errorBuilder: (_, _, _) => Text(context.l.imageError),
  );
}
