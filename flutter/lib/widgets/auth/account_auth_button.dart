import 'package:flutter/material.dart';

import '../../screens/auth/account_auth_screen.dart';

class AccountAuthButton extends StatelessWidget {
  const AccountAuthButton({super.key});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      key: const ValueKey('account-auth-entry'),
      onPressed: () => AccountAuthScreen.show(context),
      icon: const Icon(Icons.login),
      label: const Text('登录或注册'),
    );
  }
}
