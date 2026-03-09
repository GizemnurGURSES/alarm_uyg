import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:alarm/alarm.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:usage_stats/usage_stats.dart';
import 'package:device_apps/device_apps.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- TASARIM VE AYARLAR ---
class AppConfig {
  static Color primaryColor = const Color(0xFF00E5FF);
  static const Color scaffoldBg = Color(0xFF0B101E);
  static const Color cardBg = Color(0xFF161F30);
  static Color get borderColor => primaryColor.withValues(alpha: 0.1);
  static String defaultAudioPath = 'assets/sounds/alarm.mp3';
  static String defaultAudioName = 'Radar';
  static double alarmVolume = 0.7;
  static bool increasingVolume = false;
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Alarm.init();

  // 1. İZİN KONTROLÜ SADECE BİR SEFERLİK
  final prefs = await SharedPreferences.getInstance();
  bool isFirstRun = prefs.getBool('first_run') ?? true;

  Alarm.ringStream.stream.listen((settings) {
    if (navigatorKey.currentState != null) {
      navigatorKey.currentState!.push(
        MaterialPageRoute(builder: (context) => AlarmRingScreen(settings: settings)),
      );
    }
  });

  runApp(WakeUpProApp(startScreen: isFirstRun ? const PermissionScreen() : const HomeScreen()));
}

class WakeUpProApp extends StatelessWidget {
  final Widget startScreen;
  const WakeUpProApp({super.key, required this.startScreen});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'WakeUp Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppConfig.scaffoldBg,
      ),
      home: startScreen,
    );
  }
}

// --- 1. İZİNLER EKRANI ---
class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});
  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> with WidgetsBindingObserver {
  bool _notif = false, _usage = false, _overlay = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final n = await Permission.notification.isGranted;
    final u = await UsageStats.checkUsagePermission() ?? false;
    final o = await Permission.systemAlertWindow.isGranted;
    if (mounted) setState(() { _notif = n; _usage = u; _overlay = o; });
  }

  Future<void> _completePermissions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('first_run', false);
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const WelcomeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    bool all = _notif && _usage && _overlay;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            children: [
              _buildHeader(),
              const SizedBox(height: 40),
              Expanded(
                child: ListView(
                  children: [
                    _permTile(Icons.notifications_none_outlined, 'Bildirim İzni', 'Gereklidir.', _notif, () => openAppSettings()),
                    const SizedBox(height: 16),
                    _permTile(Icons.visibility_outlined, 'Kullanım Verileri', 'Takip içindir.', _usage, () => UsageStats.grantUsagePermission()),
                    const SizedBox(height: 16),
                    _permTile(Icons.layers_outlined, 'Üstte Gösterme', 'Fırlama içindir.', _overlay, () => Permission.systemAlertWindow.request()),
                  ],
                ),
              ),
              _buildContinueButton(all),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() => Column(children: [
    Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: AppConfig.cardBg, shape: BoxShape.circle, border: Border.all(color: AppConfig.borderColor)), child: Icon(Icons.shield_outlined, size: 50, color: AppConfig.primaryColor)),
    const SizedBox(height: 24),
    const Text('İzinler', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
  ]);

  Widget _permTile(IconData icon, String title, String desc, bool ok, VoidCallback onTap) => Container(
    padding: const EdgeInsets.all(16),
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(color: AppConfig.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppConfig.borderColor)),
    child: Row(children: [
      Icon(icon, color: ok ? Colors.greenAccent : Colors.white60),
      const SizedBox(width: 16),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title), Text(desc, style: const TextStyle(fontSize: 11, color: Colors.white54))])),
      ok ? const Icon(Icons.check_circle, color: Colors.greenAccent) : ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppConfig.primaryColor, foregroundColor: Colors.black), onPressed: onTap, child: const Text("İzin Ver")),
    ]),
  );

  Widget _buildContinueButton(bool isActive) => SizedBox(
    width: double.infinity, height: 55,
    child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: isActive ? AppConfig.primaryColor : Colors.white12, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        onPressed: isActive ? _completePermissions : null,
        child: Text('Hadi Başlayalım!', style: TextStyle(color: isActive ? Colors.black : Colors.white24, fontWeight: FontWeight.bold))),
  );
}

