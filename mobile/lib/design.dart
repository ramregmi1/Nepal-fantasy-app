import 'package:flutter/material.dart';
import 'stadium.dart';

const night = Color(0xff081426),
    panel = Color(0xff102440),
    mint = Color(0xff36e6ae),
    muted = Color(0xffacbed4),
    rose = Color(0xfffb7185),
    line = Color(0xff243750);
const gap = SizedBox(height: 16);
const radius = BorderRadius.all(Radius.circular(16));
TextStyle type(double size,
        [Color color = Colors.white, double weight = 700]) =>
    TextStyle(
        fontSize: size,
        color: color,
        height: 1.25,
        fontVariations: [FontVariation('wght', weight)]);
final fantasyTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Manrope',
    fontFamilyFallback: const ['Nepali'],
    scaffoldBackgroundColor: night,
    colorScheme: const ColorScheme.dark(
        primary: mint,
        onPrimary: night,
        surface: panel,
        error: rose,
        outline: line),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xff0d1b31),
        indicatorColor: mint.withAlpha(40),
        height: 74,
        labelTextStyle: WidgetStateProperty.resolveWith((states) =>
            type(12, states.contains(WidgetState.selected) ? mint : muted)),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? mint : muted))),
    inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide.none)),
    bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: night, showDragHandle: true));

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Transform(
            transform: Matrix4.skewX(-.15),
            child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                decoration: BoxDecoration(
                    color: const Color(0xffdc143c),
                    borderRadius: BorderRadius.circular(8)),
                child: Text('NF', style: type(18, Colors.white, 800)))),
        const SizedBox(width: 10),
        Flexible(
            child: Text('Nepal Fantasy', style: type(19, Colors.white, 800)))
      ]);
}

class LaunchPage extends StatelessWidget {
  const LaunchPage({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
          body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
        Brand(),
        gap,
        CircularProgressIndicator(strokeWidth: 2)
      ])));
}

class SignInPage extends StatelessWidget {
  const SignInPage(
      {super.key, required this.busy, required this.onSignIn, this.message});
  final bool busy;
  final VoidCallback onSignIn;
  final String? message;
  @override
  Widget build(BuildContext context) => Scaffold(
      body: SafeArea(
          child: Center(
              child: SingleChildScrollView(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(26, 24, 26, 0),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Brand(),
                                      const SizedBox(height: 38),
                                      Text('Your Game.\nYour Team.',
                                          style: type(44, Colors.white, 800)
                                              .copyWith(height: 1.06)),
                                      Text('Your Nepal.',
                                          style: type(44, mint, 800)
                                              .copyWith(height: 1.06))
                                    ])),
                            const AspectRatio(
                                aspectRatio: 1.3,
                                child: CustomPaint(painter: Stadium())),
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 8, 24, 24),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text('Follow Nepali football',
                                          textAlign: TextAlign.center,
                                          style: type(22)),
                                      const SizedBox(height: 6),
                                      Text(
                                          'Explore players, fixtures and deadlines.',
                                          textAlign: TextAlign.center,
                                          style: type(15, muted, 500)),
                                      gap,
                                      if (message != null) ...[
                                        Semantics(
                                            liveRegion: true,
                                            child: Text(message!,
                                                style: type(
                                                    14, busy ? muted : rose))),
                                        gap
                                      ],
                                      FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                              backgroundColor: Colors.white,
                                              foregroundColor: night,
                                              textStyle: type(16).copyWith(
                                                  fontFamily: 'Manrope'),
                                              minimumSize: const Size(0, 54)),
                                          onPressed: busy ? null : onSignIn,
                                          icon: busy
                                              ? const SizedBox.square(
                                                  dimension: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                          strokeWidth: 2))
                                              : Image.asset('assets/google.png',
                                                  width: 22),
                                          label: Text(busy
                                              ? 'Signing in…'
                                              : 'Continue with Google')),
                                      gap,
                                      Text(
                                          'Free to play · No payments or wagering',
                                          textAlign: TextAlign.center,
                                          style: type(12, muted, 500))
                                    ]))
                          ]))))));
}
