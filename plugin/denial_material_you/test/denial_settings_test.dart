import 'package:denial_material_you/src/denial_settings.dart';
import 'package:test/test.dart';

void main() {
  test('isDenialSettingsId matches bare, .desktop and launcher ids', () {
    expect(isDenialSettingsId('org.denialwm.Settings'), isTrue);
    expect(isDenialSettingsId('org.denialwm.Settings.desktop'), isTrue);
    expect(isDenialSettingsId('desktop:org.denialwm.Settings'), isTrue);
    expect(isDenialSettingsId('desktop:org.denialwm.Settings.desktop'), isTrue);
    expect(isDenialSettingsId('local:org.denialwm.settings'), isTrue);
    expect(isDenialSettingsId('desktop:org.gnome.Settings'), isFalse);
    expect(isDenialSettingsId('systemsettings'), isFalse);
  });
}