// --- 2. HOŞ GELDİN ---
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Icon(Icons.notifications_active_outlined, size: 60, color: AppConfig.primaryColor),
              const SizedBox(height: 16),
              const Text("Hoş Geldin! 👋", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text("Uygulama seni uyanık tutmak için tasarlandı.", textAlign: TextAlign.center, style: TextStyle(color: Colors.white70))),
              const SizedBox(height: 32),
              _buildGuideBox(),
              const Spacer(),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppConfig.primaryColor, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const HomeScreen())),
                child: const Text("Hadi alarmını kur! ⏰", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGuideBox() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppConfig.cardBg, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        Row(children: [Icon(Icons.auto_awesome, size: 20, color: AppConfig.primaryColor), const SizedBox(width: 8), const Text("Nasıl Çalışır?", style: TextStyle(fontWeight: FontWeight.bold))]),
        const SizedBox(height: 20),
        _step("1", "Alarmını kur ve uyanma günlerini seç."),
        _step("2", "Gerekirse uygulama görevi ve süre ekle."),
        _step("3", "Ayarlar'dan kendi favori rengini seç."),
        _step("4", "Görevi tamamla ve günü yakala! 🎉"),
      ]),
    );
  }

  Widget _step(String n, String t) => Padding(padding: const EdgeInsets.only(bottom: 16), child: Row(children: [CircleAvatar(radius: 12, backgroundColor: Colors.teal.withValues(alpha: 0.2), child: Text(n, style: TextStyle(fontSize: 12, color: AppConfig.primaryColor))), const SizedBox(width: 12), Expanded(child: Text(t, style: const TextStyle(fontSize: 13, color: Colors.white70)))]));
}

// --- 3. ANA SAYFA (PASİFLEŞTİRME EKLENDİ) ---
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<AlarmSettings> alarms = [];

  @override
  void initState() {
    super.initState();
    _refreshAlarms();
  }

  Future<void> _refreshAlarms() async {
    final res = await Alarm.getAlarms();
    setState(() {
      alarms = res;
      alarms.sort((a, b) => a.dateTime.compareTo(b.dateTime));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Alarmlar", style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.settings, size: 20)),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (c) => const SettingsScreen()));
              setState(() {}); // Tema rengi güncellenirse diye
              _refreshAlarms();
            },
          ),
          const SizedBox(width: 16),
        ],
        backgroundColor: Colors.transparent,
      ),
      body: alarms.isEmpty ? const Center(child: Text("Alarm bulunmuyor.")) : ListView.builder(padding: const EdgeInsets.all(16), itemCount: alarms.length, itemBuilder: (context, i) => _alarmCard(alarms[i])),
      floatingActionButton: FloatingActionButton.extended(backgroundColor: AppConfig.primaryColor, onPressed: () => _editAlarm(), icon: const Icon(Icons.alarm_add, color: Colors.black), label: const Text("Alarm Kur", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
    );
  }

  Widget _alarmCard(AlarmSettings a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppConfig.cardBg, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppConfig.borderColor)),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: () => _editAlarm(a),
        title: Text("${a.dateTime.hour.toString().padLeft(2,'0')}:${a.dateTime.minute.toString().padLeft(2,'0')}", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: AppConfig.primaryColor)),
        subtitle: const Text("Akıllı Alarm"),
        trailing: Switch(
          value: true,
          activeColor: AppConfig.primaryColor,
          onChanged: (v) async {
            if (!v) {
              await Alarm.stop(a.id); // ALARMI PASİFLEŞTİR (DURDUR)
              _refreshAlarms();
            }
          },
        ),
      ),
    );
  }

  Future<void> _editAlarm([AlarmSettings? a]) async {
    await showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (context) => AlarmEditor(existing: a));
    _refreshAlarms();
  }
}

