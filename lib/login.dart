import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'vault.dart';

const loginLifetime = Duration(days: 30);
const pendingKey = 'online.otp.pending.v1';

bool withinMonth(Map session, int now) {
  final stamp = session['verifiedAt'];
  return stamp is int &&
      stamp > 0 &&
      now >= stamp &&
      now - stamp < loginLifetime.inMilliseconds;
}

const sessionKey = 'online.session.v1';
const speechConsentKey = 'chat.speech.consent.v1';
const chatConsentKey = 'chat.openai.consent.v1';
typedef AuthCall =
    Future<Map<String, dynamic>> Function(String, Map<String, String>);

// Protocol 1 omits the separate account ID. Read it for local scoping
// only. The provider and the server authenticate each bearer independently.
String legacyEmailSubject(Object? token, String? email) {
  try {
    if (token is! String || token.length > 4096) throw 401;
    final parts = token.split('.');
    if (parts.length != 3 || parts.any((p) => p.isEmpty)) throw 401;
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    final sub = claims['sub'];
    if (sub is! String ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(sub) ||
        claims['role'] != 'authenticated' ||
        claims['email'] is! String ||
        (email != null &&
            claims['email'].toLowerCase() != email.toLowerCase()) ||
        claims['exp'] is! int ||
        claims['exp'] * 1000 <= DateTime.now().millisecondsSinceEpoch) {
      throw 401;
    }
    return sub;
  } catch (_) {
    throw 401;
  }
}

class OnlineLogin {
  final String origin;
  final AuthCall? mock;
  const OnlineLogin(this.origin, {this.mock});
  Future<Map<String, dynamic>> call(String op, Map<String, String> data) async {
    if (mock != null) return mock!(op, data);
    final uri = Uri.parse(origin);
    if (uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      throw 503;
    }
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await http.postUrl(uri.resolve('/auth/$op'));
      if (op == 'send' || op == 'verify') {
        const key = 'otp.install.v1';
        var device = await secure.read(key: key);
        if (device == null) {
          final random = Random.secure();
          device = List.generate(
            16,
            (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
          ).join();
          await secure.write(key: key, value: device);
        }
        req.headers.set('X-Install-Id', device);
      }
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(data));
      final res = await req.close().timeout(const Duration(seconds: 18));
      if (res.statusCode != 200) throw res.statusCode;
      final Map<String, dynamic> result = jsonDecode(
        await utf8.decoder.bind(res).join().timeout(const Duration(seconds: 8)),
      );
      // Only the configured HTTPS backend can supply this successful
      // verification response. Never accept pasted JWTs for sign-in.
      if ((op == 'verify' || op == 'refresh') &&
          !result.containsKey('subject')) {
        result['subject'] = legacyEmailSubject(
          result['access'],
          data['contact'],
        );
      }
      return result;
    } finally {
      http.close(force: true);
    }
  }

  Future<String> save(
    Map<String, dynamic> response, {
    String? email,
    int? verifiedAt,
  }) async {
    final access = response['access'] as String;
    final refresh = response['refresh'] as String;
    final ttl = response['ttl'] as int;
    final subject = response['subject'];
    if (subject is! String ||
        !RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(subject) ||
        access.isEmpty ||
        access.length > 4096 ||
        refresh.isEmpty ||
        refresh.length > 4096 ||
        ttl <= 0 ||
        ttl > 86400) {
      throw 401;
    }
    await secure.write(
      key: sessionKey,
      value: jsonEncode({
        'subject': response['subject'],
        'access': access,
        'refresh': refresh,
        'origin': origin,
        'until': DateTime.now().millisecondsSinceEpoch + ttl * 1000,
        'verifiedAt': verifiedAt ?? DateTime.now().millisecondsSinceEpoch,
        if (email != null) 'email': email,
      }),
    );
    return access;
  }

  static final renewing = <String, Future<String?>>{};
  Future<String?> token() async {
    final raw = await secure.read(key: sessionKey);
    if (raw == null) return secure.read(key: 'token');
    final session = jsonDecode(raw);
    if (session['origin'] != origin ||
        !withinMonth(session, DateTime.now().millisecondsSinceEpoch)) {
      throw 401;
    }
    if (session['until'] > DateTime.now().millisecondsSinceEpoch + 60000) {
      return session['access'];
    }
    return renewing[raw] ??= renew(raw, session['refresh']).whenComplete(() {
      renewing.remove(raw);
    });
  }

  Future<String?> renew(String raw, String refresh) async {
    final data = await call('refresh', {'refresh': refresh});
    if (await secure.read(key: sessionKey) != raw) return null;
    final old = jsonDecode(raw)['subject'];
    if (old == null || old != data['subject']) throw 401;
    final previous = jsonDecode(raw);
    if (!withinMonth(previous, DateTime.now().millisecondsSinceEpoch)) {
      throw 401;
    }
    return save(
      data,
      email: previous['email'],
      verifiedAt: previous['verifiedAt'],
    );
  }

  Future<bool> disconnect() async {
    try {
      await Future.wait(renewing.values.toList());
    } catch (_) {}
    final raw = await secure.read(key: sessionKey);
    await secure.delete(key: pendingKey);
    await secure.delete(key: speechConsentKey);
    await secure.delete(key: chatConsentKey);
    await secure.delete(key: sessionKey);
    await secure.delete(key: 'token');
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        if (data['origin'] != origin) return false;
        await call('logout', {'access': data['access']});
      } catch (_) {
        return false;
      }
    }
    return true;
  }
}

