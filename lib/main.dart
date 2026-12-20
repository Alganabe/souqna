import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'countries.dart';

// Facebook login code is kept, but the button stays hidden until the
// Firebase Facebook provider (App Secret) + Meta client token are configured,
// so group-launch users never hit a broken button. Flip to true when ready.
const facebookLoginEnabled = false;
const facebookAppId = '1845157333406592';
// Google web/server client ID from Firebase console (Authentication > Google
// > Web SDK configuration). Empty = initialize without it; Android then
// relies on SHA-1 fingerprint registered in Firebase project settings.
const googleServerClientId =
    '122988780723-bkaie796cmv8bhsl4p18dg589v6230sq.apps.googleusercontent.com';

// Moderation: banned words blocked in listing title/description.
// Arabic entries match as substrings after normalization; Latin entries
// match whole words (prefix match for stems ending in '*').
const bannedWords = <String>[
  // Arabic: porn / sexual / prostitution / profanity / drugs
  'اباحي', 'اباحية', 'بورنو', 'سكس', 'جنسي', 'جنسية', 'عاري', 'عارية',
  'دعارة', 'عاهرة', 'قحبة', 'شرموطة', 'نيك', 'مخدرات', 'حشيش',
  'كوكايين', 'هيروين', 'ترامادول',
  // English / German
  'porn*', 'sex', 'nude*', 'erotic*', 'erotik*', 'escort', 'prostitut*',
  'fuck*', 'bitch', 'hurensohn', 'schlampe', 'ficken', 'nackt*',
  'kokain', 'heroin',
];

String _normalizeForFilter(String input) {
  var out = input.toLowerCase();
  const map = {
    'إ': 'ا', 'أ': 'ا', 'آ': 'ا', 'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي',
    'ـ': '',
  };
  map.forEach((k, v) => out = out.replaceAll(k, v));
  // Strip Arabic diacritics.
  out = out.replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '');
  return out;
}

/// True when [text] contains a banned word (title/description filter).
bool containsBannedWord(String text) {
  final norm = _normalizeForFilter(text);
  for (final raw in bannedWords) {
    final w = _normalizeForFilter(raw);
    final isLatin = RegExp(r'^[a-z]').hasMatch(w);
    if (!isLatin) {
      if (norm.contains(w)) return true;
    } else if (w.endsWith('*')) {
      final stem = w.substring(0, w.length - 1);
      if (RegExp('(^|[^a-z])$stem').hasMatch(norm)) return true;
    } else {
      if (RegExp('(^|[^a-z])$w([^a-z]|\$)').hasMatch(norm)) return true;
    }
  }
  return false;
}

final _localNotifications = FlutterLocalNotificationsPlugin();
bool _notifReady = false;
Future<void> initLocalNotifications() async {
  if (_notifReady) return;
  try {
    await _localNotifications.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    _notifReady = true;
  } catch (_) {}
}

Future<void> showLocalNotification(String title, String body) async {
  await initLocalNotifications();
  try {
    await _localNotifications.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        const NotificationDetails(
            android: AndroidNotificationDetails('souqna_chat', 'رسائل سوقنا',
                channelDescription: 'إشعارات رسائل سوقنا',
                importance: Importance.high,
                priority: Priority.high,
                icon: '@mipmap/ic_launcher')));
  } catch (_) {}
}

@pragma('vm:entry-point')
Future<void> _fcmBackground(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  final n = message.notification;
  await showLocalNotification(n?.title ?? 'سوقنا',
      n?.body ?? message.data['body'] ?? 'عندك رسالة جديدة');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var ready = false;
  try {
    await Firebase.initializeApp(
      // Firebase client config: apiKey/appId are public app identifiers,
      // not secrets (they ship inside every APK). Real security comes
      // from Firestore/Auth rules + API-key restrictions in Google Cloud
      // (restrict key to package com.alganabe.souqna + signing SHA-1).
      // Never put service-account keys or server secrets here.
      options: const FirebaseOptions(
        apiKey: 'AIzaSyBPOvKkW9BXIPfDb1vaZbuOJ4KXs_F98Yk',
        authDomain: 'souqna-c55d2.firebaseapp.com',
        projectId: 'souqna-c55d2',
        storageBucket: 'souqna-c55d2.firebasestorage.app',
        messagingSenderId: '122988780723',
        appId: '1:122988780723:android:cd3fbcb6fdde52486864c6',
      ),
    );
    ready = true;
  } catch (_) {
    ready = false; // offline/demo fallback, app still opens
  }
  if (ready) {
    FirebaseMessaging.onBackgroundMessage(_fcmBackground);
    await initLocalNotifications();
  }
  runApp(SouqnaApp(firebaseReady: ready));
}

class Listing {
  Listing(
      {required this.id,
      required this.titleAr,
      required this.titleDe,
      required this.price,
      required this.city,
      required this.category,
      required this.condition,
      required this.seller,
      required this.descAr,
      required this.descDe,
      required this.icon,
      required this.color,
      this.negotiable = true,
      this.ownerId = '',
      this.demo = false,
      this.payment = 'cash',
      this.photoPath,
      this.imageUrl,
      this.createdAtMs = 0,
      this.currency = 'EUR',
      this.country = '',
      this.sellerPhotoUrl,
      this.photoPaths = const [],
      this.imageUrls = const [],
      this.status = 'active',
      this.reportCount = 0});
  final String id;
  final String titleAr, titleDe, city, category, condition;
  final String seller, descAr, descDe, ownerId;
  final int price;
  final IconData icon;
  final Color color;
  final bool negotiable, demo;
  final String payment;
  final String? photoPath;
  final String? imageUrl;
  final int createdAtMs;
  final String currency, country;
  final String? sellerPhotoUrl;
  final List<String> photoPaths, imageUrls;
  final String status;
  final int reportCount;
  List<String> get images => imageUrls.isNotEmpty
      ? imageUrls
      : (imageUrl != null && imageUrl!.isNotEmpty ? [imageUrl!] : const []);
  List<String> get localPhotos => photoPaths.isNotEmpty
      ? photoPaths
      : (photoPath != null ? [photoPath!] : const []);
}

class Cat {
  const Cat(this.key, this.ar, this.de, this.icon, this.color);
  final String key, ar, de;
  final IconData icon;
  final Color color;
}

const cats = <Cat>[
  Cat('cars', 'سيارات', 'Autos', Icons.directions_car, Colors.blue),
  Cat('electronics', 'إلكترونيات', 'Elektronik', Icons.phone_android,
      Colors.purple),
  Cat('furniture', 'أثاث', 'Möbel', Icons.chair, Colors.brown),
  Cat('clothes', 'ملابس', 'Kleidung', Icons.checkroom, Colors.pink),
  Cat('realestate', 'عقارات', 'Immobilien', Icons.home, Colors.teal),
  Cat('jobs', 'وظائف', 'Jobs', Icons.work, Colors.indigo),
  Cat('services', 'خدمات', 'Dienstleistungen', Icons.handyman, Colors.orange),
  Cat('animals', 'حيوانات', 'Tiere', Icons.pets, Colors.green),
  Cat('free', 'مجاني', 'Zu verschenken', Icons.card_giftcard, Colors.red),
];

class SouqnaApp extends StatefulWidget {
  const SouqnaApp({super.key, this.firebaseReady = false});
  final bool firebaseReady;
  @override
  State<SouqnaApp> createState() => _SouqnaAppState();
}

class _SouqnaAppState extends State<SouqnaApp> {
  bool ar = true;
  int tab = 0;
  String query = '';
  String? catFilter;
  String sortBy = 'newest';
  String? condFilter;
  final favs = <String>{};
  final blocked = <String>{};
  final localListings = <Listing>[];
  List<Listing> remoteListings = [];
  bool remoteLoaded = false;
  int listingsLimit = 20;
  bool remoteError = false;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> chatDocs = [];
  User? fbUser;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _listingsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _favSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _chatsSub;
  final demoListings = <Listing>[
    Listing(
        id: 'demo1',
        demo: true,
        titleAr: 'آيفون 13 بحالة ممتازة',
        titleDe: 'iPhone 13, sehr guter Zustand',
        price: 320,
        city: 'Düsseldorf',
        category: 'electronics',
        condition: 'used',
        seller: 'أبو علي',
        descAr: 'بطارية 89٪، مع العلبة والشاحن، بدون خدوش.',
        descDe: 'Akku 89 %, mit Box und Ladegerät, ohne Kratzer.',
        icon: Icons.phone_iphone,
        color: Colors.purple),
    Listing(
        id: 'demo2',
        demo: true,
        titleAr: 'كنبة ثلاثية رمادية',
        titleDe: 'Graues 3-Sitzer-Sofa',
        price: 150,
        city: 'Köln',
        category: 'furniture',
        condition: 'used',
        seller: 'Sara M.',
        descAr: 'مريحة ونظيفة، الاستلام من المنزل.',
        descDe: 'Bequem und sauber, Abholung.',
        icon: Icons.weekend,
        color: Colors.brown),
    Listing(
        id: 'demo3',
        demo: true,
        titleAr: 'فولكس فاغن غولف 2018',
        titleDe: 'VW Golf 2018',
        price: 8900,
        city: 'Essen',
        category: 'cars',
        condition: 'used',
        seller: 'Auto Haus',
        descAr: 'عداد 120 ألف، فحص جديد، أوتوماتيك.',
        descDe: '120.000 km, TÜV neu, Automatik.',
        icon: Icons.directions_car,
        color: Colors.blue),
    Listing(
        id: 'demo4',
        demo: true,
        titleAr: 'دراجة هوائية جديدة',
        titleDe: 'Neues Fahrrad',
        price: 210,
        city: 'Dortmund',
        category: 'electronics',
        condition: 'new',
        seller: 'Karim',
        descAr: 'لم تُستخدم، مقاس 28، فرامل قرصية.',
        descDe: 'Ungenutzt, 28 Zoll, Scheibenbremsen.',
        icon: Icons.directions_bike,
        color: Colors.green),
    Listing(
        id: 'demo5',
        demo: true,
        titleAr: 'شقة غرفتين للإيجار',
        titleDe: '2-Zimmer-Wohnung zu vermieten',
        price: 750,
        city: 'Düsseldorf',
        category: 'realestate',
        condition: 'used',
        seller: 'Immobilien Plus',
        descAr: 'قريبة من المحطة، طابق ثانٍ، شرفة.',
        descDe: 'Bahnhofsnähe, 2. OG, Balkon.',
        icon: Icons.apartment,
        color: Colors.teal),
    Listing(
        id: 'demo6',
        demo: true,
        titleAr: 'جاكيت شتوي مقاس L',
        titleDe: 'Winterjacke Größe L',
        price: 35,
        city: 'Bonn',
        category: 'clothes',
        condition: 'used',
        seller: 'Lena',
        descAr: 'دافئ جداً، لبس مرتين فقط.',
        descDe: 'Sehr warm, nur zweimal getragen.',
        icon: Icons.checkroom,
        color: Colors.pink),
    Listing(
        id: 'demo7',
        demo: true,
        titleAr: 'طاولة طعام مجاناً',
        titleDe: 'Esstisch zu verschenken',
        price: 0,
        city: 'Wuppertal',
        category: 'free',
        condition: 'used',
        seller: 'Omar',
        descAr: 'للاستلام اليوم، تحتاج سيارة نقل.',
        descDe: 'Heute abholen, Transport nötig.',
        icon: Icons.table_restaurant,
        color: Colors.red,
        negotiable: false),
    Listing(
        id: 'demo8',
        demo: true,
        titleAr: 'قطط صغيرة للتبني',
        titleDe: 'Kätzchen abzugeben',
        price: 50,
        city: 'Mönchengladbach',
        category: 'animals',
        condition: 'new',
        seller: 'Tierfreunde',
        descAr: 'عمرها 10 أسابيع، مطعّمة.',
        descDe: '10 Wochen alt, geimpft.',
        icon: Icons.pets,
        color: Colors.green),
    Listing(
        id: 'demo9',
        demo: true,
        titleAr: 'خدمة نقل أثاث',
        titleDe: 'Möbeltransport-Service',
        price: 60,
        city: 'Düsseldorf',
        category: 'services',
        condition: 'new',
        seller: 'نقل سريع',
        descAr: 'نقل داخل المدينة مع مساعدين.',
        descDe: 'Transport in der Stadt mit Helfern.',
        icon: Icons.local_shipping,
        color: Colors.orange),
    Listing(
        id: 'demo10',
        demo: true,
        titleAr: 'مطلوب عامل مستودع',
        titleDe: 'Lagerarbeiter gesucht',
        price: 2200,
        city: 'Duisburg',
        category: 'jobs',
        condition: 'new',
        seller: 'Logistik GmbH',
        descAr: 'دوام كامل، راتب شهري، بداية فورية.',
        descDe: 'Vollzeit, Monatsgehalt, sofortiger Start.',
        icon: Icons.warehouse,
        color: Colors.indigo,
        negotiable: false),
  ];

