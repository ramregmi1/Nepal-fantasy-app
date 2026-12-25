import 'package:flutter/material.dart';
import 'stadium.dart';

const night = Color(0xff081426),
    panel = Color(0xff102440),
    surface = Color(0xff0d1b31),
    elevated = Color(0xff172e4b),
    crimson = Color(0xffdc143c),
    mint = Color(0xff36e6ae),
    muted = Color(0xffa9b9ce),
    rose = Color(0xfffb7185),
    line = Color(0xff243750);
const gap = SizedBox(height: 16);
const radius = BorderRadius.all(Radius.circular(16));
TextStyle type(double size,
        [Color color = Colors.white, double weight = 700]) =>
    TextStyle(
        fontFamily: 'Manrope',
        fontFamilyFallback: const ['Nepali'],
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
        secondary: crimson,
        error: rose,
        outline: line),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: elevated,
        elevation: 0,
        height: 70,
        labelTextStyle: WidgetStateProperty.resolveWith((states) =>
            type(13, states.contains(WidgetState.selected) ? mint : muted)),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? mint : muted))),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            textStyle: type(16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)))),
    textButtonTheme:
        TextButtonThemeData(style: TextButton.styleFrom(textStyle: type(14))),
    inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide(color: line))),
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
                    color: crimson,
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
                                      const SizedBox(height: 30),
                                      Text('FOOTBALL FROM THE HIMALAYAS',
                                          style: type(11, mint, 800).copyWith(letterSpacing: 1.2)),
                                      const SizedBox(height: 12),
                                      Text('Every match.',
                                          style: type(40, Colors.white, 800)
                                              .copyWith(height: 1.06)),
                                      Text('Closer to home.',
                                          style: type(40, mint, 800)
                                              .copyWith(height: 1.06))
                                    ])),
                            const AspectRatio(
                                aspectRatio: 1.60,
                                child: CustomPaint(painter: Stadium())),
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 8, 24, 24),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text('Welcome to Nepal Fantasy',
                                          textAlign: TextAlign.center,
                                          style: type(22)),
                                      const SizedBox(height: 6),
                                      Text(
                                          'Discover the players, clubs and fixtures of Nepali football.',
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