class LoginPanel extends StatefulWidget {
  final OnlineLogin login;
  final VoidCallback? onSessionChanged;
  final bool onboarding;
  const LoginPanel(
    this.login, {
    super.key,
    this.onSessionChanged,
    this.onboarding = false,
  });
  @override
  State<LoginPanel> createState() => _LoginPanelState();
}

class _LoginPanelState extends State<LoginPanel> {
  final field = TextEditingController();
  String? contact, error;
  bool busy = true, saved = false, legacy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      if (widget.onboarding) {
        final pending = jsonDecode(await secure.read(key: pendingKey) ?? '{}');
        final raw = await secure.read(key: sessionKey);
        final session = jsonDecode(raw ?? '{}');
        final now = DateTime.now().millisecondsSinceEpoch;
        if (pending['origin'] == widget.login.origin &&
            pending['sent'] is int &&
            now >= pending['sent'] &&
            now - pending['sent'] < 300000) {
          contact = pending['email'];
        } else if (session['origin'] == widget.login.origin &&
            session['email'] is String) {
          field.text = session['email'];
          if (session['verifiedAt'] is int &&
              now - session['verifiedAt'] >= loginLifetime.inMilliseconds &&
              pending['attempt'] != session['verifiedAt'] &&
              mounted) {
            await secure.write(
              key: pendingKey,
              value: jsonEncode({
                'attempt': session['verifiedAt'],
                'origin': widget.login.origin,
              }),
            );
            if (!mounted) return;
            if (WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
              setState(() => busy = false);
              return;
            }
            busy = false;
            await submit();
          }
        }
      } else {
        saved =
            await secure.read(key: sessionKey) != null ||
            (await secure.read(key: 'token'))?.isNotEmpty == true;
      }
    } catch (_) {
      error = 'Secure storage unavailable';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final value = field.text.trim();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (legacy) {
        if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(value)) throw 400;
        await secure.write(key: 'token', value: value);
        saved = true;
      } else if (contact == null) {
        final id = value.toLowerCase();
        if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(id)) {
          throw 400;
        }
        await widget.login.call('send', {'contact': id});
        contact = id;
        if (widget.onboarding) {
          final prior = jsonDecode(await secure.read(key: pendingKey) ?? '{}');
          await secure.write(
            key: pendingKey,
            value: jsonEncode({
              'origin': widget.login.origin,
              'attempt': prior['attempt'],
              'email': id,
              'sent': DateTime.now().millisecondsSinceEpoch,
            }),
          );
        }
      } else {
        if (!RegExp(r'^\d{6,10}$').hasMatch(value)) throw 400;
        final result = await widget.login.call('verify', {
          'contact': contact!,
          'code': value,
        });
        if (!mounted) return;
        await widget.login.save(result, email: contact);
        await secure.delete(key: pendingKey);
        saved = true;
      }
      if (mounted && saved) widget.onSessionChanged?.call();
      if (mounted) field.clear();
    } catch (e) {
      error = switch (e) {
        400 => contact == null ? 'ईमेल जाँचें।' : 'OTP जाँचें।',
        401 => 'OTP गलत है, समाप्त हुआ या खाता अधिकृत नहीं है।',
        429 => 'कुछ देर बाद फिर कोशिश करें।',
        501 => 'SMS अभी उपलब्ध नहीं है। ईमेल चुनें।',
        503 || 404 => 'OTP सेवा अभी उपलब्ध नहीं है।',
        _ => 'कनेक्शन जाँचकर फिर कोशिश करें।',
      };
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('ऑनलाइन AI डिस्कनेक्ट करें?'),
        content: const Text('फिर से लॉगिन करना होगा।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    setState(() => busy = true);
    try {
      final onChange = widget.onSessionChanged;
      final revoked = await widget.login.disconnect();
      onChange?.call();
      saved = false;
      legacy = false;
      contact = null;
      error = revoked ? null : 'फ़ोन से लॉगआउट हुआ। सर्वर पर पुष्टि नहीं हुई।';
    } catch (_) {
      error = 'Unable to disconnect';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (busy)
        const LinearProgressIndicator()
      else if (saved) ...[
        const Text('Online AI • लॉगिन सेव है'),
        TextButton(
          onPressed: logout,
          child: const Text('Disconnect online AI'),
        ),
      ] else ...[
        if (contact != null)
          const Text('अपने ईमेल पर आया अंकों वाला कोड यहाँ डालें।'),
        TextField(
          key: ValueKey((contact, legacy)),
          controller: field,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: contact != null
              ? TextInputType.number
              : TextInputType.emailAddress,
          obscureText: legacy || contact != null,
          decoration: InputDecoration(
            labelText: legacy
                ? 'Trial access token'
                : contact == null
                ? 'Email'
                : 'OTP',
          ),
          onSubmitted: (_) => submit(),
        ),
        FilledButton(
          onPressed: submit,
          child: Text(
            legacy
                ? 'Save token'
                : contact == null
                ? 'Send OTP'
                : 'Verify OTP',
          ),
        ),
        if (!widget.onboarding || contact != null)
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() {
                    field.clear();
                    error = null;
                    if (contact != null) {
                      contact = null;
                    } else {
                      legacy = !legacy;
                    }
                  }),
            child: Text(
              contact != null
                  ? 'Change / resend'
                  : legacy
                  ? 'Email'
                  : 'Existing trial access',
            ),
          ),
      ],
      if (error != null) Text(error!),
    ],
  );
}

