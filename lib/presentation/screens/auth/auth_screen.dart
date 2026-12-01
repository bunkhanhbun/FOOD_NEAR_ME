import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../providers/auth_provider.dart';

class _AuthPalette {
  static const background = Color(0xFFF8FAFC);
  static const cyan = Color(0xFF06B6D4);
  static const primaryBlue = Color(0xFF0284C7);
  static const deepNavy = Color(0xFF1E3A8A);
  static const titleText = Color(0xFF0F172A);
  static const hintText = Color(0xFF94A3B8);
  static const subText = Color(0xFF64748B);
  static const facebookBlue = Color(0xFF1877F2);
}

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _obscureConfirm = true;
  int _tabIndex = 0; // 0: Đăng nhập, 1: Đăng ký
  String? _inlineError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _switchTab(int index) {
    if (_tabIndex == index) return;
    ref.read(authNotifierProvider.notifier).clearError();
    setState(() {
      _tabIndex = index;
      _inlineError = null;
    });
  }

  void _clearInlineError() {
    if (_inlineError != null) {
      setState(() => _inlineError = null);
    }
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[a-zA-Z]{2,}$').hasMatch(email);
  }

  Future<void> _openForgotPasswordSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ForgotPasswordSheet(
        initialEmail: _emailCtrl.text.trim(),
      ),
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    final confirmPass = _confirmPassCtrl.text;
    final name = _nameCtrl.text.trim();

    if (_tabIndex == 1 && name.isEmpty) {
      setState(() => _inlineError = 'Vui lòng nhập họ và tên của bạn.');
      return;
    }
    if (email.isEmpty) {
      setState(() => _inlineError = 'Vui lòng nhập địa chỉ email.');
      return;
    }
    if (!_isValidEmail(email)) {
      setState(
              () => _inlineError = 'Email chưa đúng định dạng (vd: ten@gmail.com).');
      return;
    }
    if (pass.isEmpty) {
      setState(() => _inlineError = 'Vui lòng nhập mật khẩu.');
      return;
    }
    if (pass.length < 6) {
      setState(() => _inlineError = 'Mật khẩu phải có ít nhất 6 ký tự.');
      return;
    }
    if (_tabIndex == 1 && pass != confirmPass) {
      setState(() => _inlineError = 'Mật khẩu xác nhận chưa trùng khớp.');
      return;
    }

    setState(() => _inlineError = null);
    final notifier = ref.read(authNotifierProvider.notifier);

    final ok = _tabIndex == 0
        ? await notifier.signIn(email, pass)
        : await notifier.signUp(email, pass, name);

    if (!mounted) return;
    if (ok) {
      context.go('/home');
    } else {
      final err = ref.read(authNotifierProvider).error;
      if (err != null) {
        setState(() => _inlineError = notifier.friendlyError(err));
      }
    }
  }

  Future<void> _handleSocialLogin(Future<bool> Function() action) async {
    FocusScope.of(context).unfocus();
    setState(() => _inlineError = null);
    final ok = await action();
    if (!mounted) return;
    if (ok) {
      context.go('/home');
    } else {
      final err = ref.read(authNotifierProvider).error;
      if (err != null) {
        setState(() {
          _inlineError =
              ref.read(authNotifierProvider.notifier).friendlyError(err);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState is AsyncLoading;

    return Scaffold(
      backgroundColor: _AuthPalette.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),

                  // Biểu tượng 3 lớp lục giác sắc xanh dương như mẫu
                  const Center(child: _TriHexagonLogo()),
                  const SizedBox(height: 16),

                  // Tên ứng dụng tối giản, tinh tế
                  Text(
                    AppStrings.appName.toLowerCase(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3.5,
                      color: _AuthPalette.titleText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _tabIndex == 0
                        ? 'Đăng nhập để khám phá quán ngon quanh bạn'
                        : 'Tạo tài khoản mới chỉ trong vài giây',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: _AuthPalette.subText,
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Banner lỗi rõ ràng khi nhập sai thông tin
                  if (_inlineError != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: AppColors.error.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(18),
                        border:
                        Border.all(color: AppColors.error.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded,
                              color: AppColors.error, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _inlineError!,
                              style: const TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Họ và tên (chỉ hiện khi đăng ký)
                  if (_tabIndex == 1) ...[
                    _PillInputField(
                      controller: _nameCtrl,
                      hintText: 'Họ và tên',
                      prefixIcon: Icons.person_rounded,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _clearInlineError(),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Email
                  _PillInputField(
                    controller: _emailCtrl,
                    hintText: 'Email',
                    prefixIcon: Icons.person_rounded,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _clearInlineError(),
                  ),
                  const SizedBox(height: 14),

                  // Mật khẩu
                  _PillInputField(
                    controller: _passCtrl,
                    hintText: 'Mật khẩu',
                    prefixIcon: Icons.lock_rounded,
                    obscureText: _obscurePass,
                    textInputAction: _tabIndex == 0
                        ? TextInputAction.done
                        : TextInputAction.next,
                    onChanged: (_) => _clearInlineError(),
                    onSubmitted: (_) {
                      if (_tabIndex == 0 && !isLoading) _submit();
                    },
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePass
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: _AuthPalette.hintText,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),

                  // Xác nhận mật khẩu (khi đăng ký)
                  if (_tabIndex == 1) ...[
                    const SizedBox(height: 14),
                    _PillInputField(
                      controller: _confirmPassCtrl,
                      hintText: 'Nhập lại mật khẩu',
                      prefixIcon: Icons.verified_user_rounded,
                      obscureText: _obscureConfirm,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _clearInlineError(),
                      onSubmitted: (_) {
                        if (!isLoading) _submit();
                      },
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: _AuthPalette.hintText,
                          size: 20,
                        ),
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                  ],

                  // Quên mật khẩu (khi đăng nhập)
                  if (_tabIndex == 0) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: isLoading ? null : _openForgotPasswordSheet,
                        style: TextButton.styleFrom(
                          foregroundColor: _AuthPalette.primaryBlue,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Quên mật khẩu?',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Nút chính dạng pill xanh dương
                  Container(
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF0EA5E9),
                          _AuthPalette.primaryBlue,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _AuthPalette.primaryBlue.withOpacity(0.32),
                          blurRadius: 16,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.4,
                        ),
                      )
                          : Text(
                        _tabIndex == 0 ? 'ĐĂNG NHẬP' : 'ĐĂNG KÝ NGAY',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Dải phân cách "Hoặc tiếp tục với"
                  Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: _AuthPalette.hintText.withOpacity(0.3),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'Hoặc tiếp tục với',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _AuthPalette.subText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: _AuthPalette.hintText.withOpacity(0.3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Hai nút Google & Facebook dạng pill đồng bộ
                  Row(
                    children: [
                      Expanded(
                        child: _SocialPillButton(
                          label: 'Google',
                          icon: const _GoogleBadge(),
                          backgroundColor: Colors.white,
                          textColor: _AuthPalette.titleText,
                          onTap: isLoading
                              ? null
                              : () => _handleSocialLogin(
                            ref
                                .read(authNotifierProvider.notifier)
                                .signInWithGoogle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SocialPillButton(
                          label: 'Facebook',
                          icon: const Icon(
                            Icons.facebook_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                          backgroundColor: _AuthPalette.facebookBlue,
                          textColor: Colors.white,
                          onTap: isLoading
                              ? null
                              : () => _handleSocialLogin(
                            ref
                                .read(authNotifierProvider.notifier)
                                .signInWithFacebook,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 26),

                  // Chuyển qua lại giữa Đăng nhập và Đăng ký (giống "Don't have an account? SIGN UP NOW")
                  Column(
                    children: [
                      Text(
                        _tabIndex == 0
                            ? 'Chưa có tài khoản?'
                            : 'Đã có tài khoản?',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: _AuthPalette.subText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      GestureDetector(
                        onTap: isLoading
                            ? null
                            : () => _switchTab(_tabIndex == 0 ? 1 : 0),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          child: Text(
                            _tabIndex == 0
                                ? 'ĐĂNG KÝ NGAY'
                                : 'ĐĂNG NHẬP NGAY',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: _AuthPalette.primaryBlue,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),
                  const Text(
                    'Điều khoản & Chính sách bảo mật',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: _AuthPalette.hintText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Biểu tượng 3 hình lục giác xếp lớp sắc xanh dương ─────────

class _TriHexagonLogo extends StatelessWidget {
  const _TriHexagonLogo();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 128,
      height: 76,
      child: CustomPaint(
        painter: _TriHexagonPainter(),
      ),
    );
  }
}

class _TriHexagonPainter extends CustomPainter {
  Path _hexPath(Offset center, double radius) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final angle = (math.pi / 3) * i - math.pi / 2;
      final pt = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    const r = 34.0;

    final items = [
      (Offset(size.width * 0.34, cy), _AuthPalette.cyan),
      (Offset(size.width * 0.50, cy), const Color(0xFF0EA5E9)),
      (Offset(size.width * 0.66, cy), _AuthPalette.deepNavy),
    ];

    for (final (center, color) in items) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawPath(_hexPath(center, r), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Ô nhập liệu dạng viên thuốc (Pill) nền trắng bóng nhẹ ────

class _PillInputField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final IconData prefixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffixIcon;

  const _PillInputField({
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.onSubmitted,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: const TextStyle(
          fontSize: 15,
          color: _AuthPalette.titleText,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(
            color: _AuthPalette.hintText,
            fontSize: 14.5,
            fontWeight: FontWeight.w400,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 18, right: 12),
            child: Icon(
              prefixIcon,
              color: _AuthPalette.hintText,
              size: 20,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 48),
          suffixIcon: suffixIcon != null
              ? Padding(
            padding: const EdgeInsets.only(right: 8),
            child: suffixIcon,
          )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: const BorderSide(
              color: _AuthPalette.primaryBlue,
              width: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Nút đăng nhập mạng xã hội (Google / Facebook) ─────────────

class _SocialPillButton extends StatelessWidget {
  final String label;
  final Widget icon;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback? onTap;

  const _SocialPillButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(30),
      elevation: 2,
      shadowColor: const Color(0xFF0F172A).withOpacity(0.1),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoogleBadge extends StatelessWidget {
  const _GoogleBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: 14,
          color: Color(0xFFEA4335),
        ),
      ),
    );
  }
}

// ── BottomSheet Quên mật khẩu & Gửi lại email khôi phục ──────

class _ForgotPasswordSheet extends ConsumerStatefulWidget {
  final String initialEmail;
  const _ForgotPasswordSheet({required this.initialEmail});

  @override
  ConsumerState<_ForgotPasswordSheet> createState() =>
      _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends ConsumerState<_ForgotPasswordSheet> {
  late final _emailCtrl = TextEditingController(text: widget.initialEmail);
  bool _sending = false;
  bool _sentSuccess = false;
  String? _errorMsg;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _resendSeconds = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _sendResetLink() async {
    FocusScope.of(context).unfocus();
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _errorMsg = 'Vui lòng nhập email đã đăng ký.');
      return;
    }
    if (!RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[a-zA-Z]{2,}$').hasMatch(email)) {
      setState(() => _errorMsg = 'Email chưa đúng định dạng.');
      return;
    }

    setState(() {
      _sending = true;
      _errorMsg = null;
    });

    try {
      await ref.read(authNotifierProvider.notifier).sendPasswordReset(email);
      if (!mounted) return;
      setState(() => _sentSuccess = true);
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg =
            ref.read(authNotifierProvider.notifier).friendlyError(e);
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _AuthPalette.primaryBlue.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.lock_reset_rounded,
                    color: _AuthPalette.primaryBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Khôi phục mật khẩu',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: _AuthPalette.titleText,
                        ),
                      ),
                      Text(
                        'Nhận liên kết đặt lại mật khẩu qua email',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _AuthPalette.subText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_errorMsg != null) ...[
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.error.withOpacity(0.3)),
                ),
                child: Text(
                  _errorMsg!,
                  style: const TextStyle(
                    color: AppColors.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_sentSuccess) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.success.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border:
                  Border.all(color: AppColors.success.withOpacity(0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.mark_email_read_rounded,
                            color: AppColors.success, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Đã gửi email đặt lại mật khẩu!',
                            style: TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Mở hộp thư (${_emailCtrl.text.trim()}) và bấm vào liên kết để tạo mật khẩu mới. Nếu chưa thấy, hãy kiểm tra mục Thư rác (Spam).',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: _AuthPalette.titleText,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: (_sending || _resendSeconds > 0)
                          ? null
                          : _sendResetLink,
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(
                        _resendSeconds > 0
                            ? 'Gửi lại sau ${_resendSeconds}s'
                            : 'Gửi lại email',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _AuthPalette.primaryBlue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text('Quay lại'),
                    ),
                  ),
                ],
              ),
            ] else ...[
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_errorMsg != null) setState(() => _errorMsg = null);
                },
                onSubmitted: (_) {
                  if (!_sending) _sendResetLink();
                },
                decoration: InputDecoration(
                  labelText: 'Email tài khoản',
                  hintText: 'Nhập email bạn đã dùng để đăng ký',
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : _sendResetLink,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _AuthPalette.primaryBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  icon: _sending
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _sending ? 'Đang gửi...' : 'Gửi liên kết đặt lại mật khẩu',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}