/// --- 4. ALARM EDİTÖRÜ (SÜRE MANTIĞI GÜNCELLENDİ) ---
class AlarmEditor extends StatefulWidget {
  final AlarmSettings? existing;
  const AlarmEditor({super.key, this.existing});
  @override
  State<AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<AlarmEditor> {
  TimeOfDay time = const TimeOfDay(hour: 08, minute: 00);
  bool useApp = false;

  // YENİ MANTIK: Test süresi artık hedef süreden daha büyük/eşit olacak şekilde ayarlandı.
  double testDur = 5; // Üst limit / Test süresi
  int targetUsage = 3; // Uygulamada kalması gereken alt limit süresi

  int snoozeMinutes = 5;
  int repeatCount = 3;
  Application? selectedApp;
  List<bool> days = [true, true, true, true, true, false, false];
  final List<String> dayLabels = ["P", "S", "Ç", "P", "C", "C", "P"];

  @override
  void initState() {
    super.initState();
    if(widget.existing != null) time = TimeOfDay.fromDateTime(widget.existing!.dateTime);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: const BoxDecoration(color: AppConfig.cardBg, borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      child: SingleChildScrollView(
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(widget.existing == null ? "Yeni Alarm" : "Alarmı Düzenle", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))
          ]),
          SizedBox(
            height: 150,
            child: CupertinoTheme(
              data: CupertinoThemeData(brightness: Brightness.dark, textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: TextStyle(color: AppConfig.primaryColor, fontSize: 40, fontWeight: FontWeight.bold))),
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: true,
                onDateTimeChanged: (DateTime newDate) => setState(() => time = TimeOfDay.fromDateTime(newDate)),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text("Tekrar günleri", style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(7, (i) => _dayBtn(i))),

          const SizedBox(height: 20),
          _pickerRow("Erteleme Süresi", "$snoozeMinutes dk", () => _showIntPicker("Erteleme (dk)", 1, 30, snoozeMinutes, (v) => setState(() => snoozeMinutes = v))),
          _pickerRow("Tekrar Sayısı", "$repeatCount Kez", () => _showIntPicker("Tekrar Sayısı", 1, 10, repeatCount, (v) => setState(() => repeatCount = v))),

          const SizedBox(height: 20),
          SwitchListTile(title: const Text("Uygulama Seçmek İster misin?"), value: useApp, onChanged: (v) => setState(() => useApp = v), activeColor: AppConfig.primaryColor, contentPadding: EdgeInsets.zero),

          if (useApp) ...[
            _buildAppSelector(),
            // TEST SÜRESİ SLIDERI
            _slider("Test Süresi (Üst Limit)", testDur, 3, 15, (v) {
              setState(() {
                testDur = v;
                // Eğer hedef kullanım süresi yeni test süresinden büyükse, onu aşağı çekiyoruz.
                if (targetUsage >= testDur) targetUsage = (testDur - 2).toInt();
              });
            }),
            _buildUsageSelector(),
          ],
          const SizedBox(height: 40),
          Row(children: [
            if (widget.existing != null) ...[
              Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red.withValues(alpha: 0.1), foregroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Colors.redAccent))), onPressed: _delete, child: const Text("SİL", style: TextStyle(fontWeight: FontWeight.bold)))),
              const SizedBox(width: 12),
            ],
            Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppConfig.primaryColor, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), onPressed: _save, child: Text(widget.existing == null ? "ALARM KUR" : "KAYDET", style: const TextStyle(fontWeight: FontWeight.bold)))),
          ]),
        ]),
      ),
    );
  }

  // Uygulamada kalma süresi (Hedef) artık Test süresinden küçük seçenekler sunuyor
  Widget _buildUsageSelector() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const SizedBox(height: 20),
    const Text("Uygulamada kaç dakika kalmalısın?", style: TextStyle(fontSize: 13, color: Colors.white70)),
    const SizedBox(height: 16),
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [targetUsage - 2, targetUsage - 1, targetUsage, targetUsage + 1, targetUsage + 2]
            .where((m) => m > 0 && m < testDur) // Sadece 0'dan büyük ve Test süresinden küçük olanları göster
            .take(5).map((m) {
          bool isSel = targetUsage == m;
          return InkWell(
            onTap: () => setState(() => targetUsage = m),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: isSel ? AppConfig.primaryColor : Colors.white12, borderRadius: BorderRadius.circular(20)),
              child: Text("${m} dk", style: TextStyle(color: isSel ? Colors.black : Colors.white, fontWeight: FontWeight.bold)),
            ),
          );
        }).toList()),
  ]);

  // Yardımcı widgetlar ve fonksiyonlar (Değişmedi)
  Widget _dayBtn(int i) => InkWell(onTap: () => setState(() => days[i] = !days[i]), child: CircleAvatar(radius: 18, backgroundColor: days[i] ? AppConfig.primaryColor : Colors.white12, child: Text(dayLabels[i], style: TextStyle(color: days[i] ? Colors.black : Colors.white, fontSize: 12, fontWeight: FontWeight.bold))));
  Widget _pickerRow(String label, String value, VoidCallback onTap) => ListTile(title: Text(label, style: const TextStyle(fontSize: 14)), trailing: Text(value, style: TextStyle(color: AppConfig.primaryColor, fontWeight: FontWeight.bold)), onTap: onTap, contentPadding: EdgeInsets.zero);
  void _showIntPicker(String title, int min, int max, int current, ValueChanged<int> onSelect) {
    showModalBottomSheet(context: context, backgroundColor: AppConfig.cardBg, builder: (c) => SizedBox(height: 250, child: Column(children: [
      Padding(padding: const EdgeInsets.all(16), child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
      Expanded(child: CupertinoPicker(itemExtent: 40, scrollController: FixedExtentScrollController(initialItem: current - min), onSelectedItemChanged: (i) => onSelect(i + min), children: List.generate(max - min + 1, (i) => Center(child: Text("${i + min}"))))),
    ])));
  }
  Widget _buildAppSelector() => InkWell(
    onTap: _showAppPicker,
    child: Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        selectedApp is ApplicationWithIcon ? Image.memory((selectedApp as ApplicationWithIcon).icon, width: 24) : Icon(Icons.apps, color: AppConfig.primaryColor),
        const SizedBox(width: 12),
        Text(selectedApp?.appName ?? "Uygulama Seç"),
        const Spacer(),
        const Icon(Icons.chevron_right, color: Colors.white24)
      ]),
    ),
  );
  void _showAppPicker() async {
    List<Application> apps = await DeviceApps.getInstalledApplications(onlyAppsWithLaunchIntent: true, includeSystemApps: true, includeAppIcons: true);
    if (!mounted) return;
    showModalBottomSheet(context: context, backgroundColor: AppConfig.cardBg, builder: (c) => ListView.builder(itemCount: apps.length, itemBuilder: (c, i) => ListTile(
      leading: apps[i] is ApplicationWithIcon ? Image.memory((apps[i] as ApplicationWithIcon).icon, width: 30) : null,
      title: Text(apps[i].appName),
      onTap: () { setState(() => selectedApp = apps[i]); Navigator.pop(c); },
    )));
  }
  Widget _slider(String t, double v, double min, double max, ValueChanged<double> onChanged) => Column(children: [
    const SizedBox(height: 24),
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(t, style: const TextStyle(fontSize: 13, color: Colors.white70)), Text("${v.toInt()} dk", style: TextStyle(color: AppConfig.primaryColor))]),
    Slider(value: v, min: min, max: max, divisions: (max - min).toInt(), onChanged: onChanged, activeColor: AppConfig.primaryColor),
  ]);
  Future<void> _save() async {
    final now = DateTime.now();
    DateTime dt = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    if (dt.isBefore(now)) dt = dt.add(const Duration(days: 1));
    final settings = AlarmSettings(
        id: widget.existing?.id ?? DateTime.now().millisecondsSinceEpoch % 10000,
        dateTime: dt,
        assetAudioPath: AppConfig.defaultAudioPath,
        loopAudio: true,
        vibrate: true,
        volume: AppConfig.alarmVolume,
        notificationSettings: NotificationSettings(
            title: 'Uyanma Vakti!',
            body: useApp ? 'Görev: ${selectedApp?.appName ?? "Uygulama"}' : 'Gün başlıyor.',
            stopButton: 'Kapat'
        )
    );
    await Alarm.set(alarmSettings: settings);
    if (mounted) Navigator.pop(context);
  }
  Future<void> _delete() async { if (widget.existing != null) { await Alarm.stop(widget.existing!.id); if (mounted) Navigator.pop(context); } }
}

