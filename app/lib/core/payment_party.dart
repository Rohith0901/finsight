final _timedPartyPrefix = RegExp(
  r'^(?:[01]?\d|2[0-3])(?::|\s+)[0-5]\d(?::|\s+)[0-5]\d'
  r'\s*(?:[AP]M\s+)?(?:to|from)\s+',
  caseSensitive: false,
);
final _timedPartyReference = RegExp(
  r'[\s,;:/-]+(?:upi\s+)?(?:ref(?:erence)?(?:\s*(?:no\.?|number))?|rrn|utr)'
  r'(?=\W|$).*$',
  caseSensitive: false,
);

/// Removes SMS metadata that some bank templates place around the payee.
/// Spaces between time fields also occur in older, normalised display names.
String cleanTimedPaymentParty(String value) {
  final name = value.trim();
  if (!_timedPartyPrefix.hasMatch(name)) return name;
  return name.replaceFirst(_timedPartyPrefix, '').replaceFirst(_timedPartyReference, '').trim();
}
