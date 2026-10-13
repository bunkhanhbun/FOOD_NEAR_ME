import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import 'package:flutter/foundation.dart';
import '../../../data/models/user_model.dart';
import '../../../domain/entities/user.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firebaseUser = ref.watch(currentFirebaseUserProvider);
    final userAsync   = ref.watch(currentUserProvider);

    // ── Chưa đăng nhập ────────────────────────────
    if (firebaseUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cá nhân')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.person_outline_rounded,
                  size: 64, color: AppColors.textHint),
              const SizedBox(height: 16),
              const Text('Chưa đăng nhập',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => context.go('/auth'),
                child: const Text('Đăng nhập ngay'),
              ),
            ],
          ),
        ),
      );
    }

    // ── Đang load ──────────────────────────────────
    if (userAsync.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // ── User chưa có document Firestore ────────────
    if (userAsync.valueOrNull == null && firebaseUser != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final newUser = AppUserModel(
          id: firebaseUser.uid,
          displayName: (firebaseUser.displayName?.trim().isNotEmpty ?? false)
              ? firebaseUser.displayName!.trim()
              : (firebaseUser.email ?? '').split('@').first,
          email: firebaseUser.email ?? '',
          photoUrl: firebaseUser.photoURL,
          role: UserRole.user,
          savedAddresses: [],
          favoriteRestaurantIds: [],
          createdAt: DateTime.now(),
        );

        await ref
            .read(firebaseDataSourceProvider)
            .createUser(newUser);

        debugPrint(
            '✅ Tự tạo document cho user: ${firebaseUser.uid}');
      });

      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    // ── Đã load user thành công ────────────────────
    final user = userAsync.value!;

    // Debug
    debugPrint('👤 User: ${user.displayName} | Role: ${user.role}');
    debugPrint('🔑 isAdmin: ${user.isAdmin}');

    return Scaffold(
      appBar: AppBar(title: const Text('Cá nhân')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ── Avatar + Info ────────────────────────
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: AppColors.primary.withOpacity(0.15),
                  child: Text(
                    user.displayName.isNotEmpty
                        ? user.displayName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary),
                  ),
                ),
                const SizedBox(height: 12),
                Text(user.displayName,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700)),
                Text(user.email,
                    style:
                    const TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _showEditNameDialog(
                    context,
                    ref,
                    user.displayName,
                  ),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Sửa tên'),
                ),
                const SizedBox(height: 8),

                // Role badge
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: user.isAdmin
                        ? AppColors.primary.withOpacity(0.1)
                        : AppColors.secondary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: user.isAdmin
                          ? AppColors.primary.withOpacity(0.3)
                          : AppColors.secondary.withOpacity(0.3),
                    ),
                  ),
                  child: Text(
                    user.isAdmin ? '👑 Admin' : '👤 User',
                    style: TextStyle(
                        color: user.isAdmin
                            ? AppColors.primary
                            : AppColors.secondary,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // ── Admin Dashboard ──────────────────────
          if (user.isAdmin) ...[
            Container(
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: AppColors.primary.withOpacity(0.2)),
              ),
              child: ListTile(
                leading: const Icon(Icons.dashboard_rounded,
                    color: AppColors.primary),
                title: const Text('Admin Dashboard',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Quản lý quán ăn & người dùng'),
                trailing: const Icon(Icons.arrow_forward_ios_rounded,
                    size: 16, color: AppColors.primary),
                onTap: () => context.push('/admin'),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ── Menu items ───────────────────────────
          _MenuItem(
            icon: Icons.favorite_rounded,
            color: AppColors.error,
            title: 'Quán yêu thích',
            subtitle: '${user.favoriteRestaurantIds.length} quán',
            // ✅ Thêm navigation
            onTap: () => context.push('/favorites'),
          ),
          _MenuItem(
            icon: Icons.location_on_rounded,
            color: AppColors.secondary,
            title: 'Địa chỉ đã lưu',
            subtitle: '${user.savedAddresses.length} địa chỉ',
            onTap: () {},
          ),
          _MenuItem(
            icon: Icons.notifications_outlined,
            color: AppColors.accent,
            title: 'Thông báo',
            onTap: () {},
          ),
          const Divider(height: 32),
          _MenuItem(
            icon: Icons.logout_rounded,
            color: AppColors.error,
            title: 'Đăng xuất',
            isDestructive: true,
            onTap: () async {
              await ref
                  .read(authNotifierProvider.notifier)
                  .signOut();
              if (context.mounted) context.go('/auth');
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showEditNameDialog(
      BuildContext context,
      WidgetRef ref,
      String currentName,
      ) async {
    final controller = TextEditingController(text: currentName);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sửa tên hiển thị'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Tên mới',
            hintText: 'Nhập tên hiển thị',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isEmpty) return;

              try {
                await ref.read(firebaseDataSourceProvider).updateUser({
                  'displayName': newName,
                });

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đã cập nhật tên hiển thị'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Không đổi được tên: $e')),
                  );
                }
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

}

// ── Helper Widget ──────────────────────────────────────────

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool isDestructive;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: isDestructive ? AppColors.error : AppColors.textPrimary,
        ),
      ),
      subtitle: subtitle != null
          ? Text(subtitle!,
          style: const TextStyle(
              color: AppColors.textSecondary, fontSize: 12))
          : null,
      trailing: isDestructive
          ? null
          : const Icon(Icons.arrow_forward_ios_rounded,
          size: 14, color: AppColors.textHint),
      onTap: onTap,
    );
  }
}