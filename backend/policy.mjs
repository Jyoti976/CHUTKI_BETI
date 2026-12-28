// No routing or link following. Reject financial instructions before reservation.
export function restricted(text){
  const clean=text.normalize('NFKC').toLowerCase();
  if(/[\p{Cc}\p{Cf}]|:\/\/|www\.|[a-z]+:|%[a-f\d]{2}/u.test(clean))return true;
  const compact=clean.replace(/[^\p{L}\p{M}\p{N}]/gu,'');
  return /upi|paytm|phonepe|gpay|googlepay|payment|wallet|bank|transfer|invest|trading|broker|bitcoin|crypto|sendmoney|भुगतान|बैंक|पैसेभेज|पेमेंट|यूपीआई|फोनपे|गूगलपे|ପେମେଣ୍ଟ|ଟଙ୍କାପଠା|ବ୍ୟାଙ୍କ|ব্যাংক|টাকাপাঠাও|வங்கி|பணம்அனுப்பு|బ్యాంకు|డబ్బుపంపు/u.test(compact) ||
    /\b(pay|trade)\b/.test(clean);
}
