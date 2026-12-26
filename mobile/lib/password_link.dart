import 'package:flutter/material.dart';
import 'api.dart';

/// Adds password access only after a signed-in Google user proves email control.
class PasswordLinkDialog extends StatefulWidget {
  const PasswordLinkDialog({super.key, required this.api});
  final FantasyApi api;

  @override
  State<PasswordLinkDialog> createState() => _PasswordLinkDialogState();
}

class _PasswordLinkDialogState extends State<PasswordLinkDialog> {
  final password = TextEditingController();
  final confirmation = TextEditingController();
  final code = TextEditingController();
  String? challengeId;
  String? error;
  bool busy = false;

  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() { busy = true; error = null; });
    try {
      if (challengeId == null) {
        if (password.text.length < 12 || password.text != confirmation.text) {
          throw const ApiFailure(0, 'Use a matching password of at least 12 characters.');
        }
        final result = await widget.api.emailAction('link-password', {
          'password': password.text,
          'password_confirmation': confirmation.text,
        });
        final id = result['challenge_id'];
        if (id is! String || id.isEmpty) throw const ApiFailure(0, 'No verification challenge received.');
        if (mounted) setState(() { challengeId = id; password.clear(); confirmation.clear(); });
      } else {
        if (!RegExp(r'^\d{8}$').hasMatch(code.text)) {
          throw const ApiFailure(0, 'Enter the eight-digit email code.');
        }
        await widget.api.emailAction('confirm-password-link', {
          'challenge_id': challengeId!, 'code': code.text,
        });
        if (mounted) Navigator.of(context).pop(true);
      }
    } on ApiFailure catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Unable to set a password. Please retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(challengeId == null ? 'Add email password' : 'Verify your email'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(challengeId == null
          ? 'Keep using Google and add a password for this account.'
          : 'Enter the code sent to your account email. It expires in 10 minutes.'),
      const SizedBox(height: 16),
      if (challengeId == null) ...[
        TextField(controller: password, obscureText: true, autocorrect: false,
          decoration: const InputDecoration(labelText: 'New password (12+ characters)')),
        TextField(controller: confirmation, obscureText: true, autocorrect: false,
          decoration: const InputDecoration(labelText: 'Confirm password')),
      ] else TextField(controller: code, keyboardType: TextInputType.number,
        maxLength: 8, decoration: const InputDecoration(labelText: 'Email code')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
        child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
    ])),
    actions: [
      TextButton(onPressed: busy ? null : () => Navigator.of(context).pop(false),
        child: const Text('Cancel')),
      FilledButton(onPressed: busy ? null : submit,
        child: Text(challengeId == null ? 'Send code' : 'Verify')),
    ],
  );
}
