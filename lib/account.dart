import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'basket.dart';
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
  bool failed = false;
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
              failed = false;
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
      if (mounted) {
        setState(() {
          Haptics.error();
          failed = true;
          message = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          Haptics.error();
          failed = true;
          message = 'Couldn’t sign in. Check your connection and try again.';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppFrame(
    tone: Tone.lilac,
    children: [
      PageTitle(
        signup ? 'Create your account' : 'Sign in',
        note: 'Sign in to see orders and save favorites.',
      ),
      const SizedBox(height: 4),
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
                autofillHints: const [AutofillHints.email],
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => v != null && v.trim().contains('@')
                    ? null
                    : 'Enter a valid email address',
              ),
              TextFormField(
                controller: password,
                enabled: !busy,
                autofillHints: [
                  signup ? AutofillHints.newPassword : AutofillHints.password,
                ],
                obscureText: hide,
                onFieldSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: hide ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => hide = !hide),
                    icon: FoodIcon(hide ? FoodIcons.eye : FoodIcons.eyeOff),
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
      if (message != null) Notice(message!, problem: failed),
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
  const AccountPage({
    required this.api,
    required this.basket,
    this.visits = 0,
    super.key,
  });
  final FoodieApi api;
  final Basket basket;

  /// Changes when the tab is opened again.
  final int visits;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late Future<CustomerProfile?> profile;
  late final StreamSubscription<AuthState> auth;
  @override
  void initState() {
    super.initState();
    profile = widget.api.profile();
    auth = widget.api.authChanges.listen((_) => refresh());
  }

  @override
  void didUpdateWidget(AccountPage old) {
    super.didUpdateWidget(old);
    if (old.visits != widget.visits) profile = widget.api.profile();
  }

  @override
  void dispose() {
    unawaited(auth.cancel());
    super.dispose();
  }

  void refresh() => setState(() {
    profile = widget.api.profile();
  });

  Future<void> edit(CustomerProfile? p) async {
    final result = await showFoodPrompt(
      context,
      title: 'Your name',
      label: 'Name',
      initial: p?.name ?? '',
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

  Future<void> openFavorites() async {
    final saved = await profile.catchError((_) => null);
    if (!mounted) return;
    await open(
      context,
      FavoritesPage(
        api: widget.api,
        basket: widget.basket,
        hasAddress: saved?.address.isNotEmpty == true,
      ),
    );
  }

  Future<void> logOut() async {
    final sure = await showFoodActions<bool>(
      context,
      title: 'Log out of Foodie?',
      message: 'Your cart will be emptied.',
      choices: const [
        Choice(
          'Log out',
          true,
          destructive: true,
          icon: FoodIcon(FoodIcons.logout, color: tomato),
        ),
      ],
    );
    if (sure != true || !mounted) return;
    try {
      final location = DeliveryLocationScope.of(context);
      await widget.api.signOut();
      location?.clearSelection();
      widget.basket.clear();
      if (mounted) refresh();
    } catch (_) {
      if (mounted) alert(context, 'Couldn’t log out.');
    }
  }

  @override
  Widget build(BuildContext context) => AppFrame(
    tone: Tone.lilac,
    children: [
      if (widget.api.userId == null) ...[
        const PageTitle(
          'Your account',
          note: 'Sign in to see orders and save favorites.',
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: const SizedBox(
            height: 240,
            child: PlatePattern(seed: 'welcome', rows: 3),
          ),
        ),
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
            // A refresh keeps the current details on screen.
            if (s.connectionState == ConnectionState.waiting && !s.hasData) {
              return const SkeletonList(count: 1, height: 160);
            }
            final p = s.data;
            final name = p?.name.trim() ?? '';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                PageTitle(name.isEmpty ? 'Your account' : name),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      LineTile(
                        icon: FoodIcons.user,
                        title: name.isEmpty ? 'Add your name' : name,
                        subtitle: widget.api.email,
                        onTap: () => edit(p),
                      ),
                      const Divider(height: 1, indent: 54),
                      LineTile(
                        icon: FoodIcons.pin,
                        title: p?.address.isNotEmpty == true
                            ? p!.address
                            : 'Add delivery address',
                        onTap: () => editAddress(p),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              LineTile(
                icon: FoodIcons.receipt,
                title: 'Orders',
                onTap: () => open(context, OrderHistoryPage(api: widget.api)),
              ),
              const Divider(height: 1, indent: 54),
              LineTile(
                icon: FoodIcons.heart,
                title: 'Favorites',
                onTap: openFavorites,
              ),
            ],
          ),
        ),
        Panel(
          padding: EdgeInsets.zero,
          child: LineTile(
            icon: FoodIcons.logout,
            title: 'Log out',
            ink: tomato,
            trailing: const SizedBox.shrink(),
            onTap: logOut,
          ),
        ),
      ],
    ],
  );
}
