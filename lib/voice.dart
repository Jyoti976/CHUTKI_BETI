import 'dart:async';
import 'package:cryptography/cryptography.dart' show Sha256;
import 'login.dart' show sessionKey;
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'vault.dart';

const voiceChannel = MethodChannel('chutki/actions');
String? wakeCommand(String heard, String name) {
  final text = heard.trim();
  final aliases = {
    'Hey $name',
    'Hey Chutki Beti',
    'Hey Chutki',
    'हे चुटकी बेटी',
    'हे चुटकी',
    'मेरी प्यारी चुटकी',
    name,
    'Chutki Beti',
    'चुटकी बेटी',
    'Chutki',
    'चुटकी',
    'ଚୁଟକି',
    'চুটকি',
    'சுட்கி',
    'చుట్కీ',
  }.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final alias in aliases) {
    if (alias.isEmpty) continue;
    final match = RegExp(
      "^${RegExp.escape(alias)}"
      r'(?:[\s,!.।]+|$)',
      caseSensitive: false,
    ).firstMatch(text);
    if (match != null) return text.substring(match.end).trim();
  }
  return null;
}

double similarity(List a, List b) {
  if (a.length != 256 || b.length != 256) return -1;
  double ab = 0, aa = 0, bb = 0;
  for (int i = 0; i < a.length; i++) {
    final x = (a[i] as num).toDouble(), y = (b[i] as num).toDouble();
    ab += x * y;
    aa += x * x;
    bb += y * y;
  }
  final score = ab / sqrt(aa * bb);
  return score.isFinite ? score : -1;
}

const speakerVersion = 'wespeaker-resnet34-LM-f0c48c29';
bool voiceMatches(List samples, Map candidate) {
  if (candidate['model'] != speakerVersion ||
      samples.any((s) => s['model'] != speakerVersion)) {
    return false;
  }
  if (samples.isEmpty ||
      samples.any((s) => s['digest'] == candidate['digest'])) {
    return false;
  }
  return samples.every(
    (s) => similarity(s['vector'], candidate['vector']) >= .65,
  );
}

