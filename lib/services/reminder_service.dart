import 'dart:convert';

import 'package:http/http.dart' as http;

/// Konfigurasi kanal pengingat eksternal.
///
/// Disimpan hanya di memori sesi aplikasi (mode lokal) — token tidak
/// pernah ditulis ke berkas, database lokal, atau repositori.
class ReminderConfig {
  String discordWebhookUrl = '';
  String telegramBotToken = '';
  String telegramChatId = '';
  bool discordEnabled = false;
  bool telegramEnabled = false;

  bool get discordReady =>
      discordEnabled && discordWebhookUrl.trim().isNotEmpty;
  bool get telegramReady =>
      telegramEnabled &&
      telegramBotToken.trim().isNotEmpty &&
      telegramChatId.trim().isNotEmpty;
  bool get anyReady => discordReady || telegramReady;
}

/// Fungsi POST yang dapat disuntikkan (untuk pengujian tanpa jaringan).
typedef ReminderPost = Future<int> Function(
  Uri url,
  Map<String, String> headers,
  String body,
);

/// Pengirim pengingat ke Discord (webhook) dan Telegram (Bot API).
class ReminderService {
  ReminderService({http.Client? client, ReminderPost? post})
      : _post = post ??
            ((Uri url, Map<String, String> headers, String body) async {
              final http.Client c = client ?? http.Client();
              final http.Response r =
                  await c.post(url, headers: headers, body: body);
              return r.statusCode;
            });

  final ReminderPost _post;

  /// Payload Discord webhook (teruji unit test).
  static Map<String, Object?> discordPayload(String message) {
    return <String, Object?>{
      'content':
          message.length > 2000 ? '${message.substring(0, 1997)}...' : message,
      'username': 'KalaArtha',
    };
  }

  /// Payload Telegram sendMessage (teruji unit test).
  static Map<String, Object?> telegramPayload({
    required String chatId,
    required String message,
  }) {
    return <String, Object?>{
      'chat_id': chatId,
      'text':
          message.length > 4096 ? '${message.substring(0, 4093)}...' : message,
      'disable_web_page_preview': true,
    };
  }

  static Uri telegramUri(String botToken) =>
      Uri.parse('https://api.telegram.org/bot$botToken/sendMessage');

  /// Susun pesan pengingat jatuh tempo dari daftar baris pengingat.
  static String buildDueMessage({
    required String committeeName,
    required List<String> lines,
  }) {
    final StringBuffer buffer = StringBuffer()
      ..writeln('Pengingat KalaArtha — $committeeName')
      ..writeln();
    if (lines.isEmpty) {
      buffer.writeln('Tidak ada jadwal/tugas yang jatuh tempo saat ini.');
    } else {
      for (final String line in lines) {
        buffer.writeln('- $line');
      }
    }
    return buffer.toString().trimRight();
  }

  Future<bool> sendDiscord(ReminderConfig config, String message) async {
    if (!config.discordReady) return false;
    final int status = await _post(
      Uri.parse(config.discordWebhookUrl.trim()),
      const <String, String>{'Content-Type': 'application/json'},
      jsonEncode(discordPayload(message)),
    );
    return status >= 200 && status < 300;
  }

  Future<bool> sendTelegram(ReminderConfig config, String message) async {
    if (!config.telegramReady) return false;
    final int status = await _post(
      telegramUri(config.telegramBotToken.trim()),
      const <String, String>{'Content-Type': 'application/json'},
      jsonEncode(
        telegramPayload(
          chatId: config.telegramChatId.trim(),
          message: message,
        ),
      ),
    );
    return status >= 200 && status < 300;
  }

  /// Kirim ke semua kanal yang aktif; mengembalikan nama kanal yang berhasil.
  Future<List<String>> sendToAll(
    ReminderConfig config,
    String message,
  ) async {
    final List<String> sent = <String>[];
    if (config.discordReady && await sendDiscord(config, message)) {
      sent.add('Discord');
    }
    if (config.telegramReady && await sendTelegram(config, message)) {
      sent.add('Telegram');
    }
    return sent;
  }
}
