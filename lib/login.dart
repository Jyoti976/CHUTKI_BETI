import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'vault.dart';

const sessionKey = 'online.session.v1';
const chatConsentKey = 'chat.openai.consent.v1';
typedef AuthCall =
    Future<Map<String, dynamic>> Function(String, Map<String, String>);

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
      return jsonDecode(
        await utf8.decoder.bind(res).join().timeout(const Duration(seconds: 8)),
      );
    } finally {
      http.close(force: true);
    }
  }

  Future<String> save(Map<String, dynamic> response) async {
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
      }),
    );
    return access;
  }

  static final renewing = <String, Future<String?>>{};
  Future<String?> token() async {
    final raw = await secure.read(key: sessionKey);
    if (raw == null) return secure.read(key: 'token');
    final session = jsonDecode(raw);
    if (session['origin'] != origin) throw 401;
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
    return save(data);
  }

  Future<bool> disconnect() async {
    try {
      await Future.wait(renewing.values.toList());
    } catch (_) {}
    final raw = await secure.read(key: sessionKey);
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
  const LoginPanel(this.login, {super.key, this.onSessionChanged});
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
      saved =
          await secure.read(key: sessionKey) != null ||
          (await secure.read(key: 'token'))?.isNotEmpty == true;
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
      } else {
        if (!RegExp(r'^\d{6,10}$').hasMatch(value)) throw 400;
        final result = await widget.login.call('verify', {
          'contact': contact!,
          'code': value,
        });
        if (!mounted) return;
        await widget.login.save(result);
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
          Text('यदि खाता अधिकृत है, तो $contact पर आया कोड डालें।'),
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
