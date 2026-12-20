import 'package:flutter/material.dart';

void main() => runApp(const SouqnaApp());

class Listing {
  Listing({required this.id, required this.titleAr, required this.titleDe,
    required this.price, required this.city, required this.category,
    required this.condition, required this.seller, required this.descAr,
    required this.descDe, required this.icon, required this.color,
    this.negotiable = true, this.mine = false});
  final int id; final String titleAr, titleDe, city, category, condition;
  final String seller, descAr, descDe; final int price;
  final IconData icon; final Color color; final bool negotiable, mine;
}

class Cat { const Cat(this.key, this.ar, this.de, this.icon, this.color);
  final String key, ar, de; final IconData icon; final Color color; }

const cats = <Cat>[
  Cat('cars','سيارات','Autos',Icons.directions_car,Colors.blue),
  Cat('electronics','إلكترونيات','Elektronik',Icons.phone_android,Colors.purple),
  Cat('furniture','أثاث','Möbel',Icons.chair,Colors.brown),
  Cat('clothes','ملابس','Kleidung',Icons.checkroom,Colors.pink),
  Cat('realestate','عقارات','Immobilien',Icons.home,Colors.teal),
  Cat('jobs','وظائف','Jobs',Icons.work,Colors.indigo),
  Cat('services','خدمات','Dienstleistungen',Icons.handyman,Colors.orange),
  Cat('animals','حيوانات','Tiere',Icons.pets,Colors.green),
  Cat('free','مجاني','Zu verschenken',Icons.card_giftcard,Colors.red),
];

class SouqnaApp extends StatefulWidget {
  const SouqnaApp({super.key});
  @override State<SouqnaApp> createState() => _SouqnaAppState();
}

class _SouqnaAppState extends State<SouqnaApp> {
  bool ar = true;
  int tab = 0;
  String query = '';
  String? catFilter;
  final favs = <int>{};
  final blocked = <String>{};
  final chats = <String, List<String>>{
    'أبو علي': ['مرحباً، هل ما زال متوفراً؟','نعم، متوفر.'],
    'Sara M.': ['Ist der Preis verhandelbar?'],
  };
  late final listings = <Listing>[
    Listing(id:1,titleAr:'آيفون 13 بحالة ممتازة',titleDe:'iPhone 13, sehr guter Zustand',price:320,city:'Düsseldorf',category:'electronics',condition:'used',seller:'أبو علي',descAr:'بطارية 89٪، مع العلبة والشاحن، بدون خدوش.',descDe:'Akku 89 %, mit Box und Ladegerät, ohne Kratzer.',icon:Icons.phone_iphone,color:Colors.purple),
    Listing(id:2,titleAr:'كنبة ثلاثية رمادية',titleDe:'Graues 3-Sitzer-Sofa',price:150,city:'Köln',category:'furniture',condition:'used',seller:'Sara M.',descAr:'مريحة ونظيفة، الاستلام من المنزل.',descDe:'Bequem und sauber, Abholung.',icon:Icons.weekend,color:Colors.brown),
    Listing(id:3,titleAr:'فولكس فاغن غولف 2018',titleDe:'VW Golf 2018',price:8900,city:'Essen',category:'cars',condition:'used',seller:'Auto Haus',descAr:'عداد 120 ألف، فحص جديد، أوتوماتيك.',descDe:'120.000 km, TÜV neu, Automatik.',icon:Icons.directions_car,color:Colors.blue),
    Listing(id:4,titleAr:'دراجة هوائية جديدة',titleDe:'Neues Fahrrad',price:210,city:'Dortmund',category:'electronics',condition:'new',seller:'Karim',descAr:'لم تُستخدم، مقاس 28، فرامل قرصية.',descDe:'Ungenutzt, 28 Zoll, Scheibenbremsen.',icon:Icons.directions_bike,color:Colors.green),
    Listing(id:5,titleAr:'شقة غرفتين للإيجار',titleDe:'2-Zimmer-Wohnung zu vermieten',price:750,city:'Düsseldorf',category:'realestate',condition:'used',seller:'Immobilien Plus',descAr:'قريبة من المحطة، طابق ثانٍ، شرفة.',descDe:'Bahnhofsnähe, 2. OG, Balkon.',icon:Icons.apartment,color:Colors.teal),
    Listing(id:6,titleAr:'جاكيت شتوي مقاس L',titleDe:'Winterjacke Größe L',price:35,city:'Bonn',category:'clothes',condition:'used',seller:'Lena',descAr:'دافئ جداً، لبس مرتين فقط.',descDe:'Sehr warm, nur zweimal getragen.',icon:Icons.checkroom,color:Colors.pink),
    Listing(id:7,titleAr:'طاولة طعام مجاناً',titleDe:'Esstisch zu verschenken',price:0,city:'Wuppertal',category:'free',condition:'used',seller:'Omar',descAr:'للاستلام اليوم، تحتاج سيارة نقل.',descDe:'Heute abholen, Transport nötig.',icon:Icons.table_restaurant,color:Colors.red,negotiable:false),
    Listing(id:8,titleAr:'قطط صغيرة للتبني',titleDe:'Kätzchen abzugeben',price:50,city:'Mönchengladbach',category:'animals',condition:'new',seller:'Tierfreunde',descAr:'عمرها 10 أسابيع، مطعّمة.',descDe:'10 Wochen alt, geimpft.',icon:Icons.pets,color:Colors.green),
    Listing(id:9,titleAr:'خدمة نقل أثاث',titleDe:'Möbeltransport-Service',price:60,city:'Düsseldorf',category:'services',condition:'new',seller:'نقل سريع',descAr:'نقل داخل المدينة مع مساعدين.',descDe:'Transport in der Stadt mit Helfern.',icon:Icons.local_shipping,color:Colors.orange),
    Listing(id:10,titleAr:'مطلوب عامل مستودع',titleDe:'Lagerarbeiter gesucht',price:2200,city:'Duisburg',category:'jobs',condition:'new',seller:'Logistik GmbH',descAr:'دوام كامل، راتب شهري، بداية فورية.',descDe:'Vollzeit, Monatsgehalt, sofortiger Start.',icon:Icons.warehouse,color:Colors.indigo,negotiable:false),
  ];

