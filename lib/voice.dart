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
  String status = 'No samples captured.';
  bool busy = false;
  int epoch = 0;
  static const key = 'owner.speaker.v1';
  final pending = <Map>[];
  @override
  void dispose() {
    epoch++;
    voiceChannel.invokeMethod('cancelVoice');
    pending.clear();
    super.dispose();
  }

  Future<void> action(String op) async {
    if (busy) return;
    final id = ++epoch;
    setState(() => busy = true);
    try {
      final authorized = await LocalAuthentication().authenticate(
        localizedReason: 'Authorize voice profile access',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (!mounted || id != epoch || !authorized) return;
      if (op == 'Delete') {
        pending.clear();
        await secure.delete(key: key);
        status = 'Voice profile deleted.';
        return;
      }
      final stored = await secure.read(key: key);
      if (op == 'Check' && stored == null) {
        status = 'Register three samples first.';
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
            'Allow four seconds of microphone use now? Speak a different sentence. No recording is saved. Registration stores an encrypted voice template and sample fingerprints on this device.',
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
        return;
      }
      setState(() => status = 'Listening for 4 seconds… Speak now.');
      final sample = await voiceChannel
          .invokeMapMethod<String, dynamic>('sampleVoice')
          .timeout(const Duration(seconds: 16));
      if (!mounted || id != epoch || sample == null) return;
      if (op == 'Check') {
        status = voiceMatches(jsonDecode(stored!), sample)
            ? 'Similar voice. Identity is not proven.'
            : 'No match or duplicate recording.';
      } else {
        if (pending.isNotEmpty && !voiceMatches(pending, sample)) {
          status = 'Inconsistent or duplicate sample. Try again.';
          return;
        }
        pending.add(sample);
        if (pending.length == 3) {
          await secure.write(key: key, value: jsonEncode(pending));
          pending.clear();
          status = 'Registered on this device.';
        } else {
          status =
              'Sample ${pending.length} of 3 saved in memory. Tap Register again.';
        }
      }
    } catch (_) {
      pending.clear();
      status =
          'Unable to finish. Check microphone permission, biometrics and sound quality.';
    } finally {
      if (mounted && id == epoch) {
        await voiceChannel.invokeMethod('cancelVoice');
        if (mounted) setState(() => busy = false);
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
          'Experimental • Local only',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const Text(
          'Register three short samples, then check a new sentence. Playback or a synthetic voice may fool this comparison. It never unlocks your device or authorizes an action.',
        ),
        const SizedBox(height: 24),
        Text(status),
        const SizedBox(height: 16),
        if (busy)
          FilledButton(
            onPressed: () async {
              epoch++;
              await voiceChannel.invokeMethod('cancelVoice');
              if (mounted) {
                setState(() {
                  busy = false;
                  status = 'Stopped';
                });
              }
            },
            child: const Text('Stop'),
          )
        else
          for (final op in ['Register', 'Check', 'Delete'])
            OutlinedButton(onPressed: () => action(op), child: Text(op)),
        const SizedBox(height: 24),
        const Text(
          'Speaker model by WeSpeaker • VoxCeleb ResNet34 LM, CC BY 4.0. Metadata added for sherpa-onnx.\nhttps://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM\nhttps://creativecommons.org/licenses/by/4.0/',
        ),
      ],
    ),
  );
}
