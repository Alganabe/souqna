import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  String? userName, userEmail, userCity;
  bool session = false;
  bool get loggedIn => session && userEmail != null;

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      userName = prefs.getString('souqna_name');
      userEmail = prefs.getString('souqna_email');
      userCity = prefs.getString('souqna_city');
      session = prefs.getBool('souqna_session') ?? false;
    });
  }

  // Local-trial password storage only: salted, iterated SHA-256.
  // Real accounts must use Firebase Auth; never store passwords server-side.
  String _legacyHash(String v) {
    var h = 5381;
    for (final c in v.codeUnits) { h = ((h << 5) + h + c) & 0x7fffffff; }
    return h.toString();
  }

  String _newSalt() {
    final r = Random.secure();
    return base64UrlEncode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  String _hash(String password, String salt) {
    var digest = sha256.convert(utf8.encode('$salt:$password'));
    for (var i = 0; i < 10000; i++) {
      digest = sha256.convert([...digest.bytes, ...utf8.encode(salt)]);
    }
    return digest.toString();
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<String?> _auth(String name, String email, String city,
      String password, bool signup) async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString('souqna_email');
    if (signup) {
      if (savedEmail != null && savedEmail == email) {
        return t('هذا البريد مسجل، سجّل دخولك', 'E-Mail bereits registriert, bitte anmelden');
      }
      await prefs.setString('souqna_name', name);
      await prefs.setString('souqna_email', email);
      await prefs.setString('souqna_city', city);
      final salt = _newSalt();
      await prefs.setString('souqna_salt', salt);
      await prefs.setString('souqna_pass', _hash(password, salt));
    } else {
      if (savedEmail == null) {
        return t('لا حساب بعد، أنشئ حساباً أولاً', 'Noch kein Konto, bitte zuerst registrieren');
      }
      final stored = prefs.getString('souqna_pass') ?? '';
      final salt = prefs.getString('souqna_salt');
      final ok = salt != null
          ? _constantTimeEquals(stored, _hash(password, salt))
          : _constantTimeEquals(stored, _legacyHash(password));
      if (savedEmail != email || !ok) {
        return t('البريد أو كلمة السر غير صحيحة', 'E-Mail oder Passwort falsch');
      }
      if (salt == null) {
        // Upgrade legacy weak hash on first successful login.
        final newSalt = _newSalt();
        await prefs.setString('souqna_salt', newSalt);
        await prefs.setString('souqna_pass', _hash(password, newSalt));
      }
    }
    await prefs.setBool('souqna_session', true);
    if (!mounted) return null;
    setState(() {
      userName = prefs.getString('souqna_name');
      userEmail = prefs.getString('souqna_email');
      userCity = prefs.getString('souqna_city');
      session = true;
    });
    return null;
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('souqna_session', false);
    if (mounted) setState(() => session = false);
  }

  Future<void> _deleteAccount() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in ['souqna_name','souqna_email','souqna_city','souqna_pass','souqna_salt','souqna_session']) {
      await prefs.remove(k);
    }
    if (mounted) {
      setState(() {
        userName = userEmail = userCity = null;
        session = false;
        listings.removeWhere((l) => l.mine);
      });
    }
  }

  void _openAuth(BuildContext context, {bool signup = false}) {
    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) =>
      _AuthPage(ar: ar, t: t, signup: signup, onAuth: _auth)));
  }

  Widget _loginGate(BuildContext context, String whatAr, String whatDe) {
    return Center(child: Padding(padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const CircleAvatar(radius: 42,
          backgroundColor: Color(0xFFE3E8FF),
          child: Icon(Icons.person, size: 48, color: Color(0xFF3B4FD8))),
        const SizedBox(height: 18),
        Text(t('سجّل دخولك أولاً', 'Bitte zuerst anmelden'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(t(whatAr, whatDe), textAlign: TextAlign.center),
        const SizedBox(height: 20),
        FilledButton(onPressed: () => _openAuth(context),
          child: Text(t('تسجيل الدخول', 'Anmelden'))),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: () => _openAuth(context, signup: true),
          child: Text(t('إنشاء حساب', 'Konto erstellen'))),
      ])));
  }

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
                if (!loggedIn) {
                  showDialog<void>(context: ctx, builder: (d) => AlertDialog(
                    title: Text(t('سجّل دخولك أولاً', 'Bitte zuerst anmelden')),
                    content: Text(t('تحتاج حساباً لمراسلة البائع.',
                                    'Zum Schreiben brauchst du ein Konto.')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d),
                        child: Text(t('إلغاء', 'Abbrechen'))),
                      FilledButton(onPressed: () {
                        Navigator.pop(d); _openAuth(ctx); },
                        child: Text(t('تسجيل الدخول', 'Anmelden'))),
                    ]));
                  return;
                }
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

  Widget _publish(BuildContext context) {
    if (!loggedIn) {
      return _loginGate(context, 'تحتاج حساباً لنشر إعلانك.',
        'Zum Veröffentlichen brauchst du ein Konto.');
    }
    return _PublishForm(
      ar: ar, t: t, sellerName: userName ?? t('أنا', 'Ich'),
      onAdd: (l) => setState(() { listings.insert(0, l); tab = 0; }),
      nextId: () => listings.length + 100);
  }

  Widget _chats(BuildContext context) {
    if (!loggedIn) {
      return _loginGate(context, 'تحتاج حساباً لمراسلة البائعين.',
        'Zum Schreiben brauchst du ein Konto.');
    }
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
              Expanded(child: TextField(controller: ctrl, maxLength: 1000,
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
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF3B4FD8), Color(0xFF8B5CF6), Color(0xFF38BDF8)]),
          borderRadius: BorderRadius.circular(24)),
        child: Column(children: [
          CircleAvatar(radius: 42, backgroundColor: Colors.white,
            child: loggedIn && (userName?.isNotEmpty ?? false)
              ? Text(userName!.characters.first.toUpperCase(),
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold,
                    color: Color(0xFF3B4FD8)))
              : const Icon(Icons.person, size: 48, color: Color(0xFF3B4FD8))),
          const SizedBox(height: 12),
          Text(loggedIn ? (userName ?? '') : t('زائر', 'Gast'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold,
              color: Colors.white)),
          if (loggedIn) ...[
            Text(userEmail ?? '', style: const TextStyle(color: Colors.white)),
            if ((userCity ?? '').isNotEmpty)
              Text('📍 ${userCity!}', style: const TextStyle(color: Colors.white)),
          ] else
            Text(t('أنشئ حسابك لتنشر وتراسل البائعين',
                   'Konto erstellen zum Verkaufen und Schreiben'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white)),
        ]),
      ),
      const SizedBox(height: 16),
      if (!loggedIn) ...[
        FilledButton.icon(icon: const Icon(Icons.login),
          onPressed: () => _openAuth(context),
          label: Text(t('تسجيل الدخول', 'Anmelden'))),
        const SizedBox(height: 10),
        OutlinedButton.icon(icon: const Icon(Icons.person_add),
          onPressed: () => _openAuth(context, signup: true),
          label: Text(t('إنشاء حساب', 'Konto erstellen'))),
        const SizedBox(height: 8),
        Text(t('الحساب محلي على هاتفك في النسخة التجريبية.',
               'Konto ist in der Testversion lokal auf deinem Handy.'),
          textAlign: TextAlign.center),
      ] else ...[
        Row(children: [
          _stat('${mine.length}', t('إعلاناتي', 'Anzeigen')),
          _stat('${favs.length}', t('المفضلة', 'Merkliste')),
          _stat('${chats.length}', t('محادثات', 'Chats')),
        ]),
        const SizedBox(height: 8),
        ListTile(leading: const Icon(Icons.edit),
          title: Text(t('تعديل الملف الشخصي', 'Profil bearbeiten')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _editProfile(context)),
        ListTile(leading: const Icon(Icons.favorite, color: Colors.red),
          title: Text(t('المفضلة', 'Merkliste')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => setState(() => tab = 1)),
        ListTile(leading: const Icon(Icons.chat),
          title: Text(t('المحادثات', 'Nachrichten')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => setState(() => tab = 3)),
      ],
      const SizedBox(height: 20),
      Text(t('إعلاناتي', 'Meine Anzeigen'),
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      if (mine.isEmpty)
        Padding(padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(t('لا إعلانات بعد — انشر من زر «انشر».',
                        'Noch keine Anzeigen – über „Anzeige“ erstellen.'))),
      for (final l in mine) _card(context, l),
      const Divider(height: 36),
      ListTile(leading: const Icon(Icons.language),
        title: Text(t('اللغة: العربية', 'Sprache: Deutsch')),
        trailing: Switch(value: !ar, onChanged: (v) => setState(() => ar = !v))),
      ListTile(leading: const Icon(Icons.shield_outlined),
        title: Text(t('نصائح الأمان', 'Sicherheitstipps')),
        onTap: () => showDialog<void>(context: context, builder: (d) => AlertDialog(
          title: Text(t('نصائح الأمان', 'Sicherheitstipps')),
          content: Text(t(
            'قابل البائع بمكان عام، افحص المنتج قبل الدفع، لا تحوّل مالاً مقدماً، واحذر الروابط الخارجية.',
            'Öffentlicher Treffpunkt, Ware vor Zahlung prüfen, kein Geld im Voraus, Vorsicht bei externen Links.')),
          actions: [FilledButton(onPressed: () => Navigator.pop(d),
            child: Text(t('تمام', 'OK')))]))),
      if (loggedIn) ...[
        const Divider(height: 36),
        ListTile(leading: const Icon(Icons.logout),
          title: Text(t('تسجيل الخروج', 'Abmelden')),
          onTap: () async {
            await _logout();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(t('تم تسجيل الخروج', 'Abgemeldet'))));
            }
          }),
        ListTile(leading: const Icon(Icons.delete_forever, color: Colors.red),
          title: Text(t('حذف الحساب المحلي', 'Lokales Konto löschen'),
            style: const TextStyle(color: Colors.red)),
          onTap: () => showDialog<void>(context: context, builder: (d) => AlertDialog(
            title: Text(t('حذف الحساب؟', 'Konto löschen?')),
            content: Text(t('سيُحذف حسابك المحلي وإعلاناتك من هذا الهاتف.',
                            'Lokales Konto und Anzeigen werden gelöscht.')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d),
                child: Text(t('إلغاء', 'Abbrechen'))),
              FilledButton(onPressed: () async {
                Navigator.pop(d); await _deleteAccount(); },
                child: Text(t('حذف', 'Löschen'))),
            ]))),
      ],
    ]);
  }

  Widget _stat(String n, String label) => Expanded(child: Card(
    child: Padding(padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(children: [
        Text(n, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(label),
      ]))));

  void _editProfile(BuildContext context) {
    final name = TextEditingController(text: userName ?? '');
    final city = TextEditingController(text: userCity ?? '');
    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) =>
      Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('تعديل الملف الشخصي', 'Profil bearbeiten'))),
          body: ListView(padding: const EdgeInsets.all(20), children: [
            Center(child: CircleAvatar(radius: 44,
              backgroundColor: const Color(0xFFE3E8FF),
              child: Text((userName?.isNotEmpty ?? false)
                  ? userName!.characters.first.toUpperCase() : '?',
                style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold,
                  color: Color(0xFF3B4FD8))))),
            const SizedBox(height: 8),
            Center(child: Text(t('الصورة تأتي مع النسخة الكاملة',
                                 'Foto kommt in der Vollversion'))),
            const SizedBox(height: 24),
            TextField(controller: name, decoration: InputDecoration(
              labelText: t('الاسم الكامل', 'Vollständiger Name'),
              prefixIcon: const Icon(Icons.person),
              border: const OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(controller: city, decoration: InputDecoration(
              labelText: t('المدينة', 'Stadt'),
              prefixIcon: const Icon(Icons.location_on),
              border: const OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(enabled: false,
              controller: TextEditingController(text: userEmail ?? ''),
              decoration: InputDecoration(
                labelText: t('البريد الإلكتروني', 'E-Mail'),
                prefixIcon: const Icon(Icons.email),
                border: const OutlineInputBorder())),
            const SizedBox(height: 24),
            FilledButton(onPressed: () async {
              if (name.text.trim().isEmpty) return;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('souqna_name', name.text.trim());
              await prefs.setString('souqna_city', city.text.trim());
              if (!mounted) return;
              setState(() {
                userName = name.text.trim();
                userCity = city.text.trim();
              });
              if (ctx.mounted) Navigator.pop(ctx);
            }, child: Text(t('حفظ', 'Speichern'))),
          ]),
        ))));
  }

}