// --- 5. AYARLAR EKRANI (TEMA RENGİ VE ARTAN SES) ---
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Ayarlar"), backgroundColor: Colors.transparent),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section("SES VE TİTREŞİM"),
          _card([
            ListTile(leading: const Icon(Icons.music_note), title: const Text("Varsayılan Alarm Sesi"), trailing: Text("${AppConfig.defaultAudioName} >"), onTap: _pickAudio),
            SwitchListTile(title: const Text("Artan Ses Özelliği"), subtitle: const Text("Yavaşça yükselir."), value: AppConfig.increasingVolume, onChanged: (v) => setState(() => AppConfig.increasingVolume = v), activeColor: AppConfig.primaryColor),
            Column(children: [
              Padding(padding: const EdgeInsets.fromLTRB(16,16,16,0), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text("Alarm Ses Seviyesi"), Text("${(AppConfig.alarmVolume * 100).toInt()}%")])),
              Slider(value: AppConfig.alarmVolume, onChanged: (v) => setState(() => AppConfig.alarmVolume = v), activeColor: AppConfig.primaryColor),
            ]),
          ]),
          const SizedBox(height: 24),
          _section("GÖRÜNÜM"),
          _card([
            _colorExpansion("Uygulama Vurgu Rengi", {
              "Siber Mavi": const Color(0xFF00E5FF),
              "Nane Yeşili": const Color(0xFF00FF88),
              "Sıcak Turuncu": Colors.orangeAccent,
              "Asil Mor": Colors.purpleAccent,
              "Ateş Kırmızısı": Colors.redAccent,
            }),
          ]),
          const SizedBox(height: 24),
          _section("DİĞER"),
          _card([_tile(Icons.info_outline, "Uygulama Sürümü", "v1.1.0")]),
        ],
      ),
    );
  }

  Widget _colorExpansion(String title, Map<String, Color> options) => ExpansionTile(
    title: Text(title),
    leading: CircleAvatar(backgroundColor: AppConfig.primaryColor, radius: 10),
    children: options.entries.map((e) => ListTile(
      leading: CircleAvatar(backgroundColor: e.value, radius: 12),
      title: Text(e.key),
      trailing: AppConfig.primaryColor == e.value ? Icon(Icons.check, color: AppConfig.primaryColor) : null,
      onTap: () { setState(() => AppConfig.primaryColor = e.value); },
    )).toList(),
  );

  Future<void> _pickAudio() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: false);
    if (result != null && result.files.single.path != null) {
      setState(() { AppConfig.defaultAudioPath = result.files.single.path!; AppConfig.defaultAudioName = result.files.single.name; });
    }
  }

  Widget _section(String t) => Padding(padding: const EdgeInsets.only(left: 8, bottom: 8), child: Text(t, style: TextStyle(color: AppConfig.primaryColor, fontSize: 12, fontWeight: FontWeight.bold)));
  Widget _card(List<Widget> children) => Container(decoration: BoxDecoration(color: AppConfig.cardBg, borderRadius: BorderRadius.circular(16)), child: Column(children: children));
  Widget _tile(IconData i, String t, String sub) => ListTile(leading: Icon(i, size: 20), title: Text(t), trailing: Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12)));
}

