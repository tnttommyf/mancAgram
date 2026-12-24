import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('All Telegram stories always request screenshot protection across consecutive posts', () async {
    final calls = <Json>[];
    final api = Telegram((r) async {
      calls.add(r);
      return {'@type': 'story'};
    });
    for (final movie in [true, false]) {
      for (final everyone in [false, true]) {
        final privacy = audience(everyone, {8});
        await publishTelegramStory(
          api,
          1,
          privacy,
          'Caption',
          'file',
          video: movie,
          seconds: movie ? 5 : 0,
        );
        expect(calls.last['@type'], 'postStory');
        expect(calls.last['protect_content'], isTrue);
        expect(calls.last['privacy_settings'], privacy);
        expect(
          calls.last['content']['@type'],
          movie ? 'inputStoryContentVideo' : 'inputStoryContentPhoto',
        );
      }
    }
    expect(calls.length, 4);
  });
}
