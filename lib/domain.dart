const languages = {
  'English': 'en-IN',
  'हिन्दी': 'hi-IN',
  'ଓଡ଼ିଆ': 'or-IN',
  'বাংলা': 'bn-IN',
  'తెలుగు': 'te-IN',
  'தமிழ்': 'ta-IN',
};
const premium = bool.fromEnvironment('PREMIUM_TRIAL');
const actions = {
  'home': 'Home',
  'contacts': 'Contacts',
  'dial': 'Dial number',
  'calendar': 'Calendar',
  'reminder': 'Calendar reminder',
  'maps': 'Google Maps',
  'music': 'Spotify search',
  'facebook': 'Facebook',
  'instagram': 'Instagram',
  'sms': 'SMS draft',
  'whatsapp': 'WhatsApp draft',
  'email': 'Email draft',
  'settings': 'Android settings',
  'files': 'Select a file',
};
String normalize(String text, String name) {
  var s = text.trim().toLowerCase().replaceAll(RegExp(r'[.!?।]+$'), '');
  for (final n in {
    name.toLowerCase(),
    'chutki beti',
    'चुटकी बेटी',
    'chutki',
    'चुटकी',
    'চুটকি',
    'ଚୁଟକି',
    'சுட்கி',
    'చుట్కీ',
  }) {
    if (s.startsWith('$n ') || s.startsWith('$n,')) {
      return s.substring(n.length).replaceFirst(RegExp(r'^[, ]+'), '');
    }
  }
  return s;
}

bool isStop(String s) => const {
  'stop',
  'cancel',
  'sleep',
  'रुको',
  'रुक जाओ',
  'बंद करो',
  'सो जाओ',
  'रद्द करो',
  'থামো',
  'বাতিল',
  'থামুন',
  'ରୁହ',
  'ବନ୍ଦ କର',
  'ବାତିଲ',
  'ఆపు',
  'రద్దు',
  'நிறுத்து',
  'ரத்து',
}.contains(s);
(String, String)? parse(String input, String name) {
  final s = normalize(input, name).replaceFirst(RegExp(r'^open '), '');
  for (final action in actions.keys) {
    if (s == action) return (action, '');
    if (s.startsWith('$action ') &&
        const {
          'maps',
          'music',
          'dial',
          'sms',
          'whatsapp',
          'email',
          'reminder',
        }.contains(action)) {
      return (
        action,
        input
            .trim()
            .substring(input.trim().length - s.length + action.length + 1)
            .trim(),
      );
    }
  }
  return null;
}

int paise(String text) {
  final value = text.trim();
  if (!RegExp(r'^\d{1,9}(\.\d{1,2})?$').hasMatch(value)) {
    throw const FormatException();
  }
  final parts = value.split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}

String money(int v) =>
    '${v < 0 ? "-" : ""}${v.abs() ~/ 100}.${(v.abs() % 100).toString().padLeft(2, "0")}';

class Bill {
  final int quantity, rate, basis;
  Bill(this.quantity, this.rate, this.basis) {
    if (quantity < 1 ||
        quantity > 10000 ||
        rate < 1 ||
        rate > 99999999999 ||
        basis < 0 ||
        basis > 10000) {
      throw const FormatException();
    }
  }
  int get subtotal => quantity * rate;
  int get tax =>
      subtotal ~/ 10000 * basis + ((subtotal % 10000) * basis + 5000) ~/ 10000;
  int get total => subtotal + tax;
}

bool validGstin(String s) {
  if (!RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  ).hasMatch(s)) {
    return false;
  }
  const digits = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  var sum = 0;
  for (var i = 0; i < 14; i++) {
    final v = digits.indexOf(s[i]) * (i.isEven ? 1 : 2);
    sum += v ~/ 36 + v % 36;
  }
  return digits[(36 - sum % 36) % 36] == s[14];
}

Map<String, dynamic>? ledgerDraft(String s) {
  final search = RegExp(r'^(?:records for|हिसाब दिखाओ) (.+)$').firstMatch(s);
  if (search != null) return {'query': search[1]};
  final en = RegExp(
    r'^(?:today )?i (gave|received from) (.+?) (\d{1,9}(?:\.\d{1,2})?) rupees(?:\. remember it)?$',
  ).firstMatch(s);
  final hi = RegExp(
    r'^(?:आज )?मैंने (.+?) (को|से) (\d{1,9}) (?:रुपए|रुपये) (दिए|लिए)$',
  ).firstMatch(s);
  if (en != null)
    return {
      'type': en[1] == 'gave' ? 'Given' : 'Received',
      'Name': en[2],
      'Amount': en[3],
    };
  if (hi != null && ((hi[2] == 'को') == (hi[4] == 'दिए')))
    return {
      'type': hi[2] == 'को' ? 'Given' : 'Received',
      'Name': hi[1],
      'Amount': hi[3],
    };
  return null;
}
