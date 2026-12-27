import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/models/demo_media.dart';
import 'package:infinity_tv/screens/home_screen.dart';
import 'package:infinity_tv/screens/player_screen.dart';
import 'package:infinity_tv/services/playback_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Continue Watching opens the saved series episode', (tester) async {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const media = DemoMedia(
      id: 'series',
      title: 'Resume Series',
      subtitle: '',
      url: '',
      category: 'Dizi',
      icon: Icons.tv,
      type: 'series',
      seasons: [
        DemoSeason(number: 3, episodes: [
          DemoEpisode(
            number: 7,
            title: 'Episode',
            streamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
          ),
        ]),
      ],
    );
    await PlaybackHistoryService.save(const PlaybackHistoryEntry(
      media: media,
      streamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      seasonNumber: 3,
      episodeNumber: 7,
      position: Duration(seconds: 42),
      duration: Duration(minutes: 5),
    ));
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final card = find.text('Resume Series · 3. Sezon 7. Bölüm');
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await tester.pump(const Duration(milliseconds: 350));
    final player = tester.widget<PlayerScreen>(find.byType(PlayerScreen));
    expect(player.initialSeasonIndex, 0);
    expect(player.initialEpisodeIndex, 0);
    expect(player.seasons.single.number, 3);
    expect(player.seasons.single.episodes.single.number, 7);
  });
}
