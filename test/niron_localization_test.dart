import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nir_academy_ai/features/niron/niron_localization.dart';

void main() {
  const supported = [
    Locale('en'),
    Locale('fa'),
    Locale('tr'),
    Locale('ar'),
    Locale('zh'),
  ];

  testWidgets('NIRON Native copy follows the selected app language', (tester) async {
    for (final entry in <Locale, String>{
      const Locale('fa'): 'واژگان',
      const Locale('tr'): 'Kelime',
      const Locale('ar'): 'المفردات',
      const Locale('zh'): '词汇',
      const Locale('en'): 'Vocabulary',
    }.entries) {
      await tester.pumpWidget(MaterialApp(
        locale: entry.key,
        supportedLocales: supported,
        localizationsDelegates: const [
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: const Scaffold(body: NironText('Vocabulary')),
      ));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
    }
  });

  testWidgets('dynamic NIRON counters are localized', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fa'),
      supportedLocales: supported,
      localizationsDelegates: const [
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: const Scaffold(body: Column(children: [
        NironText('Question 2 of 8'),
        NironText('Accuracy: 85%'),
        NironText('Saved 5'),
        NironText('Accepted answer: correct'),
        NironText('Review queue · 3 due'),
      ])),
    ));
    await tester.pumpAndSettle();
    expect(find.text('پرسش 2 از 8'), findsOneWidget);
    expect(find.text('دقت: 85%'), findsOneWidget);
    expect(find.text('ذخیره‌شده 5'), findsOneWidget);
    expect(find.text('پاسخ پذیرفته‌شده: correct'), findsOneWidget);
    expect(find.text('صف مرور · 3 مورد سررسیدشده'), findsOneWidget);
  });

  testWidgets('Persian and Arabic keep Flutter RTL directionality', (tester) async {
    for (final locale in const [Locale('fa'), Locale('ar')]) {
      late TextDirection direction;
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: supported,
        localizationsDelegates: const [
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(builder: (context) {
          direction = Directionality.of(context);
          return const Scaffold(body: NironText('Focus Mode'));
        }),
      ));
      await tester.pumpAndSettle();
      expect(direction, TextDirection.rtl);
    }
  });
}
