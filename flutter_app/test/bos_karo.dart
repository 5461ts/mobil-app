import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

/// Testte internete çıkmadan boş (saydam) karo döndürür.
class BosKaroSaglayici extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(_saydamPng);
}

final _saydamPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
