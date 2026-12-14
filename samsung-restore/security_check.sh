#!/bin/sh
# Read-only Android security check. Changes nothing, sends nothing anywhere.
# Best results over wireless ADB from Termux (adb pair/connect localhost:PORT).
# Without ADB many checks are blocked by Android; the script says so.

if command -v adb >/dev/null 2>&1 && adb devices 2>/dev/null | grep -qw device; then
  run() { adb shell "$1" 2>/dev/null; }; MODE=adb
else
  run() { sh -c "$1" 2>/dev/null; }; MODE=local
fi
echo "== Android security check (mode: $MODE) =="
[ "$MODE" = local ] && echo "NOTE: no ADB connection; results may be empty because Android blocks them."

sec() { printf '\n--- %s ---\n' "$1"; }

sec "1. Third-party apps installed (check for ones you don't recognise)"
run 'pm list packages -3' | sed 's/package://' | sort

sec "2. Device admin apps (spyware often hides here; should be only Google/Samsung/Find My Mobile)"
run 'dumpsys device_policy | grep -E "admin=|ComponentInfo"' | head -20

sec "3. Accessibility services enabled (can read your screen and keystrokes)"
run 'settings get secure enabled_accessibility_services'

sec "4. Notification listeners (can read your messages)"
run 'settings get secure enabled_notification_listeners'

sec "5. Apps allowed to draw over other apps (used by fake login overlays)"
run 'appops query-op SYSTEM_ALERT_WINDOW allow' | head -20

sec "6. Apps allowed to install other apps (unknown sources)"
run 'appops query-op REQUEST_INSTALL_PACKAGES allow' | head -20

sec "7. Proxy / private DNS / VPN (traffic redirection)"
echo "http_proxy: $(run 'settings get global http_proxy')"
echo "private_dns: $(run 'settings get global private_dns_mode') $(run 'settings get global private_dns_specifier')"
run 'dumpsys connectivity | grep -i "VPN" | head -5'

sec "8. User-installed certificates (should be empty unless you added one)"
run 'ls /data/misc/user/0/cacerts-added 2>&1' | head

sec "9. Developer/ADB/unknown-sources settings"
echo "adb_enabled: $(run 'settings get global adb_enabled')"
echo "development_settings_enabled: $(run 'settings get global development_settings_enabled')"

sec "10. Play Protect / verifier"
echo "package_verifier_enable: $(run 'settings get global package_verifier_enable')"

printf '\nDone. Anything you do not recognise in sections 1-6: open Settings > Apps, check it, and uninstall if unknown.\n'
echo "A clean result lowers risk but cannot prove the phone is uncompromised."
