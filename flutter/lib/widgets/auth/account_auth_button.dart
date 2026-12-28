import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/session_providers.dart';
import '../../screens/auth/account_auth_screen.dart';
import '../../screens/settings/server_endpoint_screen.dart';

class AccountAuthButton extends ConsumerWidget {
  const AccountAuthButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configured = ref.watch(serverConfiguredProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('当前使用本机离线空间', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text('无需注册即可添加宠物、记录和照片。需要多设备同步时，连接自己部署的 HeyPet 服务端。'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('account-auth-entry'),
              onPressed: () => configured
                  ? AccountAuthScreen.show(context)
                  : ServerEndpointScreen.show(context),
              icon: Icon(configured ? Icons.login : Icons.dns_outlined),
              label: Text(configured ? '登录或注册' : '配置自建服务端'),
            ),
          ],
        ),
      ),
    );
  }
}
