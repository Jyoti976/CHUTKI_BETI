import 'voice.dart';
import 'capture.dart';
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
void main() => runApp(const Chutki());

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
  final messages = <(bool, String)>[];
  HttpClient? client;
  String name = defaultName,
      lang = 'en-IN',
      phase = 'Sleeping',
      file = '',
      user = '';
  int color = 0, epoch = 0;
  double rate = .48;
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
        user = data['user'] ?? '';
        voice = data['voice'] ?? true;
        if (premium) {
          name = data['name'] ?? name;
          color = data['color'] ?? 0;
          rate = data['rate'] ?? rate;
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
          'user': user,
          'voice': voice,
          if (premium) ...{
            'name': name,
            'color': color,
            'rate': rate,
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
    if (state == AppLifecycleState.paused) stop();
  }

  @override
  void dispose() {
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
    epoch++;
    client?.close(force: true);
    client = null;
    if (mounted) setState(() => phase = 'Sleeping');
    try {
      await Future.wait([speech.cancel(), tts.stop()]);
    } catch (_) {}
  }

  Future<void> answer(String text, int id, {bool speak = true}) async {
    if (!mounted || id != epoch) return;
    notice(text);
    if (voice && speak) {
      setState(() => phase = 'Speaking');
      try {
        await tts.awaitSpeakCompletion(true);
        await tts.setLanguage(lang);
        await tts.setSpeechRate(rate);
        if (epoch == id) {
          await tts.speak(text).timeout(const Duration(seconds: 50));
        }
      } catch (_) {
        if (id == epoch) {
          notice('Speech unavailable. Check the installed voice.');
        }
      }
    }
    if (mounted && epoch == id) setState(() => phase = 'Sleeping');
  }

  bool wake = false;
  Future<void> mic([
    ValueChanged<String>? camera,
    bool wakeOnly = false,
  ]) async {
    if (phase == 'Listening') {
      await stop();
      return;
    }
    final id = epoch + 1;
    await stop();
    if (id != epoch || !mounted) return;
    try {
      final ready = await speech.initialize(
        onError: (e) {
          if (mounted && phase == 'Listening') {
            stop();
            notice('Check microphone permission and speech services.');
          }
        },
        onStatus: (s) {
          if (s == 'done' && mounted && phase == 'Listening') {
            setState(() => phase = 'Sleeping');
          }
        },
      );
      if (id != epoch) return;
      if (!ready) {
        notice('Allow Microphone in Android permissions and try again.');
        return;
      }
      setState(() {
        phase = 'Listening';
        wake = wakeOnly;
      });
      await speech.listen(
        localeId: lang,
        listenFor: const Duration(seconds: 25),
        onResult: (r) {
          if (epoch != id) return;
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
          if (wakeOnly) {
            final rest = wakeCommand(r.recognizedWords, name);
            if (rest == null) {
              stop();
              return;
            }
            if (rest.isEmpty) {
              setState(() => phase = 'Sleeping');
              mic();
              return;
            }
            submit(rest, spoken: true);
          } else {
            submit(r.recognizedWords, spoken: true);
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

  Future<bool> confirm(String text) async =>
      await showDialog<bool>(
        context: page,
        builder: (c) => AlertDialog(
          title: const Text('Review action'),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> submit(String raw, {bool spoken = false}) async {
    final text = raw.trim();
    input.clear();
    final id = epoch + 1;
    await stop();
    if (id != epoch || !mounted) return;
    final s = normalize(text, name);
    if (text.isEmpty || isStop(s)) return;
    final draft = ledgerDraft(s);
    if (draft != null) {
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
            ? 'मैं सवालों के जवाब दे सकती हूँ, नक्शा खोल सकती हूँ और संदेश का ड्राफ़्ट बना सकती हूँ। हिसाब के लिए ऊपर किताब दबाएँ।'
            : 'I can answer questions, open Maps, and prepare drafts. Tap the book for accounts. Try “maps Delhi” or “sms Hello”.',
        id,
      );
    }
    if (s == 'premium' || s == 'free') {
      return answer(
        'Free includes speech, chat and basic phone commands. Premium trial adds custom name, photo, colors and speech speed.',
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
      if (spoken && const {'open camera', 'कैमरा खोलो'}.contains(s)) {
        if (!await confirm(
              'Open the visible rear camera? Photos and videos need separate commands.',
            ) ||
            id != epoch) {
          return;
        }
        if (!await LocalAuthentication().authenticate(
          localizedReason: 'Authorize camera access',
          options: const AuthenticationOptions(biometricOnly: true),
        )) {
          return;
        }
        if (!mounted ||
            id != epoch ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        if (await bridge.invokeMethod<bool>('mediaSupported') != true) {
          notice('Gallery capture requires Android 10 or newer.');
          return;
        }
        if (id == epoch) {
          await nav.currentState!.push(
            MaterialPageRoute(builder: (_) => Capture(mic, stop)),
          );
        }
        return;
      }
      if (action != null) {
        final (key, arg) = action;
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
      final token = await secure.read(key: 'token');
      if (token == null) {
        notice('Enter your trial access token in Privacy Center.');
        return;
      }
      if (id != epoch ||
          !await confirm(
            'Send only this text to the configured server and OpenAI?\n$text',
          ) ||
          id != epoch) {
        return;
      }
      final http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      client = http;
      final request = await http.postUrl(uri.resolve('/chat'));
      request.followRedirects = false;
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({'message': text}));
      final response = await request.close().timeout(
        const Duration(seconds: 22),
      );
      if (response.statusCode != 200) {
        if (id == epoch) {
          notice('Chat unavailable (HTTP ${response.statusCode}).');
        }
        return;
      }
      final body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 12));
      await answer(jsonDecode(body)['answer'], id);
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

  Future<void> books([RecordMap? draft]) async {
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
      final vault = await Vault.open();
      if (mounted) {
        await nav.currentState!.push(
          MaterialPageRoute(builder: (_) => Books(vault, name, draft: draft)),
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
          maxWidth: 640,
        );
        if (photo == null) return;
        if (what == 'Portrait') {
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

  Future<void> settings() async {
    await stop();
    if (!mounted) return;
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
                decoration: const InputDecoration(labelText: 'Your name'),
                maxLength: 32,
                onChanged: (v) => update(() => user = v.trim()),
              ),
              DropdownButton<String>(
                value: lang,
                isExpanded: true,
                items: [
                  for (final e in languages.entries)
                    DropdownMenuItem(value: e.value, child: Text(e.key)),
                ],
                onChanged: (v) => update(() => lang = v!),
              ),
              SwitchListTile(
                title: const Text('Speak replies'),
                value: voice,
                onChanged: (v) => update(() => voice = v),
              ),
              SwitchListTile(
                title: const Text('Demo mode'),
                value: demo,
                onChanged: (v) => update(() => demo = v),
              ),
              if (premium) ...[
                TextFormField(
                  initialValue: name,
                  maxLength: 28,
                  decoration: const InputDecoration(
                    labelText: 'Assistant name',
                  ),
                  onChanged: (v) => update(
                    () =>
                        name = v.trim().isEmpty || v.contains(RegExp(r'[/\\]'))
                        ? defaultName
                        : v.trim(),
                  ),
                ),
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
                const Text('Speaking speed'),
                Slider(
                  value: rate,
                  min: .3,
                  max: .7,
                  onChanged: (v) => update(() => rate = v),
                ),
              ],
              const Divider(),
              const Text(
                'Privacy Center',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text(
                'Speech may use your Android provider’s network. Chat history stays in memory. Files are never uploaded. Wake mode listens once for up to 25 seconds while visible. Android may send speech to its provider.',
              ),
              ListTile(
                title: const Text('Voice registration and check'),
                onTap: demo
                    ? null
                    : () {
                        Navigator.pop(c);
                        nav.currentState!.push(
                          MaterialPageRoute(
                            builder: (_) => const VoiceScreen(),
                          ),
                        );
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
              if (server.isNotEmpty)
                TextField(
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Trial access token · press Enter to save',
                  ),
                  onSubmitted: (v) async {
                    if (RegExp(r'^[a-f0-9]{64}$').hasMatch(v)) {
                      await secure.write(key: 'token', value: v);
                      if (c.mounted) Navigator.pop(c);
                    }
                  },
                ),
              TextButton(
                onPressed: () async {
                  setState(() {
                    messages.clear();
                    file = '';
                    input.clear();
                  });
                  await secure.delete(key: 'token');
                  if (c.mounted) Navigator.pop(c);
                },
                child: const Text('Clear conversation and access token'),
              ),
              const Center(child: Text('Chutki Beti  ·  0.1.0+1')),
            ],
          );
        },
      ),
    );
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
    home: Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(name, overflow: TextOverflow.ellipsis),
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
                            const Text('How can I help today?'),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (phase == 'Sleeping')
                  TextButton.icon(
                    onPressed: () => mic(null, true),
                    icon: const Icon(Icons.hearing),
                    label: const Text('Wake word'),
                  ),
                Flexible(
                  child: Text(
                    phase == 'Listening' && wake
                        ? 'Listening for $name'
                        : phase,
                  ),
                ),
                if (phase != 'Sleeping')
                  TextButton(onPressed: stop, child: const Text('Stop')),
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
                      phase == 'Listening' ? Icons.stop : Icons.mic_none,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
