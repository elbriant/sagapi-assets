import 'package:sagapi_assets/downloader.dart';
import 'package:sagapi_assets/move_assets.dart';
import 'package:test/test.dart';

void main() {
  group('Downloader.encodePath', () {
    test('preserves the content hash before the final extension', () {
      expect(
        Downloader.encodePath('avg/characters/char_220_grani.1f3cc6.ab'),
        'avg_characters_char_220_grani.1f3cc6.dat',
      );
    });

    test('escapes # before flattening the path', () {
      expect(
        Downloader.encodePath('arts/dynchars/char_003_kalts_boc#6.ab'),
        'arts_dynchars_char_003_kalts_boc__6.dat',
      );
    });

    test('still works for bundles without a content hash', () {
      expect(
        Downloader.encodePath('chararts/char_220_grani.ab'),
        'chararts_char_220_grani.dat',
      );
    });
  });

  group('normalizeItemIconName', () {
    test('publishes the casing used by item_table iconId', () {
      expect(
        normalizeItemIconName('act42d0_token_evaluation.png'),
        'act42d0_token_Evaluation.png',
      );
      expect(normalizeItemIconName('MTL_SL_YHT.png'), 'MTL_SL_YHT.png');
    });
  });

  group('normalizeAvgName', () {
    test('turns # into _', () {
      expect(normalizeAvgName('char_220_grani#5.png'), 'char_220_grani_5.png');
    });

    test('keeps \$ variants intact', () {
      expect(
        normalizeAvgName('avg_377_gdglow_1#1\$1.png'),
        'avg_377_gdglow_1_1\$1.png',
      );
    });

    test('does not change plain AVG names', () {
      expect(normalizeAvgName('bg_med.png'), 'bg_med.png');
      expect(normalizeAvgName('ac1_0.png'), 'ac1_0.png');
    });
  });
}