class VoiceScreen extends StatefulWidget {
  final String origin;
  const VoiceScreen({super.key, this.origin = ''});
  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

const profileKey = 'owner.speaker.v1';
List<Map> decodeProfile(String? raw) {
  if (raw == null) return [];
  final samples = (jsonDecode(raw) as List).cast<Map>();
  if (samples.length > 3 ||
      samples.any(
        (m) =>
            m['digest'] is! String ||
            m['vector'] is! List ||
            similarity(m['vector'], m['vector']) < .99,
      )) {
    throw const FormatException();
  }
  return samples.toList();
}

// The existing device-only enrollment stays under its original key.
Future<({String key, int? until})> speakerScope(String origin) async {
  final raw = await secure.read(key: sessionKey);
  if (raw == null) return (key: profileKey, until: null);
  final data = jsonDecode(raw);
  final sub = data['subject'];
  final expiry = data['until'];
  if (origin.isEmpty ||
      data['origin'] != origin ||
      sub is! String ||
      !RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(sub) ||
      expiry is! int ||
      expiry <= DateTime.now().millisecondsSinceEpoch) {
    throw StateError('Locked');
  }
  final hash = await Sha256().hash(utf8.encode('$origin/$sub'));
  return (key: '$profileKey.${base64UrlEncode(hash.bytes)}', until: expiry);
}

class _VoiceScreenState extends State<VoiceScreen> with WidgetsBindingObserver {
  Timer? expiry;
  String? storeKey;
  void lock() {
    if (!mounted) return;
    epoch++;
    expiry?.cancel();
    cancel();
    setState(() {
      storeKey = null;
      samples.clear();
      recording = playing = busy = review = false;
      status = 'प्रोफ़ाइल लॉक है। फिर से पहचान की पुष्टि करें।';
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      lock();
    }
  }

  Future<bool> stillAuthorized() async {
    try {
      final current = await speakerScope(widget.origin);
      if (mounted && storeKey == current.key) return true;
    } catch (_) {}
    lock();
    return false;
  }

  List<Map> samples = [];
  bool busy = true,
      review = false,
      damaged = false,
      recording = false,
      playing = false;
  String status = 'प्रोफ़ाइल देख रहे हैं…';
  int epoch = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  Future<void> load() async {
    final id = epoch;
    try {
      final scope = await speakerScope(widget.origin);
      final stored = await secure.read(key: scope.key);
      if (!mounted || id != epoch) return;
      final ms = scope.until == null
          ? 180000
          : min(180000, scope.until! - DateTime.now().millisecondsSinceEpoch);
      if (ms <= 0) {
        lock();
        return;
      }
      storeKey = scope.key;
      expiry = Timer(Duration(milliseconds: ms), lock);
      samples = decodeProfile(stored);
      status = samples.isEmpty
          ? 'Register दबाकर अपना पहला वाक्य बोलें।'
          : 'Check में नमूने सुनें या नई आवाज़ मिलाएँ।';
    } catch (_) {
      if (storeKey == null) {
        lock();
        return;
      }
      damaged = true;
      status = 'प्रोफ़ाइल पढ़ नहीं पाए। फिर कोशिश करें या Delete से हटाएँ।';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> cancel() async {
    try {
      await voiceChannel.invokeMethod('cancelVoice');
    } catch (_) {}
  }

  @override
  void dispose() {
    epoch++;
    cancel();
    samples.clear();
    expiry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<bool> ask(String title, String message, String button) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(button),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> save(List<Map> next) async {
    final id = epoch;
    if (!await stillAuthorized() || id != epoch) return;
    if (next.isEmpty) {
      await secure.delete(key: storeKey!);
    } else {
      await secure.write(key: storeKey!, value: jsonEncode(next));
    }
    if (!mounted || id != epoch) return;
    samples = next;
    damaged = false;
    review = next.isNotEmpty;
  }

  Future<void> act(String op, [int? index]) async {
    if (busy) return;
    final id = ++epoch;
    bool current() => mounted && epoch == id;
    setState(() {
      busy = true;
      status = 'फ़ोन पर पहचान की पुष्टि करें।';
    });
    try {
      if (op == 'Delete') {
        if (!await ask(
          index == null ? 'पूरी प्रोफ़ाइल हटाएँ?' : 'नमूना ${index + 1} हटाएँ?',
          index == null
              ? 'सभी रिकॉर्डिंग और पहचान का डेटा हट जाएगा।'
              : 'सिर्फ़ यह रिकॉर्डिंग और उसकी पहचान का डेटा हटेगा।',
          'Delete',
        )) {
          status = 'रद्द किया गया।';
          return;
        }
      }
      if (!current()) return;
      final authorized = await LocalAuthentication().authenticate(
        localizedReason: 'Authorize voice profile access',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (!current()) return;
      if (!await stillAuthorized() || !current()) return;
      if (!authorized) {
        status = 'पहचान की पुष्टि नहीं हुई।';
        return;
      }
      if (op == 'Delete') {
        await save(
          index == null ? <Map>[] : (List<Map>.of(samples)..removeAt(index)),
        );
        if (!current()) return;
        status = index == null
            ? 'प्रोफ़ाइल हटा दी गई।'
            : 'नमूना हट गया। बाकी ${samples.length}/3।';
        return;
      }
      if (op == 'Play') {
        setState(() {
          playing = true;
          status = 'नमूना ${index! + 1} बज रहा है…';
        });
        await voiceChannel.invokeMethod('playVoice', {
          'text': samples[index!]['audio'],
        });
        await Future<void>.delayed(const Duration(seconds: 4));
        if (current()) status = 'नमूना ${index + 1} सुना गया।';
        return;
      }
      final enrolling = op == 'Register';
      final consent = await ask(
        enrolling ? 'Register' : 'आवाज़ मिलाएँ',
        enrolling
            ? '4 सेकंड का अलग वाक्य बोलें। रिकॉर्डिंग और पहचान का डेटा एन्क्रिप्ट करके इसी फ़ोन में रखेंगे। आप इसे सुन और मिटा सकते हैं।'
            : '4 सेकंड का नया वाक्य बोलें। जाँच की रिकॉर्डिंग सेव नहीं होगी।',
        'Start microphone',
      );
      if (!current()) return;
      if (!await stillAuthorized() || !current()) return;
      if (!consent ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        status = 'रद्द किया गया।';
        return;
      }
      setState(() {
        recording = true;
        status = 'माइक चालू • 4 सेकंड बोलें…';
      });
      final sample = await voiceChannel
          .invokeMapMethod<String, dynamic>('sampleVoice', {
            'enrolling': enrolling,
          })
          .timeout(const Duration(seconds: 16));
      if (!current()) return;
      setState(() {
        recording = false;
      });
      if (sample == null ||
          sample['model'] != speakerVersion ||
          sample['digest'] is! String ||
          sample['vector'] is! List ||
          similarity(sample['vector'], sample['vector']) < .99) {
        status = 'नमूना नहीं मिला। फिर बोलें।';
        return;
      }
      if (samples.any((s) => s['digest'] == sample['digest'])) {
        status = 'यही नमूना पहले लिया गया है। नया वाक्य बोलें।';
        return;
      }
      final matches = voiceMatches(samples, sample);
      if (!enrolling) {
        final count = samples
            .where((s) => similarity(s['vector'], sample['vector']) >= .65)
            .length;
        status =
            '${matches ? "आवाज़ मिलती है" : "पूरा मिलान नहीं हुआ"} • $count/${samples.length} नमूने मिले।${samples.length < 3 ? " यह शुरुआती जाँच है।" : ""}';
        return;
      }
      if (samples.isNotEmpty && !matches) {
        status = 'पहले नमूने से आवाज़ नहीं मिली। शांत जगह पर फिर बोलें।';
        return;
      }
      if (samples.length >= 3 ||
          sample['audio'] is! String ||
          base64Decode(sample['audio']).length != 128000) {
        status = 'रिकॉर्डिंग सेव नहीं हुई।';
        return;
      }
      await save([...samples, sample]);
      if (!current()) return;
      status = 'नमूना ${samples.length}/3 सेव हुआ।';
    } catch (e) {
      if (current()) {
        status = switch (e) {
          PlatformException(code: 'permission') =>
            'Android Settings में माइक की अनुमति दें।',
          PlatformException(code: 'sample') =>
            'आवाज़ बहुत धीमी, तेज़ या अस्पष्ट थी। फिर बोलें।',
          _ => 'काम पूरा नहीं हुआ। बायोमेट्रिक, माइक और स्टोरेज जाँचें।',
        };
      }
    } finally {
      if (current()) {
        await cancel();
        if (current()) {
          setState(() {
            busy = false;
            recording = false;
            playing = false;
          });
        }
      }
    }
  }

  Widget row(int i) {
    final sample = samples[i];
    final audio = sample['audio'] is String;
    final levels = sample['levels'];
    return Card(
      child: Column(
        children: [
          ListTile(
            title: Text('नमूना ${i + 1}'),
            subtitle: Text(
              audio ? '4 सेकंड' : 'पुराना नमूना • ऑडियो उपलब्ध नहीं',
            ),
            leading: IconButton(
              tooltip: 'सुनें ${i + 1}',
              onPressed: busy || !audio ? null : () => act('Play', i),
              icon: const Icon(Icons.play_circle_outline),
            ),
            trailing: IconButton(
              tooltip: 'हटाएँ ${i + 1}',
              onPressed: busy ? null : () => act('Delete', i),
              icon: const Icon(Icons.delete_outline),
            ),
          ),
          if (levels is List && levels.length == 32)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                height: 28,
                child: Row(
                  children: [
                    for (final v in levels)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          height: 2 + 26 * sqrt((v as num).clamp(0, 100) / 100),
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Voice profile')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          samples.length == 3
              ? 'Registered • 3/3'
              : 'नमूने ${samples.length}/3',
        ),
        LinearProgressIndicator(value: busy ? null : samples.length / 3),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Semantics(liveRegion: true, child: Text(status)),
        ),
        if (storeKey == null)
          const SizedBox.shrink()
        else if (playing || recording)
          FilledButton(
            onPressed: () async {
              epoch++;
              await cancel();
              if (mounted) {
                setState(() {
                  playing = false;
                  recording = false;
                  busy = false;
                  status = 'रोक दिया गया।';
                });
              }
            },
            child: const Text('Stop'),
          )
        else ...[
          FilledButton(
            onPressed: busy || damaged || samples.length == 3
                ? null
                : () => act('Register'),
            child: const Text('Register'),
          ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () {
                    setState(() {
                      review = true;
                      status = samples.isEmpty
                          ? 'कोई नमूना सेव नहीं है।'
                          : '${samples.length} नमूने • ${samples.where((m) => m["audio"] is String).length} रिकॉर्डिंग सुन सकते हैं।';
                    });
                  },
            child: const Text('Check'),
          ),
          OutlinedButton(
            onPressed: busy || (!damaged && samples.isEmpty)
                ? null
                : () => act('Delete'),
            child: const Text('Delete'),
          ),
        ],
        if (review && samples.isNotEmpty) ...[
          for (int i = 0; i < samples.length; i++) row(i),
          FilledButton.tonal(
            onPressed: busy ? null : () => act('Compare'),
            child: const Text('नई आवाज़ मिलाएँ'),
          ),
        ],
        const SizedBox(height: 10),
        const Text(
          'लॉगिन और ऑफलाइन प्रोफ़ाइल अलग हैं। पुराने नमूने मूल ऑफलाइन प्रोफ़ाइल में रहेंगे। आवाज़ की तुलना प्रयोगात्मक है। इससे पहचान की पुष्टि या फ़ोन अनलॉक नहीं होता।',
        ),
      ],
    ),
  );
}

// A comparison belongs to this capture only. Never cache an authorization.
bool commandMatches(List samples, Map candidate) {
  if (samples.length != 3 ||
      samples.map((s) => s['digest']).toSet().length != 3 ||
      candidate['digest'] is! String ||
      (candidate['digest'] as String).isEmpty ||
      candidate.containsKey('audio') ||
      candidate['vector'] is! List) {
    return false;
  }
  return voiceMatches(samples, candidate);
}
