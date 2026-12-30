import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_ui/foodie_ui.dart';

class StaffLogin extends StatefulWidget {
  const StaffLogin({required this.api, super.key});
  final FoodieApi api;

  @override
  State<StaffLogin> createState() => _StaffLoginState();
}

class _StaffLoginState extends State<StaffLogin> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool creating = false;
  String? error;
  String? notice;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      if (!creating) {
        await widget.api.signIn(email.text.trim(), password.text);
      } else {
        final signedIn = await widget.api.signUp(
          email.text.trim(),
          password.text,
        );
        if (!signedIn && mounted) {
          password.clear();
          setState(() {
            creating = false;
            notice = 'Check your email to confirm your account, then sign in to register your restaurant.';
          });
        }
      }
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = creating
              ? 'Couldn’t create your account. Try again.'
              : 'Couldn’t sign in. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppFrame(
    kitchen: true,
    children: [
      PageTitle(
        creating ? 'Create a staff account' : 'Restaurant sign-in',
        note: creating
            ? 'Create an account to register and manage your restaurant.'
            : 'Use the email for your restaurant staff account.',
      ),
      AutofillGroup(
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextFormField(
                controller: email,
                enabled: !busy,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: (value) => value?.trim().contains('@') == true
                    ? null
                    : 'Enter a valid email address',
              ),
              TextFormField(
                controller: password,
                enabled: !busy,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
                autofillHints: [
                  creating ? AutofillHints.newPassword : AutofillHints.password,
                ],
                onFieldSubmitted: (_) => submit(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Enter your password';
                  }
                  if (creating && value.length < 8) {
                    return 'Use at least 8 characters';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      if (notice != null) Notice(notice!),
      if (error != null) Notice(error!, problem: true),
      FilledButton(
        onPressed: busy ? null : submit,
        child: Text(
          busy
              ? 'Please wait…'
              : creating
              ? 'Create account'
              : 'Sign in',
        ),
      ),
      TextButton(
        onPressed: busy
            ? null
            : () => setState(() {
                creating = !creating;
                password.clear();
                error = null;
                notice = null;
              }),
        child: Text(creating ? 'Back to sign-in' : 'Register a restaurant'),
      ),
    ],
  );
}
