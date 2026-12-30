import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;

import '../../../core/network/planner_client.dart';

class ProfilePhoto {
  const ProfilePhoto(this.api);
  final PlannerClient api;
  Future<Uint8List?> load() => _request('GET');
  Future<void> save(Uint8List? bytes) async {
    await _request(bytes == null ? 'DELETE' : 'PUT', bytes);
  }

  Future<Uint8List?> _request(String method, [Uint8List? bytes]) async {
    final uri = api.baseUrl.resolve('me/avatar');
    final req = http.Request(method, uri)
      ..headers.addAll(await api.headers(uri));
    if (bytes != null) {
      req.headers['Content-Type'] = 'image/png';
      req.bodyBytes = bytes;
    }
    final res = await api.client.send(req).timeout(const Duration(seconds: 20));
    final data = await res.stream.toBytes().timeout(
      const Duration(seconds: 20),
    );
    if (res.statusCode == 204) return null;
    if (res.statusCode != 200 || method != 'GET') {
      throw ApiFailure(res.statusCode);
    }
    return data;
  }
}

// Store only the centre square. Re-encoding also drops camera metadata.
Future<Uint8List> squarePhoto(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final recorder = ui.PictureRecorder();
  try {
    final source = (await codec.getNextFrame()).image;
    try {
      final side = source.width < source.height ? source.width : source.height;
      ui.Canvas(recorder).drawImageRect(
        source,
        ui.Rect.fromLTWH(
          (source.width - side) / 2,
          (source.height - side) / 2,
          side.toDouble(),
          side.toDouble(),
        ),
        const ui.Rect.fromLTWH(0, 0, 384, 384),
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(384, 384);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          return data!.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      source.dispose();
    }
  } finally {
    codec.dispose();
  }
}
