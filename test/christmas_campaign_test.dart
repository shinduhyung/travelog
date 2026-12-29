import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/christmas_campaign.dart';

void main() {
  test('sale runs 15 Dec 00:00 to 31 Dec 23:59:59 UTC', () {
    bool on(DateTime t) => ChristmasCampaign.isSaleOn(t);
    expect(on(DateTime.utc(2026, 12, 14, 23, 59, 59)), isFalse);
    expect(on(DateTime.utc(2026, 12, 15)), isTrue);
    expect(on(DateTime.utc(2026, 12, 31, 23, 59, 59)), isTrue);
    expect(on(DateTime.utc(2027, 2)), isFalse);
    expect(on(DateTime.utc(2027, 12, 20)), isFalse);
  });

  test('New Year sale takes over for January, UTC', () {
    SaleSeason? at(DateTime t) => ChristmasCampaign.seasonAt(t);
    expect(at(DateTime.utc(2026, 12, 31, 23, 59, 59)), SaleSeason.christmas);
    expect(at(DateTime.utc(2027)), SaleSeason.newYear);
    expect(at(DateTime.utc(2027, 1, 31, 23, 59, 59)), SaleSeason.newYear);
    expect(at(DateTime.utc(2027, 2)), isNull);
  });

  test('theme ends with the year on the local clock', () {
    expect(ChristmasCampaign.isThemeOn(DateTime(2026, 12, 31, 23, 59)), isTrue);
    expect(ChristmasCampaign.isThemeOn(DateTime(2027)), isFalse);
  });

  test('sale shows only when every source confirms no Lifetime', () {
    for (final sale in [true, false]) {
      for (final ever in [true, false]) {
        for (final store in [true, false, null]) {
          for (final server in [true, false, null]) {
            expect(
              ChristmasCampaign.mayOffer(
                saleActive: sale,
                everOwnedLifetime: ever,
                storeSaysOwned: store,
                serverSaysEligible: server,
              ),
              sale && !ever && store == false && server == true,
            );
          }
        }
      }
    }
  });
}
