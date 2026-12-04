"""Remove Flutter's test-only Android plugin from a generated release registrant.

Run after `flutter pub get` and before a direct Gradle release build. Flutter
includes the integration_test dev dependency in GeneratedPluginRegistrant, but
the release Gradle classpath excludes that plugin. The file is generated and is
not tracked in Git.
"""

from pathlib import Path
import re


registrant = (
    Path(__file__).resolve().parents[1]
    / 'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java'
)
source = registrant.read_text(encoding='utf-8')
pattern = re.compile(
    r'    try \{\s*'
    r'flutterEngine\.getPlugins\(\)\.add\(new '
    r'dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin\(\)\);'
    r'\s*\} catch \(Exception e\) \{\s*'
    r'Log\.e\(TAG, "Error registering plugin integration_test, '
    r'dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin", e\);'
    r'\s*\}\s*',
)
clean, count = pattern.subn('', source)
if count > 1:
    raise SystemExit('Unexpected duplicate integration_test registrations')
if count:
    registrant.write_text(clean, encoding='utf-8')
print(f'Removed {count} test-only plugin registration from release Java source')
