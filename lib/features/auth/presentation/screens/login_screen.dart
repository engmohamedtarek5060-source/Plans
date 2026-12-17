import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/constants/demo_access.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_accounts_panel.dart';
import 'package:saudiaaaa/core/demo/demo_mode.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_effects.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/validators.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/features/auth/domain/failures/auth_failure.dart';
import 'package:saudiaaaa/features/auth/domain/policies/login_policy.dart';
import 'package:saudiaaaa/features/auth/presentation/auth_failure_message.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_state.dart';
import 'package:saudiaaaa/features/auth/presentation/screens/register_screen.dart';
import 'package:saudiaaaa/features/auth/presentation/widgets/login_language_toggle.dart';
import 'package:saudiaaaa/features/auth/presentation/widgets/login_logo.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

/// Company self-signup creates a whole new tenant on the backend
/// (`POST /auth/register`). Off in the field app; enable for a sales/demo
/// build with `--dart-define=ENABLE_SELF_SIGNUP=true`.
const bool kEnableSelfSignup = bool.fromEnvironment('ENABLE_SELF_SIGNUP');

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  /// How long the button stays disabled after a 429 (the backend allows 5
  /// login attempts per minute).
  static const _rateLimitCooldown = Duration(seconds: 60);

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();

  /// The account has two-factor sign-in on: show the code step.
  bool _needsCode = false;

  /// Set while the server is refusing attempts (429).
  bool _coolingDown = false;
  Timer? _cooldownTimer;
  late final AnimationController _entranceController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: AppEffects.easeOut,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: AppEffects.easeOut,
          ),
        );
    _entranceController.forward();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _entranceController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final cubit = context.read<AuthCubit>();
    if (cubit.isLoading || _coolingDown) return;

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    await cubit.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      twoFactorCode: _needsCode ? _codeController.text.trim() : null,
    );
  }

  /// "Try the demo (CFO 360)": signs in to the public demo CFO account,
  /// exactly as the website's demo button does.
  Future<void> _tryDemo() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final cubit = context.read<AuthCubit>();
    if (cubit.isLoading || _coolingDown) return;
    await cubit.login(email: kDemoEmail, password: kDemoPassword);
  }

  /// Demo mode: signs in as one of the in-app sample accounts.
  Future<void> _signInAsDemo(DemoAccount account) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final cubit = context.read<AuthCubit>();
    if (cubit.isLoading || _coolingDown) return;
    // Not copied into the form: signing in replaces the screen at once.
    await cubit.login(email: account.email, password: kDemoAccountPassword);
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _coolingDown = true);
    _cooldownTimer = Timer(_rateLimitCooldown, () {
      if (mounted) setState(() => _coolingDown = false);
    });
  }

  void _leaveCodeStep() {
    _codeController.clear();
    setState(() => _needsCode = false);
  }

  /// There is no self-service reset endpoint on the backend: an administrator
  /// resets passwords. Say so instead of pretending to send an email.
  Future<void> _showPasswordHelp(bool isArabic) => showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppStrings.forgotPassword(isArabic)),
          content: Text(AppStrings.passwordResetByAdmin(isArabic)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isArabic ? 'حسنًا' : 'OK'),
            ),
          ],
        ),
      );

  /// On the code step the email and password are fixed: the server is
  /// verifying *that* account, and a 401 can then only mean a wrong code.
  /// "Back to sign in" unlocks them.
  Widget _lockedOnCodeStep(Widget field) => ExcludeFocus(
        // Blocks keyboard "next"/Tab as well as taps.
        excluding: _needsCode,
        child: AbsorbPointer(
          absorbing: _needsCode,
          child: AnimatedOpacity(
            opacity: _needsCode ? 0.55 : 1,
            duration: const Duration(milliseconds: 200),
            child: field,
          ),
        ),
      );

  static String? _validateCode(String? value, bool isArabic) {
    final code = (value ?? '').replaceAll(RegExp(r'\s'), '');
    if (code.length < 6 || code.length > 12) {
      return AppStrings.twoFactorCodeRequired(isArabic);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: BlocConsumer<AuthCubit, AuthState>(
            listenWhen: (prev, next) =>
                next is AuthUnauthenticated && next.failure != null,
            listener: (context, state) {
              if (state is AuthUnauthenticated && state.failure != null) {
                final failure = state.failure!;
                if (failure is TwoFactorRequiredFailure) {
                  // Not an error: move to the code step.
                  setState(() => _needsCode = true);
                  context.read<AuthCubit>().clearFailure();
                  return;
                }
                if (failure is RateLimitedFailure) _startCooldown();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(failure.localized(isArabic)),
                    backgroundColor: colors.error,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.chipRadius,
                      ),
                    ),
                  ),
                );
                context.read<AuthCubit>().clearFailure();
              }
            },
            builder: (context, state) {
              final isLoading = state is AuthLoading;

              return LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: AppSpacing.screenPadding,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 32,
                      ),
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          // Keep the form a comfortable reading width and
                          // centered on tablets instead of stretching fields
                          // edge to edge.
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 480),
                              child: Form(
                                key: _formKey,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        LoginLanguageToggle(isArabic: isArabic),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.xl),
                                    const Center(child: LoginLogo()),
                                    const SizedBox(height: AppSpacing.xl),
                                    Text(
                                      AppStrings.loginTitle(isArabic),
                                      textAlign: TextAlign.center,
                                      style: textTheme.headlineMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      AppStrings.loginSubtitle(isArabic),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: colors.textSecondary,
                                        fontSize: 15,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xxl),
                                    GlassSurface(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.lg,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          AutofillGroup(
                                            child: Column(
                                              children: [
                                                _lockedOnCodeStep(
                                                  CustomTextField(
                                                  controller: _emailController,
                                                  label: AppStrings.email(
                                                    isArabic,
                                                  ),
                                                  prefixIcon: Icons
                                                      .alternate_email_rounded,
                                                  keyboardType: TextInputType
                                                      .emailAddress,
                                                  textInputAction:
                                                      TextInputAction.next,
                                                  autofillHints: const [
                                                    AutofillHints.email,
                                                  ],
                                                  autocorrect: false,
                                                  enableSuggestions: false,
                                                  // Locally the sample
                                                  // accounts (@demo.plans)
                                                  // can be typed in too.
                                                  validator: (value) =>
                                                      kDemoMode &&
                                                              isDemoSignInAddress(
                                                                value,
                                                              )
                                                          ? null
                                                          : Validators
                                                              .loginEmail(
                                                                value,
                                                                isArabic:
                                                                    isArabic,
                                                              ),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  height: AppSpacing.md,
                                                ),
                                                _lockedOnCodeStep(
                                                  CustomPasswordField(
                                                  controller:
                                                      _passwordController,
                                                  label: AppStrings.password(
                                                    isArabic,
                                                  ),
                                                  prefixIcon: Icons
                                                      .lock_outline_rounded,
                                                  textInputAction: _needsCode
                                                      ? TextInputAction.next
                                                      : TextInputAction.done,
                                                  onFieldSubmitted: (_) =>
                                                      _needsCode
                                                          ? null
                                                          : _submit(),
                                                  autofillHints: const [
                                                    AutofillHints.password,
                                                  ],
                                                  validator: (value) =>
                                                      Validators.loginPassword(
                                                        value,
                                                        isArabic: isArabic,
                                                      ),
                                                  ),
                                                ),
                                                // Locally, any address that
                                                // meets the rule signs in:
                                                // state the rule instead of
                                                // making people guess it.
                                                if (kDemoMode && !_needsCode) ...[
                                                  const SizedBox(
                                                    height: AppSpacing.sm,
                                                  ),
                                                  _LoginRuleHint(
                                                    isArabic: isArabic,
                                                  ),
                                                ],
                                                if (_needsCode) ...[
                                                  const SizedBox(
                                                    height: AppSpacing.md,
                                                  ),
                                                  Text(
                                                    AppStrings.twoFactorHint(
                                                      isArabic,
                                                    ),
                                                    style: TextStyle(
                                                      color:
                                                          colors.textSecondary,
                                                      fontSize: 13,
                                                      height: 1.4,
                                                    ),
                                                  ),
                                                  const SizedBox(
                                                    height: AppSpacing.sm,
                                                  ),
                                                  CustomTextField(
                                                    controller: _codeController,
                                                    label: AppStrings
                                                        .twoFactorCodeLabel(
                                                      isArabic,
                                                    ),
                                                    prefixIcon: Icons
                                                        .verified_user_outlined,
                                                    keyboardType:
                                                        TextInputType.text,
                                                    textInputAction:
                                                        TextInputAction.done,
                                                    autofocus: true,
                                                    autocorrect: false,
                                                    enableSuggestions: false,
                                                    autofillHints: const [
                                                      AutofillHints.oneTimeCode,
                                                    ],
                                                    onFieldSubmitted: (_) =>
                                                        _submit(),
                                                    validator: (value) =>
                                                        _validateCode(
                                                          value,
                                                          isArabic,
                                                        ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.sm),
                                          Align(
                                            alignment:
                                                AlignmentDirectional.centerEnd,
                                            child: _needsCode
                                                ? TextButton(
                                                    onPressed: isLoading
                                                        ? null
                                                        : _leaveCodeStep,
                                                    child: Text(
                                                      AppStrings.backToSignIn(
                                                        isArabic,
                                                      ),
                                                    ),
                                                  )
                                                : TextButton(
                                                    onPressed: () =>
                                                        _showPasswordHelp(
                                                          isArabic,
                                                        ),
                                                    child: Text(
                                                      AppStrings.forgotPassword(
                                                        isArabic,
                                                      ),
                                                    ),
                                                  ),
                                          ),
                                          const SizedBox(height: AppSpacing.sm),
                                          CustomPrimaryButton(
                                            label: _needsCode
                                                ? AppStrings.verify(isArabic)
                                                : AppStrings.signIn(isArabic),
                                            onPressed: isLoading || _coolingDown
                                                ? null
                                                : _submit,
                                            isLoading: isLoading,
                                            icon: Icons.arrow_forward_rounded,
                                            useGradient: true,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (kDemoMode) ...[
                                      const SizedBox(height: AppSpacing.lg),
                                      DemoAccountsPanel(
                                        isArabic: isArabic,
                                        enabled: !isLoading && !_coolingDown,
                                        onPick: _signInAsDemo,
                                      ),
                                    ] else if (kEnableDemoLogin) ...[
                                      const SizedBox(height: AppSpacing.lg),
                                      _DemoAccessCard(
                                        isArabic: isArabic,
                                        enabled: !isLoading && !_coolingDown,
                                        onPressed: _tryDemo,
                                      ),
                                    ],
                                    const SizedBox(height: AppSpacing.xl),
                                    if (kEnableSelfSignup)
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            AppStrings.noAccount(isArabic),
                                            style: TextStyle(
                                              color: colors.textSecondary,
                                              fontSize: 14,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: isLoading
                                                ? null
                                                : () => Navigator.of(context)
                                                    .push(
                                                      MaterialPageRoute<void>(
                                                        builder: (_) =>
                                                            const RegisterScreen(),
                                                      ),
                                                    ),
                                            child: Text(
                                              AppStrings.signUp(isArabic),
                                            ),
                                          ),
                                        ],
                                      ),
                                    const SizedBox(height: AppSpacing.md),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One line under the form stating the sign-in rule of [LoginPolicy].
class _LoginRuleHint extends StatelessWidget {
  const _LoginRuleHint({required this.isArabic});

  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final rule = AppStrings.loginRuleHint(
      isArabic,
      LoginPolicy.allowedEmailDomain,
      LoginPolicy.minPasswordLength,
    );
    final testAccounts = isArabic
        ? 'أو بأحد حسابات التجربة بالأسفل، مثل owner@demo.plans وكلمة المرور '
            '$kDemoAccountPassword.'
        : 'Or with a test account below, e.g. owner@demo.plans with the '
            'password $kDemoAccountPassword.';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 16, color: colors.textTertiary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            '$rule $testAccounts',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

/// The demo entry, mirroring the website's "جرّب النسخة التجريبية" card.
class _DemoAccessCard extends StatelessWidget {
  const _DemoAccessCard({
    required this.isArabic,
    required this.enabled,
    required this.onPressed,
  });

  final bool isArabic;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPrimaryButton(
          label: isArabic
              ? 'جرّب النسخة التجريبية (CFO 360)'
              : 'Try the demo (CFO 360)',
          icon: Icons.account_balance_outlined,
          variant: ButtonVariant.ghost,
          onPressed: enabled ? onPressed : null,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          isArabic
              ? 'يدخلك بصفة المدير المالي لشركة مقاولات نموذجية — فحوصات رقابية '
                  'حية على دفاترها، والخزينة، والارتباطات، وحزم مجلس الإدارة، '
                  'وغرفة البيانات المالية.'
              : 'Signs you in as the CFO of a sample contracting company — live '
                  'control checks on its books, treasury, commitments, board '
                  'packs and the financial data room.',
          style: TextStyle(color: colors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}