class _PublishForm extends StatefulWidget {
  const _PublishForm({required this.ar, required this.t,
    required this.onAdd, required this.nextId, required this.sellerName});
  final bool ar;
  final String sellerName;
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
      TextField(controller: title, maxLength: 80, decoration: dec(t('العنوان','Titel'), Icons.title)),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: cat,
        decoration: dec(t('الفئة','Kategorie'), Icons.category),
        items: [for (final c in cats)
          DropdownMenuItem(value: c.key, child: Text(widget.ar ? c.ar : c.de))],
        onChanged: (v) => setState(() => cat = v!)),
      const SizedBox(height: 12),
      TextField(controller: price, maxLength: 9, keyboardType: TextInputType.number,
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
      TextField(controller: city, maxLength: 60, decoration: dec(t('المدينة','Stadt'), Icons.location_on)),
      const SizedBox(height: 12),
      TextField(controller: desc, maxLength: 2000, maxLines: 4,
        decoration: dec(t('الوصف','Beschreibung'), Icons.description)),
      const SizedBox(height: 18),
      FilledButton(onPressed: () {
        final parsedPrice = int.tryParse(price.text.trim());
        if (title.text.trim().length < 3 || city.text.trim().isEmpty ||
            parsedPrice == null || parsedPrice < 0 || parsedPrice > 10000000) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
            t('تحقق من العنوان والمدينة والسعر (0 إلى 10 ملايين)',
              'Titel, Stadt und Preis prüfen (0 bis 10 Mio.)'))));
          return;
        }
        final c = cats.firstWhere((e) => e.key == cat);
        widget.onAdd(Listing(
          id: widget.nextId(), titleAr: title.text.trim(), titleDe: title.text.trim(),
          price: parsedPrice, city: city.text.trim(),
          category: cat, condition: condition, seller: widget.sellerName,
          descAr: desc.text.trim(), descDe: desc.text.trim(),
          icon: c.icon, color: c.color, negotiable: negotiable, mine: true));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          t('نُشر إعلانك محلياً (تجريبي)','Anzeige lokal veröffentlicht (Test)'))));
      }, child: Text(t('نشر الإعلان','Anzeige veröffentlichen'))),
    ]);
  }
}

