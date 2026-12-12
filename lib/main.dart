import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

void main() => runApp(const BsharVpnApp());

class VpnServer {
  final String host, ip, country, countryCode, ping, speed, sessions, config;
  VpnServer({
    required this.host, required this.ip, required this.country,
    required this.countryCode, required this.ping, required this.speed,
    required this.sessions, required this.config,
  });
}

class BsharVpnApp extends StatelessWidget {
  const BsharVpnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BSHAR PRO VPN',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00D6A0), brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF07111F),
        fontFamily: 'Roboto',
      ),
      home: const ServerPage(),
    );
  }
}

class ServerPage extends StatefulWidget {
  const ServerPage({super.key});
  @override
  State<ServerPage> createState() => _ServerPageState();
}

class _ServerPageState extends State<ServerPage> {
  List<VpnServer> servers = [];
  bool loading = false;
  String? error;
  VpnServer? selected;
  bool prepared = false;

  @override
  void initState() {
    super.initState();
    loadServers();
  }

  Future<void> loadServers() async {
    setState(() { loading = true; error = null; });
    try {
      final response = await http.get(
        Uri.parse('https://www.vpngate.net/api/iphone/'),
        headers: {'User-Agent': 'BSHAR-PRO-VPN/1.0'},
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        throw Exception('تعذر الوصول إلى مصدر الخوادم (${response.statusCode})');
      }
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      final lines = const LineSplitter().convert(text);
      final found = <VpnServer>[];
      for (final line in lines) {
        if (line.isEmpty || line.startsWith('*') || line.startsWith('#')) continue;
        final cells = _csv(line);
        if (cells.length < 15) continue;
        try {
          final encoded = cells[14].trim();
          if (encoded.isEmpty) continue;
          final config = utf8.decode(base64.decode(base64.normalize(encoded)));
          if (!config.contains('client') || !config.contains('remote ')) continue;
          found.add(VpnServer(
            host: cells[0],
            ip: cells[1],
            ping: cells[3],
            speed: cells[4],
            country: cells[5],
            countryCode: cells[6],
            sessions: cells[7],
            config: config,
          ));
        } catch (_) {}
      }
      found.sort((a, b) {
        final ap = int.tryParse(a.ping) ?? 999999;
        final bp = int.tryParse(b.ping) ?? 999999;
        return ap.compareTo(bp);
      });
      if (!mounted) return;
      setState(() {
        servers = found;
        loading = false;
        if (selected != null && !found.any((s) => s.ip == selected!.ip)) selected = null;
        if (found.isEmpty) error = 'لا توجد خوادم متاحة الآن. حاول التحديث لاحقًا.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; error = 'فشل تحميل الخوادم. تحقق من اتصال Wi-Fi ثم أعد المحاولة.'; });
    }
  }

  List<String> _csv(String line) {
    final result = <String>[];
    final field = StringBuffer();
    bool quoted = false;
    for (int i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') {
        if (quoted && i + 1 < line.length && line[i + 1] == '"') {
          field.write('"'); i++;
        } else {
          quoted = !quoted;
        }
      } else if (c == ',' && !quoted) {
        result.add(field.toString()); field.clear();
      } else {
        field.write(c);
      }
    }
    result.add(field.toString());
    return result;
  }

  Future<void> exportProfile(VpnServer server) async {
    try {
      final bytes = utf8.encode(server.config);
      await Share.shareXFiles(
        [XFile.fromData(bytes, mimeType: 'application/x-openvpn-profile', name: 'BSHAR-${server.countryCode}-${server.ip}.ovpn')],
        text: 'ملف إعداد خادم VPN من BSHAR PRO. افتحه باستخدام OpenVPN for Android.',
        subject: 'BSHAR PRO VPN profile',
      );
      if (!mounted) return;
      setState(() { selected = server; prepared = true; });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر مشاركة ملف الخادم. حاول مرة أخرى.')),
      );
    }
  }

  String _speed(String value) {
    final n = double.tryParse(value) ?? 0;
    if (n <= 0) return 'غير معروف';
    return '${(n / 1000000).toStringAsFixed(1)} Mbps';
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('BSHAR PRO VPN', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          centerTitle: true,
          actions: [IconButton(onPressed: loading ? null : loadServers, icon: const Icon(Icons.refresh))],
        ),
        body: RefreshIndicator(
          onRefresh: loadServers,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF103B3B), Color(0xFF10213B)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFF1B7669)),
                ),
                child: Column(children: [
                  const Icon(Icons.shield_moon_outlined, size: 58, color: Color(0xFF00E0A8)),
                  const SizedBox(height: 10),
                  const Text('تصفح الخوادم المجانية', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(loading ? 'جارٍ البحث عن خوادم...' : '${servers.length} خادم متاح حاليًا', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 16),
                  SizedBox(width: double.infinity, child: FilledButton.icon(
                    onPressed: loading ? null : loadServers,
                    icon: const Icon(Icons.radar),
                    label: const Text('البحث عن أفضل الخوادم'),
                  )),
                ]),
              ),
              const SizedBox(height: 18),
              if (prepared && selected != null)
                Card(color: const Color(0xFF12352F), child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    const Icon(Icons.check_circle, color: Color(0xFF00E0A8)),
                    const SizedBox(width: 10),
                    Expanded(child: Text('تم تجهيز ملف الخادم ${selected!.country}. افتحه في تطبيق OpenVPN لتأكيد الاتصال.')),
                  ]),
                )),
              if (loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
              if (error != null) Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  const Icon(Icons.wifi_off, size: 38, color: Colors.orangeAccent),
                  const SizedBox(height: 8),
                  Text(error!, textAlign: TextAlign.center),
                  TextButton(onPressed: loadServers, child: const Text('إعادة المحاولة')),
                ]),
              ),
              if (!loading && servers.isNotEmpty) ...[
                const Text('الخوادم المتاحة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...servers.take(60).map((server) => Card(
                  margin: const EdgeInsets.only(bottom: 9),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF153B39),
                      child: Text(server.countryCode.isEmpty ? 'VPN' : server.countryCode, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    title: Text(server.country, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${server.ip}  •  Ping: ${server.ping} ms\nالسرعة: ${_speed(server.speed)}  •  مستخدمون: ${server.sessions}'),
                    isThreeLine: true,
                    trailing: IconButton(
                      tooltip: 'تجهيز ملف الاتصال',
                      onPressed: () => exportProfile(server),
                      icon: const Icon(Icons.download_for_offline, color: Color(0xFF00D6A0)),
                    ),
                    onTap: () => exportProfile(server),
                  ),
                )),
              ],
              const SizedBox(height: 12),
              const Text(
                'ملاحظة: هذه خوادم عامة مجانية وقد تتوقف أو تكون بطيئة. يجب أن يكون لديك اتصال Wi-Fi بالإنترنت. اختر خادمًا ثم افتح ملفه باستخدام OpenVPN for Android؛ هذا التطبيق لا ينشئ إنترنت مجانيًا ولا يتصل تلقائيًا داخل التطبيق.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
