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

class SignInPage extends StatefulWidget {
  const SignInPage(
      {super.key, required this.busy, required this.onSignIn, this.message});
  final bool busy;
  final VoidCallback onSignIn;
  final String? message;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  bool creating = false;
  static const paper = Color(0xfff7f9fa);
  static const secondaryText = Color(0xff526474);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: night,
    body: SafeArea(child: LayoutBuilder(builder: (context, viewport) {
      final heroHeight = (viewport.maxHeight * .50).clamp(204.0, 460.0).toDouble();
      final compact = viewport.maxWidth < 360;
      return Align(alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: heroHeight,
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/nepal-login-hero.jpg',
                    fit: BoxFit.cover, alignment: const Alignment(.24, -.24),
                    excludeFromSemantics: true),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [Color(0x99081426), Color(0x00081426), Color(0x26081426), night],
                    stops: [0, .30, .56, 1]))),
                  const Positioned(top: 20, left: 24, right: 24, child: Brand()),
                  Positioned(left: 24, right: 24, bottom: 18,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 39, height: 4, decoration: BoxDecoration(color: crimson, borderRadius: BorderRadius.circular(2))),
                      const SizedBox(height: 10),
                      Text('Football is\nour game.', style: type(compact ? 32 : 43, Colors.white, 800).copyWith(height: 1.03)),
                      const SizedBox(height: 6),
                      Text('Nepali football. One fantasy home.', style: type(13, const Color(0xffd7e4ed), 600))
                    ]))
                ])),
              Container(
                constraints: BoxConstraints(minHeight: (viewport.maxHeight - heroHeight).clamp(0.0, double.infinity).toDouble()),
                padding: const EdgeInsets.fromLTRB(24, 23, 24, 26),
                decoration: const BoxDecoration(color: paper,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(27))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  Text(creating ? 'Create your account' : 'Welcome to Nepal Fantasy',
                      style: type(26, night, 800).copyWith(height: 1.13)),
                  const SizedBox(height: 9),
                  Text(creating
                    ? 'Join with Google to explore Nepali football. Your first sign-in creates your account.'
                    : 'Sign in to explore players, clubs and fixtures.',
                    style: type(14, secondaryText, 600)),
                  const SizedBox(height: 22),
                  if (widget.message != null) ...[
                    Semantics(liveRegion: true, child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: widget.busy ? const Color(0xffe6eef3) : const Color(0xffffe8ec),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: widget.busy ? const Color(0xffc2d2dc) : const Color(0xfff1b2bf))),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(widget.busy ? Icons.info_outline : Icons.error_outline,
                          color: widget.busy ? secondaryText : const Color(0xff9f1239), size: 20),
                        const SizedBox(width: 9),
                        Expanded(child: Text(widget.message!, style: type(13, widget.busy ? secondaryText : const Color(0xff9f1239), 700)))
                      ]))),
                    const SizedBox(height: 12)
                  ],
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white, foregroundColor: night,
                      disabledBackgroundColor: const Color(0xffe6eef3), disabledForegroundColor: night,
                      side: const BorderSide(color: Color(0xffbccbd4)),
                      minimumSize: const Size(0, 56), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                    onPressed: widget.busy ? null : widget.onSignIn,
                    child: Row(children: [
                      SizedBox(width: 24, height: 24, child: widget.busy
                          ? const CircularProgressIndicator(strokeWidth: 2, color: night)
                          : Image.asset('assets/google.png')),
                      const SizedBox(width: 10),
                      Expanded(child: Text(widget.busy ? 'Signing in…' : creating ? 'Sign up with Google' : 'Continue with Google',
                        textAlign: TextAlign.center, style: type(15, night, 800))),
                      const SizedBox(width: 10),
                      Icon(widget.busy ? Icons.lock_outline : Icons.arrow_forward_rounded, size: 20, color: night)
                    ])),
                  const SizedBox(height: 10),
                  Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 2, children: [
                    Text(creating ? 'Already have an account?' : 'New to Nepal Fantasy?', style: type(13, secondaryText, 600)),
                    TextButton(key: const ValueKey('auth-mode-toggle'),
                      onPressed: widget.busy ? null : () => setState(() => creating = !creating),
                      style: TextButton.styleFrom(foregroundColor: const Color(0xffb81138), minimumSize: const Size(46, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8)),
                      child: Text(creating ? 'Sign in' : 'Sign up', style: type(14, const Color(0xffb81138), 800)))
                  ]),
                  const SizedBox(height: 11),
                  const Divider(color: Color(0xffdbe4e9), height: 1),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.shield_outlined, size: 16, color: Color(0xff047857)),
                    const SizedBox(width: 6),
                    Flexible(child: Text('Free to play · No payments or wagering',
                      textAlign: TextAlign.center, style: type(12, secondaryText, 600)))
                  ])
                ]))
            ]))));
    })));
}
