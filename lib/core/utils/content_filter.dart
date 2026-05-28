class ContentFilter {
  static const _bannedWords = [
    'fuck', 'shit', 'ass', 'bitch', 'bastard', 'damn', 'crap',
    'piss', 'dick', 'cock', 'pussy', 'cunt', 'whore', 'slut',
    'nigga', 'nigger', 'fag', 'faggot', 'retard', 'motherfucker',
    'asshole', 'bullshit', 'bhenchod', 'madarchod', 'chutiya',
    'bhosdike', 'gaand', 'lund', 'randi', 'harami', 'haramzada',
  ];

  static bool containsBannedWords(String text) {
    final lower = text.toLowerCase();
    for (final word in _bannedWords) {
      if (lower.contains(word)) return true;
    }
    return false;
  }

  static bool isValidMobile(String mobile) {
    final cleaned = mobile.replaceAll(RegExp(r'[\s\-\+]'), '');
    final number = cleaned.startsWith('91') && cleaned.length == 12
        ? cleaned.substring(2)
        : cleaned.startsWith('0')
            ? cleaned.substring(1)
            : cleaned;
    return RegExp(r'^[6-9]\d{9}$').hasMatch(number);
  }

  static bool isValidEmail(String email) {
    return RegExp(r'^[\w.-]+@[\w.-]+\.\w{2,}$').hasMatch(email.trim());
  }
}