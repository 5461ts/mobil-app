import 'package:degerim/services/hata_kaydi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final gonderilen = <Map<String, Object?>>[];

  setUp(() {
    gonderilen.clear();
    HataKaydi.sifirla();
    HataKaydi.gonderici = (k) async => gonderilen.add(k);
  });

  tearDown(() => HataKaydi.gonderici = null);

  test('hata anonim kaydedilir: mesaj, iz, platform; kullanıcı bilgisi yok', () async {
    HataKaydi.kaydet(StateError('bozuk'), StackTrace.current, kaynak: 'flutter');
    await Future<void>.delayed(Duration.zero);
    expect(gonderilen, hasLength(1));
    final k = gonderilen.single;
    expect(k['mesaj'], contains('bozuk'));
    expect(k['kaynak'], 'flutter');
    expect(k['platform'], isNotNull);
    expect(k['yigin'], isNotNull);
    expect(k.keys.toSet(), {'kaynak', 'platform', 'surum', 'mesaj', 'yigin'});
  });

  test('aynı mesaj bir oturumda bir kez gönderilir', () async {
    for (var i = 0; i < 3; i++) {
      HataKaydi.kaydet(Exception('ayni'), null);
    }
    await Future<void>.delayed(Duration.zero);
    expect(gonderilen, hasLength(1));
  });

  test('bir oturumda en fazla ${HataKaydi.enFazla} kayıt gönderilir', () async {
    for (var i = 0; i < 20; i++) {
      HataKaydi.kaydet(Exception('hata $i'), null);
    }
    await Future<void>.delayed(Duration.zero);
    expect(gonderilen, hasLength(HataKaydi.enFazla));
  });

  test('uzun mesaj ve iz sunucu sınırına kırpılır', () async {
    HataKaydi.kaydet('x' * 5000, StackTrace.fromString('y' * 20000));
    await Future<void>.delayed(Duration.zero);
    expect((gonderilen.single['mesaj'] as String).length, 1000);
    expect((gonderilen.single['yigin'] as String).length, 8000);
  });

  test('gönderim hatası yeni hataya yol açmaz', () async {
    HataKaydi.gonderici = (_) async => throw Exception('ağ yok');
    HataKaydi.kaydet(Exception('a'), null);
    await Future<void>.delayed(Duration.zero);
  });
}