  String t(String a, String d) => ar ? a : d;
  String catName(String k) { final c = cats.firstWhere((e)=>e.key==k); return ar?c.ar:c.de; }

  List<Listing> get visible => listings.where((l) =>
    !blocked.contains(l.seller) &&
    (catFilter == null || l.category == catFilter) &&
    (query.isEmpty || l.titleAr.contains(query) ||
     l.titleDe.toLowerCase().contains(query.toLowerCase()) ||
     l.city.toLowerCase().contains(query.toLowerCase()))).toList();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'سوقنا',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF0E7A4F),
        useMaterial3: true),
      home: Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Builder(builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text(t('سوقنا','Souqna'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 24)),
            actions: [
              TextButton(onPressed: () => setState(() => ar = !ar),
                child: Text(ar ? 'Deutsch' : 'العربية',
                  style: const TextStyle(fontWeight: FontWeight.bold))),
            ],
          ),
          body: switch (tab) {
            0 => _home(context),
            1 => _favorites(context),
            2 => _publish(context),
            3 => _chats(context),
            _ => _profile(context),
          },
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              NavigationDestination(icon: const Icon(Icons.home), label: t('الرئيسية','Start')),
              NavigationDestination(icon: const Icon(Icons.favorite), label: t('المفضلة','Merkliste')),
              NavigationDestination(icon: const Icon(Icons.add_circle), label: t('انشر','Anzeige')),
              NavigationDestination(icon: const Icon(Icons.chat), label: t('المحادثات','Nachrichten')),
              NavigationDestination(icon: const Icon(Icons.person), label: t('حسابي','Meins')),
            ],
          ),
        )),
      ),
    );
  }

  Widget _home(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(12), children: [
      TextField(
        decoration: InputDecoration(
          hintText: t('ابحث عن منتج أو مدينة…','Produkt oder Stadt suchen…'),
          prefixIcon: const Icon(Icons.search),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
          filled: true),
        onChanged: (v) => setState(() => query = v),
      ),
      const SizedBox(height: 14),
      SizedBox(height: 96, child: ListView(scrollDirection: Axis.horizontal,
        children: [
          _catChip(null, t('الكل','Alle'), Icons.apps, Colors.grey),
          for (final c in cats) _catChip(c.key, ar?c.ar:c.de, c.icon, c.color),
        ])),
      const SizedBox(height: 8),
      Text(catFilter == null ? t('أحدث الإعلانات','Neueste Anzeigen') : catName(catFilter!),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      if (visible.isEmpty)
        Padding(padding: const EdgeInsets.all(32),
          child: Text(t('لا توجد نتائج','Keine Ergebnisse'), textAlign: TextAlign.center)),
      for (final l in visible) _card(context, l),
    ]);
  }

  Widget _catChip(String? key, String label, IconData icon, Color color) {
    final sel = catFilter == key;
    return Padding(padding: const EdgeInsetsDirectional.only(end: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => catFilter = key),
        child: Container(width: 76, padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: sel ? color.withValues(alpha: .22) : color.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sel ? color : Colors.transparent, width: 2)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 6),
            Text(label, textAlign: TextAlign.center, maxLines: 2,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ]))));
  }

  Widget _thumb(Listing l, double h) => Container(height: h, width: double.infinity,
    decoration: BoxDecoration(
      gradient: LinearGradient(colors: [l.color.withValues(alpha:.75), l.color.withValues(alpha:.35)]),
      borderRadius: BorderRadius.circular(14)),
    child: Icon(l.icon, size: h * .45, color: Colors.white));

  Widget _card(BuildContext context, Listing l) {
    return Card(margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(borderRadius: BorderRadius.circular(12),
        onTap: () => _detail(context, l),
        child: Padding(padding: const EdgeInsets.all(10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 110, child: _thumb(l, 92)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ar ? l.titleAr : l.titleDe,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(l.price == 0 ? t('مجاني','Zu verschenken') : '${l.price} €',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold,
                  color: Color(0xFF0E7A4F))),
              Text('${l.city} • ${catName(l.category)} • '
                '${l.condition == 'new' ? t('جديد','Neu') : t('مستعمل','Gebraucht')}'),
            ])),
            IconButton(
              icon: Icon(favs.contains(l.id) ? Icons.favorite : Icons.favorite_border,
                color: Colors.red),
              onPressed: () => setState(() =>
                favs.contains(l.id) ? favs.remove(l.id) : favs.add(l.id))),
          ]))));
  }

  void _detail(BuildContext context, Listing l) {
    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) =>
      Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(catName(l.category)), actions: [
            IconButton(icon: const Icon(Icons.flag_outlined),
              tooltip: t('إبلاغ','Melden'),
              onPressed: () => _report(ctx)),
          ]),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            _thumb(l, 240),
            const SizedBox(height: 8),
            Row(children: [
              for (var i = 0; i < 3; i++)
                Expanded(child: Padding(
                  padding: EdgeInsetsDirectional.only(end: i < 2 ? 8 : 0),
                  child: _thumb(l, 70))),
            ]),
            const SizedBox(height: 16),
            Text(ar ? l.titleAr : l.titleDe,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(l.price == 0 ? t('مجاني','Zu verschenken')
                : '${l.price} €${l.negotiable ? t('  (قابل للتفاوض)','  (VB)') : ''}',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold,
                color: Color(0xFF0E7A4F))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              Chip(avatar: const Icon(Icons.location_on, size: 18), label: Text(l.city)),
              Chip(label: Text(l.condition == 'new' ? t('جديد','Neu') : t('مستعمل','Gebraucht'))),
              Chip(label: Text(catName(l.category))),
            ]),
            const SizedBox(height: 16),
            Text(t('الوصف','Beschreibung'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(ar ? l.descAr : l.descDe, style: const TextStyle(fontSize: 16)),
            const Divider(height: 36),
            ListTile(contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(child: Text(l.seller.characters.first)),
              title: Text(l.seller),
              subtitle: Text(t('بائع • يرد عادة خلال يوم','Verkäufer • antwortet meist am selben Tag')),
              trailing: TextButton(
                onPressed: () => _block(ctx, l),
                child: Text(t('حظر','Blockieren')))),
            const SizedBox(height: 8),
            Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.amber.withValues(alpha:.18),
                borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.shield_outlined), const SizedBox(width: 8),
                Expanded(child: Text(t(
                  'نصيحة أمان: قابل البائع بمكان عام، افحص المنتج، ولا تدفع مقدماً خارج التطبيق.',
                  'Sicherheit: Treffen an öffentlichem Ort, Ware prüfen, nie im Voraus zahlen.'))),
              ])),
            const SizedBox(height: 18),
            FilledButton.icon(
              icon: const Icon(Icons.chat),
              label: Text(t('مراسلة البائع','Verkäufer anschreiben')),
              onPressed: () {
                Navigator.of(ctx).pop();
                setState(() { chats.putIfAbsent(l.seller, () => []); tab = 3; });
                _openChat(context, l.seller);
              }),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: Icon(favs.contains(l.id) ? Icons.favorite : Icons.favorite_border),
              label: Text(t('المفضلة','Merkliste')),
              onPressed: () => setState(() =>
                favs.contains(l.id) ? favs.remove(l.id) : favs.add(l.id))),
          ]),
        ))));
  }

  void _report(BuildContext ctx) {
    showDialog<void>(context: ctx, builder: (d) => AlertDialog(
      title: Text(t('إبلاغ عن الإعلان','Anzeige melden')),
      content: Text(t('سيتم إرسال بلاغك للمراجعة (تجريبي).',
                      'Ihre Meldung wird geprüft (Test).')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(t('إلغاء','Abbrechen'))),
        FilledButton(onPressed: () { Navigator.pop(d);
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Text(t('تم إرسال البلاغ','Meldung gesendet')))); },
          child: Text(t('إبلاغ','Melden'))),
      ]));
  }

  void _block(BuildContext ctx, Listing l) {
    showDialog<void>(context: ctx, builder: (d) => AlertDialog(
      title: Text(t('حظر ${l.seller}؟','${l.seller} blockieren?')),
      content: Text(t('لن ترى إعلاناته بعد الآن.','Sie sehen seine Anzeigen nicht mehr.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(t('إلغاء','Abbrechen'))),
        FilledButton(onPressed: () {
          setState(() => blocked.add(l.seller));
          Navigator.pop(d); Navigator.pop(ctx); },
          child: Text(t('حظر','Blockieren'))),
      ]));
  }

  Widget _favorites(BuildContext context) {
    final list = listings.where((l) => favs.contains(l.id)).toList();
    if (list.isEmpty) return Center(child: Text(
      t('المفضلة فارغة، اضغط القلب على أي إعلان','Merkliste leer – Herz antippen'),
      style: const TextStyle(fontSize: 16)));
    return ListView(padding: const EdgeInsets.all(12),
      children: [for (final l in list) _card(context, l)]);
  }

  Widget _publish(BuildContext context) => _PublishForm(
    ar: ar, t: t,
    onAdd: (l) => setState(() { listings.insert(0, l); tab = 0; }),
    nextId: () => listings.length + 100);

  Widget _chats(BuildContext context) {
    return ListView(children: [
      for (final e in chats.entries)
        ListTile(
          leading: CircleAvatar(child: Text(e.key.characters.first)),
          title: Text(e.key),
          subtitle: Text(e.value.isEmpty ? t('ابدأ المحادثة','Chat starten') : e.value.last,
            maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openChat(context, e.key)),
    ]);
  }

  void _openChat(BuildContext context, String seller) {
    final ctrl = TextEditingController();
    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) =>
      Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: StatefulBuilder(builder: (ctx, setLocal) => Scaffold(
          appBar: AppBar(title: Text(seller)),
          body: Column(children: [
            Container(width: double.infinity, padding: const EdgeInsets.all(10),
              color: Colors.amber.withValues(alpha:.18),
              child: Text(t('محادثة تجريبية محلية — لا تصل لبائع حقيقي بعد.',
                            'Lokaler Test-Chat – noch kein echter Verkäufer.'))),
            Expanded(child: ListView(padding: const EdgeInsets.all(12), children: [
              for (var i = 0; i < (chats[seller]?.length ?? 0); i++)
                Align(
                  alignment: i.isEven ? AlignmentDirectional.centerEnd
                                      : AlignmentDirectional.centerStart,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: i.isEven ? const Color(0xFF0E7A4F).withValues(alpha:.15)
                                      : Colors.grey.withValues(alpha:.15),
                      borderRadius: BorderRadius.circular(16)),
                    child: Text(chats[seller]![i]))),
            ])),
            Padding(padding: const EdgeInsets.all(10), child: Row(children: [
              Expanded(child: TextField(controller: ctrl,
                decoration: InputDecoration(
                  hintText: t('اكتب رسالة…','Nachricht schreiben…'),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24))))),
              const SizedBox(width: 8),
              FilledButton(onPressed: () {
                if (ctrl.text.trim().isEmpty) return;
                setState(() => chats[seller]!.add(ctrl.text.trim()));
                ctrl.clear(); setLocal(() {});
              }, child: Text(t('إرسال','Senden'))),
            ])),
          ]),
        )))));
  }

  Widget _profile(BuildContext context) {
    final mine = listings.where((l) => l.mine).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      const CircleAvatar(radius: 36, child: Icon(Icons.person, size: 40)),
      const SizedBox(height: 10),
      Text(t('زائر (نسخة تجريبية)','Gast (Testversion)'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      Text(t('تسجيل الدخول الحقيقي يأتي مع ربط قاعدة البيانات.',
             'Echte Anmeldung kommt mit der Datenbank.'),
        textAlign: TextAlign.center),
      const SizedBox(height: 16),
      FilledButton(onPressed: () => _loginPreview(context),
        child: Text(t('تسجيل الدخول (معاينة)','Anmelden (Vorschau)'))),
      const SizedBox(height: 20),
      Text(t('إعلاناتي','Meine Anzeigen'),
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      if (mine.isEmpty)
        Padding(padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(t('لا إعلانات بعد — انشر من زر «انشر».',
                        'Noch keine Anzeigen – über „Anzeige“ erstellen.'))),
      for (final l in mine) _card(context, l),
      const Divider(height: 36),
      ListTile(leading: const Icon(Icons.language),
        title: Text(t('اللغة: العربية','Sprache: Deutsch')),
        trailing: Switch(value: !ar, onChanged: (v) => setState(() => ar = !v))),
      ListTile(leading: const Icon(Icons.shield_outlined),
        title: Text(t('نصائح الأمان','Sicherheitstipps')),
        onTap: () => showDialog<void>(context: context, builder: (d) => AlertDialog(
          title: Text(t('نصائح الأمان','Sicherheitstipps')),
          content: Text(t(
            'قابل البائع بمكان عام، افحص المنتج قبل الدفع، لا تحوّل مالاً مقدماً، واحذر الروابط الخارجية.',
            'Öffentlicher Treffpunkt, Ware vor Zahlung prüfen, kein Geld im Voraus, Vorsicht bei externen Links.')),
          actions: [FilledButton(onPressed: () => Navigator.pop(d),
            child: Text(t('تمام','OK')))]))),
    ]);
  }

  void _loginPreview(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) =>
      Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('تسجيل الدخول','Anmelden'))),
          body: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
            Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.amber.withValues(alpha:.18),
                borderRadius: BorderRadius.circular(12)),
              child: Text(t('معاينة فقط — الحسابات الحقيقية تحتاج ربط قاعدة بيانات.',
                            'Nur Vorschau – echte Konten brauchen eine Datenbank.'))),
            const SizedBox(height: 20),
            TextField(decoration: InputDecoration(
              labelText: t('البريد الإلكتروني','E-Mail'),
              prefixIcon: const Icon(Icons.email),
              border: const OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(obscureText: true, decoration: InputDecoration(
              labelText: t('كلمة السر','Passwort'),
              prefixIcon: const Icon(Icons.lock),
              border: const OutlineInputBorder())),
            const SizedBox(height: 20),
            FilledButton(onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
                t('معاينة: لم يتم تسجيل دخول حقيقي','Vorschau: keine echte Anmeldung'))));
            }, child: Text(t('دخول','Anmelden'))),
          ])),
        ))));
  }
}

