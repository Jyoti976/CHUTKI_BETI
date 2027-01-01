import 'voice_style.dart';
import 'chat_turn.dart';
import 'chat_request.dart';
import 'login.dart';
import 'chat_consent.dart';
import 'voice.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'domain.dart';
import 'books.dart';
import 'vault.dart';

const bridge = MethodChannel('chutki/actions');
const configuredOrigin = String.fromEnvironment('CHAT_ORIGIN');
const server = configuredOrigin == ''
    ? 'https://chutki-beti-976.onrender.com'
    : configuredOrigin;
const defaultName = 'Chutki Beti';
const palette = [Color(0xff913c60), Color(0xff006861), Color(0xff51449a)];
void main() =>
    runApp(const MonthlyLogin(login: OnlineLogin(server), child: Chutki()));

class Chutki extends StatefulWidget {
  const Chutki({super.key});
  @override
  State<Chutki> createState() => _ChutkiState();
}

class _ChutkiState extends State<Chutki> with WidgetsBindingObserver {
  final input = TextEditingController();
  final speech = SpeechToText();
  final tts = FlutterTts();
  final nav = GlobalKey<NavigatorState>();
  ChatTurn? lastOnline;
  Map? balance;
  bool followUp = false;
  void forgetOnline() {
    lastOnline = null;
    followUp = false;
    balance = null;
  }

