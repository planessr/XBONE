import 'package:fl_clash/xboard/services/services.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/initialization/initialization.dart';
import 'package:fl_clash/common/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'register_page.dart';
import 'forgot_password_page.dart';
import 'package:fl_clash/xboard/features/shared/shared.dart';
import 'package:fl_clash/xboard/config/utils/config_file_loader.dart';
import 'package:fl_clash/xboard/utils/xboard_notification.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _rememberPassword = false;
  bool _isPasswordVisible = false;
  late XBoardStorageService _storageService;

  // 从配置文件加载的应用信息
  String _appTitle = 'XBoard';
  String _appWebsite = 'example.com';

  @override
  void initState() {
    super.initState();
    _storageService = ref.read(storageServiceProvider);
    _loadSavedCredentials();
    _loadAppInfo();

    // ✅ 调用统一初始化服务
    _initializeXBoard();
  }

  /// 加载应用信息（标题和网站）
  Future<void> _loadAppInfo() async {
    final title = await ConfigFileLoaderHelper.getAppTitle();
    final website = await ConfigFileLoaderHelper.getAppWebsite();
    if (mounted) {
      setState(() {
        _appTitle = title;
        _appWebsite = website;
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// 初始化 XBoard（统一入口）
  Future<void> _initializeXBoard() async {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await ref.read(initializationProvider.notifier).initialize();
      } catch (e) {
        // 初始化失败，UI 会显示错误状态
      }
    });
  }

  void refreshCredentials() {
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    try {
      final savedEmail = await _storageService.getSavedEmail();
      final savedPassword = await _storageService.getSavedPassword();
      final rememberPassword = await _storageService.getRememberPassword();
      if (savedEmail != null && savedEmail.isNotEmpty) {
        _emailController.text = savedEmail;
      }
      if (savedPassword != null &&
          savedPassword.isNotEmpty &&
          rememberPassword) {
        _passwordController.text = savedPassword;
      }
      _rememberPassword = rememberPassword;
      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      // 忽略加载凭据失败,继续正常流程
    }
  }

  Future<void> _login() async {
    if (_formKey.currentState!.validate()) {
      final userNotifier = ref.read(xboardUserProvider.notifier);
      final success = await userNotifier.login(
        _emailController.text,
        _passwordController.text,
      );
      if (mounted) {
        if (success) {
          if (_rememberPassword) {
            await _storageService.saveCredentials(
              _emailController.text,
              _passwordController.text,
              true,
            );
          } else {
            await _storageService.saveCredentials(
              _emailController.text,
              '',
              false,
            );
          }
          if (mounted) {
            XBoardNotification.showSuccess(appLocalizations.xboardLoginSuccess);
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                context.go('/');
              }
            });
          }
        } else {
          final userState = ref.read(xboardUserProvider);
          if (userState.errorMessage != null) {
            // 使用 FlClash 的原生 Toast 通知（自动消失）
            XBoardNotification.showError(userState.errorMessage!);
          }
        }
      }
    }
  }

  void _navigateToRegister() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const RegisterPage()),
    );
    _loadSavedCredentials();
    _initializeXBoard(); // 重新初始化
  }

  void _navigateToForgotPassword() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const ForgotPasswordPage()),
    );
    _initializeXBoard(); // 重新初始化
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final initState = ref.watch(initializationProvider);
    final userState = ref.watch(xboardUserProvider);

    return Scaffold(
      backgroundColor: XbColors.bg,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [XbColors.bgTop, XbColors.bg],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 84,
                              height: 84,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: XbColors.card,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.1),
                                ),
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/images/xbone_logo.png',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Center(
                            child: Text(
                              'XBONE',
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                                color: XbColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: Text(
                              'wk.xbone.fyi',
                              style: TextStyle(
                                fontSize: 11.5,
                                letterSpacing: 0.4,
                                color: XbColors.textDim,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              initState.isFailed &&
                                      (initState.errorMessage?.isNotEmpty ??
                                          false)
                                  ? '${context.xb('初始化失败', 'Init failed')}：${initState.errorMessage}'
                                  : context.xb('登录后即可使用全部服务',
                                      'Sign in to unlock everything'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: initState.isFailed
                                    ? XbColors.danger
                                    : XbColors.textDim,
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          _XbField(
                            controller: _emailController,
                            hint: appLocalizations.xboardEmail,
                            icon: Icons.alternate_email_rounded,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return appLocalizations.xboardEmail;
                              }
                              if (!value.contains('@')) {
                                return appLocalizations.xboardEmail;
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _XbField(
                            controller: _passwordController,
                            hint: appLocalizations.xboardPassword,
                            icon: Icons.lock_outline_rounded,
                            obscure: !_isPasswordVisible,
                            suffix: IconButton(
                              splashRadius: 18,
                              icon: Icon(
                                _isPasswordVisible
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 19,
                                color: XbColors.textDim,
                              ),
                              onPressed: () {
                                setState(() {
                                  _isPasswordVisible = !_isPasswordVisible;
                                });
                              },
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return appLocalizations.xboardPassword;
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: Checkbox(
                                  value: _rememberPassword,
                                  onChanged: (value) {
                                    setState(() {
                                      _rememberPassword = value ?? false;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _rememberPassword = !_rememberPassword;
                                  });
                                },
                                child: Text(
                                  context.xb('记住密码', 'Remember password'),
                                  style: TextStyle(
                                      fontSize: 12.5, color: XbColors.textSub),
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: _navigateToForgotPassword,
                                child: Text(
                                  appLocalizations.xboardForgotPassword,
                                  style: const TextStyle(
                                      fontSize: 12.5, color: Color(0xFF9FA8FF)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          GestureDetector(
                            onTap: (initState.isReady && !userState.isLoading)
                                ? _login
                                : null,
                            child: Container(
                              height: 54,
                              decoration: BoxDecoration(
                                gradient: initState.isReady &&
                                        !userState.isLoading
                                    ? XbColors.brandGradient
                                    : LinearGradient(colors: [
                                        XbColors.brand.withValues(alpha: 0.4),
                                        XbColors.purple.withValues(alpha: 0.4),
                                      ]),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow:
                                    initState.isReady && !userState.isLoading
                                        ? [
                                            BoxShadow(
                                              color: XbColors.brand
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 18,
                                              offset: const Offset(0, 8),
                                            ),
                                          ]
                                        : null,
                              ),
                              alignment: Alignment.center,
                              child: userState.isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation(
                                            Colors.white),
                                      ),
                                    )
                                  : Text(
                                      appLocalizations.xboardLogin,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(context.xb('还没有账号？', 'No account yet?'),
                                  style: TextStyle(
                                      fontSize: 12.5, color: XbColors.textDim)),
                              TextButton(
                                onPressed: _navigateToRegister,
                                child: Text(
                                  context.xb('立即注册', 'Sign up'),
                                  style: TextStyle(
                                      fontSize: 12.5, color: Color(0xFF9FA8FF)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                top: 4,
                right: 6,
                child: LanguageSelector(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建初始化状态指示器
  Widget _buildInitializationIndicator(InitializationState initState) {
    Color statusColor;
    IconData statusIcon;

    switch (initState.status) {
      case InitializationStatus.checkingDomain:
      case InitializationStatus.initializingSDK:
        statusColor = Colors.orange;
        statusIcon = Icons.sync;
        break;
      case InitializationStatus.ready:
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case InitializationStatus.failed:
        statusColor = Colors.red;
        statusIcon = Icons.error;
        break;
      case InitializationStatus.idle:
        statusColor = Colors.grey;
        statusIcon = Icons.dns;
        break;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        initState.isInitializing
            ? SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              )
            : Icon(
                statusIcon,
                size: 12,
                color: statusColor,
              ),
      ],
    );
  }
}

/// 深色输入框
class _XbField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _XbField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.obscure = false,
    this.suffix,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(fontSize: 14, color: XbColors.text),
      cursorColor: XbColors.brand,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 13.5, color: XbColors.textDim),
        filled: true,
        fillColor: XbColors.card,
        prefixIcon: Icon(icon, size: 19, color: XbColors.textDim),
        suffixIcon: suffix,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: XbColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: XbColors.brand, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: XbColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: XbColors.danger),
        ),
      ),
    );
  }
}
