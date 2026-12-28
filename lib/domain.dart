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
  'navigate': 'Start navigation in Google Maps',
  'research': 'Review publisher, ratings and data safety on Google Play',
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
  final raw = input.trim();
  final s = normalize(raw, name).replaceFirst(RegExp(r'^open '), '');
  const exact = {
    'कॉन्टैक्ट खोलो': 'contacts',
    'संपर्क खोलो': 'contacts',
    'कैलेंडर खोलो': 'calendar',
    'सेटिंग खोलो': 'settings',
    'मैप खोलो': 'maps',
    'मैप्स खोलो': 'maps',
    'मानचित्र खोलो': 'maps',
    'नक्शा खोलो': 'maps',
    'মানচিত্র খোলো': 'maps',
    'ମାନଚିତ୍ର ଖୋଲ': 'maps',
    'మ్యాప్స్ తెరువు': 'maps',
    'வரைபடம் திற': 'maps',
    'ক্যালেন্ডার খোলো': 'calendar',
    'କ୍ୟାଲେଣ୍ଡର ଖୋଲ': 'calendar',
    'క్యాలెండర్ తెరువు': 'calendar',
    'காலண்டர் திற': 'calendar',
    'google maps': 'maps',
    'spotify': 'music',
    'call': 'dial',
    'डायल करो': 'dial',
  };
  if (exact.containsKey(s)) return (exact[s]!, '');
  if (actions.containsKey(s)) return (s, '');
  const args = {
    'navigate': 'navigate',
    'research': 'research',
    'google maps': 'maps',
    'maps': 'maps',
    'music': 'music',
    'dial': 'dial',
    'call': 'dial',
    'sms': 'sms',
    'whatsapp': 'whatsapp',
    'email': 'email',
    'reminder': 'reminder',
    'नक्शा': 'maps',
    'संगीत': 'music',
    'डायल': 'dial',
    'ईमेल': 'email',
    'व्हाट्सएप': 'whatsapp',
    'रिमाइंडर': 'reminder',
  };
  for (final e in args.entries) {
    if (s.startsWith('${e.key} ')) {
      final tail = s.substring(e.key.length + 1);
      final start = raw.toLowerCase().lastIndexOf(tail);
      if (start < 0 || start >= raw.length) return null;
      return (e.value, raw.substring(start).trim());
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
  if (en != null) {
    return {
      'type': en[1] == 'gave' ? 'Given' : 'Received',
      'Name': en[2],
      'Amount': en[3],
    };
  }
  if (hi != null && ((hi[2] == 'को') == (hi[4] == 'दिए'))) {
    return {
      'type': hi[2] == 'को' ? 'Given' : 'Received',
      'Name': hi[1],
      'Amount': hi[3],
    };
  }
  return null;
}

const manualTools = {
  'maps',
  'navigate',
  'contacts',
  'calendar',
  'reminder',
  'music',
  'facebook',
  'instagram',
  'settings',
  'files',
};

bool blockedRequest(String text) {
  if (RegExp(
    r'[\x00-\x1f\u200b-\u200f\u202a-\u202e\u2066-\u2069]|://|www\.|[a-z]+:',
    caseSensitive: false,
  ).hasMatch(text)) {
    return true;
  }
  final normalized = String.fromCharCodes(
    text.runes.map((r) => r >= 0xff01 && r <= 0xff5e ? r - 0xfee0 : r),
  );
  final compact = normalized.toLowerCase().replaceAll(
    RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true),
    '',
  );
  return RegExp(
        'upi|paytm|phonepe|gpay|googlepay|payment|wallet|bank|transfer|invest|trading|broker|bitcoin|sendmoney|crypto|यूपीआई|फोनपे|गूगलपे|ପେମେଣ୍ଟ|ଟଙ୍କାପଠା|টাকাপাঠাও|பணம்அனுப்பு|డబ్బుపంపు|भुगतान|बैंक|पैसेभेज|पेमेंट|ବ୍ୟାଙ୍କ|ব্যাংক|வங்கி|బ్యాంకు',
      ).hasMatch(compact) ||
      RegExp(
        r'\b(pay|trade|send money)\b',
        caseSensitive: false,
      ).hasMatch(text);
}