class _PublishForm extends StatefulWidget {
  const _PublishForm({required this.ar, required this.t,
    required this.onAdd, required this.nextId});
  final bool ar;
  final String Function(String, String) t;
  final void Function(Listing) onAdd;
  final int Function() nextId;
  @override State<_PublishForm> createState() => _PublishFormState();
}

class _PublishFormState extends State<_PublishForm> {
  final title = TextEditingController(), price = TextEditingController(),
        desc = TextEditingController(), city = TextEditingController();
  String cat = 'electronics', condition = 'used';
  bool negotiable = true;
  @override void dispose() {
    title.dispose(); price.dispose(); desc.dispose(); city.dispose();
    super.dispose();
  }
  @override Widget build(BuildContext context) {
    final t = widget.t;
    InputDecoration dec(String label, IconData icon) => InputDecoration(
      labelText: label, prefixIcon: Icon(icon), border: const OutlineInputBorder());
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(t('انشر إعلانك','Anzeige erstellen'),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 14),
      InkWell(onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(t('اختيار الصور يأتي مع النسخة الكاملة',
                          'Fotoauswahl kommt in der Vollversion')))),
        child: Container(height: 120,
          decoration: BoxDecoration(color: Colors.grey.withValues(alpha:.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.add_a_photo, size: 36),
            Text(t('أضف صوراً','Fotos hinzufügen')),
          ]))),
      const SizedBox(height: 14),
      TextField(controller: title, decoration: dec(t('العنوان','Titel'), Icons.title)),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: cat,
        decoration: dec(t('الفئة','Kategorie'), Icons.category),
        items: [for (final c in cats)
          DropdownMenuItem(value: c.key, child: Text(widget.ar ? c.ar : c.de))],
        onChanged: (v) => setState(() => cat = v!)),
      const SizedBox(height: 12),
      TextField(controller: price, keyboardType: TextInputType.number,
        decoration: dec(t('السعر باليورو (0 = مجاني)','Preis in Euro (0 = gratis)'), Icons.euro)),
      SwitchListTile(title: Text(t('قابل للتفاوض','Verhandelbar (VB)')),
        value: negotiable, onChanged: (v) => setState(() => negotiable = v)),
      Row(children: [
        Expanded(child: ChoiceChip(label: Text(t('مستعمل','Gebraucht')),
          selected: condition == 'used',
          onSelected: (_) => setState(() => condition = 'used'))),
        const SizedBox(width: 10),
        Expanded(child: ChoiceChip(label: Text(t('جديد','Neu')),
          selected: condition == 'new',
          onSelected: (_) => setState(() => condition = 'new'))),
      ]),
      const SizedBox(height: 12),
      TextField(controller: city, decoration: dec(t('المدينة','Stadt'), Icons.location_on)),
      const SizedBox(height: 12),
      TextField(controller: desc, maxLines: 4,
        decoration: dec(t('الوصف','Beschreibung'), Icons.description)),
      const SizedBox(height: 18),
      FilledButton(onPressed: () {
        if (title.text.trim().isEmpty || city.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
            t('املأ العنوان والمدينة','Bitte Titel und Stadt ausfüllen'))));
          return;
        }
        final c = cats.firstWhere((e) => e.key == cat);
        widget.onAdd(Listing(
          id: widget.nextId(), titleAr: title.text.trim(), titleDe: title.text.trim(),
          price: int.tryParse(price.text.trim()) ?? 0, city: city.text.trim(),
          category: cat, condition: condition, seller: t('أنا','Ich'),
          descAr: desc.text.trim(), descDe: desc.text.trim(),
          icon: c.icon, color: c.color, negotiable: negotiable, mine: true));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          t('نُشر إعلانك محلياً (تجريبي)','Anzeige lokal veröffentlicht (Test)'))));
      }, child: Text(t('نشر الإعلان','Anzeige veröffentlichen'))),
    ]);
  }
}
