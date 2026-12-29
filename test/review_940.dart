import 'package:cortex/chat/screen/widgets/voice_orb.dart';
// Offline component review. Synthetic data and camera feed, no device access.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:cortex/brand/icon.dart';
import 'package:cortex/brand/mascot.dart';
import 'package:cortex/chat/messages/skeleton.dart';
import 'package:cortex/chat/messages/viewer.dart';
import 'package:cortex/chat/messages/viewer/zoom.dart';
import 'package:cortex/chat/screen/widgets/bottom/panels/attachments/sheet.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/screen/new/widgets/form.dart';
import 'package:cortex/login/view/fields.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void registerReview() {
  if (!const bool.fromEnvironment('EXPORT_CHAT')) return;
  testWidgets('9.0.4 component review at phone width', (t) async {
    final initial = AppColors.currentTheme;
    addTearDown(() => AppColors.currentTheme = initial);
    t.view.physicalSize = const Size(390, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final font in {
      'Inter': 'assets/fonts/inter/Inter-Regular.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
    const key = ValueKey('review');
    Future<void> mount(Widget child, {bool light = false}) async {
      AppColors.currentTheme = light ? 'light' : 'dark';
      await t.pumpWidget(MaterialApp(
        key: UniqueKey(),
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(brightness: light ? Brightness.light : Brightness.dark, fontFamily: 'Inter'),
        home: RepaintBoundary(key: key, child: Scaffold(
          backgroundColor: AppColors.background, body: SizedBox.expand(child: child))),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 450));
    }
    Future<void> snap(String name, {double ratio = 2}) async {
      expect(t.takeException(), isNull);
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: ratio);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final f = File('build/chat-examples/review-$name.png');
        await f.parent.create(recursive: true);
        await f.writeAsBytes(bytes!.buffer.asUint8List());
      });
    }
    Widget bar(String title, [IconData icon = Icons.more_horiz]) => Padding(
      padding: const EdgeInsets.fromLTRB(18,18,18,12),
      child: Row(children: [
        const VertexIcon(Icons.arrow_back), const Spacer(),
        Text(title, style: const TextStyle(fontSize: 18,fontWeight: FontWeight.w600)),
        const Spacer(), IconButton(
          style: IconButton.styleFrom(shape: const CircleBorder(),backgroundColor: CortexGlass.fill,
            side: BorderSide(color: CortexGlass.line)),
          onPressed: () {}, icon: VertexIcon(icon)),
      ]),
    );
    Widget label(String title) => Padding(padding: const EdgeInsets.fromLTRB(20,20,20,16),
      child: Text(title, style: const TextStyle(fontSize: 22,fontWeight: FontWeight.w700)));
    Widget group(List<String> items, IconData icon) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SettingGroup([for(final item in items) SettingRow(item, () {}, icon: icon)]));
    Widget panel(String title, List<Widget> content, {bool busy = false}) => Align(
      alignment: Alignment.bottomCenter,
      child: LiquidGlassPanel(child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children:[
          PanelGrip(busy: busy),label(title),...content,const SizedBox(height: 32),
        ])));
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    const art = DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xff172436),Color(0xff516e90),Color(0xfff9ac78),Color(0xff49202c),Color(0xff140e21)],
      stops: [0,.38,.51,.57,1])));
    final state = ValueNotifier(0);
    await mount(Stack(children: [
      bar('Cortex'), const Center(child: CortexMascot(size: 62,color: Colors.white)),
      Align(alignment: Alignment.bottomCenter,child: LiquidGlassPanel(child: SizedBox(
        height:520, child:Stack(fit:StackFit.expand,children:[
          art,
          const Center(child: CortexMascot(size: 110, color: Color(0xddffffff))),
          Padding(padding:const EdgeInsets.fromLTRB(18,0,18,16),
            child:ValueListenableBuilder<int>(valueListenable:state,builder:(_,i,_) =>
              CaptureControls(video:i>=48,recording:i>=61 && i<86,expanded:i>=11 && i<35,
                ready:true,flash:false,onCapture:(){},onBack:(){},onMode:(){},onMore:(){},onFlip:(){},onFlash:(){}))),
        ])))),
    ]));
    for(var i=0;i<100;i++) {
      state.value=i;
      await t.pump(const Duration(microseconds:33333));
      await snap('cam-$i',ratio:1.5);
    }
    await mount(Column(children:[bar('Cortex'), const Expanded(child:MessageListSkeleton()),
      Padding(padding:const EdgeInsets.all(16),child:CortexSearchBar(controller:ctrl,hintText:'Mesaj yaz'))]));
    expect(find.descendant(of:find.byType(MessageListSkeleton),matching:find.byType(Scrollable)),findsNothing);
    await snap('history');
    final loading = ValueNotifier(false);
    await mount(Stack(children:[bar('Güvenlik'),ValueListenableBuilder<bool>(
      valueListenable:loading, builder: (_,busy,_)=>panel('Aktif oturumlar',[
      group(['Bu cihaz','Diğer oturumları kapat'],Icons.devices),
      label('Giriş uyarıları'),group(['Yeni cihaz bildirimi','Şüpheli giriş bildirimi'],Icons.shield_outlined)
    ],busy:busy))]));
    for (var i=0;i<72;i++) {
      if(i==7 || i==53) loading.value=i==7;
      await t.pump(const Duration(microseconds:33333));
      await snap('security-$i',ratio:1.5);
      if(i==30) await snap('sessions');
    }
    await mount(Stack(children:[bar('Cortex'),panel('Tüm modeller',[
      group(['Cortex','Nova 2 Lite','Nova Micro'],Icons.auto_fix_normal),
    ])]));
    await snap('all-models');
    await mount(ListView(padding: const EdgeInsets.all(20),children:[
      label('Hesap'),
      for(final item in [(AccountFieldKind.username,'Kullanıcı adı'),(AccountFieldKind.email,'E-posta'),(AccountFieldKind.password,'Şifre')])
        Padding(padding:const EdgeInsets.only(bottom:12),child:AccountField(controller:TextEditingController(),
          label:item.$2,kind:item.$1,enabled:true,changed:(){})),
      const SizedBox(height:24),
      CreationFormSection(title:'Model oluştur',description:'Modelin nasıl yanıt vermesini istediğini açıkla.',
        controller:ctrl,hintText:'Talimatlar',maxLines:3),
      label('Bildir'),
      Builder(builder:(context)=>TextField(maxLines:3,
        decoration:panelFieldDecoration(context).copyWith(hintText:'Sorunu açıkla'))),
    ]),light:true);
    await snap('fields');
    AppColors.currentTheme='dark';
    for(final title in ['Eklentiler','Space']) {
      await mount(Stack(children:[
        Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[bar(title),
          label(title=='Space'?'Dosyalar':'Yüklü'),
          group(title=='Space'?['Sunum.pdf','Plan.docx','Fikirler.md','Notlar.txt']:['Gmail','Google Drive','GitHub','Google Takvim'],
            title=='Space'?Icons.photo_library_outlined:Icons.extension_outlined),
          const Spacer(),const SizedBox(height:120,child:art)]),
        Positioned(left:16,right:16,bottom:24,child:CortexSearchBar(controller:ctrl,
          hintText:title=='Space'?'Dosyalarda ara':'Eklentilerde ara')),
      ]));
      await snap(title=='Space'?'space':'plugins');
    }
    await mount(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      bar('Görevler',Icons.add),label('Bugün'),
      ValueListenableBuilder<bool>(valueListenable:loading,builder:(_,visible,_)=>
        AnimatedSwitcher(duration:const Duration(milliseconds:200),child:visible
          ? group(['Sunumu hazırla','Toplantı notlarını paylaş','Takvimi kontrol et'],Icons.check_circle)
          : const SizedBox.shrink())),
    ]));
    for (var i=0;i<36;i++) {
      if(i==7) loading.value=true;
      await t.pump(const Duration(microseconds:33333));
      await snap('task-$i',ratio:1.5);
    }
    await snap('tasks');
    await mount(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      bar('Cortex',Icons.refresh),label('Cortex Plus'),
      const SizedBox(height:180,child:Center(child:CortexMascot(size:96,color:Colors.white))),
      group(['Daha yüksek limitler','Gelişmiş modeller','Öncelikli erişim'],Icons.check_circle),
    ]));
    await snap('funds');
    await mount(Stack(children:[bar('Ayarlar'),panel('Tema',[
      for(final code in ['light','dark']) Padding(padding:const EdgeInsets.all(15),
        child:Row(children:[Container(width:36,height:36,padding:const EdgeInsets.all(1.5),
          decoration:BoxDecoration(color:code=='light'?Colors.black:Colors.white,borderRadius:BorderRadius.circular(12)),
          child:DecoratedBox(decoration:BoxDecoration(color:AppColors.getThemeColors(code).background,borderRadius:BorderRadius.circular(9)))),
          const SizedBox(width:16),Text(code=='light'?'Açık':'Koyu')]))])]));
    await snap('theme');
    for(final audio in [true,false]) {
      await mount(MediaGlow(
        frame:audio ? null : const FittedBox(fit:BoxFit.cover,clipBehavior:Clip.hardEdge,
          child:SizedBox(height:240,width:390,child:art)),
        child:Stack(fit:StackFit.expand,children:[
        if(!audio) const Center(child:SizedBox(height:240,width:390,child:art)),
        if(audio) Align(alignment:Alignment.topCenter,child:bar('Ses',Icons.download_outlined))
        else Positioned(left:12,right:12,top:8,child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,
          children:[const MediaBackButton(),FilledButton(onPressed:(){},child:const Text('Düzenle'))])),
        Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
          if(audio) Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            for(var i=0;i<48;i++) Container(margin:const EdgeInsets.all(1),width:3,height:12+(i*31%53).toDouble(),color:Colors.white70)]),
          const SizedBox(height:16),const VertexIcon(Icons.play_arrow,size:42)])),
        const Positioned(left:24,right:24,bottom:52,child:LinearProgressIndicator(value:.36,color:Colors.white)),
      ])));
      await snap(audio?'audio':'video');
    }
    final filter=ValueNotifier(false);
    await mount(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      bar('Kütüphane'),
      label('Çevrim içi zekâlar'),
      ValueListenableBuilder<bool>(valueListenable:filter,builder:(_,photo,_)=>Column(children:[
        Chip(label:Text(photo?'Fotoğraf':'Tümü')),
        AnimatedSwitcher(duration:const Duration(milliseconds:225),
          child:KeyedSubtree(key:ValueKey(photo),child:group(
            photo?['Görsel oluşturma','Görsel düzenleme']:['Nova Micro','Nova 2 Lite'],
            photo?Icons.photo_library_outlined:Icons.auto_fix_normal))),
      ])),
    ]));
    for(var i=0;i<32;i++){
      if(i==9) filter.value=true;
      await t.pump(const Duration(microseconds:33333));
      await snap('library-$i',ratio:1.5);
    }
    final orb=VoiceOrbController(vsync:t)..setPhase(VoiceOrbPhase.connecting);
    await mount(Column(children:[bar('Cortex'),const Spacer(),VoiceOrb(controller:orb,size:200),
      const Spacer(),const Padding(padding:EdgeInsets.all(30),child:Row(
        mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Flow'),VertexIcon(Icons.close)]))]));
    await snap('voice');
    await t.pumpWidget(const SizedBox());
    loading.dispose();
    orb.dispose();
    filter.dispose();
    expect(AudioViewer.route('fixture'),isA<MaterialPageRoute<void>>());
    expect(VideoViewer.route('fixture'),isA<MaterialPageRoute<void>>());
    // Capture only the source image. Letterboxing the fixture itself
    // would turn the colors sampled at the top and bottom into black.
    t.view.physicalSize = const Size(390, 360);
    await mount(const Center(child:SizedBox(width:390,height:360,
      child:Stack(fit:StackFit.expand,children:[art,Center(child:CortexMascot(size:120,color:Colors.white))]))));
    await snap('art');
    t.view.physicalSize = const Size(390, 780);
    final file=File('build/chat-examples/review-art.png');
    final context=t.element(find.byKey(key));
    await t.runAsync(() => precacheImage(FileImage(file),context).timeout(const Duration(seconds:8)));
    await mount(PhotoViewer(imageFile:file));
    await t.pump();
    Rect control(String name) => t.getRect(find.byKey(ValueKey('media-$name')));
    final download = control('download');
    final share = control('share');
    expect(share.left - download.right, closeTo(6, .01));
    expect(share.center.dy, closeTo(download.center.dy, .01));
    expect(find.byType(MediaGlow), findsOneWidget);
    await snap('photo');

    final photo = find.descendant(
      of: find.byType(PhotoZoom),
      matching: find.byType(Image),
    );
    double displayedWidth() =>
        (t.getTopRight(photo) - t.getTopLeft(photo)).distance;
    final fitted = displayedWidth();
    final left = await t.startGesture(const Offset(145, 390), pointer: 1);
    final right = await t.startGesture(const Offset(245, 390), pointer: 2);
    for (var i = 0; i < 5; i++) {
      await left.moveBy(const Offset(-12, 0));
      await right.moveBy(const Offset(12, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(displayedWidth(), greaterThan(fitted));
    expect(control('download'), download);
    expect(control('share'), share);
    await left.up();
    await right.up();
    await t.pump(const Duration(milliseconds: 250));
    await t.pumpWidget(const SizedBox());
    state.dispose();
  });
}
