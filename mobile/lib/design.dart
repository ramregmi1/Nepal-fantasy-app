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
        SizedBox(width: 220, height: 130, child: CustomPaint(painter: Stadium())),
        gap,
        CircularProgressIndicator(strokeWidth: 2),
        gap,
        Text('Restoring session…')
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
      backgroundColor: night,
      body: SafeArea(
          child: LayoutBuilder(builder: (context, viewport) {
        final heroHeight = (viewport.maxHeight * .57).clamp(216.0, 510.0).toDouble();
        final compact = viewport.maxWidth < 360;
        return Center(
            child: SingleChildScrollView(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        height: heroHeight,
                        child: Stack(fit: StackFit.expand, children: [
                          Image.asset('assets/nepal-login-hero.jpg',
                              fit: BoxFit.cover, alignment: const Alignment(.24, -.12),
                              excludeFromSemantics: true),
                          const DecoratedBox(decoration: BoxDecoration(
                              gradient: LinearGradient(begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0xa0081426), Color(0x00081426), Color(0x44081426), night],
                                  stops: [0, .30, .56, 1]))),
                          Positioned(top: 20, left: 24, right: 24,
                              child: const Brand()),
                          Positioned(left: 24, right: 24, bottom: 12,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min, children: [
                              Container(width: 42, height: 4,
                                decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(2))),
                              const SizedBox(height: 12),
                              Text('Football is\nour game.', style: type(compact ? 31 : 43, Colors.white, 800)
                                  .copyWith(height: 1.03)),
                              const SizedBox(height: 8),
                              Text('Nepali football. One fantasy home.',
                                  style: type(14, const Color(0xffd7e4ed), 600))
                            ]))
                        ])),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('Welcome to Nepal Fantasy', style: type(23, Colors.white, 800)),
                          const SizedBox(height: 7),
                          Text('Sign in to explore players, clubs and fixtures.',
                              style: type(15, muted, 500)),
                          const SizedBox(height: 18),
                          if (message != null) ...[
                            Semantics(liveRegion: true, child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: (busy ? panel : rose.withAlpha(20)),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: busy ? line : rose.withAlpha(90))),
                                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Icon(busy ? Icons.info_outline : Icons.error_outline, color: busy ? muted : rose, size: 20),
                                  const SizedBox(width: 9),
                                  Expanded(child: Text(message!, style: type(13, busy ? muted : rose, 600)))
                                ]))),
                            const SizedBox(height: 12)
                          ],
                          FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: Colors.white, foregroundColor: night,
                                disabledBackgroundColor: const Color(0xffdfe8ee),
                                disabledForegroundColor: night,
                                minimumSize: const Size(0, 56),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                            onPressed: busy ? null : onSignIn,
                            child: Row(children: [
                              SizedBox(width: 24, height: 24, child: busy
                                  ? const CircularProgressIndicator(strokeWidth: 2, color: night)
                                  : Image.asset('assets/google.png')),
                              const SizedBox(width: 12),
                              Expanded(child: Text(busy ? 'Signing in…' : 'Continue with Google',
                                  textAlign: TextAlign.center, style: type(15, night, 800))),
                              const SizedBox(width: 12),
                              Icon(busy ? Icons.lock_outline : Icons.arrow_forward_rounded, size: 21)
                            ])),
                          const SizedBox(height: 16),
                          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.shield_outlined, size: 15, color: mint),
                            const SizedBox(width: 6),
                            Flexible(child: Text('Free to play · No payments or wagering',
                                textAlign: TextAlign.center, style: type(12, muted, 500)))
                          ])
                        ]))
                    ]))));
      })));
}
