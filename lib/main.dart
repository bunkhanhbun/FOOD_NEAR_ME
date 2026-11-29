import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'presentation/screens/chat/chat_screen.dart';
import 'core/constants/app_colors.dart';
import 'core/constants/app_theme.dart';
import 'data/datasources/local/hive_local_datasource.dart';
import 'firebase_options.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/screens/auth/auth_screen.dart';
import 'presentation/screens/home/home_screen.dart';
import 'presentation/screens/search/search_screen.dart';
import 'presentation/screens/profile/profile_screen.dart';
import 'presentation/screens/what_to_eat/what_to_eat_screen.dart';
import 'presentation/screens/community/community_screen.dart';
import 'presentation/screens/admin/admin_dashboard_screen.dart';
import 'presentation/screens/admin/add_edit_restaurant_screen.dart';
import 'presentation/screens/admin/manage_dishes_screen.dart';
import 'presentation/screens/restaurant_detail/restaurant_detail_screen.dart';
import 'presentation/screens/profile/favorites_screen.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform);

  await HiveLocalDataSource.init();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const ProviderScope(child: FoodNearMeApp()));
}

class FoodNearMeApp extends StatefulWidget {
  const FoodNearMeApp({super.key});

  @override
  State<FoodNearMeApp> createState() => _FoodNearMeAppState();
}

class _FoodNearMeAppState extends State<FoodNearMeApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = GoRouter(
      initialLocation: '/auth',
      refreshListenable: GoRouterRefreshStream(
        FirebaseAuth.instance.authStateChanges(),
      ),
      redirect: (context, state) {
        final user = FirebaseAuth.instance.currentUser;
        final isAuth = state.matchedLocation == '/auth';
        if (user == null && !isAuth) return '/auth';
        if (user != null && isAuth) return '/home';
        return null;
      },
      routes: [
        // Auth
        GoRoute(
          path: '/auth',
          builder: (_, __) => const AuthScreen(),
        ),

        // Main Shell with Bottom Nav
        StatefulShellRoute.indexedStack(
          builder: (_, __, shell) => _MainShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/home',
                builder: (_, __) => const HomeScreen(),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/search',
                builder: (_, __) => const SearchScreen(),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/what-to-eat',
                builder: (_, __) => const WhatToEatScreen(),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/community',
                builder: (_, __) => const CommunityScreen(),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/profile',
                builder: (_, __) => const ProfileScreen(),
              ),
            ]),
          ],
        ),

        // Admin routes
        GoRoute(
          path: '/admin',
          builder: (_, __) => const AdminDashboardScreen(),
        ),
        GoRoute(
          path: '/admin/add-restaurant',
          builder: (_, __) =>
          const AddEditRestaurantScreen(),
        ),
        GoRoute(
          path: '/admin/edit-restaurant/:id',
          builder: (_, state) => AddEditRestaurantScreen(
            restaurantId: state.pathParameters['id'],
          ),
        ),
        GoRoute(
          path: '/admin/dishes/:id',
          builder: (_, state) => ManageDishesScreen(
            restaurantId: state.pathParameters['id']!,
          ),
        ),

        GoRoute(
          path: '/chat',
          builder: (_, __) => const ChatScreen(),
        ),

        GoRoute(
          path: '/favorites',
          builder: (_, __) => const FavoritesScreen(),
        ),

        // Restaurant detail
        GoRoute(
          path: '/restaurant/:id',
          builder: (_, state) => RestaurantDetailScreen(
            restaurantId: state.pathParameters['id']!,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'FoodNearMe',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.light,
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return const _SplashScreen();
            }
            return child ?? const SizedBox();
          },
        );
      },
    );
  }
}

// ── Splash Screen ──────────────────────────────────────────

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.restaurant_rounded,
                size: 72, color: AppColors.primary),
            SizedBox(height: 16),
            Text('FoodNearMe',
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary)),
            SizedBox(height: 8),
            Text('Tìm quán ngon gần bạn',
                style: TextStyle(color: AppColors.textSecondary)),
            SizedBox(height: 40),
            CircularProgressIndicator(color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

// ── Main Shell ─────────────────────────────────────────────

class _MainShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const _MainShell({required this.shell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: shell.currentIndex,
        onTap: (i) => shell.goBranch(i,
            initialLocation: i == shell.currentIndex),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Trang chủ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search_outlined),
            activeIcon: Icon(Icons.search_rounded),
            label: 'Tìm kiếm',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_menu_outlined),
            activeIcon: Icon(Icons.restaurant_menu_rounded),
            label: 'Ăn gì',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.groups_outlined),
            activeIcon: Icon(Icons.groups_rounded),
            label: 'Cộng đồng',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Cá nhân',
          ),
        ],
      ),
    );
  }
}

// ── GoRouter Refresh ───────────────────────────────────────

class GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _sub;

  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _sub = stream.asBroadcastStream().listen(
          (_) => notifyListeners(),
    );
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}