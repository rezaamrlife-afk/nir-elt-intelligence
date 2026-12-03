import 'package:flutter/material.dart';

/// NIRON-only copy localization. Flutter's app locale continues to own RTL.
class NironL10n {
  NironL10n._();

  static String translate(BuildContext context, String value) {
    final code = Localizations.localeOf(context).languageCode;
    final direct = _strings[code]?[value];
    if (direct != null) return direct;

    Match? m = RegExp(r'^Exit Focus Mode · (.+)$').firstMatch(value);
    if (m != null) {
      final tab = _strings[code]?[m.group(1)!] ?? m.group(1)!;
      return switch (code) {
        'fa' => 'خروج از حالت تمرکز · ' + tab,
        'tr' => 'Odak Modundan Çık · ' + tab,
        'ar' => 'الخروج من وضع التركيز · ' + tab,
        'zh' => '退出专注模式 · ' + tab,
        _ => value,
      };
    }
    m = RegExp(r'^Question (\d+) of (\d+)$').firstMatch(value);
    if (m != null) {
      final a = m.group(1)!;
      final b = m.group(2)!;
      return switch (code) {
        'fa' => 'پرسش ' + a + ' از ' + b,
        'tr' => b + ' sorudan ' + a + '.',
        'ar' => 'السؤال ' + a + ' من ' + b,
        'zh' => '第 ' + a + ' / ' + b + ' 题',
        _ => value,
      };
    }
    m = RegExp(r'^(Saved|Due now): (\d+)$').firstMatch(value);
    if (m != null) {
      final saved = m.group(1) == 'Saved';
      final n = m.group(2)!;
      return switch (code) {
        'fa' => (saved ? 'ذخیره‌شده: ' : 'سررسید: ') + n,
        'tr' => (saved ? 'Kaydedilen: ' : 'Zamanı gelen: ') + n,
        'ar' => (saved ? 'المحفوظ: ' : 'المستحق: ') + n,
        'zh' => (saved ? '已保存：' : '待复习：') + n,
        _ => value,
      };
    }
    m = RegExp(r'^Score (\d+)$').firstMatch(value);
    if (m != null) {
      final n = m.group(1)!;
      return switch (code) {
        'fa' => 'امتیاز ' + n,
        'tr' => 'Puan ' + n,
        'ar' => 'النتيجة ' + n,
        'zh' => '得分 ' + n,
        _ => value,
      };
    }
    m = RegExp(r'^(Meaning|Collocation) Lv (\d+)$').firstMatch(value);
    if (m != null) {
      final meaning = m.group(1) == 'Meaning';
      final n = m.group(2)!;
      return switch (code) {
        'fa' => (meaning ? 'معنا' : 'هم‌آیند') + ' سطح ' + n,
        'tr' => (meaning ? 'Anlam' : 'Eşdizim') + ' Seviye ' + n,
        'ar' => (meaning ? 'المعنى' : 'المتلازمات') + ' المستوى ' + n,
        'zh' => (meaning ? '词义' : '搭配') + ' 难度 ' + n,
        _ => value,
      };
    }
    m = RegExp(r'^(\d+) words$').firstMatch(value);
    if (m != null) {
      final n = m.group(1)!;
      return switch (code) {
        'fa' => n + ' واژه',
        'tr' => n + ' kelime',
        'ar' => n + ' كلمة',
        'zh' => n + ' 个词',
        _ => value,
      };
    }
    if (value.startsWith('Hint: ')) {
      final hint = value.substring(6);
      return switch (code) {
        'fa' => 'راهنما: ' + hint,
        'tr' => 'İpucu: ' + hint,
        'ar' => 'تلميح: ' + hint,
        'zh' => '提示：' + hint,
        _ => value,
      };
    }
    return value;
  }