  String? userName, userEmail, userCity, userPhotoUrl;
  ThemeMode themeMode = ThemeMode.system;
  bool notificationsOn = true;
  final _chatSeen = <String, String>{};
  bool _chatsPrimed = false;
  StreamSubscription<RemoteMessage>? _fcmSub;
  StreamSubscription<String>? _fcmTokenSub;
  String userCountry = 'DE';
  bool isFounder = false;
  static const founderEmail = 'ali.algnabe20000@gmail.com';
  String aboutText = '';
  List<({String label, String url})> contactLinks = const [
    (
      label: 'Facebook',
      url: 'https://www.facebook.com/share/1ADaKMRJTH/'
    ),
  ];
  static const defaultAboutAr =
      'سوقنا تطبيق بيع وشراء بسيط وآمن: انشر إعلانك بالصور، تصفح إعلانات الناس حسب البلد والعملة، وراسل البائع مباشرة داخل التطبيق. الدفع كاش عند الاستلام أو بالاتفاق بين الطرفين.';
  static const defaultAboutDe =
      'Souqna ist eine einfache, sichere Kauf- und Verkaufs-App: Anzeige mit Fotos erstellen, Anzeigen nach Land und Währung durchsuchen und Verkäufer direkt in der App anschreiben.';
  String get userCurrency => countryByCode(userCountry).currency;
  bool get loggedIn => widget.firebaseReady && fbUser != null;
  String get uid => fbUser?.uid ?? '';
  List<Listing> get listings => [
        ...localListings,
        ...(remoteLoaded && remoteListings.isNotEmpty
            ? remoteListings
            : demoListings),
      ];
  bool get showingDemo => !(remoteLoaded && remoteListings.isNotEmpty);
  bool _isMine(Listing l) => loggedIn && l.ownerId == uid;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    if (widget.firebaseReady) _listenFirebase();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _listingsSub?.cancel();
    _favSub?.cancel();
    _chatsSub?.cancel();
    _fcmSub?.cancel();
    _fcmTokenSub?.cancel();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      themeMode = switch (prefs.getString('theme_mode')) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      notificationsOn = prefs.getBool('notifications_on') ?? true;
    });
  }

  Future<void> _setTheme(ThemeMode mode) async {
    setState(() => themeMode = mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', mode.name);
  }

  Future<void> _setNotifications(bool on) async {
    setState(() => notificationsOn = on);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_on', on);
    if (on) await _setupNotifications();
  }

  Future<void> _setupNotifications() async {
    if (!widget.firebaseReady || !notificationsOn) return;
    try {
      await FirebaseMessaging.instance
          .requestPermission(alert: true, badge: true, sound: true);
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && loggedIn) await _saveFcmToken(token);
      _fcmTokenSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((tok) {
        if (loggedIn) _saveFcmToken(tok);
      });
      _fcmSub ??= FirebaseMessaging.onMessage.listen((m) {
        if (!notificationsOn) return;
        final n = m.notification;
        showLocalNotification(
            n?.title ?? t('سوقنا', 'Souqna'),
            n?.body ??
                m.data['body'] ??
                t('عندك رسالة جديدة', 'Neue Nachricht'));
      });
    } catch (_) {}
  }

  Future<void> _saveFcmToken(String token) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({'fcmToken': token}, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _loadAppConfig() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('config')
          .doc('app')
          .get();
      final d = doc.data();
      if (!mounted || d == null) return;
      final links = ((d['contacts'] as List?) ?? const [])
          .whereType<Map>()
          .map((m) => (
                label: (m['label'] as String?) ?? '',
                url: (m['url'] as String?) ?? ''
              ))
          .where((e) => e.label.isNotEmpty && e.url.isNotEmpty)
          .toList();
      setState(() {
        aboutText = (d['about'] as String?) ?? '';
        if (links.isNotEmpty) contactLinks = links;
      });
    } catch (_) {}
  }

  void _listenFirebase() {
    _loadAppConfig();
    _listingsSub = FirebaseFirestore.instance
        .collection('listings')
        .where('status', isEqualTo: 'active')
        .limit(listingsLimit)
        .snapshots()
        .listen((snap) {
      final items = snap.docs.map(_listingFromDoc).toList();
      if (!mounted) return;
      setState(() {
        remoteListings = items;
        remoteLoaded = true;
        remoteError = false;
      });
    }, onError: (_) {
      if (mounted) {
        setState(() {
          remoteLoaded = true;
          remoteError = true;
        });
      }
    });
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;
      setState(() {
        fbUser = user;
        userEmail = user?.email;
        if (user == null) {
          userName = userCity = userPhotoUrl = null;
          _chatsPrimed = false;
          _chatSeen.clear();
          userCountry = 'DE';
          favs.clear();
          chatDocs = [];
        }
      });
      _favSub?.cancel();
      _chatsSub?.cancel();
      isFounder =
          user?.email?.trim().toLowerCase() == founderEmail;
      if (user != null) {
        user.getIdTokenResult().then((r) {
          if (mounted) {
            setState(() => isFounder = isFounder ||
                r.claims?['admin'] == true ||
                (r.claims?['email'] as String?)?.trim().toLowerCase() ==
                    founderEmail);
          }
        }).catchError((_) {});
        _loadProfile(user);
        _setupNotifications();
        _favSub = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('favorites')
            .snapshots()
            .listen((snap) {
          if (mounted) {
            setState(() {
              favs
                ..clear()
                ..addAll(snap.docs.map((d) => d.id));
            });
          }
        }, onError: (_) {});
        _chatsPrimed = false;
        _chatSeen.clear();
        _chatsSub = FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: user.uid)
            .limit(50)
            .snapshots()
            .listen((snap) {
          if (!mounted) return;
          // Local notification for a new incoming message while app is
          // open/background (stream stays alive). First snapshot primes.
          for (final doc in snap.docs) {
            final d = doc.data();
            final stamp = '${d['lastMessage'] ?? ''}|'
                '${(d['updatedAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0}';
            final prev = _chatSeen[doc.id];
            _chatSeen[doc.id] = stamp;
            if (_chatsPrimed &&
                notificationsOn &&
                prev != null &&
                prev != stamp &&
                d['lastSenderId'] != null &&
                d['lastSenderId'] != user.uid &&
                (d['lastMessage'] as String? ?? '').isNotEmpty) {
              final other = d['sellerId'] == user.uid
                  ? (d['buyerName'] as String? ?? 'Souqna')
                  : (d['sellerName'] as String? ?? 'Souqna');
              showLocalNotification(other, d['lastMessage'] as String);
            }
          }
          _chatsPrimed = true;
          setState(() => chatDocs = snap.docs);
        }, onError: (_) {});
      }
    });
  }

  void _loadMoreListings() {
    setState(() => listingsLimit += 20);
    _listingsSub?.cancel();
    _listingsSub = FirebaseFirestore.instance
        .collection('listings')
        .where('status', isEqualTo: 'active')
        .limit(listingsLimit)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      setState(() {
        remoteListings = snap.docs.map(_listingFromDoc).toList();
        remoteLoaded = true;
        remoteError = false;
      });
    }, onError: (_) {
      if (mounted) setState(() => remoteError = true);
    });
  }

  Listing _listingFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final catKey = (d['category'] as String?) ?? 'electronics';
    final cat = cats.firstWhere((c) => c.key == catKey, orElse: () => cats[1]);
    final title = (d['title'] as String?) ?? '';
    final desc = (d['description'] as String?) ?? '';
    return Listing(
      id: doc.id,
      titleAr: title,
      titleDe: title,
      price: (d['price'] as num?)?.round() ?? 0,
      city: (d['city'] as String?) ?? '',
      category: catKey,
      condition: (d['condition'] as String?) ?? 'used',
      seller: (d['sellerName'] as String?) ?? 'Souqna',
      descAr: desc,
      descDe: desc,
      icon: cat.icon,
      color: cat.color,
      negotiable: (d['negotiable'] as bool?) ?? true,
      ownerId: (d['ownerId'] as String?) ?? '',
      payment: (d['payment'] as String?) ?? 'cash',
      imageUrl: d['imageUrl'] as String?,
      imageUrls: ((d['imageUrls'] as List?) ?? const [])
          .whereType<String>()
          .take(8)
          .toList(),
      currency: (d['currency'] as String?) ?? 'EUR',
      sellerPhotoUrl: d['sellerPhotoUrl'] as String?,
      country: (d['country'] as String?) ?? '',
      status: (d['status'] as String?) ?? 'active',
      reportCount: (d['reportCount'] as num?)?.toInt() ?? 0,
      createdAtMs: (d['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0,
    );
  }

  Future<void> _loadProfile(User user) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!mounted) return;
      final d = doc.data();
      setState(() {
        userName = (d?['name'] as String?) ?? user.displayName;
        userCity = d?['city'] as String?;
        userCountry = (d?['country'] as String?) ?? 'DE';
        userPhotoUrl = (d?['photoUrl'] as String?) ?? user.photoURL;
        userEmail = user.email;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          userName = user.displayName;
          userEmail = user.email;
          userPhotoUrl = user.photoURL;
        });
      }
    }
  }

  String _authError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return t('هذا البريد مسجل، سجّل دخولك',
            'E-Mail bereits registriert, bitte anmelden');
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return t(
            'البريد أو كلمة السر غير صحيحة', 'E-Mail oder Passwort falsch');
      case 'weak-password':
        return t('كلمة السر ضعيفة، 8 أحرف على الأقل',
            'Passwort zu schwach, mind. 8 Zeichen');
      case 'network-request-failed':
        return t('لا اتصال بالإنترنت، حاول لاحقاً',
            'Keine Internetverbindung, später erneut versuchen');
      default:
        return t('صار خطأ، حاول مرة ثانية', 'Fehler, bitte erneut versuchen');
    }
  }

  Future<String?> _auth(String name, String email, String city, String password,
      bool signup) async {
    if (!widget.firebaseReady) {
      return t('الخدمة غير متصلة حالياً، تحقق من الإنترنت',
          'Dienst nicht verbunden, Internet prüfen');
    }
    try {
      if (signup) {
        final cred = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        await cred.user?.updateDisplayName(name);
        try {
          await cred.user?.sendEmailVerification();
        } catch (_) {}
        await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .set({
          'name': name,
          'email': email,
          'city': city,
          'createdAt': FieldValue.serverTimestamp(),
        });
        if (mounted) {
          setState(() {
            userName = name;
            userCity = city;
            userEmail = email;
          });
        }
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    } catch (_) {
      return t('صار خطأ، تحقق من الإنترنت وحاول ثانية',
          'Fehler, Internet prüfen und erneut versuchen');
    }
  }

  Future<String?> _googleAuth() async {
    if (!widget.firebaseReady) {
      return t('الخدمة غير متصلة حالياً', 'Dienst nicht verbunden');
    }
    try {
      await GoogleSignIn.instance.initialize(
          serverClientId:
              googleServerClientId.isEmpty ? null : googleServerClientId);
      final account = await GoogleSignIn.instance.authenticate();
      final auth = account.authentication;
      if (auth.idToken == null) {
        return t('دخول Google لم يكتمل، جرّب البريد وكلمة السر',
            'Google-Anmeldung nicht abgeschlossen, E-Mail nutzen');
      }
      final cred = GoogleAuthProvider.credential(idToken: auth.idToken);
      final result = await FirebaseAuth.instance.signInWithCredential(cred);
      final user = result.user!;
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final doc = await ref.get();
      if (!doc.exists) {
        await ref.set({
          'name': user.displayName ?? 'Souqna',
          'email': user.email ?? '',
          'city': '',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return t('ألغيت دخول Google', 'Google-Anmeldung abgebrochen');
      }
      return t('دخول Google لم يكتمل (${e.code.name})، جرّب البريد وكلمة السر',
          'Google-Anmeldung fehlgeschlagen (${e.code.name}), E-Mail nutzen');
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    } catch (_) {
      return t('دخول Google لم يكتمل، جرّب البريد وكلمة السر',
          'Google-Anmeldung nicht abgeschlossen, E-Mail nutzen');
    }
  }

  Future<String?> _facebookAuth() async {
    if (!widget.firebaseReady) {
      return t('الخدمة غير متصلة حالياً', 'Dienst nicht verbunden');
    }
    if (facebookAppId.isEmpty) {
      return t(
          'دخول فيسبوك يحتاج إعداد تطبيق Meta أولاً، استخدم Google أو البريد',
          'Facebook-Login braucht zuerst die Meta-App-Einrichtung');
    }
    try {
      final result = await FacebookAuth.instance
          .login(permissions: ['email', 'public_profile']);
      if (result.status != LoginStatus.success || result.accessToken == null) {
        return t(
            'دخول فيسبوك لم يكتمل', 'Facebook-Anmeldung nicht abgeschlossen');
      }
      final cred =
          FacebookAuthProvider.credential(result.accessToken!.tokenString);
      final res = await FirebaseAuth.instance.signInWithCredential(cred);
      final user = res.user!;
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      if (!(await ref.get()).exists) {
        await ref.set({
          'name': user.displayName ?? 'Souqna',
          'email': user.email ?? '',
          'city': '',
          'createdAt': FieldValue.serverTimestamp()
        });
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    } catch (_) {
      return t(
          'دخول فيسبوك لم يكتمل', 'Facebook-Anmeldung nicht abgeschlossen');
    }
  }

  Future<void> _logout() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final user = fbUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .delete();
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.code == 'requires-recent-login'
                ? t('سجّل خروج ودخول من جديد ثم احذف الحساب',
                    'Erneut anmelden und dann Konto löschen')
                : _authError(e))));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(t('تعذر حذف الحساب الآن',
                'Konto kann jetzt nicht gelöscht werden'))));
      }
    }
  }

  Future<void> _toggleFav(Listing l) async {
    final add = !favs.contains(l.id);
    setState(() => add ? favs.add(l.id) : favs.remove(l.id));
    if (!loggedIn || l.demo) return;
    try {
      final ref = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('favorites')
          .doc(l.id);
      if (add) {
        await ref.set({'createdAt': FieldValue.serverTimestamp()});
      } else {
        await ref.delete();
      }
    } catch (_) {
      // keep local state; will resync from Firestore stream
    }
  }

  Future<String> _uploadToCloudinary(String path) async {
    final file = File(path);
    final bytes = await file.readAsBytes();
    if (bytes.length > 10 * 1024 * 1024) throw Exception('too-large');
    final boundary = 'souqna${DateTime.now().millisecondsSinceEpoch}';
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.postUrl(
          Uri.parse('https://api.cloudinary.com/v1_1/rx1qrsmq/image/upload'));
      req.headers.set(HttpHeaders.contentTypeHeader,
          'multipart/form-data; boundary=$boundary');
      void field(String name, String value) {
        req.write('--$boundary\r\nContent-Disposition: form-data; '
            'name="$name"\r\n\r\n$value\r\n');
      }

      field('upload_preset', 'souqna_unsigned');
      field('folder', 'souqna');
      req.write('--$boundary\r\nContent-Disposition: form-data; name="file"; '
          'filename="listing.jpg"\r\nContent-Type: image/jpeg\r\n\r\n');
      req.add(bytes);
      req.write('\r\n--$boundary--\r\n');
      final resp = await req.close().timeout(const Duration(seconds: 60));
      final body = await resp.transform(utf8.decoder).join();
      if (resp.statusCode != 200) throw Exception('upload-${resp.statusCode}');
      final url = (jsonDecode(body) as Map)['secure_url'] as String?;
      if (url == null || !url.startsWith('https://res.cloudinary.com/')) {
        throw Exception('bad-url');
      }
      return url;
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> _publishListing(Listing draft) async {
    if (!loggedIn) {
      return t('سجّل دخولك أولاً', 'Bitte zuerst anmelden');
    }
    if (containsBannedWord(draft.titleAr) ||
        containsBannedWord(draft.descAr)) {
      return t('الإعلان يحتوي كلمات ممنوعة، عدّل العنوان أو الوصف',
          'Anzeige enthält verbotene Wörter, Titel/Beschreibung ändern');
    }
    final imageUrls = <String>[];
    for (final path in draft.localPhotos.take(8)) {
      try {
        imageUrls.add(await _uploadToCloudinary(path));
      } catch (_) {
        return t('تعذر رفع إحدى الصور، تحقق من الإنترنت وحاول من جديد',
            'Ein Foto konnte nicht hochgeladen werden, Internet prüfen');
      }
    }
    final imageUrl = imageUrls.isEmpty ? null : imageUrls.first;
    try {
      await FirebaseFirestore.instance.collection('listings').add({
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (imageUrls.isNotEmpty) 'imageUrls': imageUrls,
        'currency': draft.currency,
        'country': draft.country,
        'ownerId': uid,
        'sellerName': userName ?? 'Souqna',
        if (userPhotoUrl != null && userPhotoUrl!.isNotEmpty)
          'sellerPhotoUrl': userPhotoUrl,
        'title': draft.titleAr,
        'description': draft.descAr,
        'price': draft.price,
        'city': draft.city,
        'category': draft.category,
        'condition': draft.condition,
        'negotiable': draft.negotiable,
        'payment': draft.payment,
        'status': 'active',
        'reportCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) setState(() => tab = 0);
      return null;
    } catch (_) {
      // Offline / rules not published yet: keep a clear local fallback.
      if (mounted) {
        setState(() {
          localListings.insert(
              0,
              Listing(
                  id: draft.id,
                  titleAr: draft.titleAr,
                  titleDe: draft.titleDe,
                  price: draft.price,
                  city: draft.city,
                  category: draft.category,
                  condition: draft.condition,
                  seller: draft.seller,
                  descAr: draft.descAr,
                  descDe: draft.descDe,
                  icon: draft.icon,
                  color: draft.color,
                  negotiable: draft.negotiable,
                  payment: draft.payment,
                  photoPath: draft.photoPath,
                  photoPaths: draft.localPhotos,
                  imageUrls: imageUrls,
                  currency: draft.currency,
                  country: draft.country,
                  imageUrl: imageUrl,
                  createdAtMs: draft.createdAtMs));
          tab = 0;
        });
      }
      return t('تعذر النشر على الخادم، حُفظ إعلانك محلياً على هاتفك',
          'Server nicht erreichbar, Anzeige lokal gespeichert');
    }
  }

  void _openAuth(BuildContext context, {bool signup = false}) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => _AuthPage(
            ar: ar,
            t: t,
            signup: signup,
            onAuth: _auth,
            onGoogle: _googleAuth,
            onFacebook: _facebookAuth)));
  }

  Widget _loginGate(BuildContext context, String whatAr, String whatDe) {
    return Center(
        child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircleAvatar(
                  radius: 42,
                  backgroundColor: Color(0xFFE3E8FF),
                  child:
                      Icon(Icons.person, size: 48, color: Color(0xFF3B4FD8))),
              const SizedBox(height: 18),
              Text(t('سجّل دخولك أولاً', 'Bitte zuerst anmelden'),
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(t(whatAr, whatDe), textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                  onPressed: () => _openAuth(context),
                  child: Text(t('تسجيل الدخول', 'Anmelden'))),
              const SizedBox(height: 10),
              OutlinedButton(
                  onPressed: () => _openAuth(context, signup: true),
                  child: Text(t('إنشاء حساب', 'Konto erstellen'))),
            ])));
  }

  String t(String a, String d) => ar ? a : d;
  String catName(String k) {
    final c = cats.firstWhere((e) => e.key == k);
    return ar ? c.ar : c.de;
  }

  String paymentLabel(String k) => switch (k) {
        'transfer' => t('تحويل بنكي', 'Überweisung'),
        'paypal' => 'PayPal',
        _ => t('كاش عند الاستلام', 'Barzahlung bei Abholung'),
      };

  List<Listing> get visible {
    final list = listings
        .where((l) =>
            !blocked.contains(l.seller) &&
            (catFilter == null || l.category == catFilter) &&
            (condFilter == null || l.condition == condFilter) &&
            (query.isEmpty ||
                l.titleAr.contains(query) ||
                l.titleDe.toLowerCase().contains(query.toLowerCase()) ||
                l.city.toLowerCase().contains(query.toLowerCase())))
        .toList();
    switch (sortBy) {
      case 'cheap':
        list.sort((a, b) => a.price.compareTo(b.price));
      case 'expensive':
        list.sort((a, b) => b.price.compareTo(a.price));
      default:
        list.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    }
    return list;
  }

  Widget _avatar(String? photoUrl, String name, double radius) {
    final has = photoUrl != null && photoUrl.isNotEmpty;
    return CircleAvatar(
        radius: radius,
        backgroundImage: has ? NetworkImage(photoUrl) : null,
        child: has
            ? null
            : Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: TextStyle(
                    fontSize: radius * .8, fontWeight: FontWeight.bold)));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'سوقنا',
      theme: ThemeData(
          colorSchemeSeed: const Color(0xFF0E7A4F),
          brightness: Brightness.light,
          useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF0E7A4F),
          brightness: Brightness.dark,
          useMaterial3: true),
      themeMode: themeMode,
      home: Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Builder(
            builder: (context) => Scaffold(
                  appBar: AppBar(
                    title: Text(t('سوقنا', 'Souqna'),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 24)),
                    actions: [
                      TextButton(
                          onPressed: () => setState(() => ar = !ar),
                          child: Text(ar ? 'Deutsch' : 'العربية',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold))),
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
                      NavigationDestination(
                          icon: const Icon(Icons.home),
                          label: t('الرئيسية', 'Start')),
                      NavigationDestination(
                          icon: const Icon(Icons.favorite),
                          label: t('المفضلة', 'Merkliste')),
                      NavigationDestination(
                          icon: const Icon(Icons.add_circle),
                          label: t('انشر', 'Anzeige')),
                      NavigationDestination(
                          icon: const Icon(Icons.chat),
                          label: t('المحادثات', 'Nachrichten')),
                      NavigationDestination(
                          icon: const Icon(Icons.person),
                          label: t('حسابي', 'Meins')),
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
            hintText: t('ابحث عن منتج أو مدينة…', 'Produkt oder Stadt suchen…'),
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
            filled: true),
        onChanged: (v) => setState(() => query = v),
      ),
      if (showingDemo) ...[
        const SizedBox(height: 10),
        Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12)),
            child: Text(remoteError
                ? t('لا اتصال بالخادم حالياً — هذه إعلانات تجريبية للعرض',
                    'Server nicht erreichbar – Demo-Anzeigen')
                : t('إعلانات تجريبية للعرض — انشر أول إعلان حقيقي من زر «انشر»',
                    'Demo-Anzeigen – erste echte Anzeige über „Anzeige“ erstellen'))),
      ],
      const SizedBox(height: 14),
      SizedBox(
          height: 96,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            _catChip(null, t('الكل', 'Alle'), Icons.apps, Colors.grey),
            for (final c in cats)
              _catChip(c.key, ar ? c.ar : c.de, c.icon, c.color),
          ])),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
            child: Text(
                catFilter == null
                    ? t('أحدث الإعلانات', 'Neueste Anzeigen')
                    : catName(catFilter!),
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold))),
        DropdownButton<String>(
            value: sortBy,
            underline: const SizedBox(),
            items: [
              DropdownMenuItem(
                  value: 'newest', child: Text(t('الأحدث', 'Neueste'))),
              DropdownMenuItem(
                  value: 'cheap', child: Text(t('الأرخص', 'Günstigste'))),
              DropdownMenuItem(
                  value: 'expensive', child: Text(t('الأغلى', 'Teuerste'))),
            ],
            onChanged: (v) => setState(() => sortBy = v!)),
      ]),
      Wrap(spacing: 8, children: [
        ChoiceChip(
            label: Text(t('الكل', 'Alle')),
            selected: condFilter == null,
            onSelected: (_) => setState(() => condFilter = null)),
        ChoiceChip(
            label: Text(t('جديد', 'Neu')),
            selected: condFilter == 'new',
            onSelected: (_) => setState(() => condFilter = 'new')),
        ChoiceChip(
            label: Text(t('مستعمل', 'Gebraucht')),
            selected: condFilter == 'used',
            onSelected: (_) => setState(() => condFilter = 'used')),
      ]),
      const SizedBox(height: 8),
      if (widget.firebaseReady && !remoteLoaded)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator())),
      if (visible.isEmpty)
        Padding(
            padding: const EdgeInsets.all(32),
            child: Column(children: [
              Text(t('لا توجد نتائج مطابقة', 'Keine passenden Ergebnisse'),
                  textAlign: TextAlign.center),
              const SizedBox(height: 10),
              OutlinedButton(
                  onPressed: () => setState(() {
                        query = '';
                        catFilter = null;
                        condFilter = null;
                      }),
                  child: Text(t('مسح الفلاتر', 'Filter löschen'))),
            ])),
      for (final l in visible) _card(context, l),
      if (remoteListings.length >= listingsLimit)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: OutlinedButton(
                onPressed: _loadMoreListings,
                child: Text(t('عرض المزيد', 'Mehr anzeigen')))),
    ]);
  }

  Widget _catChip(String? key, String label, IconData icon, Color color) {
    final sel = catFilter == key;
    return Padding(
        padding: const EdgeInsetsDirectional.only(end: 10),
        child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => catFilter = key),
            child: Container(
                width: 76,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: sel
                        ? color.withValues(alpha: .22)
                        : color.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: sel ? color : Colors.transparent, width: 2)),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: color, size: 30),
                      const SizedBox(height: 6),
                      Text(label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                    ]))));
  }

  Widget _thumb(Listing l, double h) {
    if (l.imageUrl != null && l.imageUrl!.isNotEmpty) {
      return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.network(l.imageUrl!,
              height: h,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                  height: h,
                  width: double.infinity,
                  color: l.color.withValues(alpha: .35),
                  child: Icon(l.icon, size: h * .45, color: Colors.white))));
    }
    if (l.photoPath != null && File(l.photoPath!).existsSync()) {
      return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.file(File(l.photoPath!),
              height: h, width: double.infinity, fit: BoxFit.cover));
    }
    return Container(
        height: h,
        width: double.infinity,
        decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              l.color.withValues(alpha: .75),
              l.color.withValues(alpha: .35)
            ]),
            borderRadius: BorderRadius.circular(14)),
        child: Icon(l.icon, size: h * .45, color: Colors.white));
  }

  Widget _card(BuildContext context, Listing l) {
    return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _detail(context, l),
            child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 110, child: _thumb(l, 92)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(ar ? l.titleAr : l.titleDe,
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            Text(
                                l.price == 0
                                    ? t('مجاني', 'Zu verschenken')
                                    : formatPrice(l.price, l.currency),
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0E7A4F))),
                            Text('${l.city} • ${catName(l.category)} • '
                                '${l.condition == 'new' ? t('جديد', 'Neu') : t('مستعمل', 'Gebraucht')}'),
                            Row(children: [
                              _avatar(l.sellerPhotoUrl, l.seller, 11),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: Text(l.seller,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13))),
                            ]),
                            Text('💶 ${paymentLabel(l.payment)}',
                                style: const TextStyle(fontSize: 13)),
                          ])),
                      IconButton(
                          icon: Icon(
                              favs.contains(l.id)
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: Colors.red),
                          onPressed: () => _toggleFav(l)),
                    ]))));
  }

  Widget _gallery(BuildContext context, Listing l) {
    final urls = l.images;
    final files = l.localPhotos.where((f) => File(f).existsSync()).toList();
    final count = urls.isNotEmpty ? urls.length : files.length;
    if (count == 0) return _thumb(l, 240);
    return _Carousel(
      count: count,
      item: (i) => urls.isNotEmpty
          ? Image.network(urls[i],
              height: 260,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _thumb(l, 260))
          : Image.file(File(files[i]),
              height: 260, width: double.infinity, fit: BoxFit.cover),
      onTap: (i) => _openGallery(context, l, i),
      hint: t('اضغط الصورة للتكبير', 'Foto antippen zum Vergrößern'),
    );
  }

  void _openGallery(BuildContext context, Listing l, int start) {
    final urls = l.images;
    final files = l.localPhotos.where((f) => File(f).existsSync()).toList();
    final count = urls.isNotEmpty ? urls.length : files.length;
    if (count == 0) return;
    Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => _FullGallery(
              count: count,
              start: start,
              item: (i) => urls.isNotEmpty
                  ? Image.network(urls[i],
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image,
                          color: Colors.white,
                          size: 64))
                  : Image.file(File(files[i]), fit: BoxFit.contain),
            )));
  }

  void _detail(BuildContext context, Listing l) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(title: Text(catName(l.category)), actions: [
                IconButton(
                    icon: const Icon(Icons.flag_outlined),
                    tooltip: t('إبلاغ', 'Melden'),
                    onPressed: () => _report(ctx, l)),
              ]),
              body: ListView(padding: const EdgeInsets.all(16), children: [
                _gallery(context, l),
                const SizedBox(height: 16),
                Text(ar ? l.titleAr : l.titleDe,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                    l.price == 0
                        ? t('مجاني', 'Zu verschenken')
                        : '${formatPrice(l.price, l.currency)}${l.negotiable ? t('  (قابل للتفاوض)', '  (VB)') : ''}',
                    style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0E7A4F))),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  Chip(
                      avatar: const Icon(Icons.location_on, size: 18),
                      label: Text(l.city)),
                  Chip(
                      label: Text(l.condition == 'new'
                          ? t('جديد', 'Neu')
                          : t('مستعمل', 'Gebraucht'))),
                  Chip(label: Text(catName(l.category))),
                  Chip(
                      avatar: const Icon(Icons.payments, size: 18),
                      label: Text(paymentLabel(l.payment))),
                ]),
                const SizedBox(height: 16),
                Text(t('الوصف', 'Beschreibung'),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                Text(ar ? l.descAr : l.descDe,
                    style: const TextStyle(fontSize: 16)),
                const Divider(height: 36),
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _avatar(l.sellerPhotoUrl, l.seller, 22),
                    title: Text(l.seller),
                    subtitle: Text('${l.city} • ${catName(l.category)}'),
                    trailing: TextButton(
                        onPressed: () => _block(ctx, l),
                        child: Text(t('حظر', 'Blockieren')))),
                const SizedBox(height: 8),
                Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.shield_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(t(
                              'نصيحة أمان: قابل البائع بمكان عام، افحص المنتج، ولا تدفع مقدماً خارج التطبيق.',
                              'Sicherheit: Treffen an öffentlichem Ort, Ware prüfen, nie im Voraus zahlen.'))),
                    ])),
                const SizedBox(height: 18),
                FilledButton.icon(
                    icon: const Icon(Icons.chat),
                    label: Text(t('مراسلة البائع', 'Verkäufer anschreiben')),
                    onPressed: () {
                      if (!loggedIn) {
                        showDialog<void>(
                            context: ctx,
                            builder: (d) => AlertDialog(
                                    title: Text(t('سجّل دخولك أولاً',
                                        'Bitte zuerst anmelden')),
                                    content: Text(t(
                                        'تحتاج حساباً لمراسلة البائع.',
                                        'Zum Schreiben brauchst du ein Konto.')),
                                    actions: [
                                      TextButton(
                                          onPressed: () => Navigator.pop(d),
                                          child: Text(t('إلغاء', 'Abbrechen'))),
                                      FilledButton(
                                          onPressed: () {
                                            Navigator.pop(d);
                                            _openAuth(ctx);
                                          },
                                          child: Text(
                                              t('تسجيل الدخول', 'Anmelden'))),
                                    ]));
                        return;
                      }
                      if (l.demo) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                            content: Text(t(
                                'هذا إعلان تجريبي، لا بائع حقيقي له',
                                'Demo-Anzeige, kein echter Verkäufer'))));
                        return;
                      }
                      if (_isMine(l)) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                            content: Text(t('هذا إعلانك أنت',
                                'Das ist deine eigene Anzeige'))));
                        return;
                      }
                      Navigator.of(ctx).pop();
                      _openChatForListing(context, l);
                    }),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                    icon: Icon(favs.contains(l.id)
                        ? Icons.favorite
                        : Icons.favorite_border),
                    label: Text(t('المفضلة', 'Merkliste')),
                    onPressed: () => _toggleFav(l)),
                if (isFounder && !l.demo) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  Text(
                      t('إشراف المؤسس (بلاغات: ${l.reportCount})',
                          'Gründer-Moderation (Meldungen: ${l.reportCount})'),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    if (l.status != 'hidden')
                      OutlinedButton.icon(
                          icon: const Icon(Icons.visibility_off),
                          label: Text(t('إخفاء الإعلان', 'Verstecken')),
                          onPressed: () =>
                              _adminSetListingStatus(ctx, l.id, 'hidden')),
                    if (l.status == 'hidden')
                      OutlinedButton.icon(
                          icon: const Icon(Icons.visibility),
                          label: Text(t('إظهار الإعلان', 'Anzeigen')),
                          onPressed: () =>
                              _adminSetListingStatus(ctx, l.id, 'active')),
                    OutlinedButton.icon(
                        icon: const Icon(Icons.delete_forever,
                            color: Colors.red),
                        label: Text(t('حذف نهائي', 'Endgültig löschen'),
                            style: const TextStyle(color: Colors.red)),
                        onPressed: () => _adminDeleteListing(ctx, l)),
                  ]),
                ],
              ]),
            ))));
  }

  void _report(BuildContext ctx, Listing l) {
    var reason = 'inappropriate';
    showDialog<void>(
        context: ctx,
        builder: (d) => StatefulBuilder(
            builder: (d, setD) => AlertDialog(
                    title: Text(t('إبلاغ عن الإعلان', 'Anzeige melden')),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(loggedIn && !l.demo
                          ? t('اختر السبب، وسيصل بلاغك للإدارة للمراجعة. الإعلان يُخفى تلقائياً بعد 3 بلاغات.',
                              'Grund wählen. Nach 3 Meldungen wird die Anzeige automatisch versteckt.')
                          : t('سجّل دخولك لإرسال بلاغ حقيقي.',
                              'Zum Melden bitte anmelden.')),
                      for (final r in [
                        ('inappropriate',
                            t('صور / محتوى غير لائق', 'Unangemessene Inhalte')),
                        ('scam', t('احتيال / نصب', 'Betrug')),
                        ('wrong', t('معلومات خاطئة', 'Falsche Angaben')),
                        ('sold', t('المنتج مباع', 'Bereits verkauft')),
                        ('other', t('سبب آخر', 'Anderer Grund')),
                      ])
                        RadioListTile<String>(
                            value: r.$1,
                            groupValue: reason,
                            title: Text(r.$2),
                            dense: true,
                            onChanged: (v) => setD(() => reason = v!)),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(d),
                          child: Text(t('إلغاء', 'Abbrechen'))),
                      FilledButton(
                          onPressed: () async {
                            Navigator.pop(d);
                            if (!loggedIn || l.demo) return;
                            if (_isMine(l)) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                    content: Text(t(
                                        'هذا إعلانك، ما تكدر تبلّغ عنه',
                                        'Das ist deine eigene Anzeige'))));
                              }
                              return;
                            }
                            final msg = await _submitReport(l, reason);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(msg)));
                            }
                          },
                          child: Text(t('إبلاغ', 'Melden'))),
                    ])));
  }

  /// One report per user per listing (deterministic doc id). In a single
  /// transaction: create the report, bump reportCount, and auto-hide the
  /// listing when the count reaches 3. Firestore rules enforce the same.
  Future<String> _submitReport(Listing l, String reason) async {
    final db = FirebaseFirestore.instance;
    final reportRef = db.collection('reports').doc('${l.id}_$uid');
    final listingRef = db.collection('listings').doc(l.id);
    try {
      final outcome = await db.runTransaction<String>((tx) async {
        final reportSnap = await tx.get(reportRef);
        if (reportSnap.exists) return 'already';
        final listingSnap = await tx.get(listingRef);
        if (!listingSnap.exists) return 'gone';
        final data = listingSnap.data()!;
        final count = ((data['reportCount'] as num?)?.toInt() ?? 0) + 1;
        tx.set(reportRef, {
          'reporterId': uid,
          'listingId': l.id,
          'ownerId': l.ownerId,
          'listingTitle': l.titleAr,
          'sellerName': l.seller,
          'reason': reason,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.update(listingRef, {
          'reportCount': count,
          'status': count >= 3 ? 'hidden' : (data['status'] ?? 'active'),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return count >= 3 ? 'hidden' : 'sent';
      });
      return switch (outcome) {
        'already' => t('أنت بلّغت عن هذا الإعلان من قبل',
            'Du hast diese Anzeige schon gemeldet'),
        'gone' => t('الإعلان غير موجود بعد', 'Anzeige nicht mehr vorhanden'),
        'hidden' => t('تم إرسال البلاغ وإخفاء الإعلان للمراجعة',
            'Meldung gesendet, Anzeige zur Prüfung versteckt'),
        _ => t('تم إرسال البلاغ', 'Meldung gesendet'),
      };
    } catch (_) {
      return t('تعذر إرسال البلاغ الآن', 'Meldung konnte nicht gesendet werden');
    }
  }

  void _block(BuildContext ctx, Listing l) {
    showDialog<void>(
        context: ctx,
        builder: (d) => AlertDialog(
                title: Text(t('حظر ${l.seller}؟', '${l.seller} blockieren?')),
                content: Text(t('لن ترى إعلاناته بعد الآن.',
                    'Sie sehen seine Anzeigen nicht mehr.')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(d),
                      child: Text(t('إلغاء', 'Abbrechen'))),
                  FilledButton(
                      onPressed: () {
                        setState(() => blocked.add(l.seller));
                        Navigator.pop(d);
                        Navigator.pop(ctx);
                      },
                      child: Text(t('حظر', 'Blockieren'))),
                ]));
  }

  Widget _favorites(BuildContext context) {
    final list = listings.where((l) => favs.contains(l.id)).toList();
    if (list.isEmpty)
      return Center(
          child: Text(
              t('المفضلة فارغة، اضغط القلب على أي إعلان',
                  'Merkliste leer – Herz antippen'),
              style: const TextStyle(fontSize: 16)));
    return ListView(
        padding: const EdgeInsets.all(12),
        children: [for (final l in list) _card(context, l)]);
  }

  Widget _publish(BuildContext context) {
    if (!loggedIn) {
      return _loginGate(context, 'تحتاج حساباً لنشر إعلانك.',
          'Zum Veröffentlichen brauchst du ein Konto.');
    }
    return _PublishForm(
        ar: ar,
        t: t,
        sellerName: userName ?? t('أنا', 'Ich'),
        country: userCountry,
        currency: userCurrency,
        onAdd: _publishListing);
  }

  Widget _chats(BuildContext context) {
    if (!loggedIn) {
      return _loginGate(context, 'تحتاج حساباً لمراسلة البائعين.',
          'Zum Schreiben brauchst du ein Konto.');
    }
    if (chatDocs.isEmpty) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                  t('لا محادثات بعد — راسل بائعاً من إعلانه',
                      'Noch keine Chats – Verkäufer über seine Anzeige anschreiben'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16))));
    }
    return ListView(children: [
      for (final doc in chatDocs)
        Builder(builder: (context) {
          final d = doc.data();
          final other = d['sellerId'] == uid
              ? (d['buyerName'] as String? ?? 'Souqna')
              : (d['sellerName'] as String? ?? 'Souqna');
          final otherPhoto = (d['sellerId'] == uid
              ? d['buyerPhotoUrl']
              : d['sellerPhotoUrl']) as String?;
          return ListTile(
              leading: _avatar(otherPhoto, other, 22),
              title: Text(other),
              subtitle: Text(
                  (d['lastMessage'] as String?) ??
                      (d['listingTitle'] as String?) ??
                      t('ابدأ المحادثة', 'Chat starten'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openChatPage(context, doc.id, other));
        }),
    ]);
  }

  Future<void> _openChatForListing(BuildContext context, Listing l) async {
    final chatId = '${uid}_${l.ownerId}_${l.id}';
    try {
      await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
        'participants': [uid, l.ownerId],
        'sellerId': l.ownerId,
        'buyerId': uid,
        'sellerName': l.seller,
        'buyerName': userName ?? 'Souqna',
        'sellerPhotoUrl': l.sellerPhotoUrl ?? '',
        'buyerPhotoUrl': userPhotoUrl ?? '',
        'listingId': l.id,
        'listingTitle': l.titleAr,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(t('تعذر فتح المحادثة، تحقق من الاتصال',
                'Chat konnte nicht geöffnet werden'))));
      }
      return;
    }
    if (context.mounted) _openChatPage(context, chatId, l.seller);
  }

  void _openChatPage(BuildContext context, String chatId, String title) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: _ChatPage(chatId: chatId, title: title, myUid: uid, t: t))));
  }

  Widget _profile(BuildContext context) {
    final mine = listings.where(_isMine).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              Color(0xFF3B4FD8),
              Color(0xFF8B5CF6),
              Color(0xFF38BDF8)
            ]),
            borderRadius: BorderRadius.circular(24)),
        child: Column(children: [
          loggedIn
              ? _avatar(userPhotoUrl, userName ?? '', 42)
              : const CircleAvatar(
                  radius: 42,
                  backgroundColor: Colors.white,
                  child:
                      Icon(Icons.person, size: 48, color: Color(0xFF3B4FD8))),
          const SizedBox(height: 12),
          Text(loggedIn ? (userName ?? '') : t('زائر', 'Gast'),
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          if (loggedIn) ...[
            Text(userEmail ?? '', style: const TextStyle(color: Colors.white)),
            Text(
                '📍 ${[
                  if ((userCity ?? '').isNotEmpty) userCity!,
                  ar
                      ? countryByCode(userCountry).ar
                      : countryByCode(userCountry).de
                ].join('، ')}'
                ' • ${userCurrency} ${currencySymbol(userCurrency)}',
                style: const TextStyle(color: Colors.white)),
          ] else
            Text(
                t('أنشئ حسابك لتنشر وتراسل البائعين',
                    'Konto erstellen zum Verkaufen und Schreiben'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white)),
        ]),
      ),
      const SizedBox(height: 16),
      if (!loggedIn) ...[
        FilledButton.icon(
            icon: const Icon(Icons.login),
            onPressed: () => _openAuth(context),
            label: Text(t('تسجيل الدخول', 'Anmelden'))),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            icon: const Icon(Icons.person_add),
            onPressed: () => _openAuth(context, signup: true),
            label: Text(t('إنشاء حساب', 'Konto erstellen'))),
        const SizedBox(height: 8),
        Text(
            t('حسابك حقيقي ومحفوظ على الخادم.',
                'Dein Konto ist echt und auf dem Server gespeichert.'),
            textAlign: TextAlign.center),
      ] else ...[
        if (fbUser != null &&
            !fbUser!.emailVerified &&
            (fbUser!.email ?? '').isNotEmpty) ...[
          Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(12)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t(
                        'أكّد بريدك الإلكتروني: أرسلنا رابط تأكيد إلى ${fbUser!.email} (رابط وليس رمزاً)، افتحه ثم اضغط «تحققت». شوف مجلد Spam همين.',
                        'E-Mail bestätigen: Link an ${fbUser!.email} gesendet (Link, kein Code). Auch Spam prüfen.')),
                    Row(children: [
                      TextButton(
                          onPressed: () async {
                            try {
                              await fbUser!.sendEmailVerification();
                            } catch (_) {}
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(t(
                                          'أعدنا إرسال رابط التأكيد',
                                          'Bestätigungslink erneut gesendet'))));
                            }
                          },
                          child: Text(
                              t('إعادة إرسال الرابط', 'Link erneut senden'))),
                      TextButton(
                          onPressed: () async {
                            await fbUser!.reload();
                            if (mounted)
                              setState(() =>
                                  fbUser = FirebaseAuth.instance.currentUser);
                          },
                          child: Text(t('تحققت', 'Ich habe bestätigt'))),
                    ]),
                  ])),
          const SizedBox(height: 12),
        ],
        Row(children: [
          _stat('${mine.length}', t('إعلاناتي', 'Anzeigen')),
          _stat('${favs.length}', t('المفضلة', 'Merkliste')),
          _stat('${chatDocs.length}', t('محادثات', 'Chats')),
        ]),
        const SizedBox(height: 8),
        ListTile(
            leading: const Icon(Icons.edit),
            title: Text(t('تعديل الملف الشخصي', 'Profil bearbeiten')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _editProfile(context)),
        ListTile(
            leading: const Icon(Icons.favorite, color: Colors.red),
            title: Text(t('المفضلة', 'Merkliste')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => tab = 1)),
        ListTile(
            leading: const Icon(Icons.chat),
            title: Text(t('المحادثات', 'Nachrichten')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => tab = 3)),
      ],
      const SizedBox(height: 20),
      Text(t('إعلاناتي', 'Meine Anzeigen'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      if (mine.isEmpty)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(t('لا إعلانات بعد — انشر من زر «انشر».',
                'Noch keine Anzeigen – über „Anzeige“ erstellen.'))),
      for (final l in mine) ...[
        _card(context, l),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
              icon: const Icon(Icons.check_circle_outline),
              label: Text(t('تم البيع', 'Verkauft')),
              onPressed: () => _markSold(context, l)),
          TextButton.icon(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              label: Text(t('حذف', 'Löschen'),
                  style: const TextStyle(color: Colors.red)),
              onPressed: () => _deleteListing(context, l)),
        ]),
      ],
      if (blocked.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(t('المحظورون', 'Blockierte'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        for (final b in blocked)
          ListTile(
              title: Text(b),
              trailing: TextButton(
                  onPressed: () => setState(() => blocked.remove(b)),
                  child: Text(t('إلغاء الحظر', 'Entblocken')))),
      ],
      const Divider(height: 36),
      ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(t('لمحة عنا', 'Über uns')),
          subtitle: Text(t('وصف البرنامج', 'Beschreibung der App')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _aboutPage(context)),
      ListTile(
          leading: const Icon(Icons.support_agent),
          title: Text(t('تواصل مع المؤسس', 'Gründer kontaktieren')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _contactPage(context)),
      if (isFounder)
        ListTile(
            leading: const Icon(Icons.admin_panel_settings),
            title: Text(t('تحرير لمحة عنا وروابط التواصل (المؤسس)',
                'Über uns & Kontakt bearbeiten (Gründer)')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _editAppConfig(context)),
      if (isFounder)
        ListTile(
            leading: const Icon(Icons.flag, color: Colors.red),
            title: Text(t('بلاغات الإعلانات (المؤسس)',
                'Anzeigen-Meldungen (Gründer)')),
            subtitle: Text(t('مراجعة البلاغات والإعلانات المخفية',
                'Meldungen und versteckte Anzeigen prüfen')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _adminReportsPage(context)),
      const Divider(height: 36),
      Text(t('الإعدادات', 'Einstellungen'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ListTile(
          leading: const Icon(Icons.brightness_6),
          title: Text(t('المظهر', 'Erscheinungsbild')),
          subtitle: Text(switch (themeMode) {
            ThemeMode.light => t('نهاري', 'Hell'),
            ThemeMode.dark => t('داكن', 'Dunkel'),
            ThemeMode.system => t('حسب النظام', 'System'),
          })),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<ThemeMode>(segments: [
            ButtonSegment(
                value: ThemeMode.light,
                icon: const Icon(Icons.light_mode),
                label: Text(t('نهاري', 'Hell'))),
            ButtonSegment(
                value: ThemeMode.dark,
                icon: const Icon(Icons.dark_mode),
                label: Text(t('داكن', 'Dunkel'))),
            ButtonSegment(
                value: ThemeMode.system,
                icon: const Icon(Icons.phone_android),
                label: Text(t('النظام', 'System'))),
          ], selected: {
            themeMode
          }, onSelectionChanged: (v) => _setTheme(v.first))),
      SwitchListTile(
          secondary: const Icon(Icons.notifications),
          title: Text(t('الإشعارات', 'Benachrichtigungen')),
          subtitle: Text(t('تنبيه عند وصول رسالة جديدة',
              'Bei neuer Nachricht benachrichtigen')),
          value: notificationsOn,
          onChanged: _setNotifications),
      ListTile(
          leading: const Icon(Icons.language),
          title: Text(t('اللغة: العربية', 'Sprache: Deutsch')),
          trailing:
              Switch(value: !ar, onChanged: (v) => setState(() => ar = !v))),
      ListTile(
          leading: const Icon(Icons.shield_outlined),
          title: Text(t('نصائح الأمان', 'Sicherheitstipps')),
          onTap: () => showDialog<void>(
              context: context,
              builder: (d) => AlertDialog(
                      title: Text(t('نصائح الأمان', 'Sicherheitstipps')),
                      content: Text(t(
                          'قابل البائع بمكان عام، افحص المنتج قبل الدفع، لا تحوّل مالاً مقدماً، واحذر الروابط الخارجية.',
                          'Öffentlicher Treffpunkt, Ware vor Zahlung prüfen, kein Geld im Voraus, Vorsicht bei externen Links.')),
                      actions: [
                        FilledButton(
                            onPressed: () => Navigator.pop(d),
                            child: Text(t('تمام', 'OK')))
                      ]))),
      if (loggedIn) ...[
        const Divider(height: 36),
        ListTile(
            leading: const Icon(Icons.logout),
            title: Text(t('تسجيل الخروج', 'Abmelden')),
            onTap: () async {
              await _logout();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(t('تم تسجيل الخروج', 'Abgemeldet'))));
              }
            }),
        ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: Text(t('حذف الحساب', 'Konto löschen'),
                style: const TextStyle(color: Colors.red)),
            onTap: () => showDialog<void>(
                context: context,
                builder: (d) => AlertDialog(
                        title: Text(t('حذف الحساب؟', 'Konto löschen?')),
                        content: Text(t('سيُحذف حسابك نهائياً من الخادم.',
                            'Dein Konto wird endgültig vom Server gelöscht.')),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(d),
                              child: Text(t('إلغاء', 'Abbrechen'))),
                          FilledButton(
                              onPressed: () async {
                                Navigator.pop(d);
                                await _deleteAccount(context);
                              },
                              child: Text(t('حذف', 'Löschen'))),
                        ]))),
      ],
    ]);
  }

  void _aboutPage(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(title: Text(t('لمحة عنا', 'Über uns'))),
              body: ListView(padding: const EdgeInsets.all(20), children: [
                const Center(
                    child: CircleAvatar(
                        radius: 44,
                        backgroundColor: Color(0xFFE3F2E9),
                        child: Icon(Icons.storefront,
                            size: 48, color: Color(0xFF0E7A4F)))),
                const SizedBox(height: 14),
                Center(
                    child: Text(t('سوقنا', 'Souqna'),
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold))),
                const SizedBox(height: 16),
                Text(
                    aboutText.isNotEmpty
                        ? aboutText
                        : (ar ? defaultAboutAr : defaultAboutDe),
                    style: const TextStyle(fontSize: 17, height: 1.6)),
              ]),
            ))));
  }

  void _contactPage(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(
                  title: Text(t('تواصل مع المؤسس', 'Gründer kontaktieren'))),
              body: ListView(padding: const EdgeInsets.all(16), children: [
                Text(
                    t('حسابات المؤسس الرسمية، اضغط أي حساب لفتحه:',
                        'Offizielle Konten des Gründers, antippen zum Öffnen:'),
                    style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 12),
                for (final c in contactLinks)
                  Card(
                      child: ListTile(
                          leading:
                              const Icon(Icons.link, color: Color(0xFF0E7A4F)),
                          title: Text(c.label),
                          subtitle: Text(c.url,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: const Icon(Icons.open_in_new),
                          onTap: () async {
                            final uri = Uri.tryParse(c.url);
                            if (uri == null ||
                                !await launchUrl(uri,
                                    mode: LaunchMode.externalApplication)) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                    content: Text(t('تعذر فتح الرابط',
                                        'Link konnte nicht geöffnet werden'))));
                              }
                            }
                          })),
              ]),
            ))));
  }

  void _editAppConfig(BuildContext context) {
    final about = TextEditingController(text: aboutText);
    final rows = contactLinks
        .map((c) => (
              label: TextEditingController(text: c.label),
              url: TextEditingController(text: c.url)
            ))
        .toList();
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(
                  title: Text(t('تحرير المحتوى (المؤسس)',
                      'Inhalt bearbeiten (Gründer)'))),
              body: StatefulBuilder(
                  builder: (ctx, setLocal) =>
                      ListView(padding: const EdgeInsets.all(16), children: [
                        TextField(
                            controller: about,
                            maxLines: 6,
                            maxLength: 2000,
                            decoration: InputDecoration(
                                labelText: t(
                                    'نص لمحة عنا (فارغ = النص الافتراضي)',
                                    'Über-uns-Text (leer = Standard)'),
                                border: const OutlineInputBorder())),
                        const SizedBox(height: 16),
                        Text(t('روابط التواصل', 'Kontaktlinks'),
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        for (var i = 0; i < rows.length; i++) ...[
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(
                                child: TextField(
                                    controller: rows[i].label,
                                    decoration: InputDecoration(
                                        labelText: t('اسم الحساب', 'Name'),
                                        border: const OutlineInputBorder()))),
                            IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.red),
                                onPressed: () =>
                                    setLocal(() => rows.removeAt(i))),
                          ]),
                          const SizedBox(height: 8),
                          TextField(
                              controller: rows[i].url,
                              keyboardType: TextInputType.url,
                              decoration: const InputDecoration(
                                  labelText: 'https://…',
                                  border: OutlineInputBorder())),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                            icon: const Icon(Icons.add),
                            label: Text(t('أضف حساباً', 'Konto hinzufügen')),
                            onPressed: () => setLocal(() => rows.add((
                                  label: TextEditingController(),
                                  url: TextEditingController()
                                )))),
                        const SizedBox(height: 18),
                        FilledButton(
                            onPressed: () async {
                              final links = rows
                                  .map((r) => {
                                        'label': r.label.text.trim(),
                                        'url': r.url.text.trim()
                                      })
                                  .where((m) =>
                                      m['label']!.isNotEmpty &&
                                      (m['url']!.startsWith('https://') ||
                                          m['url']!.startsWith('http://')))
                                  .toList();
                              try {
                                await FirebaseFirestore.instance
                                    .collection('config')
                                    .doc('app')
                                    .set({
                                  'about': about.text.trim(),
                                  'contacts': links,
                                  'updatedAt': FieldValue.serverTimestamp(),
                                });
                              } catch (_) {
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                      content: Text(t(
                                          'تعذر الحفظ — تأكد أن حسابك مؤسس (admin)',
                                          'Speichern fehlgeschlagen – Admin-Recht nötig'))));
                                }
                                return;
                              }
                              if (!mounted) return;
                              setState(() {
                                aboutText = about.text.trim();
                                if (links.isNotEmpty) {
                                  contactLinks = links
                                      .map((m) =>
                                          (label: m['label']!, url: m['url']!))
                                      .toList();
                                }
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: Text(t('حفظ ونشر للكل',
                                'Speichern & veröffentlichen'))),
                      ])),
            ))));
  }


  String _reportReasonLabel(String r) => switch (r) {
        'inappropriate' => t('صور / محتوى غير لائق', 'Unangemessene Inhalte'),
        'scam' => t('احتيال / نصب', 'Betrug'),
        'wrong' => t('معلومات خاطئة', 'Falsche Angaben'),
        'sold' => t('المنتج مباع', 'Bereits verkauft'),
        _ => t('سبب آخر', 'Anderer Grund'),
      };

  Future<void> _adminSetListingStatus(
      BuildContext ctx, String listingId, String status) async {
    try {
      await FirebaseFirestore.instance
          .collection('listings')
          .doc(listingId)
          .update(
              {'status': status, 'updatedAt': FieldValue.serverTimestamp()});
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Text(status == 'hidden'
                ? t('تم إخفاء الإعلان', 'Anzeige versteckt')
                : t('تم إظهار الإعلان', 'Anzeige wieder sichtbar'))));
      }
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Text(t('تعذر التحديث — تأكد أن حسابك مؤسس (admin)',
                'Fehlgeschlagen – Admin-Recht nötig'))));
      }
    }
  }

  Future<void> _adminDeleteListing(BuildContext ctx, Listing l) async {
    final ok = await showDialog<bool>(
        context: ctx,
        builder: (d) => AlertDialog(
                title: Text(t('حذف الإعلان نهائياً؟', 'Anzeige endgültig löschen?')),
                content: Text(l.titleAr),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(d, false),
                      child: Text(t('إلغاء', 'Abbrechen'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(d, true),
                      child: Text(t('حذف', 'Löschen'))),
                ]));
    if (ok != true) return;
    try {
      await FirebaseFirestore.instance
          .collection('listings')
          .doc(l.id)
          .delete();
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Text(t('تم حذف الإعلان', 'Anzeige gelöscht'))));
        Navigator.of(ctx).maybePop();
      }
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Text(t('تعذر الحذف — تأكد أن حسابك مؤسس (admin)',
                'Löschen fehlgeschlagen – Admin-Recht nötig'))));
      }
    }
  }

  Future<void> _adminOpenListing(BuildContext ctx, String listingId) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('listings')
          .doc(listingId)
          .get();
      if (!doc.exists) {
        if (ctx.mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
              content:
                  Text(t('الإعلان محذوف أصلاً', 'Anzeige bereits gelöscht'))));
        }
        return;
      }
      if (ctx.mounted) _detail(ctx, _listingFromDoc(doc));
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Text(t('تعذر فتح الإعلان', 'Anzeige nicht zu öffnen'))));
      }
    }
  }

  /// Founder-only moderation: all reports + auto-hidden listings.
  /// Server rules only let admin=true read reports / hidden listings.
  void _adminReportsPage(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(
                  title: Text(t('بلاغات الإعلانات', 'Anzeigen-Meldungen'))),
              body: ListView(padding: const EdgeInsets.all(16), children: [
                Text(t('البلاغات', 'Meldungen'),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('reports')
                        .orderBy('createdAt', descending: true)
                        .limit(100)
                        .snapshots(),
                    builder: (ctx, snap) {
                      if (snap.hasError) {
                        return Text(t(
                            'تعذر قراءة البلاغات — تأكد أن حسابك مؤسس (admin) وأن القواعد منشورة',
                            'Meldungen nicht lesbar – Admin-Recht/Regeln prüfen'));
                      }
                      if (!snap.hasData) {
                        return const Center(
                            child: CircularProgressIndicator());
                      }
                      final docs = snap.data!.docs;
                      if (docs.isEmpty) {
                        return Text(
                            t('لا بلاغات بعد 🎉', 'Noch keine Meldungen 🎉'));
                      }
                      return Column(children: [
                        for (final doc in docs)
                          Builder(builder: (ctx) {
                            final d = doc.data();
                            final when = (d['createdAt'] as Timestamp?)
                                ?.toDate();
                            return Card(
                                child: ListTile(
                              leading: const Icon(Icons.flag,
                                  color: Colors.red),
                              title: Text(
                                  '${_reportReasonLabel((d['reason'] as String?) ?? '')} • ${(d['listingTitle'] as String?) ?? ''}'),
                              subtitle: Text(
                                  '${t('البائع', 'Verkäufer')}: ${(d['sellerName'] as String?) ?? '-'}'
                                  '${when == null ? '' : '\n${when.day}/${when.month}/${when.year} ${when.hour}:${when.minute.toString().padLeft(2, '0')}'}'),
                              isThreeLine: when != null,
                              trailing: PopupMenuButton<String>(
                                  onSelected: (v) async {
                                    final listingId =
                                        (d['listingId'] as String?) ?? '';
                                    if (v == 'open') {
                                      _adminOpenListing(ctx, listingId);
                                    } else if (v == 'hide') {
                                      _adminSetListingStatus(
                                          ctx, listingId, 'hidden');
                                    } else if (v == 'deleteListing') {
                                      final listing = Listing(
                                          id: listingId,
                                          titleAr:
                                              (d['listingTitle'] as String?) ??
                                                  '',
                                          titleDe: '',
                                          price: 0,
                                          city: '',
                                          category: 'electronics',
                                          condition: 'used',
                                          seller: '',
                                          descAr: '',
                                          descDe: '',
                                          icon: Icons.storefront,
                                          color: Colors.grey);
                                      _adminDeleteListing(ctx, listing);
                                    } else if (v == 'dismiss') {
                                      await doc.reference.delete();
                                    }
                                  },
                                  itemBuilder: (_) => [
                                        PopupMenuItem(
                                            value: 'open',
                                            child: Text(t('فتح الإعلان',
                                                'Anzeige öffnen'))),
                                        PopupMenuItem(
                                            value: 'hide',
                                            child: Text(t('إخفاء الإعلان',
                                                'Anzeige verstecken'))),
                                        PopupMenuItem(
                                            value: 'deleteListing',
                                            child: Text(t('حذف الإعلان نهائياً',
                                                'Anzeige endgültig löschen'))),
                                        PopupMenuItem(
                                            value: 'dismiss',
                                            child: Text(t('تجاهل البلاغ',
                                                'Meldung verwerfen'))),
                                      ]),
                              onTap: () => _adminOpenListing(
                                  ctx, (d['listingId'] as String?) ?? ''),
                            ));
                          }),
                      ]);
                    }),
                const Divider(height: 40),
                Text(t('الإعلانات المخفية (للمراجعة)', 'Versteckte Anzeigen'),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('listings')
                        .where('status', isEqualTo: 'hidden')
                        .limit(50)
                        .snapshots(),
                    builder: (ctx, snap) {
                      if (snap.hasError) {
                        return Text(t('تعذر قراءة الإعلانات المخفية',
                            'Versteckte Anzeigen nicht lesbar'));
                      }
                      if (!snap.hasData) {
                        return const Center(
                            child: CircularProgressIndicator());
                      }
                      final docs = snap.data!.docs;
                      if (docs.isEmpty) {
                        return Text(t('لا إعلانات مخفية',
                            'Keine versteckten Anzeigen'));
                      }
                      return Column(children: [
                        for (final doc in docs)
                          Builder(builder: (ctx) {
                            final l = _listingFromDoc(doc);
                            return Card(
                                child: ListTile(
                              leading: const Icon(Icons.visibility_off),
                              title: Text(l.titleAr),
                              subtitle: Text(
                                  '${l.seller} • ${t('بلاغات', 'Meldungen')}: ${l.reportCount}'),
                              trailing: PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'open') _detail(ctx, l);
                                    if (v == 'show') {
                                      _adminSetListingStatus(
                                          ctx, l.id, 'active');
                                    }
                                    if (v == 'delete') {
                                      _adminDeleteListing(ctx, l);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                        PopupMenuItem(
                                            value: 'open',
                                            child: Text(t('فتح الإعلان',
                                                'Anzeige öffnen'))),
                                        PopupMenuItem(
                                            value: 'show',
                                            child: Text(t('إظهار من جديد',
                                                'Wieder anzeigen'))),
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: Text(t('حذف نهائي',
                                                'Endgültig löschen'))),
                                      ]),
                              onTap: () => _detail(ctx, l),
                            ));
                          }),
                      ]);
                    }),
              ]),
            ))));
  }

  Future<void> _markSold(BuildContext context, Listing l) async {
    try {
      if (!l.demo && l.ownerId == uid) {
        await FirebaseFirestore.instance
            .collection('listings')
            .doc(l.id)
            .update(
                {'status': 'sold', 'updatedAt': FieldValue.serverTimestamp()});
      }
      if (mounted) {
        setState(() => localListings.removeWhere((e) => e.id == l.id));
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(t('تم تعليم الإعلان كمباع', 'Als verkauft markiert'))));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(t('تعذر التحديث الآن', 'Aktualisierung fehlgeschlagen'))));
      }
    }
  }

  Future<void> _deleteListing(BuildContext context, Listing l) async {
    try {
      if (!l.demo && (l.ownerId == uid || isFounder)) {
        await FirebaseFirestore.instance
            .collection('listings')
            .doc(l.id)
            .delete();
      }
      if (mounted) {
        setState(() => localListings.removeWhere((e) => e.id == l.id));
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t('تم حذف الإعلان', 'Anzeige gelöscht'))));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(t('تعذر الحذف الآن', 'Löschen fehlgeschlagen'))));
      }
    }
  }

  Widget _stat(String n, String label) => Expanded(
      child: Card(
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(children: [
                Text(n,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
                Text(label),
              ]))));

  void _editProfile(BuildContext context) {
    final name = TextEditingController(text: userName ?? '');
    final city = TextEditingController(text: userCity ?? '');
    var country = userCountry;
    String? newPhotoUrl;
    var uploadingPhoto = false;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              appBar: AppBar(
                  title: Text(t('تعديل الملف الشخصي', 'Profil bearbeiten'))),
              body: StatefulBuilder(
                  builder: (ctx, setLocal) =>
                      ListView(padding: const EdgeInsets.all(20), children: [
                        Center(
                            child: Stack(children: [
                          _avatar(
                              newPhotoUrl ?? userPhotoUrl, userName ?? '', 44),
                          PositionedDirectional(
                              bottom: 0,
                              end: 0,
                              child: IconButton.filled(
                                  icon: uploadingPhoto
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                              color: Colors.white))
                                      : const Icon(Icons.camera_alt, size: 18),
                                  onPressed: uploadingPhoto
                                      ? null
                                      : () async {
                                          final picked = await ImagePicker()
                                              .pickImage(
                                                  source: ImageSource.gallery,
                                                  maxWidth: 512,
                                                  maxHeight: 512,
                                                  imageQuality: 85);
                                          if (picked == null) return;
                                          setLocal(() => uploadingPhoto = true);
                                          try {
                                            final url =
                                                await _uploadToCloudinary(
                                                    picked.path);
                                            setLocal(() {
                                              newPhotoUrl = url;
                                              uploadingPhoto = false;
                                            });
                                          } catch (_) {
                                            setLocal(
                                                () => uploadingPhoto = false);
                                            if (ctx.mounted) {
                                              ScaffoldMessenger.of(ctx)
                                                  .showSnackBar(SnackBar(
                                                      content: Text(t(
                                                          'تعذر رفع الصورة، حاول ثانية',
                                                          'Foto konnte nicht hochgeladen werden'))));
                                            }
                                          }
                                        })),
                        ])),
                        const SizedBox(height: 8),
                        Center(
                            child: Text(t(
                                'اضغط الكاميرا لتغيير صورة ملفك الشخصي',
                                'Kamera antippen, um Profilfoto zu ändern'))),
                        const SizedBox(height: 24),
                        TextField(
                            controller: name,
                            decoration: InputDecoration(
                                labelText:
                                    t('الاسم الكامل', 'Vollständiger Name'),
                                prefixIcon: const Icon(Icons.person),
                                border: const OutlineInputBorder())),
                        const SizedBox(height: 14),
                        TextField(
                            controller: city,
                            decoration: InputDecoration(
                                labelText: t('المدينة', 'Stadt'),
                                prefixIcon: const Icon(Icons.location_on),
                                border: const OutlineInputBorder())),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                            initialValue: country,
                            isExpanded: true,
                            decoration: InputDecoration(
                                labelText: t('البلد (عملة إعلاناتك تلقائياً)',
                                    'Land (Währung automatisch)'),
                                prefixIcon: const Icon(Icons.public),
                                border: const OutlineInputBorder()),
                            items: [
                              for (final c in countries)
                                DropdownMenuItem(
                                    value: c.code,
                                    child: Text(
                                        '${ar ? c.ar : c.de} • ${c.currency} ${currencySymbol(c.currency)}',
                                        overflow: TextOverflow.ellipsis))
                            ],
                            onChanged: (v) => setLocal(() => country = v!)),
                        const SizedBox(height: 14),
                        TextField(
                            enabled: false,
                            controller:
                                TextEditingController(text: userEmail ?? ''),
                            decoration: InputDecoration(
                                labelText: t('البريد الإلكتروني', 'E-Mail'),
                                prefixIcon: const Icon(Icons.email),
                                border: const OutlineInputBorder())),
                        const SizedBox(height: 24),
                        FilledButton(
                            onPressed: () async {
                              if (name.text.trim().isEmpty) {
                                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                    content: Text(t('اكتب اسمك أولاً',
                                        'Bitte Namen eingeben'))));
                                return;
                              }
                              try {
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(uid)
                                    .set({
                                  'name': name.text.trim(),
                                  'city': city.text.trim(),
                                  'country': country,
                                  'currency': countryByCode(country).currency,
                                  if (newPhotoUrl != null)
                                    'photoUrl': newPhotoUrl,
                                }, SetOptions(merge: true));
                                await fbUser
                                    ?.updateDisplayName(name.text.trim());
                                if (newPhotoUrl != null) {
                                  await fbUser?.updatePhotoURL(newPhotoUrl);
                                }
                              } catch (_) {
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                          content: Text(t(
                                              'تعذر الحفظ، تحقق من الاتصال',
                                              'Speichern fehlgeschlagen'))));
                                }
                                return;
                              }
                              if (!mounted) return;
                              setState(() {
                                userName = name.text.trim();
                                userCity = city.text.trim();
                                userCountry = country;
                                if (newPhotoUrl != null)
                                  userPhotoUrl = newPhotoUrl;
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: Text(t('حفظ', 'Speichern'))),
                      ])),
            ))));
  }
}

