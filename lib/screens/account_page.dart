import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/app_review_service.dart';
import '../theme/app_theme.dart';
import 'edit_profile_page.dart';
import 'login_page.dart';
import 'register_page.dart';
import 'support_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.api,
    required this.token,
    required this.onTokenChanged,
    this.onApiReload,
  });

  final ApiService api;
  final String? token;
  final void Function(String? token) onTokenChanged;

  /// Called after user saves a new API base URL (parent should recreate [ApiService]).
  final Future<void> Function()? onApiReload;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _loadingMe = false;
  Map<String, dynamic>? _payload;
  String? _meError;

  @override
  void initState() {
    super.initState();
    _loadMe();
  }

  @override
  void didUpdateWidget(AccountPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token) {
      _loadMe();
    }
  }

  Future<void> _loadMe() async {
    final t = widget.token;
    if (t == null || t.isEmpty) {
      setState(() {
        _payload = null;
        _meError = null;
      });
      return;
    }
    setState(() {
      _loadingMe = true;
      _meError = null;
    });
    try {
      final j = await widget.api.getJson('/me', token: t) as Map<String, dynamic>;
      setState(() {
        _payload = j;
        _loadingMe = false;
      });
    } catch (e) {
      setState(() {
        _meError = e is ApiConnectionException ? e.message : e.toString();
        _loadingMe = false;
      });
    }
  }

  Future<void> _logout() async {
    final t = widget.token;
    if (t != null) {
      try {
        await widget.api.postJson('/auth/logout', {}, token: t);
      } catch (_) {}
    }
    widget.onTokenChanged(null);
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _confirmDeleteAccount(String token) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_rounded, color: Colors.red, size: 28),
            SizedBox(width: 10),
            Text('Delete Account', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
        content: const Text(
          'This will permanently delete your account and all associated data.\n\nThis action cannot be undone.',
          style: TextStyle(fontSize: 14, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await widget.api.deleteJson('/me/delete', token: token);
      widget.onTokenChanged(null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account deleted successfully')),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete account: ${e.toString()}')),
        );
      }
    }
  }

  bool _showRegister = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.token;

    if (t == null) {
      return Stack(
        children: [
          if (_showRegister)
            RegisterPage(
              api: widget.api,
              onSuccess: (tok) {
                widget.onTokenChanged(tok);
                if (mounted) Navigator.of(context).pop();
              },
              onSwitchToLogin: () => setState(() => _showRegister = false),
            )
          else
            LoginPage(
              api: widget.api,
              onSuccess: (tok) {
                widget.onTokenChanged(tok);
                if (mounted) Navigator.of(context).pop();
              },
              onSwitchToRegister: () => setState(() => _showRegister = true),
            ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF0F2C59)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: const Text('My Account'),
      ),
      body: RefreshIndicator(
        color: AppColors.brandOrange,
        onRefresh: () async {
          await _loadMe();
                },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _buildSignedInPanel(context, t),
          ],
        ),
      ),
    );
  }


  Widget _buildSignedInPanel(BuildContext context, String t) {
    if (_loadingMe) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.brandNavy),
        ),
      );
    }
    if (_meError != null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Could not load profile',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandNavy,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _meError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  height: 1.35,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadMe,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (_payload == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _profileCard(context, _payload!),
        const SizedBox(height: 20),
        // 2x2 Grid Menu
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.7,
          children: [
            _gridTile(
              icon: Icons.person_rounded,
              label: 'My Profile',
              color: const Color(0xFF0B2C5F),
              onTap: () async {
                if (_payload == null) return;
                final didUpdate = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (ctx) => EditProfilePage(
                      api: widget.api,
                      token: t,
                      initialUser: _payload!['user'] ?? {},
                    ),
                  ),
                );
                if (didUpdate == true) _loadMe();
              },
            ),
            _gridTile(
              icon: Icons.support_agent_rounded,
              label: 'Support',
              color: const Color(0xFF00838F),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SupportPage()),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: _logout,
          icon: const Icon(Icons.logout_rounded, size: 20),
          label: const Text('Logout'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red.shade600,
            side: BorderSide(color: Colors.red.shade200),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        // Account Deletion (Apple requirement)
        TextButton(
          onPressed: () => _confirmDeleteAccount(t),
          child: Text(
            'Delete My Account',
            style: TextStyle(color: Colors.red.shade400, fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _profileCard(BuildContext context, Map<String, dynamic> j) {
    final user = j['user'] as Map<String, dynamic>? ?? {};
    final name = user['name'] as String? ?? '';
    final email = user['email'] as String? ?? '';

    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';

    return Column(
      children: [
        // Premium Profile Header with Gradient
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0B2C5F), Color(0xFF1A4A8A), Color(0xFF2563AB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0B2C5F).withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                // Avatar
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 2),
                  ),
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                    child: Text(initial, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text(email, style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.7))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _gridTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          HapticService.lightTap();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.15)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.8), color],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4)),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(height: 10),
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
