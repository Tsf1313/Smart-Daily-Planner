import '../lib/features/alerts/admin_invitation.dart';

void main() {
  final now = DateTime.utc(2026, 12, 21, 16);
  List<AdminInvitation> parse(List<String> dates) => AdminInvitation.parse({
    'incoming': [
      for (final date in dates)
        {
          'adminEmail': 'a@example.com',
          'recipientEmail': 'b@example.com',
          'expiresAt': date,
        },
    ],
  }, now);
  final active = parse(['2026-12-21T16:01:00.000Z', '2026-12-21T16:00:00.000Z'])
      .single;
  if (active.expiryLabel != '22/12/2026 at 00:01 MYT' ||
      active.sender != 'a@example.com' ||
      active.recipient != 'b@example.com' ||
      parse([]).isNotEmpty ||
      parse(['2026-12-21T15:59:00Z']).isNotEmpty) {
    throw StateError('Invitation filtering or Malaysia time failed');
  }
  print('Invitation checks passed');
}
