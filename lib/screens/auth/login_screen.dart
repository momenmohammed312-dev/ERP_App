import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/models/user_model.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/provider/auth_provider.dart';
import 'package:pos_offline_desktop/core/provider/locale_provider.dart';
import 'package:pos_offline_desktop/core/services/auth_service.dart';
import 'package:pos_offline_desktop/core/services/settings_service.dart';
import 'package:pos_offline_desktop/core/utils/security_utils.dart';
import 'package:pos_offline_desktop/l10n/l10n.dart';
import 'package:pos_offline_desktop/ui/user/user_management_page.dart';
import 'package:pos_offline_desktop/widgets/brand/madar_contact_dialog.dart';
import 'package:pos_offline_desktop/widgets/brand/madar_logo.dart';

const Color _bgDark = Color(0xFF0D1117);
const Color _bgCard = Color(0xFF161B22);
const Color _gold = Color(0xFFC9A84C);
const Color _border = Color(0xFF30363D);
const Color _textMuted = Color(0xFF8B949E);

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _isLoading = false;
  String? _errorMessage;
  late final AnimationController _animCtrl;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _formSlide;

  @override
  void initState() {
    super.initState();
    _usernameCtrl.addListener(_onUsernameChanged);
    _loadSavedLoginPrefs();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _logoScale = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.0, 0.5, curve: Curves.easeOutBack),
    );
    _logoFade = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
    );
    _formSlide = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.3, 1.0, curve: Curves.easeOutCubic),
    );
    _animCtrl.forward();
  }

  void _onUsernameChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSavedLoginPrefs() async {
    final lastUsername = await SettingsService.getLastUsername();
    final rememberMe = await SettingsService.getRememberMe();
    if (!mounted) return;
    setState(() {
      if (_usernameCtrl.text.isEmpty &&
          lastUsername != null &&
          lastUsername.isNotEmpty) {
        _usernameCtrl.text = lastUsername;
      }
      _rememberMe = rememberMe;
    });
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _usernameCtrl.removeListener(_onUsernameChanged);
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    final l10n = context.l10n;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final db = ref.read(appDatabaseProvider);
      final username = _usernameCtrl.text.trim();
      final password = _passwordCtrl.text;

      final authenticatedUser = await db.userDao.authenticate(
        username,
        password,
      );
      if (authenticatedUser == null) {
        String errorMsg = l10n.login_invalid_credentials;
        if (!SecurityUtils.isSuperAdminUsername(username)) {
          final existingUser = await db.userDao.getUserByUsername(username);
          if (existingUser != null) {
            if (!existingUser.isActive) {
              errorMsg = l10n.login_account_disabled;
            } else if (existingUser.lockedUntil != null &&
                existingUser.lockedUntil!.isAfter(DateTime.now())) {
              final remaining = existingUser.lockedUntil!
                  .difference(DateTime.now())
                  .inMinutes
                  .clamp(1, 5);
              errorMsg = l10n.login_account_locked(remaining);
            }
          }
        }
        if (mounted) {
          setState(() {
            _errorMessage = errorMsg;
            _isLoading = false;
          });
        }
        return;
      }

      if (!authenticatedUser.isActive) {
        if (mounted) {
          setState(() {
            _errorMessage = l10n.login_account_disabled;
            _isLoading = false;
          });
        }
        return;
      }

      await db.userDao.updateLastLogin(authenticatedUser.id);
      final user = _mapToUser(authenticatedUser);
      await ref
          .read(authProvider.notifier)
          .login(user, rememberMe: _rememberMe);

      if (mounted) {
        context.go('/');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = l10n.login_error_with_details(e.toString());
          _isLoading = false;
        });
      }
    }
  }

  User _mapToUser(AppUser appUser) {
    UserRole role;
    switch (appUser.role.toLowerCase()) {
      case 'admin':
        role = UserRole.admin;
        break;
      case 'manager':
        role = UserRole.manager;
        break;
      case 'cashier':
        role = UserRole.cashier;
        break;
      case 'accountant':
        role = UserRole.accountant;
        break;
      default:
        role = UserRole.viewer;
    }
    return User(
      id: appUser.id,
      username: appUser.username,
      passwordHash: appUser.password,
      fullName: appUser.fullName,
      role: role,
      isActive: appUser.isActive,
      lastLogin: appUser.lastLogin,
      createdAt: appUser.createdAt,
      email: null,
      phone: null,
      customPermissions: const [],
      failedAttempts: 0,
      lockedUntil: null,
      updatedAt: null,
      createdBy: null,
      updatedBy: null,
    );
  }

  Future<void> _openPreAuthUserManagement() async {
    final l10n = context.l10n;
    final passwordCtrl = TextEditingController();
    final isLight = Theme.of(context).brightness == Brightness.light;
    final isAuthorized = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isLight ? Colors.white : _bgCard,
        title: Row(
          children: [
            const Icon(Icons.admin_panel_settings, color: Colors.orange),
            const SizedBox(width: 8),
            Text(
              l10n.admin_permission_required,
              style: TextStyle(
                color: isLight ? MadarColors.lightDeepCobalt : Colors.white,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.enter_admin_password_for_users,
                style: TextStyle(
                  color: isLight ? MadarColors.lightTextSecondary : _textMuted,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passwordCtrl,
                obscureText: true,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: isLight ? MadarColors.lightTextPrimary : Colors.white,
                ),
                decoration: InputDecoration(
                  labelText: l10n.admin_password_label,
                  labelStyle: TextStyle(
                    color: isLight ? MadarColors.lightTextSecondary : _textMuted,
                  ),
                  border: const OutlineInputBorder(),
                  prefixIcon: Icon(
                    Icons.lock,
                    color: isLight ? MadarColors.lightTextSecondary : _textMuted,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              buildMadarContactInlineBox(ctx),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              l10n.cancel,
              style: TextStyle(
                color: isLight ? MadarColors.lightTextSecondary : _textMuted,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isLight ? MadarColors.lightPrimary : _gold,
              foregroundColor: isLight ? Colors.white : _bgDark,
            ),
            onPressed: () async {
              final db = ref.read(appDatabaseProvider);
              final nav = Navigator.of(ctx);
              final ok = await db.userDao.authenticateAnyAdmin(
                passwordCtrl.text,
              );
              nav.pop(ok);
            },
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    passwordCtrl.dispose();

    if (isAuthorized == true && mounted) {
      final db = ref.read(appDatabaseProvider);
      final authService = ref.read(authServiceProvider);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => UserManagementPage(
            database: db,
            authService: authService,
            isPreAuthorizedAdmin: true,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final currentLocale = ref.watch(localeProvider);
    final nextLangLabel = currentLocale.languageCode == 'ar'
        ? context.l10n.language_english
        : context.l10n.language_arabic;

    return Scaffold(
      backgroundColor: isLight ? const Color(0xFFF1F5F9) : _bgDark,
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isLight
                    ? const [Color(0xFFF8FAFC), Color(0xFFEDF2F7), Color(0xFFE2E8F0)]
                    : const [Color(0xFF0D1117), Color(0xFF161B22), Color(0xFF0D1117)],
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 840;

                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                    child: isDesktop
                        ? _buildDesktopSplitLayout(isLight)
                        : _buildMobileLayout(isLight),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: 12, end: 16),
                child: ActionChip(
                  key: const ValueKey('login_language_toggle'),
                  avatar: Icon(
                    Icons.language_rounded,
                    size: 16,
                    color: isLight ? MadarColors.lightPrimary : _gold,
                  ),
                  label: Text(
                    nextLangLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isLight ? MadarColors.lightDeepCobalt : Colors.white,
                    ),
                  ),
                  backgroundColor: isLight
                      ? Colors.white.withValues(alpha: 0.92)
                      : _bgCard.withValues(alpha: 0.92),
                  side: BorderSide(
                    color: isLight ? const Color(0xFFCBD5E1) : _border,
                  ),
                  onPressed: () =>
                      ref.read(localeProvider.notifier).toggleLocale(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Desktop Fiori Split Layout (Wide Screen):
  /// Right pane (in RTL): Login form starts immediately with "مرحبًا بعودتك"
  /// Left pane (in RTL): Authentic Madar orbital brand identity & status telemetry
  Widget _buildDesktopSplitLayout(bool isLight) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: Container(
        decoration: BoxDecoration(
          color: isLight ? Colors.white : _bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isLight ? const Color(0xFFCBD5E1) : _border,
          ),
          boxShadow: isLight
              ? [
                  BoxShadow(
                    color: const Color(0xFF0066FF).withValues(alpha: 0.08),
                    blurRadius: 36,
                    offset: const Offset(0, 14),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 40,
                    offset: const Offset(0, 16),
                  ),
                  BoxShadow(
                    color: _gold.withValues(alpha: 0.05),
                    blurRadius: 10,
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Right Pane (Form)
              Expanded(
                flex: 11,
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: FadeTransition(
                    opacity: _formSlide,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.08),
                        end: Offset.zero,
                      ).animate(_formSlide),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.l10n.welcome_back,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: isLight ? MadarColors.lightDeepCobalt : Colors.white,
                              letterSpacing: 0.5,
                            ),
                            textAlign: TextAlign.start,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.l10n.login_subtitle_desktop,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: isLight ? const Color(0xFF64748B) : _textMuted,
                            ),
                            textAlign: TextAlign.start,
                          ),
                          const SizedBox(height: 28),
                          _buildFormContent(isLight),
                          const SizedBox(height: 24),
                          _buildFooterRow(isLight),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Left Pane: Brand Identity & Telemetry
              Expanded(
                flex: 9,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: isLight
                        ? const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFE2F0FD), Color(0xFFD3E7FA)],
                          )
                        : const RadialGradient(
                            center: Alignment(0, -0.2),
                            radius: 1.1,
                            colors: [Color(0xFF1E2A3A), Color(0xFF0D1117)],
                          ),
                    border: BorderDirectional(
                      end: BorderSide(
                        color: isLight ? const Color(0xFFBAE6FD) : _border.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FadeTransition(
                        opacity: _logoFade,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: const MadarOrbitLogo(size: 88),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (isLight)
                        Text(
                          context.l10n.brand_short_name,
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            color: MadarColors.lightDeepCobalt,
                            letterSpacing: 1.5,
                          ),
                        )
                      else
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [
                              Colors.white,
                              MadarColors.goldLight,
                              MadarColors.gold,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ).createShader(bounds),
                          child: Text(
                            context.l10n.brand_short_name,
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        'MADAR',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isLight ? MadarColors.lightPrimary : _gold,
                          letterSpacing: 4.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.brand_tagline,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isLight ? const Color(0xFF334155) : Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.brand_motto,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: isLight ? const Color(0xFF64748B) : _textMuted,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _buildTelemetryPill(
                        Icons.cloud_off_rounded,
                        context.l10n.offline_desktop_system,
                        isLight ? MadarColors.lightPrimary : Colors.blueGrey.shade300,
                        isLight: isLight,
                      ),
                      const SizedBox(height: 8),
                      _buildTelemetryPill(
                        Icons.security_rounded,
                        context.l10n.encrypted_local_database,
                        isLight ? const Color(0xFF0284C7) : _gold,
                        isLight: isLight,
                      ),
                      const SizedBox(height: 8),
                      _buildTelemetryPill(
                        Icons.code_rounded,
                        'Developed by MO2',
                        isLight ? MadarColors.lightDeepCobalt : Colors.white60,
                        isLight: isLight,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mobile Compact Layout (< 840px)
  Widget _buildMobileLayout(bool isLight) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Container(
        decoration: BoxDecoration(
          color: isLight ? Colors.white : _bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isLight ? const Color(0xFFCBD5E1) : _border),
          boxShadow: [
            BoxShadow(
              color: isLight
                  ? const Color(0xFF0066FF).withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.35),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: FadeTransition(
                opacity: _logoFade,
                child: ScaleTransition(
                  scale: _logoScale,
                  child: const MadarOrbitLogo(size: 64),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                context.l10n.brand_compact_title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: isLight ? MadarColors.lightDeepCobalt : _gold,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.l10n.welcome_back,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: isLight ? MadarColors.lightDeepCobalt : Colors.white,
              ),
              textAlign: TextAlign.start,
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.login_subtitle_mobile,
              style: TextStyle(
                fontSize: 12.5,
                color: isLight ? const Color(0xFF64748B) : _textMuted,
              ),
              textAlign: TextAlign.start,
            ),
            const SizedBox(height: 20),
            _buildFormContent(isLight),
            const SizedBox(height: 20),
            _buildFooterRow(isLight),
          ],
        ),
      ),
    );
  }

  Widget _buildFormContent(bool isLight) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _usernameCtrl,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: isLight ? MadarColors.lightDeepCobalt : Colors.white,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              labelText: context.l10n.username,
              labelStyle: TextStyle(
                color: isLight ? const Color(0xFF64748B) : _textMuted,
              ),
              prefixIcon: Icon(
                Icons.person_outline,
                color: isLight ? MadarColors.lightDeepCobalt : _textMuted,
              ),
              suffixIcon: _usernameCtrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: context.l10n.clear_username,
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: isLight ? const Color(0xFF64748B) : _textMuted,
                      ),
                      onPressed: () {
                        _usernameCtrl.clear();
                        SettingsService.setLastUsername(null);
                      },
                    )
                  : null,
              fillColor: isLight ? Colors.white : const Color(0xFF21262D),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? const Color(0xFFCBD5E1) : _border,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? const Color(0xFFCBD5E1) : _border,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? MadarColors.lightPrimary : _gold,
                  width: 2,
                ),
              ),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? context.l10n.enter_username_error : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: isLight ? MadarColors.lightDeepCobalt : Colors.white,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              labelText: context.l10n.password,
              labelStyle: TextStyle(
                color: isLight ? const Color(0xFF64748B) : _textMuted,
              ),
              prefixIcon: Icon(
                Icons.lock_outline,
                color: isLight ? MadarColors.lightDeepCobalt : _textMuted,
              ),
              fillColor: isLight ? Colors.white : const Color(0xFF21262D),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? const Color(0xFFCBD5E1) : _border,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? const Color(0xFFCBD5E1) : _border,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? MadarColors.lightPrimary : _gold,
                  width: 2,
                ),
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  color: isLight ? const Color(0xFF64748B) : _textMuted,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            onFieldSubmitted: (_) => _login(),
            validator: (v) =>
                (v == null || v.isEmpty) ? context.l10n.enter_password_error : null,
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => setState(() => _rememberMe = !_rememberMe),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _rememberMe,
                      onChanged: (v) =>
                          setState(() => _rememberMe = v ?? false),
                      activeColor:
                          isLight ? MadarColors.lightPrimary : _gold,
                      checkColor: isLight ? Colors.white : _bgDark,
                      side: BorderSide(
                        color: isLight
                            ? const Color(0xFF94A3B8)
                            : _textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.l10n.remember_me_device,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isLight
                            ? MadarColors.lightDeepCobalt
                            : Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, size: 18, color: Colors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _login,
              style: ElevatedButton.styleFrom(
                backgroundColor: isLight ? MadarColors.lightBabyBlueContainer : _gold,
                foregroundColor: isLight ? MadarColors.lightDeepCobalt : _bgDark,
                disabledBackgroundColor: (isLight ? MadarColors.lightBabyBlueContainer : _gold).withValues(alpha: 0.4),
                side: isLight
                    ? const BorderSide(color: MadarColors.lightDeepCobalt, width: 1.5)
                    : BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: isLight ? MadarColors.lightDeepCobalt : _bgDark,
                      ),
                    )
                  : Text(
                      context.l10n.login_submit,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterRow(bool isLight) {
    final linkColor = isLight ? MadarColors.lightDeepCobalt : _gold;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: () => showMadarContactDialog(context),
              icon: Icon(
                Icons.support_agent,
                size: 16,
                color: linkColor,
              ),
              label: Text(
                context.l10n.contact_methods,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: linkColor,
                ),
              ),
              style: TextButton.styleFrom(foregroundColor: linkColor),
            ),
            TextButton.icon(
              onPressed: () => _openPreAuthUserManagement(),
              icon: Icon(
                Icons.admin_panel_settings,
                size: 16,
                color: linkColor,
              ),
              label: Text(
                context.l10n.user_management,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: linkColor,
                ),
              ),
              style: TextButton.styleFrom(foregroundColor: linkColor),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          context.l10n.reset_password_support_hint(kMadarSupportPhone),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: isLight
                ? const Color(0xFF64748B)
                : _textMuted.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  Widget _buildTelemetryPill(IconData icon, String text, Color accent, {bool isLight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isLight ? const Color(0xFFBAE6FD) : Colors.white.withValues(alpha: 0.08),
        ),
        boxShadow: isLight
            ? [
                BoxShadow(
                  color: const Color(0xFF0066FF).withValues(alpha: 0.05),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              fontFamily: 'NotoSansArabic',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isLight ? MadarColors.lightDeepCobalt : Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