class _Carousel extends StatefulWidget {
  const _Carousel(
      {required this.count,
      required this.item,
      required this.onTap,
      required this.hint});
  final int count;
  final Widget Function(int) item;
  final void Function(int) onTap;
  final String hint;
  @override
  State<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<_Carousel> {
  final _ctl = PageController();
  int _page = 0;
  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(children: [
            SizedBox(
                height: 260,
                child: PageView.builder(
                    controller: _ctl,
                    itemCount: widget.count,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => GestureDetector(
                        onTap: () => widget.onTap(i), child: widget.item(i)))),
            PositionedDirectional(
                bottom: 8,
                end: 8,
                child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.zoom_in, color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                      Text('${_page + 1}/${widget.count}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12)),
                    ]))),
          ])),
      if (widget.count > 1)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < widget.count; i++)
                Container(
                    width: i == _page ? 18 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                        color: i == _page
                            ? const Color(0xFF0E7A4F)
                            : Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(4))),
            ])),
      Text(widget.hint,
          style: const TextStyle(fontSize: 12, color: Colors.black54)),
    ]);
  }
}

class _FullGallery extends StatefulWidget {
  const _FullGallery(
      {required this.count, required this.start, required this.item});
  final int count, start;
  final Widget Function(int) item;
  @override
  State<_FullGallery> createState() => _FullGalleryState();
}

