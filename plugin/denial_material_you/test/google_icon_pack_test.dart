import 'package:denial_material_you/src/widgets/google_icon_pack_math.dart';
import 'package:test/test.dart';

void main() {
  group('google icon pack matching', () {
    test('normalizes UI surface prefixes and .desktop suffix', () {
      expect(
        normalizeGoogleIconKey('shelf:org.kde.dolphin.desktop'),
        'org.kde.dolphin',
      );
      expect(normalizeGoogleIconKey('cap-kitty'), 'kitty');
      expect(
        normalizeGoogleIconKey('notif-org.denialwm.Settings'),
        'org.denialwm.settings',
      );
      expect(normalizeGoogleIconKey('hist-btop'), 'btop');
    });

    test(
      'maps Chrome and system/Linux utility apps to Google/Android roles',
      () {
        expect(matchGoogleIconRole('google-chrome'), GoogleIconRole.chrome);
        expect(
          matchGoogleIconRole('shelf:com.google.Chrome'),
          GoogleIconRole.chrome,
        );
        expect(
          matchGoogleIconRole('org.denialwm.Settings'),
          GoogleIconRole.settings,
        );
        expect(
          matchGoogleIconRole('shelf:org.kde.dolphin'),
          GoogleIconRole.files,
        );
        expect(matchGoogleIconRole('cap-kitty'), GoogleIconRole.terminal);
        expect(
          matchGoogleIconRole('com.mitchellh.ghostty'),
          GoogleIconRole.terminal,
        );
        expect(matchGoogleIconRole('gwenview'), GoogleIconRole.photos);
        expect(
          matchGoogleIconRole('com.danklinux.dankcalendar'),
          GoogleIconRole.calendar,
        );
        expect(matchGoogleIconRole('org.kde.kclock'), GoogleIconRole.clock);
        expect(
          matchGoogleIconRole('accessories-calculator'),
          GoogleIconRole.calculator,
        );
        expect(matchGoogleIconRole('kate'), GoogleIconRole.docs);
        expect(
          matchGoogleIconRole('io.github.kolunmi.Bazaar'),
          GoogleIconRole.store,
        );
        expect(matchGoogleIconRole('mpv'), GoogleIconRole.video);
        expect(matchGoogleIconRole('kew'), GoogleIconRole.music);
        expect(
          matchGoogleIconRole('org.pulseaudio.pavucontrol'),
          GoogleIconRole.audioMixer,
        );
        expect(matchGoogleIconRole('spectacle'), GoogleIconRole.screenshot);
        expect(matchGoogleIconRole('btop'), GoogleIconRole.systemMonitor);
        expect(
          matchGoogleIconRole('org.gnome.DiskUtility'),
          GoogleIconRole.disks,
        );
        expect(matchGoogleIconRole('ark'), GoogleIconRole.archive);
        expect(matchGoogleIconRole('arch-update'), GoogleIconRole.update);
      },
    );

    test('preserves distinctive third-party brand icons', () {
      expect(matchGoogleIconRole('firefox'), isNull);
      expect(matchGoogleIconRole('equibop'), isNull);
      expect(matchGoogleIconRole('spotify-client'), isNull);
      expect(matchGoogleIconRole('steam'), isNull);
      expect(matchGoogleIconRole('code-oss'), isNull);
      expect(matchGoogleIconRole('dev.zed.Zed'), isNull);
      expect(matchGoogleIconRole('blender'), isNull);
      expect(matchGoogleIconRole('com.obsproject.Studio'), isNull);
      expect(matchGoogleIconRole('com.anthropic.Claude'), isNull);
    });
  });
}
