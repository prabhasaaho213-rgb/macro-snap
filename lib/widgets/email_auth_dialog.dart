import 'localized_text.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Email/password fallback. Existing Google users can link a password from Settings.
class EmailAuthDialog extends StatefulWidget {
  const EmailAuthDialog({super.key, this.link = false});
  final bool link;
  @override
  State<EmailAuthDialog> createState() => _EmailAuthDialogState();
}

class _EmailAuthDialogState extends State<EmailAuthDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _create = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit({bool reset = false}) async {
    if (_busy || (reset ? !_email.text.contains('@') : !_form.currentState!.validate())) return;
    setState(() { _busy = true; _message = null; });
    final auth = FirebaseAuth.instance;
    try {
      final email = _email.text.trim();
      final password = _password.text;
      if (reset) {
        await auth.sendPasswordResetEmail(email: email);
        if (mounted) setState(() => _message = 'If an account exists, a reset email will be sent.');
      } else if (widget.link) {
        final user = auth.currentUser;
        if (user == null || user.email != email) throw StateError('Account changed');
        await user.linkWithCredential(EmailAuthProvider.credential(email: email, password: password));
        await user.sendEmailVerification();
        if (mounted) Navigator.pop(context, true);
      } else {
        final result = _create
            ? await auth.createUserWithEmailAndPassword(email: email, password: password)
            : await auth.signInWithEmailAndPassword(email: email, password: password);
        final user = result.user!;
        await user.reload();
        if (auth.currentUser?.emailVerified != true) {
          await auth.currentUser?.sendEmailVerification();
          await auth.signOut();
          if (mounted) setState(() => _message = 'Verify your email using the link we sent, then sign in.');
        } else if (mounted) {
          Navigator.pop(context, true);
        }
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() => _message = switch (e.code) {
        'email-already-in-use' => 'This email is already registered. Sign in with your existing method.',
        'credential-already-in-use' || 'provider-already-linked' => 'This sign-in method is already linked.',
        'operation-not-allowed' => 'Email sign-in is not enabled for this app yet.',
        'weak-password' => 'Choose a stronger password.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => 'Could not sign in. Check your details and try again.',
        });
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not complete email sign-in.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: LocalizedText(widget.link ? AppText.uiLinkEmailSignIn : _create ? AppText.createAccount : AppText.uiSignInWithEmail),
      content: Form(
        key: _form,
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: _email,
            enabled: !_busy && !widget.link,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: appLabel(context, AppText.email)),
            validator: (v) => v == null || !v.contains('@') ? 'Enter a valid email' : null,
          ),
          TextFormField(
            controller: _password,
            enabled: !_busy,
            obscureText: true,
            decoration: InputDecoration(labelText: appLabel(context, AppText.password)),
            validator: (v) => (v?.length ?? 0) < 6 ? 'Use at least 6 characters' : null,
          ),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!)),
        ])),
      ),
      actions: [
        if (!widget.link) TextButton(onPressed: _busy ? null : () => setState(() => _create = !_create),
          child: Text(_create ? 'Sign in' : 'Create account')),
        if (!widget.link && !_create) TextButton(onPressed: _busy ? null : () {
          if (_email.text.contains('@')) {
            _submit(reset: true);
          } else {
            setState(() => _message = 'Enter your email first.');
          }
        }, child: const LocalizedText(AppText.resetPassword)),
        FilledButton(onPressed: _busy ? null : () => _submit(), child: Text(widget.link ? 'Link' : _create ? 'Create' : 'Sign in')),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.link) _email.text = FirebaseAuth.instance.currentUser?.email ?? '';
  }
}