class _FullGalleryState extends State<_FullGallery> {
  late final _ctl = PageController(initialPage: widget.start);
  late int _page = widget.start;
  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text('${_page + 1} / ${widget.count}')),
      body: PageView.builder(
          controller: _ctl,
          itemCount: widget.count,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => InteractiveViewer(
              minScale: 1, maxScale: 5, child: Center(child: widget.item(i)))),
    );
  }
}

class _PublishForm extends StatefulWidget {
  const _PublishForm(
      {required this.ar,
      required this.t,
      required this.onAdd,
      required this.sellerName,
      this.country = 'DE',
      this.currency = 'EUR'});
  final bool ar;
  final String sellerName, country, currency;
  final String Function(String, String) t;
  final Future<String?> Function(Listing) onAdd;
  @override
  State<_PublishForm> createState() => _PublishFormState();
}

class _PublishFormState extends State<_PublishForm> {
  final title = TextEditingController(),
      price = TextEditingController(),
      desc = TextEditingController(),
      city = TextEditingController();
  String cat = 'electronics', condition = 'used', payment = 'cash';
  bool negotiable = true, busy = false;
  final photoPaths = <String>[];
  late String currency = widget.currency;
  @override
  void dispose() {
    title.dispose();
    price.dispose();
    desc.dispose();
    city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    InputDecoration dec(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder());
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(t('انشر إعلانك', 'Anzeige erstellen'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 14),
      if (photoPaths.isNotEmpty)
        SizedBox(
            height: 120,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (var i = 0; i < photoPaths.length; i++)
                Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Stack(children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(File(photoPaths[i]),
                              width: 120, height: 120, fit: BoxFit.cover)),
                      PositionedDirectional(
                          top: 2,
                          end: 2,
                          child: IconButton.filled(
                              iconSize: 18,
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  setState(() => photoPaths.removeAt(i)))),
                      if (i == 0)
                        PositionedDirectional(
                            bottom: 4,
                            start: 4,
                            child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(8)),
                                child: Text(t('الرئيسية', 'Hauptfoto'),
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 11)))),
                    ])),
            ])),
      const SizedBox(height: 10),
      OutlinedButton.icon(
          icon: const Icon(Icons.add_a_photo),
          label: Text(photoPaths.isEmpty
              ? t('أضف صوراً من هاتفك (إلزامية، حتى 8)',
                  'Fotos hinzufügen (Pflicht, bis 8)')
              : t('أضف صوراً أخرى (${photoPaths.length}/8)',
                  'Weitere Fotos (${photoPaths.length}/8)')),
          onPressed: photoPaths.length >= 8
              ? null
              : () async {
                  final picked = await ImagePicker().pickMultiImage(
                      maxWidth: 1920,
                      maxHeight: 1920,
                      imageQuality: 90,
                      limit: 8 - photoPaths.length);
                  if (picked.isNotEmpty && mounted) {
                    setState(() => photoPaths.addAll(
                        picked.map((e) => e.path).take(8 - photoPaths.length)));
                  }
                }),
      Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              t('الصور تُرفع مع الإعلان وتظهر لكل الناس، الأولى هي الرئيسية.',
                  'Fotos werden mit der Anzeige hochgeladen; das erste ist das Hauptfoto.'),
              style: const TextStyle(fontSize: 12, color: Colors.black54))),
      const SizedBox(height: 14),
      TextField(
          controller: title,
          maxLength: 80,
          decoration: dec(t('العنوان', 'Titel'), Icons.title)),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
          initialValue: cat,
          decoration: dec(t('الفئة', 'Kategorie'), Icons.category),
          items: [
            for (final c in cats)
              DropdownMenuItem(
                  value: c.key, child: Text(widget.ar ? c.ar : c.de))
          ],
          onChanged: (v) => setState(() => cat = v!)),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            flex: 3,
            child: TextField(
                controller: price,
                maxLength: 9,
                keyboardType: TextInputType.number,
                decoration: dec(t('السعر (0 = مجاني)', 'Preis (0 = gratis)'),
                    Icons.payments))),
        const SizedBox(width: 10),
        Expanded(
            flex: 2,
            child: DropdownButtonFormField<String>(
                initialValue:
                    commonCurrencies.contains(currency) ? currency : null,
                isExpanded: true,
                decoration:
                    dec(t('العملة', 'Währung'), Icons.currency_exchange),
                hint: Text('$currency ${currencySymbol(currency)}'),
                items: [
                  for (final c in {...commonCurrencies, currency})
                    DropdownMenuItem(
                        value: c,
                        child: Text('$c ${currencySymbol(c)}',
                            overflow: TextOverflow.ellipsis))
                ],
                onChanged: (v) => setState(() => currency = v!))),
      ]),
      Text(
          t('العملة الافتراضية من بلدك في الملف الشخصي (${countryByCode(widget.country).ar})، وتقدر تغيّرها هنا.',
              'Standardwährung aus deinem Land im Profil, hier änderbar.'),
          style: const TextStyle(fontSize: 12, color: Colors.black54)),
      SwitchListTile(
          title: Text(t('قابل للتفاوض', 'Verhandelbar (VB)')),
          value: negotiable,
          onChanged: (v) => setState(() => negotiable = v)),
      Row(children: [
        Expanded(
            child: ChoiceChip(
                label: Text(t('مستعمل', 'Gebraucht')),
                selected: condition == 'used',
                onSelected: (_) => setState(() => condition = 'used'))),
        const SizedBox(width: 10),
        Expanded(
            child: ChoiceChip(
                label: Text(t('جديد', 'Neu')),
                selected: condition == 'new',
                onSelected: (_) => setState(() => condition = 'new'))),
      ]),
      const SizedBox(height: 12),
      Text(t('طريقة الدفع', 'Zahlungsart'),
          style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        ChoiceChip(
            label: Text(t('كاش عند الاستلام', 'Bar bei Abholung')),
            selected: payment == 'cash',
            onSelected: (_) => setState(() => payment = 'cash')),
        ChoiceChip(
            label: Text(t('تحويل بنكي', 'Überweisung')),
            selected: payment == 'transfer',
            onSelected: (_) => setState(() => payment = 'transfer')),
        ChoiceChip(
            label: const Text('PayPal'),
            selected: payment == 'paypal',
            onSelected: (_) => setState(() => payment = 'paypal')),
      ]),
      const SizedBox(height: 12),
      TextField(
          controller: city,
          maxLength: 60,
          decoration: dec(t('المدينة', 'Stadt'), Icons.location_on)),
      const SizedBox(height: 12),
      TextField(
          controller: desc,
          maxLength: 2000,
          maxLines: 4,
          decoration: dec(t('الوصف', 'Beschreibung'), Icons.description)),
      const SizedBox(height: 18),
      FilledButton(
          onPressed: busy
              ? null
              : () async {
                  final parsedPrice = int.tryParse(price.text.trim());
                  if (photoPaths.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(t(
                            'اختر صورة للإعلان أولاً، الصورة إلزامية حتى تظهر للناس',
                            'Bitte zuerst ein Foto wählen (Pflicht)'))));
                    return;
                  }
                  if (title.text.trim().length < 3 ||
                      city.text.trim().isEmpty ||
                      parsedPrice == null ||
                      parsedPrice < 0 ||
                      parsedPrice > 10000000) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(t(
                            'تحقق من العنوان والمدينة والسعر (0 إلى 10 ملايين)',
                            'Titel, Stadt und Preis prüfen (0 bis 10 Mio.)'))));
                    return;
                  }
                  if (containsBannedWord(title.text) ||
                      containsBannedWord(desc.text)) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(t(
                            'الإعلان يحتوي كلمات ممنوعة، عدّل العنوان أو الوصف',
                            'Anzeige enthält verbotene Wörter, Titel/Beschreibung ändern'))));
                    return;
                  }
                  setState(() => busy = true);
                  final c = cats.firstWhere((e) => e.key == cat);
                  final msg = await widget.onAdd(Listing(
                      id: 'local${DateTime.now().millisecondsSinceEpoch}',
                      titleAr: title.text.trim(),
                      titleDe: title.text.trim(),
                      price: parsedPrice,
                      city: city.text.trim(),
                      category: cat,
                      condition: condition,
                      seller: widget.sellerName,
                      descAr: desc.text.trim(),
                      descDe: desc.text.trim(),
                      icon: c.icon,
                      color: c.color,
                      negotiable: negotiable,
                      payment: payment,
                      photoPath: photoPaths.first,
                      photoPaths: List.of(photoPaths),
                      currency: currency,
                      country: widget.country,
                      createdAtMs: DateTime.now().millisecondsSinceEpoch));
                  if (!mounted) return;
                  setState(() => busy = false);
                  if (msg == null) {
                    title.clear();
                    price.clear();
                    desc.clear();
                    city.clear();
                    setState(() => photoPaths.clear());
                  }
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(msg ??
                          t('نُشر إعلانك، صار يظهر لكل الناس',
                              'Anzeige veröffentlicht, für alle sichtbar'))));
                },
          child: busy
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white)),
                  const SizedBox(width: 10),
                  Text(t('جاري رفع الصور ونشر الإعلان…',
                      'Fotos werden hochgeladen…')),
                ])
              : Text(t('نشر الإعلان', 'Anzeige veröffentlichen'))),
    ]);
  }
}

