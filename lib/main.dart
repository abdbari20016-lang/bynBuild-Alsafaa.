import 'dart:math' as math;

import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  runApp(const AlsafaApp());
}

final ValueNotifier<bool> brownPaletteNotifier = ValueNotifier<bool>(false);

Color navy = const Color(0xFF245A9B);
Color blue = const Color(0xFF79B8EE);
Color brown = const Color(0xFF8B5E3C);
Color darkBrown = const Color(0xFF5D4030);
Color warmPale = const Color(0xFFEAF5FF);
Color pageBackground = const Color(0xFFF7FBFF);

void applyPalette(bool useBrown) {
  if (useBrown) {
    navy = const Color(0xFF6D4935);
    blue = const Color(0xFFB98B68);
    brown = const Color(0xFF8B5E3C);
    darkBrown = const Color(0xFF5D4030);
    warmPale = const Color(0xFFF5EDE6);
    pageBackground = const Color(0xFFFAF7F3);
  } else {
    navy = const Color(0xFF245A9B);
    blue = const Color(0xFF79B8EE);
    brown = const Color(0xFF397FB8);
    darkBrown = const Color(0xFF245A9B);
    warmPale = const Color(0xFFEAF5FF);
    pageBackground = const Color(0xFFF7FBFF);
  }
}

