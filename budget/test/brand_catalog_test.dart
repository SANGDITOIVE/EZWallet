import 'dart:io';

import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BrandTagCodec', () {
    test('encodes and decodes wallet brand icons', () {
      expect(BrandTagCodec.encodeWalletIcon('bidv'), 'brand:bidv');
      expect(BrandTagCodec.encodeWalletIcon(''), isNull);
      expect(BrandTagCodec.encodeWalletIcon(null), isNull);

      expect(BrandTagCodec.decodeWalletIcon('brand:bidv'), 'bidv');
      expect(BrandTagCodec.decodeWalletIcon('brand:circle-k'), 'circle-k');
      expect(BrandTagCodec.decodeWalletIcon('other_icon'), isNull);
      expect(BrandTagCodec.decodeWalletIcon(null), isNull);
    });

    test('encodes, extracts, and strips brand tags in transaction notes', () {
      final encoded =
          BrandTagCodec.encodeNoteWithBrand('Mua nước suối', 'circle-k');
      expect(encoded, 'Mua nước suối [brand:circle-k]');
      expect(BrandTagCodec.extractBrandIdFromNote(encoded), 'circle-k');
      expect(BrandTagCodec.stripBrandTagFromNote(encoded), 'Mua nước suối');

      // Re-encoding with a different brand replaces old tag cleanly
      final replaced = BrandTagCodec.encodeNoteWithBrand(encoded, 'gs25');
      expect(replaced, 'Mua nước suối [brand:gs25]');
      expect(BrandTagCodec.extractBrandIdFromNote(replaced), 'gs25');

      // Brand-only note (empty text)
      final brandOnly = BrandTagCodec.encodeNoteWithBrand('', 'highlands-coffee');
      expect(brandOnly, '[brand:highlands-coffee]');
      expect(BrandTagCodec.extractBrandIdFromNote(brandOnly), 'highlands-coffee');
      expect(BrandTagCodec.stripBrandTagFromNote(brandOnly), '');

      // Clearing brand leaves clean note
      final cleared = BrandTagCodec.encodeNoteWithBrand(encoded, null);
      expect(cleared, 'Mua nước suối');
      expect(BrandTagCodec.extractBrandIdFromNote(cleared), isNull);
    });
  });

  group('BrandCatalogService', () {
    setUpAll(() {
      final catalogFile = File('assets/brands/catalog.json');
      expect(catalogFile.existsSync(), isTrue,
          reason: 'assets/brands/catalog.json must exist');
      BrandCatalogService.instance
          .loadFromJsonString(catalogFile.readAsStringSync());
    });

    test('loads all bundled VN banks and brands', () {
      expect(BrandCatalogService.instance.isLoaded, isTrue);
      expect(BrandCatalogService.instance.allItems.length, greaterThan(700));
      expect(BrandCatalogService.instance.byId('bidv')?.name, 'BIDV');
      expect(BrandCatalogService.instance.byId('circle-k')?.name, 'Circle K');
    });

    test('suggests BIDV for wallet name with preferBanks', () {
      final results = BrandCatalogService.instance
          .suggestForText('Ví BIDV cá nhân', preferBanks: true);
      expect(results, isNotEmpty);
      expect(results.first.id, 'bidv');
    });

    test('suggests Circle K from natural Vietnamese transaction note', () {
      final results = BrandCatalogService.instance
          .suggestForText('Mua nước ở circle k');
      expect(results, isNotEmpty);
      expect(results.first.id, 'circle-k');
    });

    test('supports diacritics-insensitive and alias matching', () {
      final bhx = BrandCatalogService.instance.suggestForText('đi siêu thị bhx');
      expect(bhx.any((b) => b.id == 'bach-hoa-xanh'), isTrue);

      final vcb = BrandCatalogService.instance
          .suggestForText('vcb', preferBanks: true);
      expect(vcb.first.id, 'vcb');
    });
  });
}