class _AuthPage extends StatefulWidget {
  const _AuthPage(
      {required this.ar,
      required this.t,
      required this.signup,
      required this.onAuth,
      required this.onGoogle,
      required this.onFacebook});
  final bool ar;
  final String Function(String, String) t;
  final bool signup;
  final Future<String?> Function(String, String, String, String, bool) onAuth;
  final Future<String?> Function() onGoogle;
  final Future<String?> Function() onFacebook;
  @override
  State<_AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<_AuthPage> {
  late bool signup = widget.signup;
  bool showPass = false, showConfirm = false, busy = false;
  int failCount = 0;
  DateTime? lockedUntil;
  Timer? _lockTimer;
  int get lockSecondsLeft => lockedUntil == null
      ? 0
      : lockedUntil!.difference(DateTime.now()).inSeconds.clamp(0, 9999);
  bool get locked => lockSecondsLeft > 0;

  @override
  void initState() {
    super.initState();
    _loadLock();
  }

  Future<void> _loadLock() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      failCount = prefs.getInt('login_fail_count') ?? 0;
      final until = prefs.getInt('login_locked_until') ?? 0;
      lockedUntil = until > DateTime.now().millisecondsSinceEpoch
          ? DateTime.fromMillisecondsSinceEpoch(until)
          : null;
    });
    _startLockTimer();
  }

  void _startLockTimer() {
    _lockTimer?.cancel();
    if (!locked) return;
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!locked) _lockTimer?.cancel();
    });
  }

  Future<void> _recordFailure() async {
    final prefs = await SharedPreferences.getInstance();
    failCount++;
    if (failCount >= 5) {
      lockedUntil = DateTime.now().add(const Duration(minutes: 5));
      failCount = 0;
      await prefs.setInt(
          'login_locked_until', lockedUntil!.millisecondsSinceEpoch);
      _startLockTimer();
    }
    await prefs.setInt('login_fail_count', failCount);
    if (mounted) setState(() {});
  }

  Future<void> _clearFailures() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('login_fail_count');
    await prefs.remove('login_locked_until');
    failCount = 0;
    lockedUntil = null;
  }

  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      city = TextEditingController(),
      pass = TextEditingController(),
      confirm = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    city.dispose();
    pass.dispose();
    confirm.dispose();
    _lockTimer?.cancel();
    super.dispose();
  }

  String t(String a, String d) => widget.t(a, d);

  InputDecoration dec(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: suffix,
          border: const UnderlineInputBorder());

  Future<void> submit() async {
    if (!signup && locked) return;
    if (!(form.currentState?.validate() ?? false)) return;
    setState(() => busy = true);
    final err = await widget.onAuth(name.text.trim(),
        email.text.trim().toLowerCase(), city.text.trim(), pass.text, signup);
    if (!mounted) return;
    setState(() => busy = false);
    if (err != null) {
      if (!signup) await _recordFailure();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(!signup && locked
              ? t('محاولات كثيرة خاطئة، انتظر 5 دقائق ثم حاول',
                  'Zu viele Fehlversuche, 5 Minuten warten')
              : !signup && failCount > 0
                  ? '$err (${t('المحاولة', 'Versuch')} $failCount/5)'
                  : err)));
    } else {
      await _clearFailures();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(signup
              ? t('تم إنشاء حسابك، أرسلنا رابط تأكيد إلى بريدك (رابط وليس رمزاً)',
                  'Konto erstellt, Bestätigungslink per E-Mail gesendet')
              : t('أهلاً بعودتك', 'Willkommen zurück'))));
    }
  }

  Widget social(
          String label, IconData icon, Future<String?> Function() handler) =>
      OutlinedButton(
          style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(vertical: 12)),
          onPressed: () async {
            setState(() => busy = true);
            final err = await handler();
            if (!mounted) return;
            setState(() => busy = false);
            if (err != null) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(err)));
            } else {
              Navigator.pop(context);
            }
          },
          child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [Icon(icon), const SizedBox(width: 8), Text(label)]));

  @override
  Widget build(BuildContext context) {
    return Directionality(
        textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _WavePainter())),
            SafeArea(
                child: ListView(padding: const EdgeInsets.all(20), children: [
              Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context))),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: Text(
                      signup
                          ? t('أنشئ\nحسابك الجديد', 'Create\nSomething New')
                          : t('أهلاً\nبعودتك', 'Welcome\nBack'),
                      key: ValueKey(signup),
                      style: const TextStyle(
                          fontSize: 38,
                          height: 1.15,
                          fontWeight: FontWeight.w300,
                          color: Colors.white))),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.black26,
                          blurRadius: 24,
                          offset: Offset(0, 10))
                    ]),
                child: Form(
                    key: form,
                    child: Column(children: [
                      AnimatedSize(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeInOut,
                          child: signup
                              ? Column(children: [
                                  TextFormField(
                                      controller: name,
                                      decoration: dec(
                                          t('الاسم الكامل', 'Full name'),
                                          Icons.person),
                                      validator: (v) =>
                                          (v == null || v.trim().length < 2)
                                              ? t('اكتب اسمك', 'Name eingeben')
                                              : null),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                      controller: city,
                                      decoration: dec(t('المدينة', 'Stadt'),
                                          Icons.location_on)),
                                  const SizedBox(height: 8),
                                ])
                              : const SizedBox.shrink()),
                      TextFormField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          decoration:
                              dec(t('البريد الإلكتروني', 'Email'), Icons.email),
                          validator: (v) => (v == null ||
                                  !v.contains('@') ||
                                  !v.contains('.'))
                              ? t('بريد غير صحيح', 'Ungültige E-Mail')
                              : null),
                      const SizedBox(height: 8),
                      TextFormField(
                          controller: pass,
                          obscureText: !showPass,
                          decoration: dec(
                              t('كلمة السر', 'Password'), Icons.lock,
                              suffix: IconButton(
                                  icon: Icon(showPass
                                      ? Icons.visibility_off
                                      : Icons.visibility),
                                  onPressed: () =>
                                      setState(() => showPass = !showPass))),
                          validator: (v) => (v == null ||
                                  v.length < (signup ? 8 : 1) ||
                                  v.length > 128)
                              ? t('8 أحرف على الأقل', 'Mindestens 8 Zeichen')
                              : null),
                      AnimatedSize(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeInOut,
                          child: signup
                              ? Column(children: [
                                  const SizedBox(height: 8),
                                  TextFormField(
                                      controller: confirm,
                                      obscureText: !showConfirm,
                                      decoration: dec(
                                          t('تأكيد كلمة السر',
                                              'Confirm password'),
                                          Icons.verified_user,
                                          suffix: IconButton(
                                              icon: Icon(showConfirm
                                                  ? Icons.visibility_off
                                                  : Icons.visibility),
                                              onPressed: () => setState(() =>
                                                  showConfirm = !showConfirm))),
                                      validator: (v) => v != pass.text
                                          ? t('كلمتا السر غير متطابقتين',
                                              'Passwörter stimmen nicht überein')
                                          : null),
                                ])
                              : const SizedBox.shrink()),
                      const SizedBox(height: 24),
                      SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF3B4FD8),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14))),
                              onPressed:
                                  (busy || (!signup && locked)) ? null : submit,
                              child: busy
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                          color: Colors.white))
                                  : Text(
                                      signup
                                          ? t('إنشاء حساب', 'Create account')
                                          : t('تسجيل الدخول', 'Log in'),
                                      style: const TextStyle(fontSize: 17)))),
                      if (!signup && locked)
                        Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                                t('توقف مؤقتاً بعد 5 محاولات خاطئة، حاول بعد ${lockSecondsLeft ~/ 60}:${(lockSecondsLeft % 60).toString().padLeft(2, '0')}',
                                    'Nach 5 Fehlversuchen gesperrt, erneut in ${lockSecondsLeft ~/ 60}:${(lockSecondsLeft % 60).toString().padLeft(2, '0')}'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold))),
                      if (!signup)
                        Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                                onPressed: busy
                                    ? null
                                    : () async {
                                        final mail =
                                            email.text.trim().toLowerCase();
                                        if (!mail.contains('@')) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(SnackBar(
                                                  content: Text(t(
                                                      'اكتب بريدك أولاً',
                                                      'Bitte zuerst E-Mail eingeben'))));
                                          return;
                                        }
                                        try {
                                          await FirebaseAuth.instance
                                              .sendPasswordResetEmail(
                                                  email: mail);
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(SnackBar(
                                                    content: Text(t(
                                                        'أرسلنا رابط إعادة كلمة السر إلى بريدك',
                                                        'Link zum Zurücksetzen wurde gesendet'))));
                                          }
                                        } catch (_) {
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(SnackBar(
                                                    content: Text(t(
                                                        'تعذر الإرسال، تحقق من البريد',
                                                        'Senden fehlgeschlagen, E-Mail prüfen'))));
                                          }
                                        }
                                      },
                                child: Text(t('نسيت كلمة السر؟',
                                    'Passwort vergessen?')))),
                      const SizedBox(height: 18),
                      Row(children: [
                        const Expanded(child: Divider()),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(t('أو تابع عبر', 'or continue with'))),
                        const Expanded(child: Divider()),
                      ]),
                      const SizedBox(height: 14),
                      SizedBox(
                          width: double.infinity,
                          child: social(
                              'Google', Icons.g_mobiledata, widget.onGoogle)),
                      if (facebookLoginEnabled) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                            width: double.infinity,
                            child: social(
                                'Facebook', Icons.facebook, widget.onFacebook)),
                      ],
                      const SizedBox(height: 16),
                      TextButton(
                          onPressed: () => setState(() => signup = !signup),
                          child: Text(signup
                              ? t('عندك حساب؟ سجّل دخولك',
                                  'Already have an account? Log in')
                              : t('ما عندك حساب؟ أنشئ حساباً',
                                  'No account? Create one'))),
                      Text(
                          t('حساب حقيقي محفوظ على الخادم.',
                              'Echtes Konto, auf dem Server gespeichert.'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey)),
                    ])),
              ),
            ])),
          ]),
        ));
  }
}

