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
        secondary: mint,
        onSecondary: night,
        error: rose,
        outline: line),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: mint,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 70,
        labelTextStyle: WidgetStateProperty.resolveWith((states) =>
            type(13, states.contains(WidgetState.selected) ? mint : muted)),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? night : muted))),
    appBarTheme: AppBarTheme(backgroundColor: night, surfaceTintColor: Colors.transparent,
        titleTextStyle: type(21, Colors.white, 800), iconTheme: const IconThemeData(color: Colors.white)),
    cardTheme: CardThemeData(color: surface, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    dividerTheme: const DividerThemeData(color: line),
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
                    color: mint,
                    borderRadius: BorderRadius.circular(8)),
                child: Text('NF', style: type(18, night, 800)))),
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

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: night,
    body: SafeArea(child: LayoutBuilder(builder: (context, viewport) {
      final heroHeight = (viewport.maxHeight * .48).clamp(218.0, 420.0).toDouble();
      final compact = viewport.maxWidth < 370;
      return Align(alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(borderRadius: BorderRadius.circular(24), child: SizedBox(height: heroHeight,
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/nepal-login-hero.jpg', fit: BoxFit.cover,
                    alignment: const Alignment(.24, -.24), excludeFromSemantics: true),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [Color(0xb0081426), Color(0x00081426), Color(0x33081426), night],
                    stops: [0, .28, .53, 1]))),
                  const Positioned(top: 18, left: 18, right: 18, child: Brand()),
                  Positioned(left: 19, right: 19, bottom: 17,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 34, height: 4, decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(2))),
                      const SizedBox(height: 11),
                      Text('Your football.\nYour team.', style: type(compact ? 31 : 40, Colors.white, 800).copyWith(height: 1.04)),
                      const SizedBox(height: 7),
                      Text('Nepali football, reimagined for fans.', style: type(13, const Color(0xffd7e4ed), 600))
                    ]))
                ]))),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(19, 16, 19, 18),
                decoration: BoxDecoration(color: surface, border: Border.all(color: line),
                  borderRadius: BorderRadius.circular(22)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(creating ? 'Create your account' : 'Welcome back',
                      style: type(26, Colors.white, 800).copyWith(height: 1.13))),
                    const SizedBox(width: 8),
                    Container(padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: mint.withAlpha(22), borderRadius: BorderRadius.circular(12)),
                      child: Icon(creating ? Icons.person_add_alt_1 : Icons.sports_soccer, color: mint, size: 25)),
                  ]),
                  const SizedBox(height: 8),
                  Text(creating
                    ? 'Join with Google. Your first sign-in creates your Nepal Fantasy account.'
                    : 'Sign in to explore players, fixtures and manage your fantasy team.',
                    style: type(14, muted, 600)),
                  const SizedBox(height: 18),
                  if (widget.message != null) ...[
                    Semantics(liveRegion: true, child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: widget.busy ? panel : const Color(0xff3a2032),
                        borderRadius: BorderRadius.circular(12), border: Border.all(color: widget.busy ? line : rose)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(widget.busy ? Icons.info_outline : Icons.error_outline, color: widget.busy ? muted : rose, size: 20),
                        const SizedBox(width: 9),
                        Expanded(child: Text(widget.message!, style: type(13, widget.busy ? muted : rose, 700)))
                      ]))),
                    const SizedBox(height: 12)
                  ],
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white, foregroundColor: night,
                      disabledBackgroundColor: const Color(0xffd9e4e9), disabledForegroundColor: night,
                      side: const BorderSide(color: Color(0xffbccbd4)),
                      minimumSize: const Size(0, 56), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                    onPressed: widget.busy ? null : widget.onSignIn,
                    child: Row(children: [
                      SizedBox(width: 23, height: 23, child: widget.busy
                          ? const CircularProgressIndicator(strokeWidth: 2, color: night)
                          : Image.asset('assets/google.png')),
                      const SizedBox(width: 10),
                      Expanded(child: Text(widget.busy ? 'Signing in…' : creating ? 'Sign up with Google' : 'Continue with Google',
                        textAlign: TextAlign.center, style: type(15, night, 800))),
                      const SizedBox(width: 6),
                      Icon(widget.busy ? Icons.lock_outline : Icons.arrow_forward_rounded, size: 20, color: night)
                    ])),
                  const SizedBox(height: 5),
                  Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 2, children: [
                    Text(creating ? 'Already have an account?' : 'New to Nepal Fantasy?', style: type(13, muted, 600)),
                    TextButton(key: const ValueKey('auth-mode-toggle'),
                      onPressed: widget.busy ? null : () => setState(() => creating = !creating),
                      style: TextButton.styleFrom(foregroundColor: mint, minimumSize: const Size(46, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8)),
                      child: Text(creating ? 'Sign in' : 'Sign up', style: type(14, mint, 800)))
                  ]),
                ])),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.shield_outlined, size: 17, color: mint), const SizedBox(width: 7),
                Flexible(child: Text('Free to play · No payments or wagering',
                  textAlign: TextAlign.center, style: type(12, muted, 600)))
              ])
            ]))));
    })));
}