class AlsafaApp extends StatelessWidget {
  const AlsafaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: brownPaletteNotifier,
      builder: (context, useBrown, child) {
        applyPalette(useBrown);
        return MaterialApp(
      title: 'الصفى',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Arial',
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: pageBackground,
        appBarTheme: AppBarTheme(
          backgroundColor: pageBackground,
          foregroundColor: navy,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      home: const HomePage(),
        );
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  Position? position;
  PrayerTimes? prayerTimes;
  int method = 0;
  bool loading = true;
  String? error;

  static const List<String> prayerNames = [
    'الفجر',
    'الشروق',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const List<Prayer> prayers = [
    Prayer.fajr,
    Prayer.sunrise,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    method = prefs.getInt('calculation_method') ?? 0;
    brownPaletteNotifier.value = prefs.getBool('brown_palette_enabled') ?? false;
    await _locate();
  }

  Future<void> _locate() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('يرجى تفعيل خدمة الموقع في الهاتف.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('يرجى السماح للتطبيق بالوصول إلى الموقع.');
      }

      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
      _calculate();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }

    if (mounted) {
      setState(() => loading = false);
    }
  }

  CalculationParameters _parameters(int selectedMethod) {
    CalculationParameters params;
    switch (selectedMethod) {
      case 1:
        params = CalculationMethod.egyptian.getParameters();
        break;
      case 2:
        params = CalculationMethod.karachi.getParameters();
        break;
      case 3:
        params = CalculationMethod.umm_al_qura.getParameters();
        break;
      default:
        params = CalculationMethod.muslim_world_league.getParameters();
    }
    params.madhab = Madhab.shafi;
    return params;
  }

  void _calculate() {
    final currentPosition = position;
    if (currentPosition == null) return;

    final coordinates = Coordinates(
      currentPosition.latitude,
      currentPosition.longitude,
    );
    final date = DateComponents.from(DateTime.now());
    prayerTimes = PrayerTimes(
      coordinates,
      date,
      _parameters(method),
    );
  }

  Future<void> _setMethod(int? value) async {
    if (value == null) return;
    method = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('calculation_method', method);
    _calculate();
    if (mounted) setState(() {});
  }

  DateTime? _prayerTime(Prayer prayer) {
    final times = prayerTimes;
    if (times == null) return null;

    switch (prayer) {
      case Prayer.fajr:
        return times.fajr;
      case Prayer.sunrise:
        return times.sunrise;
      case Prayer.dhuhr:
        return times.dhuhr;
      case Prayer.asr:
        return times.asr;
      case Prayer.maghrib:
        return times.maghrib;
      case Prayer.isha:
        return times.isha;
      default:
        return null;
    }
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return '--:--';
    return DateFormat('hh:mm a', 'en').format(dateTime);
  }

  Widget _homePage() {
    final now = DateTime.now();
    final nextPrayer = prayerTimes?.nextPrayer();

    return RefreshIndicator(
      onRefresh: _locate,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [navy, brown, blue],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text(
                  'السلام عليكم ورحمة الله',
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Text(
                  DateFormat('EEEE، d MMMM yyyy', 'ar').format(now),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  position == null
                      ? 'مواقيت الصلاة حولك'
                      : 'تم تحديد موقعك بنجاح',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'مواقيت الصلاة',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
          const SizedBox(height: 10),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error != null)
            Card(
              child: ListTile(
                title: Text(error!, textAlign: TextAlign.right),
                trailing: IconButton(
                  onPressed: _locate,
                  icon: Icon(Icons.refresh, color: navy),
                ),
              ),
            )
          else
            ...List.generate(prayerNames.length, (index) {
              final prayer = prayers[index];
              final isNext = prayer == nextPrayer;
              return Card(
                color: isNext ? warmPale : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isNext ? brown : const Color(0xFFE8F0F8),
                  ),
                ),
                child: ListTile(
                  leading: Icon(
                    index == 1
                        ? Icons.wb_sunny_outlined
                        : Icons.access_time,
                    color: isNext ? brown : navy,
                  ),
                  title: Text(
                    prayerNames[index],
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: navy,
                      fontWeight:
                          isNext ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  trailing: Text(
                    _formatTime(_prayerTime(prayer)),
                    style: TextStyle(
                      fontSize: 16,
                      color: navy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          Text(
            'قال رسول الله ﷺ: «أحب الأعمال إلى الله أدومها وإن قل»',
            textAlign: TextAlign.center,
            style: TextStyle(color: darkBrown, fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (!loading && error == null)
            TextButton.icon(
              onPressed: _locate,
              icon: const Icon(Icons.my_location),
              label: const Text('تحديث الموقع والمواقيت'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _homePage(),
      const QiblaPage(),
      const AzkarPage(),
      SettingsPage(
        method: method,
        onMethodChanged: _setMethod,
        onRefreshLocation: _locate,
        brownThemeEnabled: brownPaletteNotifier.value,
        onBrownThemeChanged: (enabled) async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('brown_palette_enabled', enabled);
          brownPaletteNotifier.value = enabled;
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'الصفى',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        backgroundColor: Colors.white,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.mosque_outlined),
            selectedIcon: Icon(Icons.mosque),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'القبلة',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            selectedIcon: Icon(Icons.auto_stories),
            label: 'الأذكار',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }
}

class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key});

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  Position? position;
  bool loading = true;
  String? error;

  static const double kaabaLatitude = 21.4225;
  static const double kaabaLongitude = 39.8262;

  @override
  void initState() {
    super.initState();
    _getPosition();
  }

  Future<void> _getPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('يرجى تفعيل خدمة الموقع.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('يلزم السماح بالوصول إلى الموقع لحساب اتجاه القبلة.');
      }

      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }

    if (mounted) setState(() => loading = false);
  }

  double _qiblaBearing(double latitude, double longitude) {
    final lat1 = latitude * math.pi / 180;
    final lat2 = kaabaLatitude * math.pi / 180;
    final deltaLongitude =
        (kaabaLongitude - longitude) * math.pi / 180;

    final y = math.sin(deltaLongitude);
    final x = math.cos(lat1) * math.tan(lat2) -
        math.sin(lat1) * math.cos(deltaLongitude);

    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error != null || position == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error ?? 'تعذر تحديد الموقع.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    loading = true;
                    error = null;
                  });
                  _getPosition();
                },
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    final targetBearing = _qiblaBearing(
      position!.latitude,
      position!.longitude,
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'اتجاه القبلة',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'اتجاه مكة المكرمة: ${targetBearing.toStringAsFixed(0)}°',
              style: TextStyle(color: navy, fontSize: 16),
            ),
            const SizedBox(height: 28),
            StreamBuilder<CompassEvent>(
              stream: FlutterCompass.events,
              builder: (context, snapshot) {
                final heading = snapshot.data?.heading;
                if (heading == null) {
                  return Column(
                    children: [
                      Icon(Icons.explore_off, size: 72, color: blue),
                      SizedBox(height: 12),
                      Text(
                        'البوصلة غير متاحة على هذا الجهاز أو تحتاج إلى معايرة.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  );
                }

                final rotation =
                    (targetBearing - heading) * math.pi / 180;

                return Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: const Color(0xFFD7E9F8), width: 3),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.explore_outlined,
                        size: 220,
                        color: Color(0xFFE9E0D9),
                      ),
                      Transform.rotate(
                        angle: rotation,
                        child: Icon(
                          Icons.navigation,
                          size: 112,
                          color: navy,
                        ),
                      ),
                      Positioned(
                        top: 18,
                        child: Text(
                          'N',
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 18,
                        child: Icon(Icons.mosque, color: brown, size: 24),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            const Text(
              'حرّك الهاتف بشكل أفقي للحصول على قراءة أفضل.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

class AzkarPage extends StatelessWidget {
  const AzkarPage({super.key});

  static const List<Map<String, String>> azkar = [
    {
      'title': 'ذكر الصباح',
      'text': 'أصبحنا وأصبح الملك لله، والحمد لله، لا إله إلا الله وحده لا شريك له.',
    },
    {
      'title': 'ذكر المساء',
      'text': 'أمسينا وأمسى الملك لله، والحمد لله، لا إله إلا الله وحده لا شريك له.',
    },
    {
      'title': 'التسبيح',
      'text': 'سبحان الله وبحمده، سبحان الله العظيم.',
    },
    {
      'title': 'الاستغفار',
      'text': 'أستغفر الله العظيم وأتوب إليه.',
    },
    {
      'title': 'الصلاة على النبي ﷺ',
      'text': 'اللهم صل وسلم على نبينا محمد.',
    },
    {
      'title': 'دعاء',
      'text': 'ربنا آتنا في الدنيا حسنة وفي الآخرة حسنة وقنا عذاب النار.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'الأذكار',
          textAlign: TextAlign.right,
          style: TextStyle(
            color: navy,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ...azkar.map(
          (zekr) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    zekr['title']!,
                    style: TextStyle(
                      color: brown,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    zekr['text']!,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 17, height: 1.8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.method,
    required this.onMethodChanged,
    required this.onRefreshLocation,
    required this.brownThemeEnabled,
    required this.onBrownThemeChanged,
  });

  final int method;
  final ValueChanged<int?> onMethodChanged;
  final VoidCallback onRefreshLocation;
  final bool brownThemeEnabled;
  final ValueChanged<bool> onBrownThemeChanged;

  static const List<String> methods = [
    'رابطة العالم الإسلامي',
    'الهيئة المصرية العامة للمساحة',
    'جامعة العلوم الإسلامية بكراتشي',
    'أم القرى - مكة المكرمة',
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'الإعدادات',
          textAlign: TextAlign.right,
          style: TextStyle(
            color: navy,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: SwitchListTile(
            value: brownThemeEnabled,
            onChanged: onBrownThemeChanged,
            secondary: Icon(Icons.palette_outlined, color: brown),
            title: const Text(
              'تفعيل اللون البني',
              textAlign: TextAlign.right,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'يمكنك تشغيل أو إيقاف المظهر البني في أي وقت',
              textAlign: TextAlign.right,
            ),
            activeThumbColor: brown,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'طريقة حساب مواقيت الصلاة',
                  style: TextStyle(
                    color: navy,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: method,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: List.generate(
                    methods.length,
                    (index) => DropdownMenuItem<int>(
                      value: index,
                      child: Text(
                        methods[index],
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ),
                  onChanged: onMethodChanged,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: Icon(Icons.my_location, color: navy),
            title: const Text(
              'تحديث الموقع',
              textAlign: TextAlign.right,
            ),
            subtitle: const Text(
              'إعادة تحديد موقعك لحساب المواقيت',
              textAlign: TextAlign.right,
            ),
            onTap: onRefreshLocation,
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: Text(
            'الصفى',
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
        ),
        const Center(
          child: Text(
            'نسأل الله أن يجعل هذا العمل نافعاً',
            style: TextStyle(color: Colors.black54),
          ),
        ),
      ],
    );
  }
}
