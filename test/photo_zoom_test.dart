import 'package:cortex/chat/messages/viewer/zoom.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const view = Size(400, 800);
  const square = Size.square(400);

  test('pinch keeps the same pixel under the moving focal point', () {
    const initial = PhotoPose(2, Offset(20, -10));
    const anchor = Offset(50, 30);
    const focus = Offset(80, -40);
    final next = initial.zoom(3, anchor, focus);
    expect((focus - next.offset) / next.scale,
        (anchor - initial.offset) / initial.scale);
  });

  test('pan uses the fitted photo and centers each short axis', () {
    const pose = PhotoPose(1.5, Offset(300, -500));
    expect(pose.bounded(view, square).offset, const Offset(100, 0));
    expect(pose.bounded(view, const Size(200, 800)).offset,
        const Offset(0, -200));
  });

  test('undershoot returns to fit while a valid zoom stays put', () {
    final small = PhotoPose(PhotoPose.elastic(.6), const Offset(10, 5));
    expect(small.scale, inExclusiveRange(.8, 1));
    expect(small.settled(view, square).scale, 1);
    expect(small.settled(view, square).offset, Offset.zero);
    const valid = PhotoPose(3, Offset(-10, 45));
    expect(valid.settled(view, square).offset, valid.offset);
    expect(valid.settled(view, square).scale, 3);
  });

  test('interrupting a return does not jump at either limit', () {
    for (final raw in [.3, .8, 1.0, 2.5, 4.0, 5.5]) {
      final pose = PhotoPose(PhotoPose.elastic(raw));
      expect(PhotoPose.elastic(pose.rawScale), closeTo(pose.scale, 1e-9));
    }
    expect(PhotoPose(4.2).settled(view, square).scale, 4);
  });
}
