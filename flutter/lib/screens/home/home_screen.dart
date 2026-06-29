import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/theme.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hay!Pet'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              // TODO: 导航到设置页面
            },
          ),
        ],
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pets,
              size: 64,
              color: HayPetColors.primary,
            ),
            SizedBox(height: 16),
            Text(
              '欢迎使用 Hay!Pet',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              '宠物成长记录与智能分析平台',
              style: TextStyle(
                fontSize: 14,
                color: HayPetColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: 0,
        selectedItemColor: HayPetColors.primary,
        unselectedItemColor: HayPetColors.textTertiary,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: '概览',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.pets),
            label: '档案',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: '明细',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.insights),
            label: '洞察',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.photo_library),
            label: '相册',
          ),
        ],
      ),
    );
  }
}