class MonthlyLogin extends StatefulWidget {
  final OnlineLogin login;
  final Widget child;
  const MonthlyLogin({super.key, required this.login, required this.child});
  static void recheck(BuildContext context) =>
      context.findAncestorStateOfType<_MonthlyLoginState>()?.check();
  @override
  State<MonthlyLogin> createState() => _MonthlyLoginState();
}

class _MonthlyLoginState extends State<MonthlyLogin>
    with WidgetsBindingObserver {
  Timer? expiry;
  int generation = 0;
  bool? allowed;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check();
  }

  @override
  void dispose() {
    generation++;
    expiry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && allowed != false) check();
  }

  Future<void> check() async {
    final id = ++generation;
    bool current() => mounted && generation == id;
    try {
      final raw = await secure.read(key: sessionKey);
      if (!current()) return;
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed &&
          allowed == null) {
        return;
      }
      final session = jsonDecode(raw ?? '{}') as Map;
      final now = DateTime.now().millisecondsSinceEpoch;
      var valid =
          session['origin'] == widget.login.origin &&
          session['email'] is String &&
          (session['email'] as String).isNotEmpty &&
          session['subject'] is String &&
          (session['subject'] as String).isNotEmpty &&
          session['access'] is String &&
          (session['access'] as String).isNotEmpty &&
          session['refresh'] is String &&
          (session['refresh'] as String).isNotEmpty &&
          session['until'] is int &&
          withinMonth(session, now);
      if (valid && session['until'] <= now + 60000) {
        try {
          valid = await widget.login.token() != null;
        } catch (e) {
          // A failed refresh cannot reopen a signed-out or replaced session.
          final transient =
              e is SocketException ||
              e is TimeoutException ||
              e is HttpException ||
              e == 429 ||
              e == 502 ||
              e == 503 ||
              e == 504;
          valid = transient && await secure.read(key: sessionKey) == raw;
        }
      }
      if (!current()) return;
      expiry?.cancel();
      if (valid) {
        final remaining =
            session['verifiedAt'] +
            loginLifetime.inMilliseconds -
            DateTime.now().millisecondsSinceEpoch;
        valid = remaining > 0;
        if (valid) {
          expiry = Timer(Duration(milliseconds: remaining), () {
            if (!mounted) return;
            setState(() => allowed = null);
            if (WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
              check();
            }
          });
        }
      }
      if (!valid) {
        try {
          await const MethodChannel(
            'chutki/actions',
          ).invokeMethod('wakeOff').timeout(const Duration(seconds: 2));
        } catch (_) {}
        if (!current()) return;
      }
      setState(() {
        allowed = valid;
        failed = false;
      });
    } catch (_) {
      if (current()) {
        setState(() {
          allowed = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (allowed == true) return widget.child;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xff913c60)),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Chutki Beti',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 18),
                  if (allowed == null)
                    const CircularProgressIndicator()
                  else if (failed)
                    FilledButton(
                      onPressed: check,
                      child: const Text('सुरक्षित लॉगिन फिर जाँचें'),
                    )
                  else ...[
                    const Text(
                      'ईमेल से लॉगिन करें',
                      style: TextStyle(fontSize: 20),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'सही OTP के बाद इस फ़ोन पर लॉगिन 30 दिन याद रहेगा। फिर ऐप खोलने पर इसी ईमेल पर नया कोड आएगा।',
                    ),
                    const SizedBox(height: 16),
                    LoginPanel(
                      widget.login,
                      onboarding: true,
                      onSessionChanged: check,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
