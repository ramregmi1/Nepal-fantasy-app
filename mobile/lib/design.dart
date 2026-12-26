import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

typedef EmailAction = Future<String?> Function(String action, Map<String, String> values);

class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.busy, required this.onSignIn,
    this.onEmailAction, this.message, this.onClearMessage, this.localLogMail = false});
  final bool busy;
  final VoidCallback onSignIn;
  final EmailAction? onEmailAction;
  final VoidCallback? onClearMessage;
  final bool localLogMail;
  final String? message;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final form = GlobalKey<FormState>();
  final scroll = ScrollController();
  final email = TextEditingController(), name = TextEditingController(),
      password = TextEditingController(), confirmation = TextEditingController(),
      code = TextEditingController();
  String mode = 'login';
  String? challenge, notice;
  bool hide = true, hideConfirmation = true, submitting = false;
  bool get busy => widget.busy || submitting;
  bool get creating => mode == 'register';
  bool get verifying => mode == 'verify-email';
  bool get resetting => mode == 'reset-password';
  bool get forgot => mode == 'forgot-password';
  bool get normal => mode == 'login' || creating;
  static const ink = Color(0xff09273a), green = Color(0xff087a60), soft = Color(0xff526575);

  @override
  void didUpdateWidget(SignInPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.message != null && widget.message != oldWidget.message) {
      hide = true;
      hideConfirmation = true;
    }
  }

  @override
  void dispose() {
    for (final c in [email, name, password, confirmation, code]) { c.dispose(); }
    scroll.dispose();
    super.dispose();
  }

  void scrollTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && scroll.hasClients) scroll.jumpTo(0); });
  }

  void change(String next) {
    if (busy && !submitting) return;
    FocusScope.of(context).unfocus();
    widget.onClearMessage?.call();
    final previousEmail = email.text;
    form.currentState?.reset();
    email.text = previousEmail;
    setState(() {
      mode = next; challenge = null; notice = null;
      password.clear(); confirmation.clear(); code.clear(); hide = true; hideConfirmation = true;
    });
    scrollTop();
  }

  Future<void> submit() async {
    if (busy || widget.onEmailAction == null || form.currentState == null || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() { submitting = true; notice = null; });
    try {
      final result = await widget.onEmailAction!(mode, {
        if (!verifying && !resetting) 'email': email.text.trim(),
        if (creating) 'name': name.text.trim(),
        if (normal || resetting) 'password': password.text,
        if (creating || resetting) 'password_confirmation': confirmation.text,
        if (verifying || resetting) 'challenge_id': challenge!,
        if (verifying || resetting) 'code': code.text.trim(),
      });
      if (!mounted) return;
      if (result == null) { scrollTop(); return; }
      if (creating || forgot) {
        final next = creating ? 'verify-email' : 'reset-password';
        setState(() { challenge = result; mode = next; password.clear(); confirmation.clear();
          code.clear(); hide = true; hideConfirmation = true;
          notice = widget.localLogMail
              ? 'Local test: if eligible, the code is in the backend mail log. No real email is sent.'
              : 'If your account is eligible, check your email for the 8-digit code.'; });
        scrollTop();
      } else if (verifying || resetting) {
        final wasVerify = verifying;
        change('login');
        setState(() => notice = wasVerify ? 'Email verified. Sign in to begin.' : 'Password updated. Sign in again.');
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Widget field(TextEditingController controller, String label, IconData icon, {
    bool secret = false, TextInputType? keyboard, Iterable<String>? autofill,
    String? Function(String?)? validator, bool visibility = false,
    bool last = false, bool digits = false,
  }) => Padding(padding: const EdgeInsets.only(bottom: 10), child: TextFormField(
    key: ValueKey(label), controller: controller, enabled: !busy,
    obscureText: secret && (controller == confirmation ? hideConfirmation : hide),
    textInputAction: last ? TextInputAction.done : TextInputAction.next,
    onFieldSubmitted: last ? (_) => submit() : null,
    inputFormatters: digits ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)] : null,
    keyboardType: keyboard, autofillHints: autofill, autocorrect: false,
    enableSuggestions: !secret, style: type(14, ink, 600),
    validator: validator ?? (v) => v == null || v.trim().isEmpty ? 'Enter $label' : null,
    decoration: InputDecoration(labelText: label, labelStyle: type(13, soft, 600),
      prefixIcon: Icon(icon, color: soft, size: 20),
      suffixIcon: visibility ? IconButton(
          tooltip: controller == confirmation
              ? (hideConfirmation ? 'Show confirmation' : 'Hide confirmation')
              : (hide ? 'Show password' : 'Hide password'),
          onPressed: busy ? null : () => setState(() {
            if (controller == confirmation) { hideConfirmation = !hideConfirmation; }
            else { hide = !hide; }
          }),
          icon: Icon((controller == confirmation ? hideConfirmation : hide) ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: soft)) : null,
      filled: true, fillColor: const Color(0xfff3f6f7), isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xffdce5e8))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xffdce5e8))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: green, width: 2))),
  ));

  String? passwordCheck(String? v) => v == null || v.isEmpty ? 'Enter your password' :
    (creating || resetting) && v.runes.length < 12 ? 'Use at least 12 characters' :
    utf8.encode(v).length > 72 ? 'Password is too long (72 bytes maximum)' : null;

  @override
  Widget build(BuildContext context) {
    final title = creating ? 'Create your account' : verifying ? 'Verify your email' :
        forgot ? 'Forgot password?' : resetting ? 'Reset your password' : 'Welcome back';
    final subtitle = creating ? 'Join Nepal Fantasy and explore available leagues.' :
      verifying || resetting ? 'Enter the 8-digit code for ${email.text.trim()}. Codes expire after 10 minutes.' :
      forgot ? 'Request a secure code to reset your password.' : 'Choose your league and continue your fantasy season.';
    return Scaffold(backgroundColor: night, body: SafeArea(child: LayoutBuilder(builder: (context, viewport) {
      final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
      final heroHeight = keyboardOpen ? 58.0 : (viewport.maxHeight * (creating ? .19 : .24)).clamp(130.0, 225.0).toDouble();
      return Align(alignment: Alignment.topCenter, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          controller: scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: heroHeight, child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/nepal-login-hero.jpg', fit: BoxFit.cover,
                alignment: const Alignment(.36, -.78), excludeFromSemantics: true),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                begin: Alignment.centerLeft, end: Alignment.centerRight,
                colors: [Color(0xee081426), Color(0x64081426), Color(0x08081426)]))),
              const Positioned(top: 14, left: 20, right: 20, child: Brand()),
              if (!keyboardOpen) Positioned(left: 20, bottom: 19, right: 110, child: Text('Your leagues.\nYour game.',
                style: type(viewport.maxWidth < 370 ? 23 : 27, Colors.white, 800).copyWith(height: 1.06))),
            ])),
            Container(
              decoration: const BoxDecoration(color: Colors.white,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(26))),
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Theme(data: ThemeData(useMaterial3: true, brightness: Brightness.light,
                  fontFamily: 'Manrope', colorScheme: const ColorScheme.light(primary: green,
                    onPrimary: Colors.white, error: Color(0xffb42336))),
                child: AutofillGroup(child: Form(key: form, child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(title, style: type(27, ink, 800).copyWith(height: 1.1)),
                    const SizedBox(height: 6),
                    Text(subtitle, style: type(13, soft, 600)),
                    const SizedBox(height: 16),
                    if (widget.message != null || notice != null) ...[
                      Semantics(liveRegion: true, child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: widget.message == null ? const Color(0xffe6f5ed) : const Color(0xffffedf0),
                          borderRadius: BorderRadius.circular(10)),
                        child: Text(widget.message ?? notice!, style: type(13, widget.message != null ? const Color(0xff9f1239) : green, 700)))),
                      const SizedBox(height: 10),
                    ],
                    if (creating) field(name, 'Full name', Icons.person_outline, autofill: const [AutofillHints.name],
                      validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Enter your full name' : (v!.trim().length > 100 ? 'Use at most 100 characters' : null)),
                    if (normal || forgot) field(email, 'Email address', Icons.mail_outline, keyboard: TextInputType.emailAddress,
                      last: forgot, autofill: const [AutofillHints.email], validator: (v) => v == null || v.trim().length > 254 ||
                        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim()) ? 'Enter a valid email address' : null),
                    if (verifying || resetting) field(code, '8-digit code', Icons.pin_outlined, keyboard: TextInputType.number,
                      last: verifying, digits: true, autofill: const [AutofillHints.oneTimeCode], validator: (v) => !RegExp(r'^\d{8}$').hasMatch(v?.trim() ?? '') ? 'Enter the 8-digit code' : null),
                    if (normal || resetting) field(password, resetting ? 'New password' : 'Password', Icons.lock_outline,
                      secret: true, visibility: true, last: mode == 'login', validator: passwordCheck,
                      autofill: [creating || resetting ? AutofillHints.newPassword : AutofillHints.password]),
                    if (creating || resetting) field(confirmation, 'Confirm password', Icons.lock_outline, secret: true, visibility: true, last: true,
                      validator: (v) => v != password.text ? 'Passwords do not match' : null),
                    if (creating || resetting) Text('Use at least 12 characters.', style: type(12, soft, 600)),
                    if (mode == 'login') Align(alignment: Alignment.centerRight, child: TextButton(
                      onPressed: busy ? null : () => change('forgot-password'), child: Text('Forgot password?', style: type(13, green, 800)))),
                    const SizedBox(height: 6),
                    FilledButton(onPressed: busy || widget.onEmailAction == null ? null : submit,
                      style: FilledButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white,
                        minimumSize: const Size(0, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      child: Text(submitting ? 'Please wait…' : creating ? 'Create account' : verifying ? 'Verify email' :
                        resetting ? 'Set new password' : forgot ? 'Send reset code' : 'Sign in', style: type(15, Colors.white, 800))),
                    if (normal) ...[
                      const SizedBox(height: 10),
                      Row(children: [const Expanded(child: Divider(color: Color(0xffdce5e8))),
                        Flexible(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text('or continue with', textAlign: TextAlign.center, style: type(12, soft, 600)))),
                        const Expanded(child: Divider(color: Color(0xffdce5e8)))]),
                      const SizedBox(height: 10),
                      OutlinedButton(style: OutlinedButton.styleFrom(backgroundColor: Colors.white,
                        foregroundColor: ink, minimumSize: const Size(0, 48), side: const BorderSide(color: Color(0xffcbd9df)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        onPressed: busy ? null : widget.onSignIn,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          SizedBox(width: 20, height: 20, child: Image.asset('assets/google.png')),
                          const SizedBox(width: 10), Flexible(child: Text(widget.busy && !submitting ? 'Signing in…' : creating ? 'Sign up with Google' : 'Continue with Google',
                            style: type(14, ink, 800))),
                        ])),
                      Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(creating ? 'Already have an account?' : 'New to Nepal Fantasy?', style: type(12, soft, 600)),
                        TextButton(key: const ValueKey('auth-mode-toggle'), onPressed: busy ? null : () => change(creating ? 'login' : 'register'),
                          child: Text(creating ? 'Sign in' : 'Sign up', style: type(13, green, 800))),
                      ]),
                    ] else ...[
                      TextButton(onPressed: busy ? null : () => change(verifying ? 'register' : resetting ? 'forgot-password' : 'login'),
                        child: Text(verifying ? 'Start over and request a new code' : resetting ? 'Request another code' : 'Back to sign in', style: type(13, green, 800))),
                      if (verifying || resetting) TextButton(onPressed: busy ? null : () => change('login'),
                        child: Text('Back to sign in', style: type(13, green, 800))),
                    ],
                  ])))),
            ),
            Padding(padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.shield_outlined, size: 17, color: mint), const SizedBox(width: 7),
              Flexible(child: Text('Free to play · No payments or wagering', textAlign: TextAlign.center, style: type(12, muted, 600)))
            ])),
          ]))));
    })));
  }
}
