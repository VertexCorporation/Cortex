import 'package:cortex/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/search_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [320.0, 768.0, 1280.0]) {
    for (final direction in TextDirection.values) {
      testWidgets('Search and fog keep the viewport at $width in $direction', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 720);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final input = TextEditingController();
        final scroll = ScrollController();
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: Column(
                  children: [
                    CortexSearchBar(controller: input, hintText: 'Search'),
                    Expanded(
                      child: FogSurface(
                        color: Colors.white,
                        child: ScrollFog(
                          scrollController: scroll,
                          child: ListView.builder(
                            controller: scroll,
                            itemCount: 50,
                            itemBuilder: (_, i) =>
                                SizedBox(height: 64, child: Text('Row $i')),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = tester.getRect(find.byType(TextField));
        expect(field.width, lessThanOrEqualTo(560));
        expect(field.center.dx, closeTo(width / 2, 1));
        final viewport = tester.getRect(find.byType(ListView));
        expect(viewport.top, greaterThanOrEqualTo(field.bottom));
        scroll.jumpTo(220);
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(ListView)), viewport);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        input.dispose();
        scroll.dispose();
      });
    }
  }
  testWidgets('system brightness is live until an explicit palette is chosen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    final provider = ThemeProvider('system');
    addTearDown(provider.dispose);
    expect(provider.currentTheme, 'light');
    platform.platformBrightnessTestValue = Brightness.dark;
    expect(AppColors.currentTheme, 'dark');
    final write = provider.changeTheme('light');
    expect(AppColors.currentTheme, 'light');
    await write;
    platform.platformBrightnessTestValue = Brightness.dark;
    expect(provider.currentTheme, 'light');
  });
}
