import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'vault.dart';

const voiceChannel = MethodChannel('chutki/actions');
String? wakeCommand(String heard, String name) {
  final text = heard.trim();
  for (final alias in {
    name,
    'Chutki Beti',
    'चुटकी बेटी',
    'Chutki',
    'चुटकी',
    'ଚୁଟକି',
    'চুটকি',
    'சுட்கி',
    'చుట్కీ',
  }) {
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

bool voiceMatches(List samples, Map candidate) {
  if (samples.isEmpty ||
      samples.any((s) => s['digest'] == candidate['digest'])) {
    return false;
  }
  return samples.every(
    (s) => similarity(s['vector'], candidate['vector']) >= .65,
  );
}

class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});
  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  String status = 'प्रोफ़ाइल देख रहे हैं…';
  bool registered = false, loading = true, listening = false;
  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    try {
      final value = await secure.read(key: key);
      registered = value != null;
      status = registered
          ? 'प्रोफ़ाइल सेव है। Check दबाकर नया वाक्य बोलें।'
          : 'Register दबाएँ और हर बार अलग वाक्य बोलें।';
    } catch (_) {
      status = 'प्रोफ़ाइल पढ़ नहीं पाए। फिर कोशिश करें।';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> cancelCapture() async {
    try {
      await voiceChannel.invokeMethod('cancelVoice');
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }

  Future<void> confirmDelete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('आवाज़ की प्रोफ़ाइल हटाएँ?'),
        content: const Text('सभी नमूने हट जाएँगे। दोबारा Register करना होगा।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await action('Delete');
  }

  bool busy = false;
  int epoch = 0;
  static const key = 'owner.speaker.v1';
  final pending = <Map>[];
  @override
  void dispose() {
    epoch++;
    cancelCapture();
    pending.clear();
    super.dispose();
  }

  Future<void> action(String op) async {
    if (busy) return;
    final id = ++epoch;
    setState(() {
      busy = true;
      status = 'फ़ोन पर पहचान की पुष्टि करें।';
    });
    try {
      final authorized = await LocalAuthentication().authenticate(
        localizedReason: 'Authorize voice profile access',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (!mounted || id != epoch) return;
      if (!authorized) {
        status = 'पहचान की पुष्टि नहीं हुई।';
        return;
      }
      if (op == 'Delete') {
        await secure.delete(key: key);
        pending.clear();
        registered = false;
        status = 'प्रोफ़ाइल और नमूने हटा दिए गए हैं।';
        return;
      }
      final stored = await secure.read(key: key);
      if (!mounted || id != epoch) return;
      registered = stored != null;
      if (op == 'Check' && stored == null) {
        status = 'पहले तीन नमूने पूरे करें।';
        return;
      }
      if (op == 'Register' && stored != null) {
        status = 'Delete your existing profile before replacing it.';
        return;
      }
      if (!mounted || id != epoch) return;
      final consent = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('$op voice'),
          content: const Text(
            'माइक 4 सेकंड के लिए चालू करें? अलग वाक्य बोलें। ऑडियो सेव नहीं होगा। आवाज़ की पहचान का डेटा इसी फ़ोन पर एन्क्रिप्ट करके रखा जाएगा।',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Start microphone'),
            ),
          ],
        ),
      );
      if (consent != true ||
          !mounted ||
          id != epoch ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        if (id == epoch) status = 'रद्द किया गया।';
        return;
      }
      setState(() {
        listening = true;
        status = 'माइक चालू • 4 सेकंड तक बोलें…';
      });
      final sample = await voiceChannel
          .invokeMapMethod<String, dynamic>('sampleVoice')
          .timeout(const Duration(seconds: 16));
      if (!mounted || id != epoch) return;
      listening = false;
      if (sample == null) {
        status = 'नमूना नहीं मिला। फिर बोलें।';
        return;
      }
      if (op == 'Check') {
        status = voiceMatches(jsonDecode(stored!), sample)
            ? 'आवाज़ मिलती है। इससे पहचान साबित नहीं होती।'
            : 'आवाज़ नहीं मिली या नमूना दोहराया गया।';
      } else {
        if (pending.isNotEmpty && !voiceMatches(pending, sample)) {
          status = 'नमूना अलग है या दोहराया गया। फिर कोशिश करें।';
          return;
        }
        pending.add(sample);
        if (pending.length == 3) {
          await secure.write(key: key, value: jsonEncode(pending));
          pending.clear();
          registered = true;
          status = 'तीनों नमूने पूरे हुए। प्रोफ़ाइल सेव है।';
        } else {
          status =
              'नमूना ${pending.length}/3 मिला। इसी स्क्रीन पर फिर Register दबाएँ।';
        }
      }
    } catch (e) {
      if (id == epoch) {
        if (pending.length == 3) pending.removeLast();
        status = switch (e) {
          PlatformException(code: 'permission') =>
            'Android Settings में माइक की अनुमति दें।',
          PlatformException(code: 'sample') =>
            'आवाज़ साफ़ नहीं मिली। शांत जगह पर फिर बोलें।',
          _ => 'काम पूरा नहीं हुआ। माइक, बायोमेट्रिक और स्टोरेज जाँचें।',
        };
      }
    } finally {
      if (mounted && id == epoch) {
        await cancelCapture();
        if (mounted && id == epoch) {
          setState(() {
            busy = false;
            listening = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Voice profile')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Voice profile • केवल इस फ़ोन पर',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (!loading) ...[
          Text(registered ? 'Registered • 3/3' : 'नमूने ${pending.length}/3'),
          LinearProgressIndicator(value: registered ? 1 : pending.length / 3),
        ],
        Card(
          child: ListTile(
            leading: Icon(
              listening
                  ? Icons.mic
                  : registered
                  ? Icons.verified_user_outlined
                  : Icons.info_outline,
            ),
            title: Semantics(liveRegion: true, child: Text(status)),
          ),
        ),
        if (listening) const LinearProgressIndicator(),
        if (!registered)
          const Text(
            'तीनों नमूने इसी स्क्रीन पर पूरे करें। बीच में वापस जाने पर अधूरे नमूने हट जाते हैं।',
          ),
        const SizedBox(height: 12),
        if (loading)
          const LinearProgressIndicator()
        else if (busy)
          FilledButton(
            onPressed: () async {
              epoch++;
              await cancelCapture();
              if (mounted) {
                setState(() {
                  busy = false;
                  listening = false;
                  status = 'रोक दिया गया।';
                });
              }
            },
            child: const Text('Stop'),
          )
        else ...[
          if (!registered)
            FilledButton(
              onPressed: () => action('Register'),
              child: const Text('Register'),
            ),
          if (registered)
            FilledButton(
              onPressed: () => action('Check'),
              child: const Text('Check'),
            ),
          if (registered || pending.isNotEmpty)
            OutlinedButton(
              onPressed: confirmDelete,
              child: const Text('Delete'),
            ),
        ],
        const Text(
          'ऑडियो रिकॉर्डिंग सेव नहीं होती। यह प्रयोगात्मक तुलना है। रिकॉर्ड की गई या कृत्रिम आवाज़ से गलत परिणाम आ सकता है। इससे फ़ोन अनलॉक नहीं होता।',
        ),
        const SizedBox(height: 24),
        const Text(
          'Speaker model by WeSpeaker • VoxCeleb ResNet34 LM, CC BY 4.0. Metadata added for sherpa-onnx.\nhttps://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM\nhttps://creativecommons.org/licenses/by/4.0/',
        ),
      ],
    ),
  );
}
