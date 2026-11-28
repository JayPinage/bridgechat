import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static String messageTime(DateTime dt) {
    final local = dt.toLocal();
    return DateFormat('HH:mm').format(local);
  }

  static String chatListTime(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(local.year, local.month, local.day);
    final diff = today.difference(date).inDays;

    if (diff == 0) {
      return DateFormat('HH:mm').format(local);
    } else if (diff == 1) {
      return 'Yesterday';
    } else if (diff < 7) {
      return DateFormat('EEE').format(local);
    } else {
      return DateFormat('MMM d').format(local);
    }
  }

  static String dateSeparator(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(local.year, local.month, local.day);
    final diff = today.difference(date).inDays;

    if (diff == 0) {
      return 'Today';
    } else if (diff == 1) {
      return 'Yesterday';
    } else if (local.year == now.year) {
      return DateFormat('MMMM d').format(local);
    } else {
      return DateFormat('MMMM d, y').format(local);
    }
  }

  static String lastSeen(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);

    if (diff.inMinutes < 1) {
      return 'last seen just now';
    } else if (diff.inHours < 1) {
      return 'last seen ${diff.inMinutes}m ago';
    } else if (diff.inDays < 1) {
      return 'last seen at ${DateFormat('HH:mm').format(local)}';
    } else if (diff.inDays == 1) {
      return 'last seen yesterday at ${DateFormat('HH:mm').format(local)}';
    } else {
      return 'last seen ${DateFormat('MMM d').format(local)}';
    }
  }

  static bool isSameDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }
}
