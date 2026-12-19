import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

Future<void> main() async {
  // Must run before any song plays, so playback keeps going in the background.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.aone.aone.channel.audio',
    androidNotificationChannelName: 'Audio playback',
    androidNotificationOngoing: true,
  );
  runApp(const ProviderScope(child: AoneApp()));
}
