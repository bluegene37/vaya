// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Gene - Dec, 25, 2026: link privacy policy and terms info in auth sheet
import 'package:vaya/core/config/app_env.dart';
// Gene - Dec, 23, 2026: sanitize auth errors, handle email confirm, and add reset flow
import 'package:vaya/core/utils/error_mapper.dart';
// Gene - Dec, 8, 2026: import VayaLogoMark for auth sheet header
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
import 'package:vaya/data/repositories/auth_repository.dart';
import 'package:vaya/data/repositories/sync_repository.dart';

class AuthSheet extends ConsumerStatefulWidget {
  const AuthSheet({super.key});

  @override
  ConsumerState<AuthSheet> createState() => _AuthSheetState();
}

class _AuthSheetState extends ConsumerState<AuthSheet> {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _handleRegex = RegExp(r'^[a-zA-Z0-9_]{3,24}$');

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _error;
  String? _infoMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Gene - Dec, 25, 2026: announce client validation failures to screen readers
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _error = 'Please fix the highlighted fields before continuing.';
        _infoMessage = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _infoMessage = null;
    });

    try {
      final auth = ref.read(authRepositoryProvider);
      if (_isSignUp) {
        final outcome = await auth.signUpWithEmail(
          email: _emailCtrl.text,
          password: _passCtrl.text,
          displayName: _nameCtrl.text,
          username: _handleCtrl.text,
        );
        if (outcome == SignUpOutcome.emailConfirmationRequired) {
          if (mounted) {
            setState(() {
              _isSignUp = false;
              _infoMessage =
                  'Check your email to confirm your account, then sign in.';
            });
          }
          return;
        }
      } else {
        await auth.signInWithEmail(
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
      }
      await ref.read(syncStatusProvider.notifier).syncNow();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = ErrorMapper.friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (!_emailRegex.hasMatch(email)) {
      setState(() {
        _error = 'Enter your email address first to reset your password.';
        _infoMessage = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _infoMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (mounted) {
        setState(() {
          // Gene - Dec, 24, 2026: avoid confirming whether an email has an account
          // _infoMessage = 'Password reset link sent to $email.';
          _infoMessage =
              'If an account exists for $email, a password reset link has been sent.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorMapper.friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const VayaLogoMark(
                    size: 36,
                    borderRadius: 9,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _isSignUp
                          ? 'Create Driver Account'
                          : 'Sign In to Vaya Cloud',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  // Gene - Dec, 25, 2026: add explicit close button for keyboard and switch users
                  IconButton(
                    tooltip: 'Close sign in sheet',
                    onPressed: _loading ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Card(
                    color: scheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        _error!,
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_infoMessage != null) ...[
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Card(
                    color: scheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        _infoMessage!,
                        style: TextStyle(color: scheme.onPrimaryContainer),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_isSignUp) ...[
                TextFormField(
                  controller: _nameCtrl,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  maxLength: 80,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(
                    labelText: 'Display Name',
                    counterText: '',
                  ),
                  validator: (v) {
                    final trimmed = v?.trim() ?? '';
                    if (trimmed.isEmpty) return 'Required';
                    if (trimmed.length > 80) return 'Max 80 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _handleCtrl,
                  textInputAction: TextInputAction.next,
                  maxLength: 24,
                  autofillHints: const [AutofillHints.username],
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixText: '@',
                    counterText: '',
                  ),
                  validator: (v) {
                    final trimmed = v?.trim() ?? '';
                    if (!_handleRegex.hasMatch(trimmed)) {
                      return 'Use 3-24 letters, numbers, or _';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _emailCtrl,
                autofocus: !_isSignUp,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) {
                  final trimmed = v?.trim() ?? '';
                  return _emailRegex.hasMatch(trimmed)
                      ? null
                      : 'Enter valid email';
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _passCtrl,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: [
                  _isSignUp
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip:
                        _obscurePassword ? 'Show password' : 'Hide password',
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (v) {
                  final minLen = _isSignUp ? 8 : 6;
                  return v == null || v.length < minLen
                      ? 'Min $minLen characters'
                      : null;
                },
              ),
              if (!_isSignUp)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _loading ? null : _forgotPassword,
                    child: const Text('Forgot password?'),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isSignUp ? 'Create Account' : 'Sign In'),
              ),
              TextButton(
                onPressed: _loading
                    ? null
                    : () => setState(() {
                          _isSignUp = !_isSignUp;
                          _error = null;
                          _infoMessage = null;
                        }),
                child: Text(
                  _isSignUp
                      ? 'Already have an account? Sign In'
                      : 'New driver? Create an Account',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'By continuing, you agree to the Vaya Privacy Policy (${AppEnv.privacyPolicyUrl}) and Terms (${AppEnv.termsUrl}). You can delete your account anytime in Profile.',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Gene - Dec, 25, 2026: modal dialog to finish Supabase password recovery links on mobile and web
class PasswordRecoveryDialog extends StatefulWidget {
  const PasswordRecoveryDialog({
    super.key,
    required this.onUpdatePassword,
  });

  final Future<void> Function(String newPassword) onUpdatePassword;

  @override
  State<PasswordRecoveryDialog> createState() => _PasswordRecoveryDialogState();
}

class _PasswordRecoveryDialogState extends State<PasswordRecoveryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _error = 'Enter matching passwords with at least 8 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onUpdatePassword(_passCtrl.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = ErrorMapper.friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Set New Password'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Card(
                    color: scheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        _error!,
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _passCtrl,
                autofocus: true,
                obscureText: _obscure,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'New Password',
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (v) =>
                    v == null || v.length < 8 ? 'Min 8 characters' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Confirm Password',
                ),
                validator: (v) =>
                    v != _passCtrl.text ? 'Passwords do not match' : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Update Password'),
        ),
      ],
    );
  }
}

/*
class _AuthSheetState extends ConsumerState<AuthSheet> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final auth = ref.read(authRepositoryProvider);
      if (_isSignUp) {
        await auth.signUpWithEmail(
          email: _emailCtrl.text,
          password: _passCtrl.text,
          displayName: _nameCtrl.text,
          username: _handleCtrl.text,
        );
      } else {
        await auth.signInWithEmail(
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
      }
      await ref.read(syncStatusProvider.notifier).syncNow();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) { ... }
}
*/