// --- 6. ÇALMA EKRANI (DİNAMİK BUTONLAR) ---
class AlarmRingScreen extends StatelessWidget {
  final AlarmSettings settings;

  const AlarmRingScreen({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    bool hasAppTask = settings.notificationSettings.body.contains("Görev");

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Spacer(),
          const Icon(Icons.alarm, size: 100, color: Colors.redAccent),
          const SizedBox(height: 40),
          Text("${settings.dateTime.hour}:${settings.dateTime.minute
              .toString()
              .padLeft(2, '0')}", style: const TextStyle(
              fontSize: 60, fontWeight: FontWeight.bold)),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(children: [
              if (hasAppTask) ...[
                _ringBtn("GÖREVE BAŞLA", Colors.green, () async {
                  await Alarm.stop(settings.id);
                  await DeviceApps.openApp(
                      "com.instagram.android"); // Değiştirilebilir
                  if (context.mounted) Navigator.pop(context);
                }),
                const SizedBox(height: 16),
                _ringBtn("ERTELE (5 DK)", Colors.white12, () {
                  Alarm.set(alarmSettings: settings.copyWith(dateTime: DateTime
                      .now().add(const Duration(minutes: 5))));
                  Navigator.pop(context);
                }),
              ] else
                ...[
                  _ringBtn("DURDUR", Colors.redAccent, () async {
                    await Alarm.stop(settings.id);
                    if (context.mounted) Navigator.pop(context);
                  }),
                  const SizedBox(height: 16),
                  _ringBtn("ERTELE", Colors.white12, () {
                    Alarm.set(alarmSettings: settings.copyWith(
                        dateTime: DateTime.now().add(
                            const Duration(minutes: 5))));
                    Navigator.pop(context);
                  }),
                ],
            ]),
          ),
          const SizedBox(height: 60),
        ]),
      ),
    );
  }

  Widget _ringBtn(String t, Color c, VoidCallback onTap) =>
      SizedBox(width: double.infinity,
          height: 65,
          child: ElevatedButton(style: ElevatedButton.styleFrom(
              backgroundColor: c,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20))),
              onPressed: onTap,
              child: Text(t, style: const TextStyle(fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white))));
}