class _AuthPage extends StatefulWidget {
  const _AuthPage({required this.ar, required this.t,
    required this.signup, required this.onAuth});
  final bool ar;
  final String Function(String, String) t;
  final bool signup;
  final Future<String?> Function(String, String, String, String, bool) onAuth;
  @override State<_AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<_AuthPage> {
  late bool signup = widget.signup;
  bool showPass = false, showConfirm = false, busy = false;
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), email = TextEditingController(),
        city = TextEditingController(), pass = TextEditingController(),
        confirm = TextEditingController();

  @override void dispose() {
    name.dispose(); email.dispose(); city.dispose();
    pass.dispose(); confirm.dispose();
    super.dispose();
  }

  String t(String a, String d) => widget.t(a, d);

  InputDecoration dec(String label, IconData icon, {Widget? suffix}) =>
    InputDecoration(labelText: label, prefixIcon: Icon(icon),
      suffixIcon: suffix, border: const UnderlineInputBorder());

  Future<void> submit() async {
    if (!(form.currentState?.validate() ?? false)) return;
    setState(() => busy = true);
    final err = await widget.onAuth(name.text.trim(),
      email.text.trim().toLowerCase(), city.text.trim(), pass.text, signup);
    if (!mounted) return;
    setState(() => busy = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        signup ? t('تم إنشاء حسابك المحلي', 'Lokales Konto erstellt')
               : t('أهلاً بعودتك', 'Willkommen zurück'))));
    }
  }

  Widget social(String label, IconData icon) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.symmetric(vertical: 12)),
    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t('$label: معاينة، الربط الحقيقي يأتي مع قاعدة البيانات',
                      '$label: Vorschau, echte Anmeldung kommt mit der Datenbank')))),
    child: Icon(icon));

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _WavePainter())),
          SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
            Align(alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context))),
            const SizedBox(height: 10),
            AnimatedSwitcher(duration: const Duration(milliseconds: 350),
              child: Text(
                signup ? t('أنشئ\nحسابك الجديد', 'Create\nSomething New')
                       : t('أهلاً\nبعودتك', 'Welcome\nBack'),
                key: ValueKey(signup),
                style: const TextStyle(fontSize: 38, height: 1.15,
                  fontWeight: FontWeight.w300, color: Colors.white))),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: BoxDecoration(color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [BoxShadow(color: Colors.black26,
                  blurRadius: 24, offset: Offset(0, 10))]),
              child: Form(key: form, child: Column(children: [
                AnimatedSize(duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOut,
                  child: signup ? Column(children: [
                    TextFormField(controller: name,
                      decoration: dec(t('الاسم الكامل', 'Full name'), Icons.person),
                      validator: (v) => (v == null || v.trim().length < 2)
                        ? t('اكتب اسمك', 'Name eingeben') : null),
                    const SizedBox(height: 8),
                    TextFormField(controller: city,
                      decoration: dec(t('المدينة', 'Stadt'), Icons.location_on)),
                    const SizedBox(height: 8),
                  ]) : const SizedBox.shrink()),
                TextFormField(controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: dec(t('البريد الإلكتروني', 'Email'), Icons.email),
                  validator: (v) => (v == null || !v.contains('@') || !v.contains('.'))
                    ? t('بريد غير صحيح', 'Ungültige E-Mail') : null),
                const SizedBox(height: 8),
                TextFormField(controller: pass, obscureText: !showPass,
                  decoration: dec(t('كلمة السر', 'Password'), Icons.lock,
                    suffix: IconButton(
                      icon: Icon(showPass ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => showPass = !showPass))),
                  validator: (v) => (v == null ||
                          v.length < (signup ? 8 : 1) || v.length > 128)
                    ? t('8 أحرف على الأقل', 'Mindestens 8 Zeichen') : null),
                AnimatedSize(duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOut,
                  child: signup ? Column(children: [
                    const SizedBox(height: 8),
                    TextFormField(controller: confirm, obscureText: !showConfirm,
                      decoration: dec(t('تأكيد كلمة السر', 'Confirm password'),
                        Icons.verified_user,
                        suffix: IconButton(
                          icon: Icon(showConfirm
                            ? Icons.visibility_off : Icons.visibility),
                          onPressed: () =>
                            setState(() => showConfirm = !showConfirm))),
                      validator: (v) => v != pass.text
                        ? t('كلمتا السر غير متطابقتين', 'Passwörter stimmen nicht überein')
                        : null),
                  ]) : const SizedBox.shrink()),
                const SizedBox(height: 24),
                SizedBox(width: double.infinity, height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3B4FD8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14))),
                    onPressed: busy ? null : submit,
                    child: busy
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(color: Colors.white))
                      : Text(signup ? t('إنشاء حساب', 'Create account')
                                    : t('تسجيل الدخول', 'Log in'),
                          style: const TextStyle(fontSize: 17)))),
                const SizedBox(height: 18),
                Row(children: [
                  const Expanded(child: Divider()),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(t('أو تابع عبر', 'or continue with'))),
                  const Expanded(child: Divider()),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: social('Google', Icons.g_mobiledata)),
                  const SizedBox(width: 10),
                  Expanded(child: social('Facebook', Icons.facebook)),
                  const SizedBox(width: 10),
                  Expanded(child: social('Apple', Icons.apple)),
                ]),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => setState(() => signup = !signup),
                  child: Text(signup
                    ? t('عندك حساب؟ سجّل دخولك', 'Already have an account? Log in')
                    : t('ما عندك حساب؟ أنشئ حساباً', 'No account? Create one'))),
                Text(t('حساب محلي تجريبي على هاتفك، ليس حساباً حقيقياً بعد.',
                       'Lokales Testkonto auf deinem Handy, noch kein echtes Konto.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ])),
            ),
          ])),
        ]),
      ));
  }
}

class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFF2B3BD6), Color(0xFF6D5DF6), Color(0xFF38BDF8)],
    ).createShader(rect));
    void wave(Color color, double y, double amp) {
      final path = Path()..moveTo(0, y);
      path.quadraticBezierTo(size.width * .35, y - amp, size.width * .65, y);
      path.quadraticBezierTo(size.width * .9, y + amp, size.width, y - amp * .4);
      path.lineTo(size.width, 0); path.lineTo(0, 0); path.close();
      canvas.drawPath(path, Paint()..color = color);
    }
    wave(Colors.white.withValues(alpha: .14), size.height * .30, 70);
    wave(const Color(0xFFF0ABFC).withValues(alpha: .35), size.height * .24, 60);
    wave(Colors.white.withValues(alpha: .10), size.height * .38, 90);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
