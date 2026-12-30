import 'package:cortex/chat/messages/tiles/ai/search_media.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const video = {
    'url': 'https://www.youtube.com/watch?v=ab012345678',
    'media': {
      'kind': 'video',
      'layout': 'right',
      'preview': 'https://i.ytimg.com/vi/ab012345678/hqdefault.jpg',
    },
  };

  test('only attributed matching HTTPS previews become cards', () {
    expect(SearchPreview.parse(video)?.videoId, 'ab012345678');
    expect(SearchPreview.parse(video)?.layout, 'right');
    expect(SearchPreview.parse({...video, 'url': 'https://www.youtube.com/watch?v=bb012345678'}), isNull);
    expect(SearchPreview.parse('https://example.org'), isNull);
    for (final layout in ['left', 'right', 'wide']) {
      expect(SearchPreview.parse({
        'url': 'https://example.org/source',
        'media': {
          'kind': 'image',
          'layout': layout,
          'preview': 'https://encrypted-tbn0.gstatic.com/images?q=demo',
        },
      })?.layout, layout);
    }
  });
}