  static const Map<String, Map<String, String>> _strings = {
    'fa': {
      'Open full NIRON workspace': 'باز کردن فضای کامل NIRON',
      'Focus Mode': 'حالت تمرکز',
      'Grammar & Vocabulary Intelligence': 'هوشمندی دستور زبان و واژگان',
      'Learning settings': 'تنظیمات یادگیری',
      'NIRON Core Intelligence': 'هسته هوشمند NIRON',
      'Analyse grammar structures or vocabulary with CEFR and IELTS alignment.': 'ساختارهای گرامری یا واژگان را با هم‌ترازی CEFR و IELTS تحلیل کنید.',
      'Vocabulary': 'واژگان', 'Grammar': 'گرامر',
      'Analyse with NIRON': 'تحلیل با NIRON',
      'Save to Grammar Lab': 'ذخیره در آزمایشگاه گرامر',
      'NIRON Intelligence Report': 'گزارش هوشمندی NIRON',
      'Vocabulary Hub': 'مرکز واژگان',
      'Generate vocabulary from a word, phrase, or topic.': 'از یک واژه، عبارت یا موضوع واژگان بسازید.',
      'Word': 'واژه', 'Phrase': 'عبارت', 'Topic': 'موضوع', 'Words': 'واژگان',
      'Passive': 'دریافتی', 'Active': 'فعال',
      'Generate vocabulary': 'تولید واژگان',
      'Think of the meaning and an example. Reveal when ready.': 'معنا و یک مثال را به خاطر بیاورید؛ سپس پاسخ را نمایش دهید.',
      'Reveal answer': 'نمایش پاسخ',
      'Add to Learning Lab': 'افزودن به آزمایشگاه یادگیری',
      'Previous': 'قبلی', 'Next': 'بعدی',
      'Learner’s Dictionary': 'واژه‌نامه زبان‌آموز',
      'Look up': 'جست‌وجو', 'Did you mean?': 'منظورتان این بود؟',
      'Pronounce word': 'تلفظ واژه',
      'Learning Lab': 'آزمایشگاه یادگیری',
      'Reveal meaning & example': 'نمایش معنا و مثال',
      'Create AI practice': 'ساخت تمرین هوشمند',
      'All saved vocabulary': 'همه واژگان ذخیره‌شده',
      'Dictionary+': 'واژه‌نامه پیشرفته',
      'Recent activity': 'فعالیت‌های اخیر', 'Clear history': 'پاک کردن تاریخچه',
      'Close': 'بستن', 'Saved Outputs': 'خروجی‌های ذخیره‌شده',
      'Progress Dashboard': 'داشبورد پیشرفت',
      'Mastery pathway': 'مسیر تسلط',
      'CEFR vocabulary progress': 'پیشرفت واژگان CEFR',
      'Backup & Recovery': 'پشتیبان‌گیری و بازیابی',
      'Generate backup JSON': 'ساخت پشتیبان JSON',
      'Restore backup': 'بازیابی پشتیبان',
      'Adaptive Vocabulary Drills': 'تمرین تطبیقی واژگان',
      'Open Vocabulary Hub': 'باز کردن مرکز واژگان',
      'Drill session complete': 'جلسه تمرین کامل شد',
      'Start another 8-question session': 'شروع جلسه ۸ سؤالی دیگر',
      'Mixed': 'ترکیبی', 'Meaning': 'معنا', 'Collocations': 'هم‌آیندها',
      'Check answer': 'بررسی پاسخ',
      'Adaptive Grammar Practice': 'تمرین تطبیقی گرامر',
      'Check': 'بررسی', 'Hint': 'راهنما',
      'Next adaptive item': 'مورد تطبیقی بعدی',
      'Saved grammar analyses': 'تحلیل‌های گرامری ذخیره‌شده',
      'Context Practice · Cloze': 'تمرین بافت · جای‌خالی',
      'Choose': 'انتخاب', 'Type': 'تایپ', 'Next sentence': 'جمله بعدی',
      'Sentence production self-check': 'خودارزیابی تولید جمله',
      'Check my practice': 'بررسی تمرین من',
      'Get grammar & vocabulary feedback': 'دریافت بازخورد گرامر و واژگان',
      'Self-assess your sentence': 'جمله خود را ارزیابی کنید',
      'Sounds natural': 'طبیعی به نظر می‌رسد',
      'Needs more work': 'نیازمند تمرین بیشتر',
      'Intelligent Vocabulary Network': 'شبکه هوشمند واژگان',
      'Shared collocation hubs': 'گره‌های هم‌آیند مشترک',
      'Vocabulary sets': 'مجموعه‌های واژگان',
      'Connected vocabulary': 'واژگان مرتبط',
      'Your vocabulary nodes': 'گره‌های واژگانی شما',
      'Adaptive Coach': 'مربی تطبیقی',
      'Your next step': 'گام بعدی شما',
      'Generate evidence-based learning plan': 'ساخت برنامه یادگیری مبتنی بر شواهد',
      'Retention forecast & review priority': 'پیش‌بینی ماندگاری و اولویت مرور',
      'Weak-point trends': 'روند نقاط ضعف',
      'Practise this area': 'تمرین این حوزه',
      'Confusable words': 'واژه‌های اشتباه‌گیر',
      'Journey': 'مسیر یادگیری', 'Core': 'هسته',
      'Dictionary': 'واژه‌نامه', 'Adaptive Drills': 'تمرین‌های تطبیقی',
      'Grammar Lab': 'آزمایشگاه گرامر', 'Context Practice': 'تمرین بافت',
      'Word Network': 'شبکه واژگان', 'History': 'تاریخچه',
      'Backup': 'پشتیبان‌گیری',
    },
    'tr': {
      'Open full NIRON workspace': 'Tam NIRON çalışma alanını aç',
      'Focus Mode': 'Odak Modu',
      'Grammar & Vocabulary Intelligence': 'Dilbilgisi ve Kelime Zekâsı',
      'Learning settings': 'Öğrenme ayarları',
      'NIRON Core Intelligence': 'NIRON Temel Zekâ',
      'Analyse grammar structures or vocabulary with CEFR and IELTS alignment.': 'Dilbilgisi yapılarını veya kelimeleri CEFR ve IELTS uyumuyla analiz edin.',
      'Vocabulary': 'Kelime', 'Grammar': 'Dilbilgisi',
      'Analyse with NIRON': 'NIRON ile analiz et',
      'Save to Grammar Lab': 'Dilbilgisi Laboratuvarına kaydet',
      'NIRON Intelligence Report': 'NIRON Zekâ Raporu',
      'Vocabulary Hub': 'Kelime Merkezi',
      'Generate vocabulary from a word, phrase, or topic.': 'Bir kelime, ifade veya konudan kelime listesi oluşturun.',
      'Word': 'Kelime', 'Phrase': 'İfade', 'Topic': 'Konu',
      'Words': 'Kelime sayısı', 'Passive': 'Pasif', 'Active': 'Aktif',
      'Generate vocabulary': 'Kelime oluştur',
      'Think of the meaning and an example. Reveal when ready.': 'Anlamı ve bir örneği düşünün. Hazır olduğunuzda gösterin.',
      'Reveal answer': 'Yanıtı göster',
      'Add to Learning Lab': 'Öğrenme Laboratuvarına ekle',
      'Previous': 'Önceki', 'Next': 'Sonraki',
      'Learner’s Dictionary': 'Öğrenci Sözlüğü',
      'Look up': 'Ara', 'Did you mean?': 'Şunu mu demek istediniz?',
      'Pronounce word': 'Kelimeyi telaffuz et',
      'Learning Lab': 'Öğrenme Laboratuvarı',
      'Reveal meaning & example': 'Anlamı ve örneği göster',
      'Create AI practice': 'Yapay zekâ alıştırması oluştur',
      'All saved vocabulary': 'Kaydedilen tüm kelimeler',
      'Dictionary+': 'Sözlük+', 'Recent activity': 'Son etkinlikler',
      'Clear history': 'Geçmişi temizle', 'Close': 'Kapat',
      'Saved Outputs': 'Kaydedilen çıktılar',
      'Progress Dashboard': 'İlerleme Paneli',
      'Mastery pathway': 'Yetkinlik yolu',
      'CEFR vocabulary progress': 'CEFR kelime ilerlemesi',
      'Backup & Recovery': 'Yedekleme ve Kurtarma',
      'Generate backup JSON': 'JSON yedeği oluştur',
      'Restore backup': 'Yedeği geri yükle',
      'Adaptive Vocabulary Drills': 'Uyarlanabilir Kelime Alıştırmaları',
      'Open Vocabulary Hub': 'Kelime Merkezini aç',
      'Drill session complete': 'Alıştırma oturumu tamamlandı',
      'Start another 8-question session': 'Yeni 8 soruluk oturum başlat',
      'Mixed': 'Karma', 'Meaning': 'Anlam', 'Collocations': 'Eşdizimler',
      'Check answer': 'Yanıtı kontrol et',
      'Adaptive Grammar Practice': 'Uyarlanabilir Dilbilgisi Pratiği',
      'Check': 'Kontrol et', 'Hint': 'İpucu',
      'Next adaptive item': 'Sonraki uyarlanabilir soru',
      'Saved grammar analyses': 'Kaydedilen dilbilgisi analizleri',
      'Context Practice · Cloze': 'Bağlam Pratiği · Boşluk Doldurma',
      'Choose': 'Seç', 'Type': 'Yaz', 'Next sentence': 'Sonraki cümle',
      'Sentence production self-check': 'Cümle üretimi öz değerlendirmesi',
      'Check my practice': 'Pratiğimi kontrol et',
      'Get grammar & vocabulary feedback': 'Dilbilgisi ve kelime geri bildirimi al',
      'Self-assess your sentence': 'Cümlenizi değerlendirin',
      'Sounds natural': 'Doğal görünüyor', 'Needs more work': 'Daha fazla çalışma gerekiyor',
      'Intelligent Vocabulary Network': 'Akıllı Kelime Ağı',
      'Shared collocation hubs': 'Ortak eşdizim merkezleri',
      'Vocabulary sets': 'Kelime kümeleri',
      'Connected vocabulary': 'Bağlantılı kelimeler',
      'Your vocabulary nodes': 'Kelime düğümleriniz',
      'Adaptive Coach': 'Uyarlanabilir Koç',
      'Your next step': 'Sonraki adımınız',
      'Generate evidence-based learning plan': 'Kanıta dayalı öğrenme planı oluştur',
      'Retention forecast & review priority': 'Hatırlama tahmini ve tekrar önceliği',
      'Weak-point trends': 'Zayıf nokta eğilimleri',
      'Practise this area': 'Bu alanda pratik yap',
      'Confusable words': 'Karıştırılan kelimeler',
      'Journey': 'Öğrenme Yolculuğu', 'Core': 'Temel',
      'Dictionary': 'Sözlük', 'Adaptive Drills': 'Uyarlanabilir Alıştırmalar',
      'Grammar Lab': 'Dilbilgisi Laboratuvarı', 'Context Practice': 'Bağlam Pratiği',
      'Word Network': 'Kelime Ağı', 'History': 'Geçmiş', 'Backup': 'Yedekleme',
    },
    'ar': {
      'Open full NIRON workspace': 'فتح مساحة عمل NIRON الكاملة',
      'Focus Mode': 'وضع التركيز',
      'Grammar & Vocabulary Intelligence': 'ذكاء القواعد والمفردات',
      'Learning settings': 'إعدادات التعلّم',
      'NIRON Core Intelligence': 'ذكاء NIRON الأساسي',
      'Analyse grammar structures or vocabulary with CEFR and IELTS alignment.': 'حلّل تراكيب القواعد أو المفردات بما يتوافق مع CEFR وIELTS.',
      'Vocabulary': 'المفردات', 'Grammar': 'القواعد',
      'Analyse with NIRON': 'التحليل باستخدام NIRON',
      'Save to Grammar Lab': 'الحفظ في مختبر القواعد',
      'NIRON Intelligence Report': 'تقرير ذكاء NIRON',
      'Vocabulary Hub': 'مركز المفردات',
      'Generate vocabulary from a word, phrase, or topic.': 'أنشئ مفردات من كلمة أو عبارة أو موضوع.',
      'Word': 'كلمة', 'Phrase': 'عبارة', 'Topic': 'موضوع',
      'Words': 'عدد الكلمات', 'Passive': 'استقبالي', 'Active': 'نشط',
      'Generate vocabulary': 'إنشاء المفردات',
      'Think of the meaning and an example. Reveal when ready.': 'تذكّر المعنى ومثالاً. اعرض الإجابة عندما تكون مستعداً.',
      'Reveal answer': 'إظهار الإجابة',
      'Add to Learning Lab': 'إضافة إلى مختبر التعلّم',
      'Previous': 'السابق', 'Next': 'التالي',
      'Learner’s Dictionary': 'قاموس المتعلّم',
      'Look up': 'بحث', 'Did you mean?': 'هل تقصد؟',
      'Pronounce word': 'نطق الكلمة',
      'Learning Lab': 'مختبر التعلّم',
      'Reveal meaning & example': 'إظهار المعنى والمثال',
      'Create AI practice': 'إنشاء تدريب بالذكاء الاصطناعي',
      'All saved vocabulary': 'كل المفردات المحفوظة',
      'Dictionary+': 'القاموس المتقدم',
      'Recent activity': 'النشاط الأخير', 'Clear history': 'مسح السجل',
      'Close': 'إغلاق', 'Saved Outputs': 'المخرجات المحفوظة',
      'Progress Dashboard': 'لوحة التقدّم', 'Mastery pathway': 'مسار الإتقان',
      'CEFR vocabulary progress': 'تقدّم مفردات CEFR',
      'Backup & Recovery': 'النسخ الاحتياطي والاستعادة',
      'Generate backup JSON': 'إنشاء نسخة JSON احتياطية',
      'Restore backup': 'استعادة النسخة الاحتياطية',
      'Adaptive Vocabulary Drills': 'تدريبات المفردات التكيفية',
      'Open Vocabulary Hub': 'فتح مركز المفردات',
      'Drill session complete': 'اكتملت جلسة التدريب',
      'Start another 8-question session': 'بدء جلسة أخرى من 8 أسئلة',
      'Mixed': 'مختلط', 'Meaning': 'المعنى', 'Collocations': 'المتلازمات اللفظية',
      'Check answer': 'تحقق من الإجابة',
      'Adaptive Grammar Practice': 'تدريب القواعد التكيفي',
      'Check': 'تحقق', 'Hint': 'تلميح',
      'Next adaptive item': 'العنصر التكيفي التالي',
      'Saved grammar analyses': 'تحليلات القواعد المحفوظة',
      'Context Practice · Cloze': 'تدريب السياق · ملء الفراغ',
      'Choose': 'اختر', 'Type': 'اكتب', 'Next sentence': 'الجملة التالية',
      'Sentence production self-check': 'تقييم ذاتي لإنتاج الجملة',
      'Check my practice': 'تحقق من تدريبي',
      'Get grammar & vocabulary feedback': 'احصل على ملاحظات القواعد والمفردات',
      'Self-assess your sentence': 'قيّم جملتك ذاتياً',
      'Sounds natural': 'تبدو طبيعية', 'Needs more work': 'تحتاج إلى مزيد من العمل',
      'Intelligent Vocabulary Network': 'شبكة المفردات الذكية',
      'Shared collocation hubs': 'مراكز المتلازمات المشتركة',
      'Vocabulary sets': 'مجموعات المفردات',
      'Connected vocabulary': 'المفردات المرتبطة',
      'Your vocabulary nodes': 'عُقد المفردات لديك',
      'Adaptive Coach': 'المدرّب التكيفي',
      'Your next step': 'خطوتك التالية',
      'Generate evidence-based learning plan': 'إنشاء خطة تعلّم قائمة على الأدلة',
      'Retention forecast & review priority': 'توقع الاحتفاظ وأولوية المراجعة',
      'Weak-point trends': 'اتجاهات نقاط الضعف',
      'Practise this area': 'تدرّب على هذا المجال',
      'Confusable words': 'الكلمات القابلة للالتباس',
      'Journey': 'الرحلة', 'Core': 'الأساسي',
      'Dictionary': 'القاموس', 'Adaptive Drills': 'التدريبات التكيفية',
      'Grammar Lab': 'مختبر القواعد', 'Context Practice': 'تدريب السياق',
      'Word Network': 'شبكة الكلمات', 'History': 'السجل',
      'Backup': 'النسخ الاحتياطي',
    },
    'zh': {
      'Open full NIRON workspace': '打开完整 NIRON 工作区',
      'Focus Mode': '专注模式',
      'Grammar & Vocabulary Intelligence': '语法与词汇智能',
      'Learning settings': '学习设置',
      'NIRON Core Intelligence': 'NIRON 核心智能',
      'Analyse grammar structures or vocabulary with CEFR and IELTS alignment.': '按照 CEFR 和 IELTS 标准分析语法结构或词汇。',
      'Vocabulary': '词汇', 'Grammar': '语法',
      'Analyse with NIRON': '使用 NIRON 分析',
      'Save to Grammar Lab': '保存到语法实验室',
      'NIRON Intelligence Report': 'NIRON 智能报告',
      'Vocabulary Hub': '词汇中心',
      'Generate vocabulary from a word, phrase, or topic.': '根据单词、短语或主题生成词汇。',
      'Word': '单词', 'Phrase': '短语', 'Topic': '主题',
      'Words': '词汇数量', 'Passive': '被动', 'Active': '主动',
      'Generate vocabulary': '生成词汇',
      'Think of the meaning and an example. Reveal when ready.': '先回忆含义和例句，准备好后再显示答案。',
      'Reveal answer': '显示答案',
      'Add to Learning Lab': '添加到学习实验室',
      'Previous': '上一个', 'Next': '下一个',
      'Learner’s Dictionary': '学习者词典',
      'Look up': '查询', 'Did you mean?': '您是否想找？',
      'Pronounce word': '朗读单词',
      'Learning Lab': '学习实验室',
      'Reveal meaning & example': '显示含义和例句',
      'Create AI practice': '创建 AI 练习',
      'All saved vocabulary': '所有已保存词汇',
      'Dictionary+': '高级词典',
      'Recent activity': '最近活动', 'Clear history': '清除历史记录',
      'Close': '关闭', 'Saved Outputs': '已保存的输出',
      'Progress Dashboard': '进度仪表板', 'Mastery pathway': '掌握路径',
      'CEFR vocabulary progress': 'CEFR 词汇进度',
      'Backup & Recovery': '备份与恢复',
      'Generate backup JSON': '生成 JSON 备份',
      'Restore backup': '恢复备份',
      'Adaptive Vocabulary Drills': '自适应词汇练习',
      'Open Vocabulary Hub': '打开词汇中心',
      'Drill session complete': '练习已完成',
      'Start another 8-question session': '开始另一组 8 题练习',
      'Mixed': '混合', 'Meaning': '词义', 'Collocations': '词语搭配',
      'Check answer': '检查答案',
      'Adaptive Grammar Practice': '自适应语法练习',
      'Check': '检查', 'Hint': '提示',
      'Next adaptive item': '下一个自适应项目',
      'Saved grammar analyses': '已保存的语法分析',
      'Context Practice · Cloze': '语境练习 · 填空',
      'Choose': '选择', 'Type': '输入', 'Next sentence': '下一句',
      'Sentence production self-check': '句子产出自检',
      'Check my practice': '检查我的练习',
      'Get grammar & vocabulary feedback': '获取语法和词汇反馈',
      'Self-assess your sentence': '自我评估句子',
      'Sounds natural': '表达自然', 'Needs more work': '仍需改进',
      'Intelligent Vocabulary Network': '智能词汇网络',
      'Shared collocation hubs': '共同搭配中心',
      'Vocabulary sets': '词汇集合', 'Connected vocabulary': '关联词汇',
      'Your vocabulary nodes': '您的词汇节点',
      'Adaptive Coach': '自适应教练',
      'Your next step': '您的下一步',
      'Generate evidence-based learning plan': '生成基于证据的学习计划',
      'Retention forecast & review priority': '记忆保持预测与复习优先级',
      'Weak-point trends': '薄弱点趋势',
      'Practise this area': '练习此领域',
      'Confusable words': '易混淆词汇',
      'Journey': '学习旅程', 'Core': '核心',
      'Dictionary': '词典', 'Adaptive Drills': '自适应练习',
      'Grammar Lab': '语法实验室', 'Context Practice': '语境练习',
      'Word Network': '词汇网络', 'History': '历史记录', 'Backup': '备份',
    },
  };
}

/// A const-compatible Text replacement that translates NIRON-authored copy.
class NironText extends StatelessWidget {
  const NironText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) => Text(
    NironL10n.translate(context, data),
    style: style,
    strutStyle: strutStyle,
    textAlign: textAlign,
    textDirection: textDirection,
    locale: locale,
    softWrap: softWrap,
    overflow: overflow,
    textScaler: textScaler,
    maxLines: maxLines,
    semanticsLabel: semanticsLabel,
    textWidthBasis: textWidthBasis,
    textHeightBehavior: textHeightBehavior,
    selectionColor: selectionColor,
  );
}
