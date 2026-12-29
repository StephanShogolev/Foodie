import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'basket.dart';
import 'edit_profile_dialog.dart';
import 'delivery_location.dart';
import 'delivery_address_page.dart';
import 'favorites_page.dart';
import 'orders.dart';
import 'food_widgets.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({required this.api, super.key});
  final FoodieApi api;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  bool signup = false, busy = false, hide = true;
  String? message;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (signup) {
        final signed = await widget.api.signUp(
          email.text.trim(),
          password.text,
        );
        if (!signed) {
          if (mounted) {
            setState(() {
              signup = false;
              message =
                  'Check your email to confirm the account, then sign in.';
            });
          }
          return;
        }
      } else {
        await widget.api.signIn(email.text.trim(), password.text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Couldn’t sign in. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FoodFrame(
    children: [
      title(context, signup ? 'Create your account' : 'Sign in'),
      note('Sign in to see orders and save favorites.'),
      Glass(
        child: Form(
          key: form,
          child: Column(
            children: [
              TextFormField(
                controller: email,
                autofillHints: [AutofillHints.email],
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => v != null && v.trim().contains('@')
                    ? null
                    : 'Enter a valid email address',
              ),
              TextFormField(
                controller: password,
                autofillHints: [
                  signup ? AutofillHints.newPassword : AutofillHints.password,
                ],
                obscureText: hide,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: hide ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => hide = !hide),
                    icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
                validator: (v) => v != null && v.length >= 6
                    ? null
                    : 'Use at least six characters',
              ),
            ],
          ),
        ),
      ),
      if (message != null) Glass(child: Text(message!)),
      FilledButton(
        onPressed: busy ? null : submit,
        child: Text(
          busy
              ? 'Please wait…'
              : signup
              ? 'Create account'
              : 'Sign in',
        ),
      ),
      TextButton(
        onPressed: busy
            ? null
            : () => setState(() {
                signup = !signup;
                message = null;
              }),
        child: Text(signup ? 'Already have an account?' : 'Create an account'),
      ),
    ],
  );
}

class AccountPage extends StatefulWidget {
  const AccountPage({required this.api, required this.basket, super.key});
  final FoodieApi api;
  final Basket basket;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late Future<CustomerProfile?> profile;
  @override
  void initState() {
    super.initState();
    profile = widget.api.profile();
  }

  void refresh() => setState(() => profile = widget.api.profile());
  Future<void> edit(CustomerProfile? p) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => EditProfileDialog(initialName: p?.name ?? ''),
    );
    if (result == null || !mounted) return;
    try {
      await widget.api.updateProfile(
        CustomerProfile(name: result, address: p?.address ?? ''),
      );
      if (mounted) refresh();
    } catch (_) {
      if (mounted) alert(context, 'Couldn’t save your profile.');
    }
  }

  Future<void> editAddress(CustomerProfile? profile) async {
    final location = DeliveryLocationScope.of(context);
    final result = await open<DeliveryAddress>(
      context,
      DeliveryAddressPage(previous: profile?.address ?? ''),
    );
    if (result == null || !mounted) return;
    try {
      await widget.api.updateProfile(
        CustomerProfile(name: profile?.name ?? '', address: result.label),
      );
      if (!mounted) return;
      location?.select(result);
      refresh();
    } catch (_) {
      if (mounted) alert(context, 'Couldn’t save your delivery address.');
    }
  }

  @override
  Widget build(BuildContext context) => FoodFrame(
    children: [
      title(context, 'Your account'),
      if (widget.api.userId == null) ...[
        note('Sign in to see orders and save favorites.'),
        FilledButton(
          onPressed: () async {
            await open(context, AuthPage(api: widget.api));
            if (mounted) refresh();
          },
          child: const Text('Use email to sign in'),
        ),
      ] else ...[
        FutureBuilder<CustomerProfile?>(
          future: profile,
          builder: (context, s) {
            if (s.hasError) return failure(refresh);
            if (s.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final p = s.data;
            String display(String? value) =>
                value?.trim().isNotEmpty == true ? value! : 'Add details';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Glass(
                  onTap: () => edit(p),
                  child: Column(
                    children: [
                      Pairs('Name', display(p?.name)),
                      const Divider(),
                      Text(widget.api.email ?? '', textAlign: TextAlign.start),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Glass(
                  onTap: () => editAddress(p),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          p?.address.isNotEmpty == true
                              ? p!.address
                              : 'Add delivery address',
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        Glass(
          onTap: () => open(context, OrderHistoryPage(api: widget.api)),
          child: const Center(child: Text('Orders')),
        ),
        Glass(
          onTap: () async {
            final saved = await profile.catchError((_) => null);
            if (!context.mounted) return;
            await open(
              context,
              FavoritesPage(
                api: widget.api,
                basket: widget.basket,
                hasAddress: saved?.address.isNotEmpty == true,
              ),
            );
          },
          child: const Center(child: Text('Favourites')),
        ),
        Glass(
          onTap: () async {
            try {
              final location = DeliveryLocationScope.of(context);
              await widget.api.signOut();
              location?.clearSelection();
              widget.basket.clear();
              if (mounted) refresh();
            } catch (_) {
              if (context.mounted) alert(context, 'Couldn’t log out.');
            }
          },
          child: const Center(child: Text('Log out')),
        ),
      ],
    ],
  );
}