class _ChatPage extends StatefulWidget {
  const _ChatPage(
      {required this.chatId,
      required this.title,
      required this.myUid,
      required this.t});
  final String chatId, title, myUid;
  final String Function(String, String) t;
  @override
  State<_ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<_ChatPage> {
  final ctrl = TextEditingController();
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    ctrl.clear();
    final chatRef =
        FirebaseFirestore.instance.collection('chats').doc(widget.chatId);
    try {
      await chatRef.collection('messages').add({
        'senderId': widget.myUid,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await chatRef.update({
        'lastMessage': text,
        'lastSenderId': widget.myUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      if (mounted) {
        ctrl.text = text;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(widget.t('تعذر إرسال الرسالة، حاول ثانية',
                'Nachricht konnte nicht gesendet werden'))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: Colors.amber.withValues(alpha: .18),
            child: Text(t('نصيحة أمان: قابل البائع بمكان عام ولا تدفع مقدماً.',
                'Sicherheit: Öffentlicher Treffpunkt, nie im Voraus zahlen.'))),
        Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('chats')
              .doc(widget.chatId)
              .collection('messages')
              .orderBy('createdAt')
              .limitToLast(100)
              .snapshots(),
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                  child: Text(t('تعذر تحميل الرسائل',
                      'Nachrichten konnten nicht geladen werden')));
            }
            final docs = snap.data?.docs ?? [];
            if (docs.isEmpty) {
              return Center(child: Text(t('ابدأ المحادثة', 'Chat starten')));
            }
            return ListView(padding: const EdgeInsets.all(12), children: [
              for (final doc in docs)
                Align(
                    alignment: doc.data()['senderId'] == widget.myUid
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: doc.data()['senderId'] == widget.myUid
                                ? const Color(0xFF0E7A4F).withValues(alpha: .15)
                                : Colors.grey.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(16)),
                        child: Text(doc.data()['text'] as String? ?? ''))),
            ]);
          },
        )),
        Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Expanded(
                  child: TextField(
                      controller: ctrl,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                          hintText: t('اكتب رسالة…', 'Nachricht schreiben…'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24))))),
              const SizedBox(width: 8),
              FilledButton(onPressed: _send, child: Text(t('إرسال', 'Senden'))),
            ])),
      ]),
    );
  }
}

class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B3BD6), Color(0xFF6D5DF6), Color(0xFF38BDF8)],
          ).createShader(rect));
    void wave(Color color, double y, double amp) {
      final path = Path()..moveTo(0, y);
      path.quadraticBezierTo(size.width * .35, y - amp, size.width * .65, y);
      path.quadraticBezierTo(
          size.width * .9, y + amp, size.width, y - amp * .4);
      path.lineTo(size.width, 0);
      path.lineTo(0, 0);
      path.close();
      canvas.drawPath(path, Paint()..color = color);
    }

    wave(Colors.white.withValues(alpha: .14), size.height * .30, 70);
    wave(const Color(0xFFF0ABFC).withValues(alpha: .35), size.height * .24, 60);
    wave(Colors.white.withValues(alpha: .10), size.height * .38, 90);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
