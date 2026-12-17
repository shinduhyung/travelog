import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether a popup appears when a badge is unlocked. Badges are still earned
/// while this is off; only the popups are skipped.
class BadgeAlerts {
  BadgeAlerts._();

  static const _key = 'badge_popups_enabled';
  static final ValueNotifier<bool> enabled = ValueNotifier(true);
  static bool _loaded = false;

  static Future<bool> isEnabled() async {
    if (!_loaded) {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_key) ?? true;
      _loaded = true;
    }
    return enabled.value;
  }

  static Future<void> set(bool value) async {
    enabled.value = value;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}

/// Bell that turns badge popups on and off.
/// [boxed] draws it as a white rounded button (Badges screen); otherwise it is
/// a plain grey icon like the close button of the badge popup.
class BadgeAlertBell extends StatefulWidget {
  const BadgeAlertBell({super.key, this.boxed = false});
  final bool boxed;

  @override
  State<BadgeAlertBell> createState() => _BadgeAlertBellState();
}

class _BadgeAlertBellState extends State<BadgeAlertBell> {
  @override
  void initState() {
    super.initState();
    BadgeAlerts.isEnabled();
  }

  Future<void> _toggle(bool on) async {
    await BadgeAlerts.set(!on);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        content: Text(
          tr(!on ? 'Badge alerts on' : 'Badge alerts off'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return ValueListenableBuilder<bool>(
      valueListenable: BadgeAlerts.enabled,
      builder: (context, on, _) {
        final icon = Icon(
          on ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
          color: widget.boxed ? (on ? const Color(0xFF14B8A6) : Colors.grey[500]) : Colors.grey,
          size: widget.boxed ? 22 : 24,
        );
        final label = on ? tr('Turn off badge alerts') : tr('Turn on badge alerts');
        if (!widget.boxed) {
          return Semantics(
            button: true,
            label: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _toggle(on),
              child: icon,
            ),
          );
        }
        return Tooltip(
          message: label,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            elevation: 0,
            shadowColor: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _toggle(on),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: icon,
              ),
            ),
          ),
        );
      },
    );
  }
}