  final messages = <(bool, String)>[];
  HttpClient? client;
  String name = defaultName,
      lang = 'hi-IN',
      phase = 'Sleeping',
      file = '',
      father = '',
      user = '';
  int color = 0, epoch = 0;
  double rate = .48, pitch = 1;
  bool previewing = false;
  final favorites = <String, String>{};
  bool demo = false, voice = true, busy = false;
  Uint8List? avatar;
  Map<String, dynamic> savedPrefs = {};
  BuildContext get page => nav.currentState!.overlay!.context;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    restore();
    loadDefault();
    loadWallpaper();
    WidgetsBinding.instance.addPostFrameCallback((_) => setupMic());
  }

  Uint8List? wallpaper;
  Future<void> loadWallpaper() async {
    try {
      final data = await secure.read(key: 'wallpaper');
      if (data != null && mounted) {
        setState(() => wallpaper = base64Decode(data));
      }
    } catch (_) {
      if (mounted) notice('Background unavailable');
    }
  }

  Uint8List? supplied;
  Future<void> loadDefault() async {
    try {
      final photo = await rootBundle.load('assets/chutki.jpg');
      if (mounted) {
        setState(
          () => supplied = photo.buffer.asUint8List(
            photo.offsetInBytes,
            photo.lengthInBytes,
          ),
        );
      }
    } on FlutterError {
      try {
        final v = await secure.read(key: 'portrait');
        if (v != null && mounted) {
          setState(() => supplied = base64Decode(v));
        }
      } catch (_) {}
    }
  }

  Future<void> restore() async {
    try {
      final data = jsonDecode(await secure.read(key: 'prefs') ?? '{}');
      if (!mounted) return;
      setState(() {
        savedPrefs = data;
        lang = data['lang'] ?? lang;
        father = data['father'] ?? '';
        user = data['user'] ?? '';
        final stored = data['voiceFavorites'];
        if (stored is Map) {
          for (final locale in languages.values) {
            if (stored[locale] is String) favorites[locale] = stored[locale];
          }
        }
        selectedVoice = favorites[lang] ?? data['ttsVoice'];
        if (selectedVoice != null) favorites[lang] = selectedVoice!;
        rate = voiceNumber(data['rate'], .48, .3, .7);
        pitch = voiceNumber(data['pitch'], 1, .75, 1.5);
        voice = data['voice'] ?? true;
        name = data['name'] ?? name;
        if (premium) {
          color = data['color'] ?? 0;

          if (data['photo'] != null) avatar = base64Decode(data['photo']);
        }
      });
    } catch (_) {
      notice('Preferences unavailable');
    }
  }

  Future<void> persist() async {
    try {
      await secure.write(
        key: 'prefs',
        value: jsonEncode({
          ...savedPrefs,
          'lang': lang,
          'father': father,
          'user': user,
          'voice': voice,
          'ttsVoice': selectedVoice,
          'voiceFavorites': favorites,
          'rate': rate,
          'pitch': pitch,
          'name': name,
          if (premium) ...{
            'color': color,

            'photo': avatar == null ? null : base64Encode(avatar!),
          },
        }),
      );
    } catch (_) {
      notice('Could not save preferences');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive && phase == comparing) {
      stop();
    }
    if (state == AppLifecycleState.paused) {
      forgetOnline();
      stop();
      if (settingsVisible) nav.currentState?.popUntil((route) => route.isFirst);
    }
    if (state == AppLifecycleState.resumed) reviewWakeCommand();
  }

  Future<void> reviewWakeCommand() async {
    try {
      final command = await bridge.invokeMethod<String>('takeCommand');
      if (!mounted ||
          command == null ||
          command.isEmpty ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      await submit(command, spoken: true);
    } catch (_) {
      if (mounted) notice('Unable to review the voice command.');
    }
  }

  @override
  void dispose() {
    speechDeadline?.cancel();
    endGrace?.cancel();
    settingsExpiry?.cancel();
    if (previewing) {
      epoch++;
      tts.stop();
    }
    WidgetsBinding.instance.removeObserver(this);
    client?.close(force: true);
    input.dispose();
    super.dispose();
  }

  void notice(String text) {
    if (mounted) {
      setState(() {
        messages.add((false, text));
        if (messages.length > 40) messages.removeRange(0, messages.length - 40);
      });
    }
  }

  Future<void> stop() async {
    endGrace?.cancel();
    speechDeadline?.cancel();
    epoch++;
    client?.close(force: true);
    client = null;
    if (mounted) {
      setState(() {
        phase = 'Sleeping';
        heard = '';
      });
    }
    try {
      await Future.wait<dynamic>([
        speech.cancel(),
        tts.stop(),
        bridge.invokeMethod('cancelVoice'),
      ]);
    } catch (_) {}
  }

  Future<void> answer(
    String text,
    int id, {
    bool speak = true,
    String? language,
  }) async {
    if (!mounted || id != epoch) return;
    notice(text);
    if (voice && speak) {
      setState(() => phase = 'Speaking');
      try {
        var idle = await bridge.invokeMethod<bool>('audioIdle') == true;
        if (!idle && epoch == id) {
          await Future<void>.delayed(const Duration(milliseconds: 350));
          if (!mounted || id != epoch) return;
          idle = await bridge.invokeMethod<bool>('audioIdle') == true;
        }
        if (!idle || epoch != id) {
          if (mounted && epoch == id) setState(() => phase = 'Sleeping');
          return;
        }
        await tts.awaitSpeakCompletion(true);
        final locale = replyLocale(text, language ?? lang);
        final favorite = favorites[locale];
        try {
          await prepareVoice(tts, locale, favorite, rate, pitch);
        } catch (_) {
          if (epoch != id) return;
          await prepareVoice(tts, locale, null, rate, pitch);
        }
        for (final part in speechChunks(text)) {
          if (!mounted || epoch != id) return;
          if (await tts.speak(part).timeout(const Duration(seconds: 100)) !=
              1) {
            throw StateError('speech');
          }
        }
      } catch (_) {
        if (id == epoch) {
          await tts.stop();
          if (epoch == id) {
            notice(
              'जवाब स्क्रीन पर है। Settings में Speak replies और Android voice का नमूना जाँचें।',
            );
          }
        }
      }
    }
    if (mounted && epoch == id) setState(() => phase = 'Sleeping');
  }

  Timer? speechDeadline;
  String heard = '';
  String listeningLanguage = '';
  bool wake = false;
  bool allowPartialDraft = false;
  Timer? endGrace;

  bool preservePartial() {
    final draft = heard.trim();
    if (!allowPartialDraft || draft.isEmpty || input.text.isNotEmpty) {
      return false;
    }
    input.text = draft;
    notice('पूरा सवाल नहीं मिला। लिखे शब्द जाँचकर ही भेजें।');
    return true;
  }

  Future<bool> initializeSpeech() => speech.initialize(
    options: [SpeechToText.androidNoBluetooth],
    finalTimeout: Duration.zero,
    onError: (e) {
      if (mounted && phase == 'Listening') {
        final kept = preservePartial();
        stop();
        if (kept) return;
        notice(switch (e.errorMsg) {
          'error_no_match' || 'error_speech_timeout' =>
            'शब्द साफ़ नहीं मिले। माइक दबाएँ और सुनना शुरू होने पर बोलें।',
          'error_language_not_supported' || 'error_language_unavailable' =>
            'इस भाषा का स्पीच पैक उपलब्ध नहीं है। Android में भाषा डाउनलोड करें या Settings में दूसरी भाषा चुनें।',
          'error_network' || 'error_network_timeout' =>
            'बोलने की पहचान के लिए फ़ोन का नेटवर्क जाँचें।',
          _ => 'माइक की अनुमति और Android की आवाज़ पहचान सेवा जाँचें।',
        });
      }
    },
    onStatus: (s) {
      if (s == 'done' && mounted && phase == 'Listening') {
        final id = epoch;
        endGrace?.cancel();
        endGrace = Timer(const Duration(milliseconds: 900), () {
          if (!mounted || epoch != id || phase != 'Listening') return;
          if (!preservePartial()) {
            notice(
              'शब्द नहीं मिले। भाषा $listeningLanguage जाँचें और फिर बोलें।',
            );
          }
          stop();
        });
      }
    },
  );

  Future<void> setupMic() async {
    try {
      if (!mounted || await secure.read(key: 'micSetup') != null) return;
      final allowed = await speech.hasPermission;
      if (!mounted) return;
      if (!allowed &&
          ModalRoute.of(page)?.isCurrent != false &&
          !nav.currentState!.canPop()) {
        final enable = await showDialog<bool>(
          context: page,
          builder: (c) => AlertDialog(
            title: const Text('माइक सेटअप / Microphone'),
            content: const Text(
              'नमस्ते! मैं चुटकी बेटी हूँ। आवाज़ से कमांड देने के लिए “ऐप इस्तेमाल करते समय” चुनें। माइक अभी चालू नहीं होगा। आप बाद में भी अनुमति दे सकते हैं।',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('बाद में'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('अनुमति दें'),
              ),
            ],
          ),
        );
        if (enable == true && mounted && !await initializeSpeech() && mounted) {
          notice('Check microphone permission and speech services.');
        }
      }
      await secure.write(key: 'micSetup', value: 'done');
    } catch (_) {
      // Manual mic setup remains available if startup checks fail.
    }
  }

  Future<void> awaitNextUtterance(int id) async {
    if (epoch != id) return;
    await stop();
    if (mounted &&
        epoch == id + 1 &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      await answer(switch (lang) {
        'hi-IN' => 'जी, बोलिए।',
        'or-IN' => 'ହଁ, କୁହନ୍ତୁ।',
        'bn-IN' => 'হ্যাঁ, বলুন।',
        'ta-IN' => 'சொல்லுங்கள்',
        'te-IN' => 'చెప్పండి',
        _ => 'Yes, I’m listening.',
      }, id + 1);
      if (mounted &&
          epoch == id + 1 &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await mic();
      }
    }
  }

  static const comparing = 'बोलिए • आवाज़ मिलान';
  Future<bool> compareCommand(
    int id, {
    bool requireName = false,
    bool retry = true,
  }) async {
    bool current() =>
        mounted &&
        id == epoch &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    try {
      final scope = await speakerScope(server);
      final raw = await secure.read(key: scope.key);
      final samples = decodeProfile(raw);
      if (!current()) return true;
      if (samples.length != 3 ||
          samples.any((s) => s['model'] != speakerVersion)) {
        return false;
      }
      if (input.text.isNotEmpty) {
        notice('पहले लिखा हुआ संदेश भेजें या हटाएँ।');
        return true;
      }
      setState(() {
        phase = comparing;
        wake = false;
      });
      final elapsed = Stopwatch()..start();
      final sample = await bridge
          .invokeMapMethod<String, dynamic>('commandVoice', {'language': lang})
          .timeout(const Duration(seconds: 32));
      if (!current() ||
          await speakerScope(server) != scope ||
          await secure.read(key: scope.key) != raw ||
          !current() ||
          elapsed.elapsed >= const Duration(seconds: 32)) {
        return true;
      }
      final words = (sample?['transcript'] as String?)?.trim() ?? '';
      final normalized = normalize(words, name);
      if (isStop(normalized)) return true;
      if (sample == null || !commandMatches(samples, sample)) {
        await answer(
          retry && voice
              ? 'मैं आपकी आवाज़ पहचान नहीं पाई। एक बार फिर मेरा नाम लेकर बुलाइए।'
              : 'आवाज़ पहचान नहीं पाई। माइक दबाकर फिर बुलाइए।',
          id,
        );
        if (retry &&
            voice &&
            current() &&
            await bridge.invokeMethod<bool>('audioIdle') == true &&
            current()) {
          await compareCommand(id, requireName: true, retry: false);
        }
        return true;
      }
      if (words.isEmpty) {
        await answer(
          'आवाज़ मिलती है। शब्द नहीं मिले। साधारण माइक दबाकर अपना सवाल बोलिए।',
          id,
        );
        return true;
      }
      final rest = wakeCommand(words, name);
      if (requireName && rest == null) {
        await answer(
          'आपकी आवाज़ मिलती है। मुझे बुलाने के लिए मेरा नाम भी बोलिए।',
          id,
        );
        return true;
      }
      if (rest != null &&
          const {
            '',
            'जाग जाओ',
            'सुनो',
            'wake up',
          }.contains(rest.toLowerCase())) {
        await awaitNextUtterance(id);
        return true;
      }
      if (const {'hi', 'hello', 'नमस्ते'}.contains(normalized)) {
        await answer('नमस्ते! बताइए, मैं क्या मदद करूँ?', id);
        return true;
      }
      notice('आवाज़ तीनों नमूनों से मिलती है।');
      if (input.text.isEmpty) {
        await submit(rest ?? words, spoken: true, reviewDraft: true);
      }
    } on PlatformException catch (e) {
      if (current()) {
        notice(
          e.code == 'permission'
              ? 'माइक की अनुमति देकर फिर बोलें।'
              : e.code == 'too_long'
              ? 'पूरा सवाल नहीं मिला। साधारण माइक से फिर बोलिए।'
              : 'साफ़ आवाज़ नहीं मिली। शांत जगह में फिर बोलें या साधारण माइक चुनें।',
        );
      }
    } on TimeoutException {
      if (current()) {
        await stop();
        notice('आवाज़ की जाँच का समय समाप्त हुआ।');
      }
    } catch (_) {
      if (current()) {
        notice('वॉइस प्रोफ़ाइल उपलब्ध नहीं है। लॉगिन और Voice सेटिंग जाँचें।');
      }
    } finally {
      if (current() && phase == comparing) setState(() => phase = 'Sleeping');
    }
    return true;
  }

  Future<void> chooseSpeechLanguage() async {
    final id = epoch;
    final choices = {for (final e in languages.entries) e.value: e.key};
    try {
      if (await initializeSpeech()) {
        for (final item in await speech.locales().timeout(
          const Duration(seconds: 4),
        )) {
          final tag = item.localeId.replaceAll('_', '-');
          if (RegExp(r'^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})*$').hasMatch(tag)) {
            choices.putIfAbsent(tag, () => item.name);
          }
        }
      }
    } catch (_) {}
    if (!mounted || id != epoch || phase != 'Sleeping') return;
    final once = await showModalBottomSheet<String>(
      context: page,
      builder: (c) => SafeArea(
        child: ListView(
          children: [
            const ListTile(
              title: Text('इस सवाल की भाषा चुनें'),
              subtitle: Text(
                'चुनने पर साधारण माइक शुरू होगा। कुछ भाषाओं के लिए फ़ोन में स्पीच पैक चाहिए।',
              ),
            ),
            for (final e in choices.entries)
              ListTile(
                title: Text(e.value),
                subtitle: Text(e.key),
                onTap: () => Navigator.pop(c, e.key),
              ),
          ],
        ),
      ),
    );
    if (once != null &&
        mounted &&
        id == epoch &&
        phase == 'Sleeping' &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      await mic(null, false, true, once);
    }
  }

  Future<void> mic([
    ValueChanged<String>? camera,
    bool wakeOnly = false,
    bool basic = false,
    String? once,
  ]) async {
    if (phase == 'Listening' || phase == comparing) {
      await stop();
      return;
    }
    final id = epoch + 1;
    await stop();
    if (id != epoch || !mounted) return;
    try {
      await bridge.invokeMethod('wakeOff');
      if (id != epoch) return;
      if (await bridge.invokeMethod<bool>('audioIdle') != true) {
        if (id == epoch) notice('पहले संगीत या कॉल रोकें।');
        return;
      }
      if (id != epoch) return;
      if (camera == null && input.text.isNotEmpty) {
        notice('पहले लिखा हुआ संदेश भेजें या हटाएँ।');
        return;
      }
      if (!basic &&
          camera == null &&
          await compareCommand(id, requireName: wakeOnly)) {
        return;
      }
      if (!mounted || id != epoch) return;
      final ready = await initializeSpeech();
      if (id != epoch) return;
      if (!ready) {
        notice('Allow Microphone in Android permissions and try again.');
        return;
      }
      final recognitionLanguage = once ?? lang;
      var requested = recognitionLanguage.replaceAll('-', '_');
      try {
        final locales = await speech.locales();
        requested = recognitionLocale(
          recognitionLanguage,
          locales.map((l) => l.localeId),
        );
      } catch (_) {}
      if (id != epoch || !mounted) return;
      allowPartialDraft = !wakeOnly && camera == null;
      listeningLanguage = recognitionLanguage;
      var finished = false;
      heard = '';
      setState(() {
        phase = 'Listening';
        wake = wakeOnly;
      });
      speechDeadline = Timer(const Duration(seconds: 29), () {
        if (!mounted || epoch != id || finished) return;
        finished = true;
        final partial = heard;
        stop();
        if (partial.isNotEmpty &&
            input.text.isEmpty &&
            !wakeOnly &&
            camera == null) {
          input.text = partial;
          notice('पूरा सवाल नहीं मिला। लिखे शब्द जाँचकर ही भेजें।');
        } else {
          notice('आवाज़ नहीं मिली। भाषा और माइक जाँचें।');
        }
      });
      await speech.listen(
        localeId: requested,
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
        ),
        listenFor: const Duration(seconds: 25),
        onResult: (r) async {
          if (epoch != id || !mounted || finished) return;
          if (r.finalResult) {
            endGrace?.cancel();
            speechDeadline?.cancel();
            finished = true;
          }
          if (camera == null && r.recognizedWords.trim().isNotEmpty) {
            setState(() => heard = r.recognizedWords);
          }
          if (camera != null) {
            if (r.finalResult) {
              stop();
              camera(r.recognizedWords);
            }
            return;
          }
          if (isStop(normalize(r.recognizedWords, name))) {
            stop();
            return;
          }
          if (!r.finalResult) return;
          if (r.recognizedWords.trim().isEmpty) {
            final kept = preservePartial();
            await stop();
            if (!kept) notice('आवाज़ साफ़ नहीं मिली। फिर बोलिए।');
            return;
          }
          if (input.text.isNotEmpty) {
            await stop();
            return;
          }
          if (wakeOnly) {
            final rest = wakeCommand(r.recognizedWords, name);
            if (rest == null) {
              stop();
              return;
            }
            if (rest.isEmpty ||
                const {
                  'जाग जाओ',
                  'सुनो',
                  'wake up',
                }.contains(rest.toLowerCase())) {
              setState(() => phase = 'Sleeping');
              awaitNextUtterance(id);
              return;
            }
            submit(rest, spoken: true, reviewDraft: true);
          } else {
            submit(
              r.recognizedWords,
              spoken: true,
              reviewDraft: true,
              language: recognitionLanguage,
            );
          }
        },
      );
    } catch (_) {
      if (id == epoch) {
        stop();
        notice('Speech recognition unavailable.');
      }
    }
  }

  Future<bool> confirm(String text, {bool online = false}) async =>
      await showDialog<bool>(
        context: page,
        builder: (c) => AlertDialog(
          title: Text(online ? 'ऑनलाइन AI' : 'Review action'),
          scrollable: true,
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(online ? 'अनुमति दें' : 'Continue'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> submit(
    String raw, {
    bool spoken = false,
    bool reviewDraft = false,
    String? language,
  }) async {
    final text = raw.trim();
    input.clear();
    final id = epoch + 1;
    await stop();
    if (id != epoch || !mounted) return;
    final s = normalize(text, name);
    if (isStop(s)) return;
    if (const {
      'माइक बंद करो',
      'माइक्रोफोन बंद करो',
      'stop microphone',
      'turn off microphone',
    }.contains(s)) {
      try {
        await bridge.invokeMethod('wakeOff');
      } catch (_) {}
      return;
    }
    if (text.isEmpty) return;
    if (text.length > 1500) {
      return answer('Please shorten this request.', id, speak: false);
    }
    if (blockedRequest(text)) {
      return answer(
        'Financial actions and external links are blocked.',
        id,
        speak: false,
      );
    }
    if (const {
      'time',
      'what time is it',
      'समय बताओ',
      'date',
      'आज की तारीख बताओ',
    }.contains(s)) {
      final now = DateTime.now();
      final date = s == 'date' || s == 'आज की तारीख बताओ';
      return answer(
        date
            ? '${now.day}/${now.month}/${now.year}'
            : '${now.hour}:${now.minute.toString().padLeft(2, '0')}',
        id,
      );
    }
    if (const {'battery', 'battery level', 'बैटरी कितनी है'}.contains(s)) {
      try {
        final charge = await bridge.invokeMethod<int>('battery');
        if (charge != null && charge >= 0 && charge <= 100) {
          return answer('$charge%', id);
        }
      } catch (_) {}
      return answer('बैटरी की जानकारी नहीं मिली।', id, speak: false);
    }
    if (!spoken &&
        const {'who is your father', 'तुम्हारे पापा कौन हैं'}.contains(s)) {
      return answer(
        father.isEmpty ? 'नाम तय नहीं है।' : 'मेरे पापा $father हैं।',
        id,
        speak: false,
      );
    }
    if (spoken &&
        const {
          'hi',
          'hello',
          'नमस्ते',
          'हेलो',
          'हैलो',
          'नमस्कार',
        }.contains(s)) {
      return answer(
        lang == 'en-IN'
            ? 'Hello! How can I help?'
            : 'नमस्ते! बताइए, मैं क्या मदद करूँ?',
        id,
      );
    }
    if (spoken &&
        !const {
          'help',
          'what can you do',
          'तुम क्या कर सकती हो',
          'free',
          'premium',
        }.contains(s)) {
      if (reviewDraft &&
          input.text.isEmpty &&
          !blockedRequest(text) &&
          parse(text, name) == null &&
          !localOnlyText(text) &&
          ledgerDraft(s) == null &&
          diaryDraft(text, name) == null &&
          !demo) {
        // Only general foreground questions can reach the consent check.
        // A transcript never authorizes a device action.
        if (await secure.read(key: sessionKey) == null &&
            await secure.read(key: 'token') == null) {
          if (mounted && epoch == id) input.text = text;
          return answer('सवाल पढ़कर भेजने के लिए तीर दबाएँ।', id, speak: false);
        }
        if (!mounted || id != epoch) return;
      } else {
        return answer(
          reviewDraft
              ? 'इस काम के लिए ऐप में खुद विकल्प चुनें।'
              : 'माइक से आवाज़ मिलाने के लिए Settings में Voice registration and check के तीन नमूने जाँचें।',
          id,
          speak: false,
        );
      }
    }
    final draft = ledgerDraft(s) ?? diaryDraft(text, name);
    if (draft != null) {
      if (spoken) return;
      if (demo) {
        return answer(
          'Demo • Unlock accounts, review the entry and tap Save.',
          id,
        );
      }
      return books(draft);
    }
    setState(() {
      messages.add((true, text));
      if (messages.length > 40) messages.removeAt(0);
      file = '';
      phase = 'Processing';
    });
    if (s == 'what can you do' || s == 'help' || s == 'तुम क्या कर सकती हो') {
      return answer(
        lang == 'hi-IN'
            ? 'मैं सवालों के जवाब दे सकती हूँ, नक्शा खोल सकती हूँ और हिसाब दिखा सकती हूँ। हिसाब के लिए ऊपर किताब दबाएँ।'
            : 'I can answer questions, open Maps and show accounts. Tap the book for accounts. Try “maps Delhi”.',
        id,
      );
    }
    if (s == 'premium' || s == 'free') {
      return answer(
        'Free includes speech, chat and basic phone commands. Custom names are free. Premium trial adds photo and colors.',
        id,
      );
    }
    final action = parse(text, name);
    if (demo) {
      return answer(
        action == null
            ? 'Demo • Say “maps Delhi” to practice. Nothing is sent.'
            : 'Demo • Review ${actions[action.$1]} and tap Continue to open it. No action taken.',
        id,
      );
    }
    try {
      if (spoken && action != null) return;
      if (action != null && !manualTools.contains(action.$1)) {
        return answer(
          'This action is unavailable. Use the destination app manually.',
          id,
          speak: false,
        );
      }
      if (action != null) {
        final (key, arg) = action;
        if ((key == 'navigate' || key == 'reminder') && arg.trim().isEmpty) {
          return answer(
            key == 'navigate'
                ? 'Enter a destination.'
                : 'Enter a reminder title.',
            id,
          );
        }
        final args = <String, dynamic>{'text': arg};
        if (key == 'reminder') {
          if (!mounted) return;
          final date = await showDatePicker(
            context: page,
            firstDate: DateTime.now(),
            lastDate: DateTime(2100),
          );
          if (!mounted || date == null || id != epoch) return;
          final time = await showTimePicker(
            context: page,
            initialTime: TimeOfDay.now(),
          );
          if (time == null || id != epoch) return;
          final when = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
          if (!when.isAfter(DateTime.now())) {
            notice('Choose a future time.');
            return;
          }
          args['when'] = when.millisecondsSinceEpoch;
        }
        if (await confirm(
              '${actions[key]}\n$arg\nComplete the action in the other app.',
            ) &&
            id == epoch) {
          final result = await bridge.invokeMethod(key, args);
          if (key == 'files' && result != null) {
            notice('Selected locally • $result');
          }
        }
        return;
      }
      if (RegExp(
        r'\b(pay|transfer|bank|upi|invest|trade|camera|record video)\b|भुगतान|बैंक|कैमरा',
        caseSensitive: false,
      ).hasMatch(s)) {
        return answer(
          'Financial controls and camera actions are disabled.',
          id,
        );
      }
      if (localOnlyText(text)) {
        return answer(
          'निजी रिकॉर्ड और हिसाब के लिए ऊपर किताब खोलें। यह संदेश ऑनलाइन नहीं भेजा गया।',
          id,
          speak: false,
        );
      }
      final uri = Uri.tryParse(server);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        return answer(
          'Offline • Type help for local commands. AI chat needs a configured secure server.',
          id,
          speak: false,
        );
      }
      String? token;
      try {
        token = await const OnlineLogin(server).token();
      } catch (e) {
        if (mounted && id == epoch) {
          notice(
            e == 401
                ? 'Settings में दोबारा लॉगिन करें।'
                : 'नेटवर्क जाँचकर फिर कोशिश करें।',
          );
        }
        return;
      }
      if (token == null || token.isEmpty) {
        notice('Settings में ईमेल से लॉगिन करें।');
        return;
      }
      if (!await allowChat(
            server,
            token,
            text,
            () => mounted && id == epoch,
            () => confirm(
              spoken
                  ? 'माइक से पूछे गए सामान्य सवालों का पहचाना हुआ टेक्स्ट इस सर्वर और OpenAI को भेजें? आगे ऐसा अपने आप होगा। साधारण माइक बोलने वाले की पहचान नहीं करता। निजी बातें न बोलें। Settings से अनुमति हटा सकते हैं।\n\n$text'
                  : 'ऑनलाइन AI की अनुमति दें?\n\nयह और आगे के ऑनलाइन सवाल इस ऐप के सर्वर और OpenAI को भेजे जाएँगे। हर बार सिर्फ़ मौजूदा संदेश जाएगा। निजी जानकारी न लिखें। Settings में अनुमति हटा सकते हैं।\n\n$text',
              online: true,
            ),
            spoken: spoken,
          ) ||
          !mounted ||
          id != epoch) {
        if (spoken && mounted && epoch == id && input.text.isEmpty) {
          input.text = text;
        }
        return;
      }
      final scope = await chatScope(server, token);
      if (!mounted || id != epoch || scope == null) return;
      List<String>? previous;
      if (followUp) {
        setState(() => followUp = false);
        previous = lastOnline?.review(scope);
        if (previous == null ||
            !await confirm(
              'सर्वर और OpenAI को ये तीनों संदेश भेजें?\n\nपिछला सवाल: ${previous[0]}\n\nजवाब: ${previous[1]}\n\nअभी: $text',
              online: true,
            ) ||
            await chatScope(server, token) != scope ||
            !mounted ||
            id != epoch) {
          if (mounted && id == epoch && input.text.isEmpty) input.text = text;
          return;
        }
      }
      final http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      client = http;
      final request = await openChat(
        () => http.postUrl(uri.resolve('/chat')),
        () => mounted && id == epoch,
      );
      if (!mounted || id != epoch) {
        request.abort();
        return;
      }
      request.headers.set('Idempotency-Key', requestId());
      request.followRedirects = false;
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'message': text,
          if (previous != null) 'previous': previous,
        }),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 22),
      );
      if (response.statusCode != 200) {
        if (mounted && id == epoch) {
          if (response.statusCode == 502 && input.text.isEmpty) {
            input.text = text;
          }
          notice(switch (response.statusCode) {
            401 => 'Settings में ऑनलाइन AI का लॉगिन फिर करें।',
            429 => 'अभी अनुरोध या खर्च की सीमा पूरी है। बाद में कोशिश करें।',
            502 => 'ऑनलाइन AI से जवाब नहीं मिला (502)। बाद में फिर भेजें।',
            503 || 504 => 'ऑनलाइन सेवा अभी उपलब्ध नहीं है। बाद में कोशिश करें।',
            _ => 'चैट उपलब्ध नहीं है (HTTP ${response.statusCode})।',
          });
        }
        return;
      }
      final body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 12));
      final decoded = jsonDecode(body);
      if (await chatScope(server, token) != scope || !mounted || id != epoch) {
        return;
      }
      final reply = decoded['answer'] as String;
      balance = decoded['balance'] is Map ? decoded['balance'] : null;
      lastOnline = ChatTurn(scope, text, reply);
      await answer(reply, id, language: language);
    } catch (_) {
      if (epoch == id) {
        notice('Action unavailable. Check the app, input or connection.');
      }
    } finally {
      if (mounted && id == epoch) {
        client?.close(force: true);
        setState(() => phase = 'Sleeping');
      }
    }
  }

  Future<void> chooseBackup() async {
    if (busy || demo) return;
    try {
      final bytes = await bridge.invokeMethod<Uint8List>('importDiary');
      if (mounted && bytes != null) await books(null, bytes);
    } catch (_) {
      notice('Unable to open diary backup.');
    }
  }

  Future<void> books([RecordMap? draft, Uint8List? backup]) async {
    if (busy || demo) return;
    busy = true;
    await stop();
    try {
      if (!await LocalAuthentication().authenticate(
        localizedReason: 'Unlock private accounts',
        options: const AuthenticationOptions(biometricOnly: true),
      )) {
        return;
      }
      final session = await secure.read(key: sessionKey);
      String? account;
      DateTime? expires;
      if (session != null) {
        final data = jsonDecode(session);
        final subject = data['subject'];
        if (data['origin'] != server ||
            subject is! String ||
            subject.isEmpty ||
            data['until'] <= DateTime.now().millisecondsSinceEpoch) {
          notice(
            'Refresh your email login or disconnect to unlock the original device records.',
          );
          return;
        }
        expires = DateTime.fromMillisecondsSinceEpoch(data['until']);
        account = '$server/$subject';
      }
      if (!mounted ||
          !await confirm(
            account == null
                ? 'Open the original device records? These stay separate from email accounts.'
                : 'Open this account’s local records? Disconnect to access the original device records. No data will be moved.',
          )) {
        return;
      }
      if (session != await secure.read(key: sessionKey)) return;
      final vault = await Vault.open(account: account);
      if (backup != null) {
        try {
          final entries = await vault.reviewDiary(backup);
          if (!mounted ||
              !await confirm(
                'Restore ${entries.length} entries into an empty diary? Existing records cannot be overwritten.',
              )) {
            return;
          }
          if (session != await secure.read(key: sessionKey) ||
              !mounted ||
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed ||
              (expires?.isBefore(DateTime.now()) ?? false)) {
            return;
          }
          await vault.restoreDiary(backup);
          notice('Diary restored.');
        } catch (_) {
          notice(
            'Restore failed. Check the profile, original key, file and empty diary.',
          );
        }
        return;
      }
      if (session != await secure.read(key: sessionKey) ||
          (expires != null && !expires.isAfter(DateTime.now()))) {
        return;
      }
      if (mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await nav.currentState!.push(
          MaterialPageRoute(
            builder: (_) => Books(vault, name, draft: draft, expires: expires),
          ),
        );
      }
    } catch (_) {
      notice('Accounts locked. Check device biometrics and storage.');
    } finally {
      busy = false;
    }
  }

  Future<void> pick(String what) async {
    if (demo) {
      notice('Demo • Attachments stay closed.');
      return;
    }
    await stop();
    try {
      if (what == 'File') {
        final f = await bridge.invokeMethod<String>('files', {'text': ''});
        if (f != null) setState(() => file = f);
      } else {
        final photo = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: what == 'Background' ? 1080 : 640,
          maxHeight: what == 'Background' ? 1920 : null,
          imageQuality: what == 'Background' ? 82 : null,
        );
        if (photo == null) return;
        if (what == 'Background') {
          if (await photo.length() > 2500000) {
            notice('Please choose a smaller photo.');
            return;
          }
          final bytes = await photo.readAsBytes();
          final image = await decodeImageFromList(bytes);
          image.dispose();
          await secure.write(key: 'wallpaper', value: base64Encode(bytes));
          if (mounted) setState(() => wallpaper = bytes);
        } else if (what == 'Portrait') {
          final bytes = await photo.readAsBytes();
          await secure.write(key: 'portrait', value: base64Encode(bytes));
          if (mounted) setState(() => supplied = bytes);
        } else if (what == 'Avatar') {
          final bytes = await photo.readAsBytes();
          setState(() => avatar = bytes);
          await persist();
        } else {
          setState(() => file = photo.name);
        }
      }
    } catch (_) {
      notice('Selection unavailable');
    }
  }

  String? selectedVoice;
  Future<void> chooseVoice(BuildContext c, StateSetter refresh) async {
    final locale = lang;
    try {
      final raw = await tts.getVoices as List;
      final voices = raw
          .whereType<Map>()
          .where((v) => v['locale'] == locale && v['name'] is String)
          .toList();
      if (!c.mounted || lang != locale) return;
      final choice = await showDialog<String>(
        context: c,
        builder: (dialog) => SimpleDialog(
          title: Text('Android TTS • $locale'),
          children: [
            if (voices.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No matching voice reported by this engine.'),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, ''),
              child: const Text('Use system default'),
            ),
            for (final item in voices)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, item['name']),
                child: Text(
                  "${item['name']} • ${item['network_required'] == '0' ? 'offline capable' : 'network may be needed'}",
                ),
              ),
          ],
        ),
      );
      if (choice == null || !c.mounted || locale != lang) return;
      setState(() {
        selectedVoice = choice.isEmpty ? null : choice;
        if (choice.isEmpty) {
          favorites.remove(locale);
        } else {
          favorites[locale] = choice;
        }
      });
      refresh(() {});
      await persist();
    } catch (_) {
      if (c.mounted) {
        ScaffoldMessenger.of(c).showSnackBar(
          const SnackBar(content: Text('Android voices unavailable')),
        );
      }
    }
  }

  bool settingsVisible = false;
  Timer? settingsExpiry;
  Future<void> settings() async {
    if (settingsVisible) return;
    await stop();
    if (!mounted) return;
    try {
      if (!await LocalAuthentication().authenticate(
            localizedReason: 'Unlock owner settings',
          ) ||
          !mounted) {
        return;
      }
    } catch (_) {
      notice('Device authentication required for settings.');
      return;
    }
    bool enabled = false;
    try {
      enabled = await bridge.invokeMethod<bool>('wakeStatus') ?? false;
    } catch (_) {}
    if (!mounted) return;
    settingsVisible = true;
    settingsExpiry = Timer(const Duration(minutes: 3), () {
      if (mounted && settingsVisible) {
        nav.currentState?.popUntil((route) => route.isFirst);
      }
    });
    await showModalBottomSheet<void>(
      context: page,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) {
          void update(VoidCallback change) {
            setState(change);
            refresh(() {});
            persist();
          }

          return ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(
              22,
              0,
              22,
              24 + MediaQuery.viewInsetsOf(c).bottom,
            ),
            children: [
              Text(
                'Settings  ·  ${premium ? "Premium trial" : "Free"}',
                style: Theme.of(c).textTheme.titleLarge,
              ),
              TextFormField(
                initialValue: user,
                decoration: const InputDecoration(
                  labelText: 'How to address you (optional)',
                ),
                maxLength: 32,
                onChanged: (v) => update(() => user = v.trim()),
              ),
              TextFormField(
                initialValue: father,
                maxLength: 32,
                decoration: const InputDecoration(
                  labelText: 'Father name for local replies (optional)',
                ),
                onChanged: (v) => update(() => father = v.trim()),
              ),
              DropdownButton<String>(
                value: lang,
                isExpanded: true,
                items: [
                  for (final e in languages.entries)
                    DropdownMenuItem(value: e.value, child: Text(e.key)),
                ],
                onChanged: (v) => update(() {
                  lang = v!;
                  selectedVoice = favorites[lang];
                }),
              ),
              SwitchListTile(
                title: const Text('Speak replies'),
                value: voice,
                onChanged: (v) => update(() => voice = v),
              ),
              ListTile(
                title: const Text('Android voice'),
                subtitle: Text(selectedVoice ?? 'System default'),
                onTap: () => chooseVoice(c, refresh),
              ),
              const Divider(),
              const Text(
                'आवाज़ और सुर',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Wrap(
                spacing: 10,
                children: [
                  ActionChip(
                    label: const Text('मीठी आवाज़'),
                    onPressed: () => update(() {
                      pitch = 1.15;
                      rate = .44;
                    }),
                  ),
                  ActionChip(
                    label: const Text('सामान्य'),
                    onPressed: () => update(() {
                      pitch = 1;
                      rate = .48;
                    }),
                  ),
                ],
              ),
              Text('सुर  ·  ${pitch.toStringAsFixed(2)}'),
              Slider(
                value: pitch,
                min: .75,
                max: 1.5,
                divisions: 15,
                onChanged: (v) {
                  setState(() => pitch = v);
                  refresh(() {});
                },
                onChangeEnd: (_) => persist(),
              ),
              Text('बोलने की गति  ·  ${rate.toStringAsFixed(2)}'),
              Slider(
                value: rate,
                min: .3,
                max: .7,
                divisions: 20,
                onChanged: (v) {
                  setState(() => rate = v);
                  refresh(() {});
                },
                onChangeEnd: (_) => persist(),
              ),
              FilledButton.icon(
                icon: Icon(previewing ? Icons.stop : Icons.volume_up),
                label: Text(previewing ? 'नमूना रोकें' : 'आवाज़ सुनें'),
                onPressed: () async {
                  if (previewing) {
                    refresh(() => previewing = false);
                    await stop();
                    return;
                  }
                  final id = ++epoch;
                  refresh(() => previewing = true);
                  try {
                    if (enabled ||
                        await bridge.invokeMethod<bool>('audioIdle') != true) {
                      throw StateError('busy');
                    }
                    if (!c.mounted || epoch != id) return;
                    await tts.awaitSpeakCompletion(true);
                    await prepareVoice(tts, lang, selectedVoice, rate, pitch);
                    if (!c.mounted || epoch != id) return;
                    if (await tts
                            .speak(voiceSamples[lang]!)
                            .timeout(const Duration(seconds: 15)) !=
                        1) {
                      throw StateError('speech');
                    }
                  } catch (_) {
                    if (c.mounted && epoch == id) {
                      await tts.stop();
                      if (c.mounted) {
                        ScaffoldMessenger.of(c).showSnackBar(
                          SnackBar(
                            content: Text(
                              enabled
                                  ? 'पहले बैकग्राउंड वेक मोड बंद करें।'
                                  : 'ऑडियो खाली होने पर फिर कोशिश करें या Android voice बदलें।',
                            ),
                          ),
                        );
                      }
                    }
                  } finally {
                    if (c.mounted && epoch == id) {
                      refresh(() => previewing = false);
                    }
                  }
                },
              ),
              const Text(
                'चुनी हुई आवाज़ इस भाषा के लिए सहेजी जाती है। कुछ आवाज़ों को इंटरनेट चाहिए।',
              ),
              SwitchListTile(
                title: const Text('Demo mode'),
                value: demo,
                onChanged: (v) async {
                  if (v && enabled) {
                    try {
                      await bridge.invokeMethod('wakeOff');
                      enabled = false;
                    } catch (_) {
                      return;
                    }
                  }
                  if (c.mounted) update(() => demo = v);
                },
              ),
              TextFormField(
                initialValue: name,
                maxLength: 28,
                decoration: const InputDecoration(labelText: 'Assistant name'),
                onChanged: (v) => update(
                  () => name = v.trim().isEmpty || v.contains(RegExp(r'[/\\]'))
                      ? defaultName
                      : v.trim(),
                ),
              ),
              if (premium) ...[
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      IconButton(
                        onPressed: () => update(() => color = i),
                        icon: Icon(
                          color == i ? Icons.check_circle : Icons.circle,
                          color: palette[i],
                        ),
                      ),
                    TextButton(
                      onPressed: () async {
                        await pick('Avatar');
                      },
                      child: const Text('Profile photo'),
                    ),
                  ],
                ),
              ],
              const Divider(),
              const Text(
                'Privacy Center',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text(
                'माइक का उपयोग Android की वॉइस सेवा कर सकती है। वह इंटरनेट का इस्तेमाल भी कर सकती है। बैकग्राउंड में सुनना रोकने के लिए सूचना में Stop दबाएँ। चुटकी सामान्य बातचीत की रिकॉर्डिंग सेव नहीं करती। आपकी मंज़ूरी से आवाज़ के नमूने इस फ़ोन में एन्क्रिप्ट होकर रहते हैं। इन्हें Voice में मिटा सकते हैं। डायरी और हिसाब इसी फ़ोन में रहते हैं। चैट का केवल वह सवाल ऑनलाइन जाता है जिसे आप मंज़ूर करते हैं।',
              ),
              ListTile(
                leading: const Icon(Icons.hearing),
                title: Text(
                  enabled
                      ? 'Stop background wake word'
                      : 'Android speech wake trial • no speaker authentication',
                ),
                subtitle: const Text(
                  'Android 12+ • ऑफलाइन भाषा और आवाज़ ज़रूरी हैं।',
                ),
                onTap: demo && !enabled
                    ? null
                    : () async {
                        Navigator.pop(c);
                        try {
                          if (enabled) {
                            await bridge.invokeMethod('wakeOff');
                            return;
                          }
                          if (!await confirm(
                            'दूसरे ऐप में रहते समय अनलॉक फ़ोन पर माइक बार-बार सुनेगा। नाम बोलकर आदेश दें। समय, तारीख और बैटरी का जवाब यहीं मिलेगा। दूसरे कामों के लिए उसी नोटिफिकेशन पर टैप करें। “सो जाओ” के बाद नाम सुनना जारी रहेगा। बैटरी अधिक लग सकती है। नोटिफिकेशन में Stop से बंद करें। ऑफलाइन भाषा या आवाज़ न मिलने पर सेवा बंद होगी।',
                          )) {
                            return;
                          }
                          if (!mounted) return;
                          final info = await bridge.invokeMethod<String>(
                            'wakeOn',
                            {'text': lang, 'name': name},
                          );
                          if (mounted && info != null) notice(info);
                        } catch (_) {
                          if (mounted) {
                            notice('Background microphone unavailable.');
                          }
                        }
                      },
              ),
              ListTile(
                title: const Text('Voice registration and check'),
                onTap: demo
                    ? null
                    : () {
                        Navigator.pop(c);
                        nav.currentState!.push(
                          MaterialPageRoute(
                            builder: (_) => const VoiceScreen(origin: server),
                          ),
                        );
                      },
              ),
              ListTile(
                leading: const Icon(Icons.wallpaper),
                title: const Text('Background photo'),
                subtitle: Text(
                  wallpaper == null
                      ? 'बैकग्राउंड फोटो चुनें'
                      : 'बैकग्राउंड फोटो बदलें',
                ),
                onTap: demo
                    ? null
                    : () {
                        Navigator.pop(c);
                        pick('Background');
                      },
              ),
              if (wallpaper != null)
                ListTile(
                  title: const Text('Remove background photo'),
                  onTap: demo
                      ? null
                      : () async {
                          Navigator.pop(c);
                          try {
                            await secure.delete(key: 'wallpaper');
                            if (mounted) setState(() => wallpaper = null);
                          } catch (_) {
                            if (mounted) notice('Could not remove background');
                          }
                        },
                ),
              if (supplied == null)
                ListTile(
                  title: const Text('Import default Chutki portrait once'),
                  onTap: demo
                      ? null
                      : () async {
                          Navigator.pop(c);
                          await pick('Portrait');
                        },
                ),
              ListTile(
                title: const Text('Android permissions'),
                onTap: demo
                    ? null
                    : () async {
                        try {
                          await bridge.invokeMethod('permissions');
                        } catch (_) {
                          notice('Open Android Settings manually.');
                        }
                      },
              ),
              ListTile(
                title: const Text('Restore encrypted diary'),
                subtitle: const Text('Same installation and profile only'),
                onTap: demo
                    ? null
                    : () {
                        Navigator.pop(c);
                        chooseBackup();
                      },
              ),
              if (server.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('ऑनलाइन AI की अनुमति हटाएँ'),
                  subtitle: const Text(
                    'अगला ऑनलाइन सवाल भेजने से पहले फिर पूछा जाएगा।',
                  ),
                  onTap: () async {
                    try {
                      forgetOnline();
                      await secure.delete(key: speechConsentKey);
                      await secure.delete(key: chatConsentKey);
                      if (await secure.read(key: chatConsentKey) != null) {
                        throw StateError('delete');
                      }
                      if (c.mounted) Navigator.pop(c);
                      if (mounted) notice('ऑनलाइन AI की अनुमति हटा दी गई है।');
                    } catch (_) {
                      if (mounted) {
                        notice('अनुमति हट नहीं सकी। फिर कोशिश करें।');
                      }
                    }
                  },
                ),
              if (server.isNotEmpty)
                LoginPanel(
                  const OnlineLogin(server),
                  onSessionChanged: () {
                    MonthlyLogin.recheck(context);
                    if (!mounted) return;
                    stop();
                    setState(() {
                      messages.clear();
                      forgetOnline();
                      file = '';
                      input.clear();
                    });
                  },
                ),
              TextButton(
                onPressed: () async {
                  setState(() {
                    messages.clear();
                    forgetOnline();
                    file = '';
                    input.clear();
                  });
                  if (c.mounted) Navigator.pop(c);
                },
                child: const Text('Clear conversation'),
              ),
              const Center(child: Text('Chutki Beti  ·  0.2.7+11')),
            ],
          );
        },
      ),
    );
    settingsExpiry?.cancel();
    if (previewing) {
      previewing = false;
      await stop();
    }
    settingsVisible = false;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: nav,
    debugShowCheckedModeBanner: false,
    title: defaultName,
    theme: ThemeData(
      colorSchemeSeed: palette[color],
      scaffoldBackgroundColor: const Color(0xfffffaf6),
    ),
    home: DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xfff8deea), Color(0xffffeedc), Color(0xffdedbee)],
        ),
        image: wallpaper == null
            ? null
            : DecorationImage(
                image: MemoryImage(wallpaper!),
                fit: BoxFit.cover,
                colorFilter: const ColorFilter.mode(
                  Color(0x99fff8f4),
                  BlendMode.srcOver,
                ),
              ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, overflow: TextOverflow.ellipsis),
              if (allowance(balance, DateTime.now()) case final String amount)
                Text(
                  amount,
                  style: const TextStyle(fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Accounts',
              onPressed: demo ? null : books,
              icon: const Icon(Icons.menu_book_outlined),
            ),
            IconButton(
              tooltip: 'Settings',
              onPressed: settings,
              icon: const Icon(Icons.tune),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (demo) const Text('DEMO  ·  No actions'),
              Expanded(
                child: messages.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 66,
                                backgroundColor: palette[color],
                                foregroundImage: (avatar ?? supplied) == null
                                    ? null
                                    : MemoryImage((avatar ?? supplied)!),
                                child: const Text(
                                  'च',
                                  style: TextStyle(
                                    fontSize: 60,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                user.isEmpty ? 'नमस्ते' : 'नमस्ते, $user',
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Text(
                                'Local tools work offline • AI chat requires login',
                              ),
                              TextButton(
                                onPressed: settings,
                                child: const Text('Choose names and language'),
                              ),
                              const SizedBox(height: 24),
                              ActionChip(
                                label: const Text('What can you do?'),
                                onPressed: () => submit('What can you do?'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(18),
                        itemCount: messages.length,
                        itemBuilder: (c, i) {
                          final m = messages[messages.length - i - 1];
                          return Align(
                            alignment: m.$1
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(15),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.sizeOf(c).width * .78,
                              ),
                              decoration: BoxDecoration(
                                color: m.$1 ? palette[color] : Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: SelectableText(
                                m.$2,
                                style: TextStyle(
                                  color: m.$1 ? Colors.white : Colors.black87,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (file.isNotEmpty)
                InputChip(
                  label: Text(
                    'Local only · $file',
                    overflow: TextOverflow.ellipsis,
                  ),
                  onDeleted: () => setState(() => file = ''),
                ),
              if (phase == 'Sleeping' &&
                  lastOnline != null &&
                  lastOnline!.review(lastOnline!.scope) != null)
                FilterChip(
                  label: const Text('अगले सवाल में पिछली बात जोड़ें'),
                  selected: followUp,
                  onSelected: (v) => setState(() => followUp = v),
                ),
              if (phase == 'Sleeping')
                TextButton.icon(
                  onPressed: chooseSpeechLanguage,
                  icon: const Icon(Icons.language),
                  label: Text('बोलने की भाषा · $lang · बदलें'),
                ),
              if (phase == 'Listening' && heard.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    heard,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (phase == 'Sleeping')
                    TextButton.icon(
                      onPressed: () => mic(null, true),
                      icon: const Icon(Icons.hearing),
                      label: const Text('Wake word'),
                    ),
                  if (phase == 'Sleeping')
                    TextButton(
                      onPressed: () => mic(null, false, true),
                      child: const Text('साधारण माइक'),
                    ),
                  Flexible(
                    child: Text(
                      phase == 'Listening' && wake
                          ? 'Listening for $name'
                          : phase == 'Listening'
                          ? 'बोलिए · $listeningLanguage'
                          : phase,
                    ),
                  ),
                  if (phase != 'Sleeping')
                    TextButton(
                      onPressed: () async {
                        await stop();
                        try {
                          await bridge.invokeMethod('wakeOff');
                        } catch (_) {
                          notice('Check the wake notification and tap Stop.');
                        }
                      },
                      child: const Text('Stop'),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 12, 14),
                child: Row(
                  children: [
                    PopupMenuButton<String>(
                      tooltip: 'Attach',
                      icon: const Icon(Icons.add),
                      onSelected: pick,
                      itemBuilder: (_) => [
                        for (final item in ['Photo', 'File'])
                          PopupMenuItem(value: item, child: Text(item)),
                      ],
                    ),
                    Expanded(
                      child: TextField(
                        controller: input,
                        onSubmitted: submit,
                        maxLength: 1500,
                        textInputAction: TextInputAction.send,
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: 'Ask $name',
                          border: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(30)),
                          ),
                          suffixIcon: IconButton(
                            onPressed: () => submit(input.text),
                            icon: const Icon(Icons.arrow_upward),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Microphone',
                      onPressed: mic,
                      icon: Icon(
                        phase == 'Listening' || phase == comparing
                            ? Icons.stop
                            : Icons.mic_none,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
