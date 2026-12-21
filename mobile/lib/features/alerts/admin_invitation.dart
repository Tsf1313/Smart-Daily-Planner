class AdminInvitation {
  const AdminInvitation(this.sender, this.recipient, this.expires);
  final String sender;
  final String recipient;
  final DateTime expires;

  String get expiryLabel {
    final t = expires.toUtc().add(const Duration(hours: 8));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} at ${two(t.hour)}:${two(t.minute)} MYT';
  }

  static List<AdminInvitation> parse(dynamic data, DateTime now) {
    final result = <AdminInvitation>[];
    for (final row in data['incoming'] as List) {
      final expiry = DateTime.parse(row['expiresAt'] as String);
      if (expiry.isAfter(now)) {
        result.add(
          AdminInvitation(
            row['adminEmail'] as String,
            row['recipientEmail'] as String,
            expiry,
          ),
        );
      }
    }
    return result;
  }
}
