// One entry stamp for each country, drawn after the stamp its border uses or
// last used. Positions are around the middle of a stamp 164 wide and 124 high.
//
//   ink RRGGBB            colour of what follows
//   date LANG PATTERN     how {date} is written: dd, MM or MMM, yy or yyyy
//   r  x y w h radius width     box            rd  the same, dashed
//   f  x y w h radius           filled box
//   o  x y w h width            oval           od  the same, dashed
//   b  x y w h dx dy width      box with sides swelling by dx and dy
//   w  x y w h dy width         box waving like a flag
//   l  x y x y width            line
//   p  width x y x y ...        closed outline
//   t  x y size max text        centred text   tl from x, tr up to x
//   v  x y size max turn text   turned text
//   a  x y w h size text        letters over an oval, u under it, g around it
//   i  name x y size            small picture

/// The design for a two-letter [country], or a plain one where none is known.
String stampDesign(String country) => stampBook[country] ?? _plain[country.hashCode.abs() % _plain.length];

/// The stamp every Schengen country shares, with its own letter.
String _eu(String letter) =>
    'r 0 0 152 106 3 2.2; i eu -52 -30 34; t -52 -24.5 ${letter.length > 1 ? 11 : 15} 20 $letter;'
    'i jet 46 -34 44; ink C4343A; date en dd-MM-yy; t 0 8 25 124 {date}; ink 2A2A33; i in -52 34 26;'
    't 14 33 14 104 {city}; t 14 46 9.5 60 {code}';

final stampBook = <String, String>{
  for (final (country, letter) in const [
    ('BE', 'B'), ('BG', 'BG'), ('HR', 'HR'), ('EE', 'EST'), ('FI', 'FIN'), ('FR', 'F'), ('DE', 'D'),
    ('IS', 'IS'), ('IT', 'I'), ('LV', 'LV'), ('LU', 'L'), ('PT', 'P'), ('SI', 'SLO'), ('ES', 'E'),
  ])
    country: 'ink 2A2A33; ${_eu(letter)}',
  'AD':
      'ink 2F2F36; p 5 -14 -50 24 -26 -14 2; t 0 30 28 140 Andorra; t 0 43 9 140 EL PAÍS DELS PIRINEUS; date en dd_MM_yyyy; t 0 57 12 100 {date}',
  'AE':
      'ink 23262C; o 0 0 164 116 2.6; t 0 -34 12 100 دولة الإمارات العربية المتحدة; t 0 -17 17 40 UAe; r 0 0 108 26 0 1.6; date en dd_MMM_yyyy; t 0 7 19 98 {date}; t -67 4 9.5 22 10533; t 67 4 9.5 22 10533; t 0 25 11 90 {city} AIRPORT; t 0 37 10 40 10533; t 0 50 12 60 ENTRY',
  'AF':
      'ink 2F2F38; rd 0 0 156 108 0 3; od 0 0 92 92 1.4; t -48 -36 13 50 افغانستان; tl -74 -22 8 26 AFG-177; i left 52 -36 20; ink D8437A; date en dd._MMM_yyyy; t 0 8 22 130 {date}; ink 2F2F38; t 0 45 13 120 {city}',
  'AG':
      'ink 3A4FA0; r 0 0 160 108 3 2; i shield -62 -34 20; t 8 -38 12 118 ANTIGUA & BARBUDA; t 8 -25 10.5 110 IMMIGRATION DEPT.; t 0 -11 12 60 ENTRY; tl -72 -4 12 30 110; date en dd_MMM_yyyy; t 6 10 18 100 {date}; t 0 27 9.5 134 EMPLOYMENT PROHIBITED; tl -72 45 10 40 UNTIL; l -40 45 70 45 1',
  'AI':
      'ink 2A2F48; r 0 0 158 112 2 1.8; t 0 -38 13 146 ANGUILLA IMMIGRATION DEPT.; t 0 -22 12 100 ENTRY BY AIR; r -58 -4 22 20 0 1.3; date en MMM_dd_yyyy; t 10 2 16 100 {date}; tl -72 21 9 60 REMAIN UNTIL:; l -16 21 70 21 1; tl -72 35 9 70 OFFICER SIGNATURE; l 0 35 70 35 1; t 0 49 10 130 EMPLOYMENT PROHIBITED',
  'AL':
      'ink 2F2F3B; r 0 0 156 102 0 2; i eagle -60 -34 22; i jet 50 -34 40; ink C4343A; date en dd-MM-yy; t 0 9 23 128 {date}; ink 2F2F3B; i in -56 33 24; t 14 31 15 100 {city}; t 14 44 10 100 K/150-01',
  'AM':
      'ink 7B4AA6; r 0 0 160 108 0 1.8; r 0 0 124 48 0 1.4; t 0 -34 13 130 ՀԱՅԱՍՏԱՆ; date en dd_MM_yy; t -6 8 21 90 {date}; i tri 48 1 12; tl -72 45 12 60 ARMENIA; tr 72 45 12 70 {city}',
  'AO':
      'ink 2C8A62; o 0 0 118 118 2.2; od 0 0 106 106 4; o 0 0 94 94 1.2; a 0 0 79 79 8 MIGRAÇÃO E ESTRANGEIROS; i up 0 -22 16; date pt dd_MMM_yyyy; t 0 8 14 74 {date}; t 0 23 13 40 19; t 0 36 10 60 {city}',
  'AQ':
      'ink 2C62A0; o 0 0 122 122 2.4; o 0 0 90 90 1.2; a 0 0 97 97 13 ANTARCTICA; u 0 0 113 113 9.5 {city}; i globe 0 -20 24; date en dd_MMM_yyyy; t 0 10 16 84 {date}; t 0 27 11 50 {code}',
  'AR':
      'ink 24407E; r 0 0 158 112 10 2.6; i sun -40 -34 26; tl -20 -29 17 90 Argentina; r 8 0 116 32 0 1.7; date es dd_MMM._yyyy; t 8 8 21 106 {date}; i globe -64 2 20; t 0 30 8 132 PERMANENCIA AUTORIZADA; l -70 36 70 36 1; t 0 49 12 130 {city}',
  'AS':
      'ink 34508C; r 0 0 158 104 0 2.4; t 0 -32 14 146 AMERICAN SAMOA; t 0 -17 11 110 IMMIGRATION OFFICE; date en MMM_dd_yyyy; t 0 8 22 130 {date}; l -79 17 79 17 1.2; tl -70 34 12 60 ADMITTED; tr 70 34 12 70 {city}; t 0 46 9 100 PAGO PAGO INT’L AIRPORT',
  'AT':
      'ink 4A4E5C; r 0 0 158 104 0 1.8; t 0 -31 17 144 Republik Österreich; t 0 -13 15 130 {city}; date en dd._MMM._yyyy; t 0 14 21 130 {date}; tl -72 43 14 80 Einreise',
  'AU':
      'ink 34343D; b 0 0 146 92 6 7 2.4; b 0 1 116 52 5 4 1.5; a 0 28 200 142 13 IMMIGRATION; u 0 -28 200 142 14 AUSTRALIA; t 0 -14 11.5 80 ARRIVED; date en dd_MMM_yyyy; t 0 5 20 108 {date}; t 0 21 11 104 {city} AIRPORT',
  'AW':
      'ink 3E6FB2; r 0 0 158 110 5 2.6; t -8 -36 13 110 Bon Bini Aruba; t -8 -22 9 100 ARUBA AIRPORT; date en dd_MMM_yyyy; t -12 8 18 96 {date}; t 56 6 20 36 234; tl -70 24 9 40 ADMITTED; t 0 46 21 142 INMIGRACION',
  'AZ':
      'ink 1F7F72; r 0 0 158 112 0 2.6; i star0 -66 -42 16; i star0 66 -42 16; t 0 -42 10 112 AZƏRBAYCAN RESPUBLİKASI; t 0 -30 9.5 112 DÖVLƏT SƏRHƏD XİDMƏTİ; r 0 0 118 44 0 1.8; date en dd_MM_yy; t -16 7 20 72 {date}; i left 34 0 18; t 51 6 16 12 2; v -69 0 12 56 -90 HEYDƏR; v 69 0 12 56 90 ƏLİYEV; i jet 0 32 34; t 0 50 11 144 116 {city} 116',
  'BA':
      'ink 2C2E30; r 0 0 158 110 0 2.8; tl -70 -36 13 30 BiH; tl -70 -22 13 30 БиХ; t -14 -26 13 40 {code}; i jet 46 -34 46; date en dd.MM.yy; t 0 9 23 120 {date}; i in -58 38 24; t 16 44 13 110 {city}',
  'BB':
      'ink 2C2B2A; r 0 0 154 114 10 2.4; t 0 -36 17 110 BARBADOS; t 0 -19 13 30 62; i shield -60 -5 24; i shield 60 -5 24; date en dd_MMM_yyyy; t 0 2 18 92 {date}; t 0 21 10 100 ENTRY BY AIR; t 0 34 10 140 VISITOR: THREE MONTHS PERMITTED; t 0 47 10 120 EMPLOYMENT PROHIBITED',
  'BD':
      'ink 25252C; t 0 -51 7 150 A-12-29 A-12-29 A-12-29 A-12-29 A-12-29 A-12-29; t 0 56 7 150 A-12-29 A-12-29 A-12-29 A-12-29 A-12-29 A-12-29; v -75 2 7 96 -90 A-12-29 A-12-29 A-12-29; v 75 2 7 96 90 A-12-29 A-12-29 A-12-29; i in -62 -36 15; i jet 56 -36 26; t 0 -32 14 74 ARRIVAL; r 0 -2 108 40 0 2; ink D03C52; date en dd_MMM_yyyy; t 0 5 20 100 {date}; ink 25252C; t 0 30 9 134 {city} INTERNATIONAL AIRPORT; t 0 43 9.5 100 IMMIGRATION POLICE',
  'BF':
      'ink 5A6CC0; r 0 0 160 112 6 2; r 0 0 153 105 4 1; t -8 -37 13 104 BURKINA FASO; o 62 -40 17 17 1.3; t 62 -35.5 12 14 A; t 0 -22 10 140 AÉROPORT DE {city}; r -6 4 118 36 0 1.7; date fr dd_MMM._yyyy; t -6 11 20 108 {date}; v 66 6 9.5 54 90 NATIONALE; i plane -58 40 18; t 8 47 20 90 ENTRÉE',
  'BH':
      'ink 5C6472; r 0 0 160 108 5 2.4; t 0 -37 14 110 مملكة البحرين; t 0 -22 12.5 120 KINGDOM OF BAHRAIN; r 0 3 122 38 3 1.8; date en dd_MMM_yyyy; t 0 10.5 20 112 {date}; v -70 3 11 46 -90 217 دخول; v 70 3 11 40 90 ENTRY; t 0 45 11 148 {city} INT. AIRPORT',
  'BI':
      'ink 33508E; o 0 0 164 114 2.4; o 0 0 157 107 1; o 0 0 118 68 1.4; a 0 0 134 84 11.5 RÉPUBLIQUE DU BURUNDI; u 0 0 148 98 9.5 COMMISSARIAT GÉNÉRAL DES MIGRATIONS; t 0 -16 10 60 ENTRÉE; ink A8344C; date fr dd_MMM_yyyy; t 0 5 17 100 {date}; ink 33508E; t 0 21 11 70 {city}',
  'BJ':
      'ink 5A4238; l -62 -50 -76 -50 2.4; l -76 -50 -76 -26 2.4; l 62 -50 76 -50 2.4; l 76 -50 76 -26 2.4; l -76 30 -76 52 2.4; l 76 30 76 52 2.4; t 0 -36 14 118 RÉPUBLIQUE DU BÉNIN; t 0 -22 11 100 D.G.P.N - D.R.G.S.T; v -70 2 12 50 -90 ARRIVÉE; v 70 2 12 50 90 ARRIVÉE; ink C03A34; date fr dd_MMM_yyyy; t 0 7 20 116 {date}; ink 5A4238; t 0 33 11 130 AÉROPORT DE {city}; t 0 47 10.5 144 POLICE DE L’AIR ET DES FRONTIÈRES',
  'BL':
      'ink 57504A; r 0 0 160 90 0 2; t 0 -25 13 130 Gendarmerie Nationale; t 0 -9 12.5 130 « {city} »; r -62 11 18 16 0 1.4; i right -62 11 12; date fr dd_MMM._yyyy; t 8 18 20 112 {date}; t 0 38 14 146 C.O.M. St-BARTHÉLEMY',
  'BM':
      'ink 2F5D8C; r 0 0 156 104 10 2.4; r 0 0 146 94 6 1; t 0 -26 15 130 BERMUDA IMMIGRATION; i shield -56 0 22; date en dd_MMM_yyyy; t 12 7 19 104 {date}; t 0 27 11 120 L.F. WADE INT’L AIRPORT; t 0 40 11 80 LANDED',
  'BN':
      'ink 3C8CC4; rd 0 0 152 118 0 1.6; i crown 0 -46 15; t 0 -29 9.5 138 BRUNEI DARUSSALAM IMMIGRATION; t 0 -17 9.5 120 INTERNATIONAL AIRPORT; v -68 0 9 40 -90 1188; date en dd_MMM_yyyy; t 0 2 20 116 {date}; t 0 18 12 110 VISIT PASS Reg. 9(4); t 0 31 11 120 PERMITTED 14 DAYS; t 0 43 9.5 120 FOR SOCIAL VISIT ONLY; t 0 54 8 120 {city}',
  'BO':
      'ink 5A66A6; r 0 0 158 104 0 1.4; tl -72 -34 12 100 ESTADO PLURINACIONAL; tl -72 -20 12 80 DE BOLIVIA; i sun 58 -32 26; ink D0484C; date es dd_MMM_yyyy; t -4 7 23 130 {date}; ink 5A66A6; tl -72 25 10 100 ADMITIDO HASTA 90 DÍAS; tr 72 25 11 34 {code}; t 0 43 11.5 146 DIRECCIÓN GENERAL DE MIGRACIÓN',
  'BQ':
      'ink 26262B; r 0 0 160 98 0 2.6; i jet -8 -33 42; i palm -62 -14 32; i sun 64 -28 18; ink D25A32; date en dd.MM.yyyy; t 10 7 21 104 {date}; ink 26262B; t 0 25 15 96 BONAIRE.NL; t 0 40 13 40 017; i in 62 32 22',
  'BR':
      'ink 4C5160; r 0 0 162 104 0 2; l -81 -26 81 -26 1.4; t -4 -33 14.5 140 POLÍCIA FEDERAL BRASIL; l 66 -26 66 52 1.2; v 74 10 11 70 90 {code}; date pt dd_MM_yy; t -8 6 23 134 {date}; l -81 22 66 22 1.2; l -8 22 -8 52 1.2; tl -76 32 8 60 CLASSIF.; tl -3 32 8 60 PRAZO; t -44 46 13 64 {city}; t 28 46 15 60 90',
  'BS':
      'ink 34343A; r 0 0 158 104 0 2.4; t 0 -30 16 146 BAHAMAS IMMIGRATION; date en MMM_dd_yyyy; t 0 7 21 130 {date}; t 0 42 15 144 {city} AIRPORT',
  'BT':
      'ink 2F3A7E; o 0 0 122 122 3; o 0 0 90 90 1.6; a 0 0 98 98 12 KINGDOM OF BHUTAN; u 0 0 116 116 11 IMMIGRATION : {city}; t 0 -21 14 60 ENTRY; ink A03A5A; date en dd_MMM_yyyy; t 0 4 16 82 {date}; ink 2F3A7E; r 0 22 42 20 0 1.3; i right 0 22 18',
  'BW':
      'ink D4606A; r 0 0 156 118 0 2.2; t 0 -42 11.5 130 IMMIGRATION OFFICER; t 0 -28 12 80 ARRIVAL; t 0 -14 11.5 120 {city}; date en dd_MMM_yyyy; t 0 8 21 122 {date}; tl -70 40 21 100 BOTSWANA; tl -70 53 9 104 Our pride, your destination; i sun 58 28 28',
  'BY':
      'ink B85A5A; r 0 0 160 104 0 2; r 0 4 118 40 0 1.8; t 0 -32 13 146 РЭСПУБЛІКА БЕЛАРУСЬ; date en dd_MM_yy; t -8 11 21 88 {date}; i left 46 4 14; tl -72 44 13 100 {city}; tr 72 44 13 34 {code}',
  'BZ':
      'ink 34479E; o 0 0 122 122 2.6; o 0 0 86 86 1.6; a 0 0 94 94 11.5 VISITOR’S PERMIT TO BELIZE; u 0 0 114 114 11.5 {city} INT’L AIRPORT; t 0 -24 9 40 (49); date en dd_MMM_yyyy; t 0 -5 15 78 {date}; l -36 0 36 0 1; t 0 14 8 74 IMMIGRATION OFFICER; l -34 19 34 19 1; t 0 32 11 40 D.I.N.S.',
  'CA':
      'ink 2C5D8C; od 0 0 164 112 2.4; a 0 0 138 86 9 CANADA BORDER SERVICES AGENCY; u 0 0 150 98 9 AGENCE DES SERVICES FRONTALIERS; t 0 -16 10 84 {city}; i leaf 57 0 17; ink 25408E; date en dd_MMM_yyyy; t -10 9 20 104 {date}; ink 2C5D8C; t 0 25 11 60 {code}',
  'CC':
      'ink 34343D; b 0 0 146 92 6 7 2.4; b 0 1 116 52 5 4 1.5; a 0 28 200 142 13 IMMIGRATION; u 0 -28 200 142 14 AUSTRALIA; t 0 -14 11.5 80 ARRIVED; date en dd_MMM_yyyy; t 0 5 20 108 {date}; t 0 21 11 104 {city} AIRPORT',
  'CD':
      'ink 3F74AC; r 0 0 156 112 0 1.8; t 0 -42 9 146 RÉPUBLIQUE DÉMOCRATIQUE DU CONGO; t 0 -30 9 140 DIRECTION GÉNÉRALE DE MIGRATION; o -34 10 68 68 1.8; o -34 10 48 48 1; a -34 10 52 52 7 R.D. CONGO · D.G.M; i star -34 10 18; t 38 -8 12 70 ENTRÉE; date fr dd_MMM_yy; t 38 12 16 72 {date}; l 4 20 72 20 1; t 38 34 11 70 {city}; t 38 47 10 60 {code}',
  'CF':
      'ink 5E6478; r 0 0 160 104 0 1.8; t 0 -38 11.5 148 POLICE AÉRIENNE ET DES FRONTIÈRES; t 0 -24 11 140 RCA - AÉROPORT {city}; r 0 1 108 34 0 1.8; ink B8403C; date fr dd_MMM_yyyy; t 0 8.5 20 98 {date}; ink 5E6478; t 0 44 23 110 ARRIVÉE',
  'CG':
      'ink 2E7D58; r 0 0 158 108 0 2.2; t 0 -36 13 146 RÉPUBLIQUE DU CONGO; t 0 -22 10 140 POLICE AUX FRONTIÈRES; r 0 2 116 32 0 1.8; date fr dd_MMM_yyyy; t 0 9 20 104 {date}; i star -68 2 9; i star 68 2 9; t 0 32 13 90 ENTRÉE; t 0 46 11 140 AÉROPORT {city}',
  'CH':
      'ink 34343E; r 0 0 158 88 12 2.6; t 0 -20 21 130 SCHWEIZ; date en E_dd.MM.yy; t -6 8 20 112 {date}; t 64 0 16 16 2; t 0 34 17 136 {city}',
  'CI':
      'ink 33363A; r 0 0 162 108 0 2.2; t 0 -38 13 146 RÉPUBLIQUE DE CÔTE D’IVOIRE; t 0 -25 10.5 152 DIRECTION Gle DE LA POLICE NATIONALE; r 0 0 108 38 0 2; tl -77 5 10 22 Entrée; tr 76 5 11 20 E 17; date fr dd_MMM._yyyy; t 0 8 20 98 {date}; t 0 33 11 152 Dir DE LA SURVEILLANCE DU TERRITOIRE; t 0 47 12 146 AÉROPORT {city}',
  'CK':
      'ink 2B7F8C; r 0 0 158 104 0 2.4; t 0 -33 14 140 COOK ISLANDS IMMIGRATION; i palm -60 0 30; date en dd_MMM_yyyy; t 14 2 19 108 {date}; t 14 20 11 100 VISITOR 31 DAYS; t 0 41 12 140 {city} AIRPORT',
  'CL':
      'ink 5B4732; r 0 0 162 108 0 2.2; t 0 -39 11.5 150 POLICÍA DE INVESTIGACIONES; t 0 -27 10.5 120 CONTROL MIGRATORIO; o -58 4 34 34 2; i star -58 4 20; r 20 1 112 34 0 1.4; tl -32 7 10 20 ENT; date es dd_MMM_yy; t 30 8.5 20 84 {date}; t 40 34 18 72 CHILE; t 0 49 11.5 150 AEROPUERTO {city}',
  'CM':
      'ink 4F93B4; r 0 0 160 104 0 1.6; t 0 -34 13 140 RÉPUBLIQUE DU CAMEROUN; t 0 -20 10 120 REPUBLIC OF CAMEROON; ink B0405A; date fr dd_MMM_yyyy; t 0 6 23 130 {date}; ink 4F93B4; tl -72 28 20 24 50; tr 72 24 10 100 CONTRÔLE ENTRÉE; tr 72 36 10 100 ENTRY CONTROL; t 0 48 10 110 {city}',
  'CN':
      'ink D2442F; o 0 0 164 114 2.2; g 0 0 150 100 7 ✦055010LR✦055010LR✦055010LR✦055010LR; t 0 -21 15 90 中国边检; date en yyyy-MM-dd; t 0 5 20 120 {date}; t 0 26 14 90 {city} (入)',
  'CO':
      'ink 34388C; t 0 -48 8 156 UNIDAD ADMINISTRATIVA ESPECIAL MIGRACIÓN COLOMBIA; tl -76 -32 16 74 MIGRACIÓN; tl -76 -17 16 74 COLOMBIA; f 24 -29 32 24 0; ink FFFFFF; t 24 -31 10 26 MC; t 24 -20 10 26 2854; ink 34388C; i globe -60 6 26; date es dd_MMM._yyyy; t 0 13 19 88 {date}; ink D8803A; o 62 -28 28 28 1.6; i up 62 -28 18; t 62 8 18 34 {code}; o 62 28 26 26 1.6; t 62 34 15 20 I; tl -76 38 11 120 {city}; tl -76 51 9 130 REPÚBLICA DE COLOMBIA',
  'CR':
      'ink B8405E; o 0 0 120 120 1.2; a 0 0 104 104 9 DIRECCIÓN GENERAL DE MIGRACIÓN; u 0 0 116 116 9 REPÚBLICA DE COSTA RICA; i palm 0 -33 15; t 0 -14 10 88 {city}; date es dd_MMM._yyyy; t 0 8 18 100 {date}; l -38 18 38 18 1; t 0 29 8 80 AUTORIZADO POR; t 0 40 9 50 {code}',
  'CU':
      'ink C04A94; r -4 -40 140 24 9 2.2; t -4 -34.5 15 126 REPÚBLICA DE CUBA; i up 74 -40 16; l -76 -20 -76 30 2; r -62 4 22 26 0 1.6; t -62 10 15 20 23; date es dd_MMM._yyyy; t 6 11 20 104 {date}; o 70 6 22 22 2; i star 70 6 11; i star -66 42 18; t -2 47 15 94 {city}; tr 78 47 15 30 108; l -52 31 62 31 1.4',
  'CV':
      'ink 4C4F55; r 0 0 158 108 0 1.6; i left -58 -36 26; t 48 -36 15 40 CV; t 42 -22 11 60 Cabo Verde; ink D06A74; date en dd.MM.yy; t 0 9 23 116 {date}; ink 4C4F55; t 0 38 17 130 {city}',
  'CW':
      'ink 6C5BB4; r 0 0 160 106 0 2.4; o -56 -20 34 46 1.6; i shield -56 -20 20; t 18 -31 19 100 Immigration; t 18 -14 16 90 Curaçao; t 18 -1 11 40 050; date en MMM_dd_yyyy; t 0 18 20 120 {date}; t 0 32 11 60 Arrival; r -52 28 9 9 0 1.2; r 52 28 9 9 0 1.2; t 0 46 11.5 130 Employment Prohibited',
  'CX':
      'ink 34343D; b 0 0 146 92 6 7 2.4; b 0 1 116 52 5 4 1.5; a 0 28 200 142 13 IMMIGRATION; u 0 -28 200 142 14 AUSTRALIA; t 0 -14 11.5 80 ARRIVED; date en dd_MMM_yyyy; t 0 5 20 108 {date}; t 0 21 11 104 {city} AIRPORT',
  'CY':
      'ink 2F2F33; r 0 0 158 108 0 2.6; i eu -56 -32 34; t -56 -27 12 22 CY; i jet 44 -34 46; date en dd.MM.yy; t 0 9 23 120 {date}; r -54 34 32 24 0 1.4; i in -54 34 20; t 18 34 14 100 {city}; t 18 47 10 60 {code}',
  'CZ':
      'ink 23548C; r 0 0 160 108 0 2.4; r 0 -2 122 48 0 1.8; tl -72 -36 17 30 ČR; t 12 -36 14 100 {city}; date en dd_MM_yy; t -6 6 22 90 {date}; i left 50 -2 14; tl -68 44 18 30 19; i jet 4 38 34; t 58 43 14 34 {code}; v 71 0 11 40 90 1916',
  'DJ':
      'ink 3A66B0; r 0 0 158 104 0 2; t 0 -37 12.5 140 République de Djibouti; t 0 -23 10.5 146 Police des Frontières - Immigration; r 0 2 106 32 0 2.6; tl -72 8 12 14 A; tr 72 8 12 14 1; date fr dd_MMM_yyyy; t 0 9 19 96 {date}; t 0 31 12 80 ENTRÉE; t 0 45 11 146 Poste de Contrôle de {city}',
  'DK':
      'ink 23262F; r 0 0 158 108 0 2; t 0 -31 18 140 Indrejst den; date en dd_MMM_yyyy; t 0 -4 21 140 {date}; t 0 17 12.5 100 Rigspolitiet; t 0 31 12.5 120 {city} (4); t 0 46 13 100 DANMARK',
  'DM':
      'ink 41567E; o 0 0 164 116 2.4; o 0 0 122 74 1.6; a 0 0 134 86 9.5 IMMIGRATION OFFICE COMM. OF DOMINICA; u 0 0 152 104 13 ROSEAU; t 0 -18 9.5 74 LEAVE TO ENTER; t 0 -7 8 100 EMPLOYMENT PROHIBITED; date en dd_MMM_yyyy; t 0 12 17 100 {date}; t 0 24 8.5 80 IMM. OFFICER',
  'DO':
      'ink CE3E50; r 0 0 160 116 0 3.4; i shield -58 -41 22; t 14 -42 12.5 112 REPÚBLICA DOMINICANA; t 14 -29 9 112 DIRECCIÓN GENERAL DE MIGRACIÓN; r 0 0 110 38 0 1.8; date es dd_MMM_yyyy; t 0 7.5 20 100 {date}; v -67 0 13 60 -90 ENTRADA; v 67 0 13 50 90 1-1037; t 0 36 9.5 140 AEROPUERTO INTERNACIONAL; t 0 49 10 130 {city}',
  'DZ':
      'ink 2F2F3B; o 0 0 160 108 2; t 0 -26 17 100 شرطة الحدود; u 0 0 138 92 12 {city}; ink B23A44; date fr dd_MMM_yyyy; t 0 7 21 120 {date}; ink 2F2F3B; i star -58 -22 10; i star 58 -22 10; i star -58 24 10; i star 58 24 10; i star 0 -45 8',
  'EC':
      'ink 6E4A44; t 0 -48 7 158 ECUADOR ECUADOR ECUADOR ECUADOR ECUADOR ECUADOR; v -76 0 7 84 -90 ECUADOR ECUADOR ECUADOR; v 76 0 7 84 90 ECUADOR ECUADOR ECUADOR; t 0 54 7 158 ECUADOR ECUADOR ECUADOR ECUADOR ECUADOR ECUADOR; i shield -56 -26 24; tl -36 -26 13 104 REPÚBLICA DEL ECUADOR; tl -36 -11 13 104 ENTRADA {city}; ink C03A40; date es dd_MMM_yyyy; t 4 15 22 128 {date}; ink 6E4A44; tl -64 38 12 90 005 AIMS-{code}; i sun 56 34 20',
  'EG':
      'ink 2C2C36; p 2.4 -56 -52 0 -58 56 -52 76 -28 60 6 64 30 0 56 -64 30 -60 6 -76 -28; p 1.1 -50 -45 0 -50 50 -45 66 -26 52 5 56 25 0 48 -56 25 -52 5 -66 -26; t 0 -33 12 96 جمهورية مصر العربية; t 0 -17 15 80 EGYPT; date en dd_MMM_yyyy; t 0 5 17 100 {date}; t 0 23 12 80 {city}; i plane 0 35 14',
  'EH':
      'ink 2C2C36; r 0 0 158 112 0 3; l -79 -34 79 -34 2; l -56 -34 -56 56 2; l 58 -34 58 56 2; l -56 28 58 28 2; t 0 -41 14 146 المملكة المغربية; v -67.5 11 17 84 90 ENTREE; t 0 -21 11 104 {country}; date fr dd_MMM_yyyy; t 1 9 21 106 {date}; t 1 46 13 106 police {city}; v 69 11 13 70 90 {code}',
  'ER':
      'ink 2B2B31; r 0 0 152 104 0 2.2; t 0 -31 17 140 055 *ENTRY* 055; v -66 2 13 50 -90 መእተዊ; date en dd_MMM_yyyy; t 6 6 21 118 {date}; t 0 31 13 130 {city} Int. Air Port; t 0 46 12 120 “Eritrea Immigration”',
  'ET':
      'ink 38302A; r 0 0 162 114 14 1.8; r 0 0 130 82 5 1.8; t 0 -45.5 9 140 ARV 226  ARV 226  ARV 226  ARV 226; t 0 53 9 140 ARV 226  ARV 226  ARV 226  ARV 226; v -73 0 9 76 -90 ARV 226  ARV 226; v 73 0 9 76 90 ARV 226  ARV 226; t 0 -22 12 116 የኢትዮጵያ ኢሚግሬሽን; i wreath -52 2 18; i wreath 52 2 18; date en dd_MMM_yyyy; t 0 5 17 82 {date}; t 0 24 9.5 120 ETHIOPIAN IMMIGRATION {city}; t 0 35 10 50 Arrival',
  'FJ':
      'ink 26262C; r 0 0 160 104 0 3.4; t 0 -36 15 110 FIJI IMMIGRATION; t 0 -23 9 130 ENTRY PERMITTED AS A VISITOR FOR; t 0 -13 9 60 FOUR MONTHS; i right -64 7 14; i left 64 7 14; date en dd_MMM_yyyy; t 0 14 21 106 {date}; t 0 34 11.5 130 EMPLOYMENT PROHIBITED; t 0 47 11 100 {city} {code}',
  'FK':
      'ink 34508E; r 0 0 158 106 3 2.4; t 0 -36 13 140 FALKLAND ISLANDS; i crown 0 -20 15; date en dd_MMM_yyyy; t 0 6 22 130 {date}; t 0 23 12 100 IMMIGRATION; t 0 41 11 130 {city} · ENTRY',
  'FM':
      'ink 2A6FA8; o 0 0 164 114 2.4; a 0 0 146 96 10 FEDERATED STATES OF MICRONESIA; u 0 0 154 104 11 IMMIGRATION; i star -10 -27 7; i star 10 -27 7; i star 0 -34 7; i star 0 -20 7; date en dd_MMM_yyyy; t 0 5 21 120 {date}; t 0 24 12 90 {city}',
  'FO':
      'ink 2B2B2E; r 0 0 158 110 0 2.6; i eu -56 -34 34; t -56 -29 12 22 DK; i jet 44 -36 46; ink C4343A; date en dd.MM.yy; t 0 9 23 120 {date}; ink 2B2B2E; r -54 36 32 24 0 1.4; i in -54 36 20; t 18 36 17 90 FØROYAR; t 18 50 12 50 F 50',
  'GA':
      'ink 2F2B2C; r 0 0 160 100 7 2.6; tl -70 -28 17 70 GABON; i jet 48 -32 46; date en yyyy_-MM-_dd; t 0 5 20 124 {date}; r -60 32 24 22 5 1.6; i in -60 32 15; t 6 29 12 90 DGDI  DPAF; t 6 43 12 90 {city}; t 62 42 18 24 12',
  'GB':
      'ink 25252E; r 0 0 134 116 16 2.6; rd 0 0 121 103 11 1.7; t 0 -28 12.5 108 IMMIGRATION OFFICER; t 0 -11 13 70 (3631); i star -42 -15 9; i star 42 -15 9; date en -_dd_MMM_yyyy; t 0 14 20 108 {date}; t 0 36 14 104 {city}',
  'GD':
      'ink 2C7FB8; r 0 0 160 108 0 2.4; t 0 -34 15 146 GRENADA IMMIGRATION; t 0 -18 13 50 M.B.I.A.; tl -72 -4 12 12 3; tl -72 10 12 12 7; tr 72 -4 12 12 7; tr 72 10 12 12 3; date en MMM_dd_yyyy; t 0 6 21 116 {date}; tl -72 27 11 70 ADMITTED UNTIL; l 0 27 72 27 1.1; t 0 45 12.5 130 EMPLOYMENT PROHIBITED',
  'GE':
      'ink 25262A; rd 0 0 160 110 0 2.2; i eu -58 -34 34; t -58 -29 12 22 GE; t 4 -29 17 74 {city}; r 60 -36 28 24 0 1.4; l 60 -48 60 -24 2.4; l 46 -36 74 -36 2.4; date en dd_MM_yyyy; t -8 8 21 104 {date}; i in 58 1 16; i plane -58 38 24; t 4 45 18 60 0064; i sun 60 38 20',
  'GF':
      'ink 2C2E30; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    973; i jet 34 -36 44; ink D06058; date en dd.MM.yy; t 0 9 23 120 {date}; ink 2C2E30; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'GG':
      'ink 25252E; r 0 0 134 116 16 2.6; rd 0 0 121 103 11 1.7; t 0 -28 12.5 108 IMMIGRATION OFFICER; t 0 -11 13 70 (27); i star -42 -15 9; i star 42 -15 9; date en -_dd_MMM_yyyy; t 0 14 20 108 {date}; t 0 33 13 104 GUERNSEY',
  'GH':
      'ink 5BA595; p 2.2 -52 -56 52 -56 78 -28 78 28 52 56 -52 56 -78 28 -78 -28; t 0 -37 13 100 GHANA IMMIGRATION; t 0 -22 12 90 SERVICE; date en dd_MMM_yyyy; t 0 7 22 140 {date}; t 0 27 12 120 {city} AIRPORT; t 0 44 13 80 ENTRY',
  'GI':
      'ink A82C3E; o 0 6 162 104 2.6; i sun 0 -40 14; t 0 -21 17 90 GIBRALTAR; t 0 -9 9 80 visitgibraltar.gi; date en dd_MMM_yyyy; t 0 13 21 124 {date}; t 0 29 10.5 120 Thank you for visiting; t 0 41 10.5 104 the rock of Gibraltar',
  'GL':
      'ink 4C6A92; r 0 0 158 108 0 1.8; t 0 -31 19 130 Indrejst den; date en dd_MMM._yyyy; t 0 -4 21 130 {date}; t 0 19 13 100 Rigspolitiet; t 0 33 12 120 {city}; t 0 47 12 110 GRØNLAND',
  'GM':
      'ink 2E4A9A; r 0 0 158 110 0 3; t 0 -40 15 20 4; t 0 -20 21 140 THE GAMBIA; t 0 -5 12 140 ECOWAS VISITORS PASS; tl -70 13 12 70 SEEN ON ENTRY; date en dd/MM/yy; tr 70 14 17 64 {date}; tl -70 30 11 70 PERMITTED STAY; l 2 30 70 30 1; t 0 48 13 130 {city}',
  'GN':
      'ink 5A6E94; r 0 0 160 104 0 2; t 0 -34 14 140 COMMISSARIAT SPÉCIAL; t 0 -19 12 130 De Police de l’Aéroport; t 0 -5 11 140 Immigration - Émigration; date fr dd_-_MM_-_yyyy; t 0 16 20 130 {date}; t 0 32 12 120 {city}; t 0 46 11 130 Le Commissaire de Police',
  'GP':
      'ink 34322F; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    971; i jet 34 -36 44; ink C8525C; date en dd.MM.yy; t 0 9 23 120 {date}; ink 34322F; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'GQ':
      'ink 3C6E46; r 0 0 158 106 3 2.4; t 0 -36 10.5 146 REPÚBLICA DE GUINEA ECUATORIAL; t 0 -22 10 120 SEGURIDAD NACIONAL; ink B83A42; date es dd_MMM_yyyy; t 0 6 23 130 {date}; ink 3C6E46; l -79 16 79 16 1.4; tl -70 33 14 60 ENTRADA; tr 70 33 13 34 {code}; t 0 47 11 130 AEROPUERTO DE {city}',
  'GR':
      'ink 1F8A72; r 0 0 158 106 0 2.4; t 0 -30 14.5 140 ΑΕΡΟΛΙΜΕΝΑΣ; t 0 -13 14 130 {city}; date en dd_MMM._yyyy; t 0 11 21 130 {date}; t 0 41 18 140 18 ΕΙΣΟΔΟΣ 18',
  'GT':
      'ink 25252A; r 0 0 160 110 0 2; i eagle -58 -36 24; tl -38 -42 9 80 INSTITUTO GUATEMALTECO DE; tl -38 -25 17 86 MIGRACIÓN; tr 74 -34 9 24 IGM IGM; l -80 -19 80 -19 2; l -48 -19 -48 20 1.6; tl -76 -5 9 26 IGM IGM; tl -76 6 9 26 IGM IGM; tl -76 17 9 26 IGM IGM; ink C04048; date es dd_MMM_yyyy; t 14 8 20 112 {date}; ink 25252A; l -80 20 80 20 2; t 0 36 16 130 {city}; tl -74 50 11 60 Delegación; tr 74 50 13 30 E / S',
  'GU':
      'ink 2F6F8F; o 0 0 164 118 2; a 0 2 146 100 8.6 U.S. CUSTOMS AND BORDER PROTECTION; t 0 -29 13 90 ADMITTED; ink C4343A; date en MMM_dd_yyyy; t 0 2 23 126 {date}; ink 2F6F8F; tl -46 21 10 40 CLASS; l -14 21 46 21 1; t 0 41 14 84 {city}; i star -66 26 9; i star 66 26 9',
  'GW':
      'ink 4350A6; r 0 0 162 112 0 1.2; t 0 -42 12 150 AEROPORTO INT. OSV. VIEIRA; l -81 -38 81 -38 1.2; t 0 -22 15 104 ENTRADA; r -4 0 112 36 0 1.8; date pt dd_MMM_yyyy; t -4 7.5 20 100 {date}; v 72 6 12 80 90 AEROPORTO; i plane -60 38 20; t 4 34 11 100 GUINÉ-BISSAU; t 4 48 12 110 {city}',
  'GY':
      'ink 3C4640; o 0 0 164 116 2.4; o 0 0 118 70 1.8; a 0 0 134 86 12 GUYANA IMMIGRATION SERVICE; u 0 0 150 102 13 ARRIVAL {city}; t 0 -16 10 30 -1-; date en yyyy-MM-dd; t 0 6 18 96 {date}; t 0 21 9 50 Signature',
  'HK':
      'ink 1F7E6B; rd 0 0 150 104 2 3; t 0 -29 14 130 IMMIGRATION; t 0 -14 14 130 SERVICE; r 0 6 116 28 0 1.6; date en dd_MMM_yyyy; t 0 13 19 106 {date}; t 0 31 9.5 60 (3311); t 0 46 14.5 100 HONG KONG; i shield -60 38 14; i shield 60 38 14',
  'HN':
      'ink 3A2E22; l -80 -50 -52 -50 6; l -80 -40 -52 -40 3; l -80 -33 -52 -33 3; tr 80 -42 12.5 128 REPÚBLICA DE HONDURAS; tr 80 -29 9.5 128 INSTITUTO NACIONAL DE MIGRACIÓN; t 0 -12 13 80 ENTRADA; t 0 4 15 150 100000028729102; date es dd/MM/yyyy; tl -70 22 11 60 FECHA:; tl -8 22 14 90 {date}; tl -70 36 11 60 DELEGACIÓN:; tl -8 36 13 90 {code}; tl -70 50 11 60 AEROPUERTO:; tl -8 50 13 86 {city}',
  'HT':
      'ink D2616C; p 2.2 -56 -54 56 -54 78 -32 78 32 56 54 -56 54 -78 32 -78 -32; p 1.4 -46 -34 46 -34 58 -22 58 20 46 32 -46 32 -58 20 -58 -22; t 0 -40 13 104 RÉPUBLIQUE D’HAÏTI; i palm 0 -23 16; v -68 0 12 54 -90 ENTRÉE; v 68 0 12 54 90 MICTAL; date fr dd_MMM._yyyy; t 0 9 18 106 {date}; t 0 25 10 100 Aéroport / {city}; t 0 48 10.5 104 IMMIGRATION',
  'HU':
      'ink 1F6E80; r 0 -28 158 48 0 1.8; l -72 -42 34 -42 1.2; t -18 -24 15 104 {city}; l -72 -14 34 -14 1.2; i wreath 58 -28 34; date en yy_MM_dd; t 0 16 21 120 {date}; i star -70 9 9; i star 70 9 9; ink C2567C; r 0 38 158 32 0 1.8; r -58 38 26 20 0 1.3; t -58 43 14 24 23; t -8 43 13 60 {code}; i jet 48 38 40',
  'ID':
      'ink 1F8A66; rd 0 0 148 118 2 3.4; t 0 -36 11.5 130 IMMIGRATION INDONESIA; t 0 -22 11 100 VISIT VISA; t 0 -9 11 120 {city}; date en dd_MMM_yyyy; t 0 16 23 128 {date}; t 0 32 8 120 PERMITTED TO ENTER AND STAY; t 0 43 8 120 FROM DATE SHOWN ABOVE',
  'IE':
      'ink 1E9C8C; r 0 0 154 102 0 2; t 0 -31 13 130 IMMIGRATION OFFICER; t 0 -15 12 60 (001); date en dd_MMM_yyyy; t 0 9 22 120 {date}; i star -68 2 9; t 0 26 11 60 ({code}); t 0 42 13 134 {city} AIRPORT',
  'IL':
      'ink B4305E; p 2.2 0 -58 78 -34 78 34 0 58 -78 34 -78 -34; o 0 -36 28 28 1.5; t 0 -31.5 12 24 332; t -44 -23 8.5 56 {city}; t -44 -13 8 58 BORDER CONTROL; t 44 -23 10 56 {code}; t 44 -13 9 58 ביקורת גבולות; date en dd_-MM-_yyyy; t 0 8 21 130 {date}; tl -70 24 9 60 VISIT PERMIT; t 10 24 9 30 B/2; tr 70 24 9 50 רישיון ביקור; t 0 39 12 80 3 MONTHS',
  'IM':
      'ink 25252E; r 0 0 134 116 16 2.6; rd 0 0 121 103 11 1.7; t 0 -28 12.5 108 IMMIGRATION OFFICER; t 0 -11 13 70 (9); i star -42 -15 9; i star 42 -15 9; date en -_dd_MMM_yyyy; t 0 14 20 108 {date}; t 0 33 13 104 ISLE OF MAN',
  'IN':
      'ink 33333E; o 0 0 160 114 1.8; o 0 0 118 74 1.3; a 0 0 134 90 11 ARRIVAL · {city}; u 0 0 144 98 11 IMMIGRATION INDIA; t 0 -14 11 80 A-019; date en dd_MMM_yyyy; t 0 8 18 104 {date}; t 0 24 11 60 {code}; i star0 -69 0 11; i star0 69 0 11',
  'IO':
      'ink 3A3A48; o 0 0 120 120 2.4; a 0 0 102 102 10 BRITISH INDIAN OCEAN TERRITORY; i palm 0 -20 22; date en dd_MMM_yyyy; t 0 9 17 100 {date}; t 0 26 11 70 DIEGO GARCIA; t 0 41 10 50 ARRIVAL',
  'IQ':
      'ink 4676B4; r 0 -28 124 60 6 2.4; t 0 -47 10 110 Republic Of Iraq; t 0 -36 10 110 جمهورية العراق; ink D0586E; date en dd_MMM_yyyy; t 0 -17 19 110 {date}; ink 4676B4; i right -50 -7 12; t 0 -3 10 76 {city}; t 48 -3 11 22 131; r 0 31 124 54 8 2.8; r 0 26 62 26 3 1.6; t 0 32 16 54 VISIT; o -46 26 22 22 1.8; t -46 31.5 15 16 A; o 46 26 22 22 1.8; t 46 31.5 15 16 3; t 0 52 11 110 30 DAYS · ٣٠ يوم',
  'IR':
      'ink 33357C; o 0 0 164 116 3.4; o 0 0 156 108 1; t 0 -33 12 100 جمهوری اسلامی ایران; i down 0 -20 13; date en yyyy/MM/dd; t 0 8 21 130 {date}; t -58 20 10 30 2-23; t 0 23 10 70 ENTRY 10681; t 0 36 11 90 {city} AIRPORT; t 0 47 9 84 I.R. IRAN IMG & PASSPORT',
  'JE':
      'ink 25252E; r 0 0 134 116 16 2.6; rd 0 0 121 103 11 1.7; t 0 -28 12.5 108 IMMIGRATION OFFICER; t 0 -11 13 70 (18); i star -42 -15 9; i star 42 -15 9; date en -_dd_MMM_yyyy; t 0 14 20 108 {date}; t 0 33 13 104 JERSEY',
  'JM':
      'ink 5A5CA8; o 0 0 164 112 2.6; o 0 0 118 66 1.6; a 0 0 134 82 13 IMMIGRATION OFFICER; u 0 0 150 98 13 JAMAICA; t 0 -14 11 40 169; date en dd_MMM_yyyy; t 0 5 19 104 {date}; t 0 22 12 70 LANDED; i star 0 -28 6; i star -70 0 7; i star 70 0 7',
  'JO':
      'ink 2C62A8; r 0 0 160 110 3 2.6; r 0 -40 132 18 9 1.4; t 0 -35.5 12 120 المملكة الأردنية الهاشمية; r 0 -20 60 17 6 1.4; t 0 -15 13 52 H.K.J; r 0 6 116 28 5 1.8; date en dd_MMM_yyyy; t 0 13 20 106 {date}; o 0 38 40 24 1.6; t 0 42.5 13 32 901; t -48 43 11 48 ARRIVAL; t 48 43 11 48 {city}',
  'JP':
      'ink 2B2B44; p 2 -76 -36 -58 -54 58 -54 76 -36 76 36 58 54 -58 54 -76 36; t 0 -31 17 120 上陸許可; t 0 -17 9 120 LANDING PERMISSION; date en dd._MMM._yyyy; t 0 7 21 140 {date}; t 0 25 13 130 {city} A.P.; t 0 43 12.5 126 入国審査官・日本国',
  'KE':
      'ink 2B4E9B; od 0 0 164 104 2.4; a 0 4 148 88 12 REPUBLIC OF KENYA; ink E0A030; t 0 -16 13 40 {code}; ink CC3B43; date en dd_MMM_yyyy; t 0 7 20 100 {date}; t -66 6 12 24 ★47★; t 66 6 12 24 ★140; ink 2B4E9B; i right -34 24 18; t 6 28 13 50 ENTRY; u 0 0 150 92 11 {city}',
  'KG':
      'ink 1D8A78; r 0 0 160 106 0 3; tl -74 -38 11.5 62 Кыргыз; tl -74 -26 11.5 62 Республикасы; i sun 0 -36 22; tr 74 -38 11.5 62 The Kyrgyz; tr 74 -26 11.5 62 Republic; r 0 4 126 42 0 2; date en dd_MM_yy; t -10 12 23 88 {date}; i left 48 4 15; i plane -58 40 20; t 4 46 17 90 {city}; tr 74 45 13 26 151',
  'KH':
      'ink 2B2F86; r 0 0 160 116 16 4; r 0 0 148 104 10 1; i crown 0 -36 20; t 0 -16 11 90 PERMITTED; v -64 0 9 64 -90 CAMBODIA; v 64 0 9 64 90 IMMIGRATION; ink C4343A; date en dd_MMM_yyyy; t 0 9 22 112 {date}; ink 2B2F86; tl -52 27 10 40 UNTIL; l -18 27 52 27 1; t 0 43 11 100 {city} {code}',
  'KI':
      'ink B0463C; r 0 0 156 104 0 2.4; i sun 0 -34 22; t 0 -10 14 130 KIRIBATI IMMIGRATION; date en dd_MMM_yyyy; t 0 13 21 128 {date}; t 0 30 12 80 ARRIVED; t 0 44 11 120 {city}',
  'KM':
      'ink C2383E; r 0 0 160 108 10 2.4; t 0 -41 10 110 UNION DES COMORES; t 0 -22 21 100 ARRIVÉE; r 0 4 114 36 0 1.8; date fr dd_MMM_yyyy; t 0 11 20 102 {date}; tl -76 -4 9 18 PAF; tl -76 8 9 18 PSI; o 68 20 14 14 1.4; t 68 24 11 10 1; i plane 0 34 13; t -42 47 10 66 SÛRETÉ; t 42 47 10 66 NATIONALE',
  'KN':
      'ink 3B3840; r 0 0 160 108 5 2.6; t 0 -34 17 130 ST. KITTS & NEVIS; i crown -62 -8 18; i crown 62 -8 18; date en MMM_dd_yyyy; t 0 -4 18 98 {date}; t -68 18 11 10 1; r -32 14 10 10 0 1.3; t 0 18 10 44 AIR / SEA; r 32 14 10 10 0 1.3; t 68 18 11 10 1; tl -70 34 10 44 VISITOR:; l -24 34 0 34 1; tr 72 34 10 70 MONTHS PERMITTED; t 0 48 10.5 130 EMPLOYMENT PROHIBITED',
  'KP':
      'ink DC4460; o 0 0 164 104 2.4; l -48 -18 60 -18 1.2; l -48 -18 -48 22 1.2; l -48 22 60 22 1.2; t 0 -25 15 80 조선★평양; p 1.6 -72 2 -56 -14 -56 18; date en yyyy_-MM-_dd; t 6 9 21 104 {date}; t 0 38 13 100 항공통행검사소 111',
  'KR':
      'ink B03AA0; r 0 0 122 104 12 2.4; a 0 330 700 774 8 KOREA IMMIGRATION; t 0 60 8 120 KOREA IMMIGRATION; v -68 0 8 100 -90 KOREA IMMIGRATION; v 68 0 8 100 90 KOREA IMMIGRATION; t 0 -37 10.5 108 REPUBLIC OF KOREA; t 0 -22 14 90 대 한 민 국; t 0 -10 10.5 80 ADMITTED; date en yyyy_MMM_dd; t 0 10 20 106 {date}; tl -52 24 9 40 UNTIL; i plane -42 37 20; t 14 42 10 78 {city} AIRPORT',
  'KS':
      'ink 3F5C9E; r 0 0 160 106 0 2; i shield -62 -36 22; t 14 -42 9.5 120 REPUBLIKA E KOSOVËS; t 14 -31 9.5 120 РЕПУБЛИКА КОСОВО; t 14 -20 9.5 120 REPUBLIC OF KOSOVO; l -80 -14 80 -14 1; date en dd_MMM_yyyy; t 0 9 22 112 {date}; t -68 9 15 14 4; t 68 9 15 14 4; l -80 18 80 18 1; i in -60 36 18; t 0 34 12 80 {city}; t 0 48 10 60 {code}; i jet 56 36 36',
  'KW':
      'ink 6F9BB0; r 0 0 146 116 3 2.6; tl -62 -40 13 24 109; t 14 -40 14 80 دولة الكويت; i sun 0 -22 18; v -65 4 10 40 -90 109; v 65 4 10 40 90 109; date en dd_MMM_yyyy; t 0 9 22 112 {date}; tl -62 28 11 50 Arrival; tr 62 28 9 60 State of Kuwait; tl -62 46 12 120 {city} Airport',
  'KY':
      'ink 4A3F8E; r 0 0 152 106 9 3.4; rd 0 0 138 92 4 1.4; t 0 -26 12 124 IMMIGRATION OFFICER; t 0 -12 12 40 (49); i star -50 -14 10; i star 50 -14 10; date en dd_MMM_yyyy; t 0 8 19 116 {date}; t 0 25 12 110 CAYMAN ISLANDS; t 0 39 12 60 ENTER',
  'KZ':
      'ink 7A2448; r 0 0 158 104 0 6; tl -66 -30 9.5 48 QAZAQSTAN; tl -66 -19 9.5 48 RESPÝBLIKASY; i sun 0 -27 22; tr 66 -30 9.5 48 REPUBLIC OF; tr 66 -19 9.5 48 KAZAKHSTAN; v -68 2 11 40 -90 103014; v 68 2 11 40 90 103014; date en dd_MM_yy; t -8 9 24 88 {date}; i left 48 0 15; tl -66 29 9 50 SHEKARALYQ; tl -66 40 9 50 BAQYLAY; i plane 0 29 18; tr 66 29 9 46 BORDER; tr 66 40 9 46 CONTROL; t 0 46 9 50 {city}',
  'LA':
      'ink D26066; r 0 0 156 116 0 3; r 0 0 148 108 0 1; t 0 -34 18 130 ★LAO PDR★14; i plane -56 -22 12; t 6 -17 12 104 {city} AIRPORT; t 0 -4 11 90 IMMIGRATION; ink 3F62A4; date en dd_MMM_yyyy; t 6 14 20 124 {date}; ink D26066; tl -68 27 9 50 ADMITTED; l -24 27 68 27 1; tl -68 39 9 40 UNTIL; l -38 39 68 39 1; tl -68 50 9 50 SIGNATURE; l -20 50 68 50 1',
  'LB':
      'ink D83E5C; r 0 0 158 100 0 2.6; tl -72 -31 12 70 S.G. DU LIBAN; i palm 8 -34 16; tr 72 -31 12 52 الأمن العام; l -79 -21 79 -21 1.4; date fr dd_MMM_yyyy; t 0 8 25 136 {date}; l -79 18 79 18 1.4; tl -72 32 11 40 Arrivée; t 0 32 11 30 3670; tr 72 32 12 36 وصول; tl -72 45 12 40 R.H.I.A; tr 72 45 11 90 {city}',
  'LC':
      'ink 3C4468; r 0 0 162 114 20 2.4; r 0 0 150 102 15 1.4; t 0 -32 13 100 SAINT LUCIA; t 0 -18 12 110 {city}; r 0 1 100 26 0 1.8; date en dd_MMM_yyyy; t 0 8 18 92 {date}; t -62 7 14 20 60; t 62 7 14 20 60; tl -62 30 12 50 VISITOR; l -10 30 62 30 1.2; t 0 45 11 110 Employment Prohibited',
  'LI':
      'ink 2F55A4; r 0 0 158 98 0 1.8; i crown -58 -28 20; i shield -58 4 28; t 14 -31 13 104 FÜRSTENTUM; t 14 -17 13 104 LIECHTENSTEIN; t 14 -4 10.5 100 PASSKONTROLLE; date en A_dd._MMM._yyyy; t 14 18 17 104 {date}; t 8 41 14 120 {city}',
  'LK':
      'ink 2C2C36; r 0 0 158 106 0 2.4; t 0 -32 14 146 SRI LANKA IMMIGRATION; tl -70 -14 12 12 1; tl -70 -1 12 12 6; tl -70 12 12 12 0; date en dd_MMM_yyyy; t -2 5 22 108 {date}; i left 66 -3 12; tl -70 28 13 110 Permitted to land; tl -70 45 13 30 Stay; l -40 45 -8 45 1; tl -4 45 13 40 Days; tr 72 45 11 34 {code}',
  'LR':
      'ink 2F6A7C; t 0 -44 15 150 BUREAU OF IMMIGRATION; t 0 -28 14 130 MINISTRY OF JUSTICE; t 0 -12 13 140 GRANTED TEMPORARY STAY; tl -70 6 13 20 OF; l -48 6 -10 6 1.2; tl -4 6 13 80 DAYS IN LIBERIA; date en dd_MMM_yyyy; t 0 28 20 130 {date}; l -78 34 78 34 1.8; tl -60 50 13 40 DATE; tr 66 50 13 50 OFFICER',
  'LS':
      'ink 9080C4; r 0 0 146 118 0 2; t 0 -40 14 130 Lesotho Immigration; t 0 -26 11 130 Permitted to enter and remain; t 0 -14 11 100 in Lesotho until; date en dd_MMM_yyyy; t 0 9 22 120 {date}; tl -64 28 11 40 Sign; l -36 28 64 28 1; t 0 48 12 130 {city} BORDER CONTROL',
  'LT':
      'ink 35564E; r 0 0 160 104 0 2.4; r 0 2 126 44 0 1.8; t 0 -31 15 146 LIETUVOS RESPUBLIKA; date en yy_MM_dd; t -8 10 23 92 {date}; i left 48 2 18; tl -72 44 16 104 {city}; tr 72 44 17 30 10',
  'LY':
      'ink 3C4A66; r 0 0 158 110 6 2.4; t 0 -37 14 130 الجوازات والجنسية; t 0 -22 11 100 LIBYA; r 0 2 118 32 0 1.7; date en dd_MMM_yyyy; t 0 9 20 108 {date}; o -58 38 24 24 1.6; i star -58 38 12; t 8 34 13 80 دخول · ENTRY; t 8 48 11 100 {city}',
  'MA':
      'ink 2C2C36; r 0 0 158 112 0 3; l -79 -34 79 -34 2; l -56 -34 -56 56 2; l 58 -34 58 56 2; l -56 28 58 28 2; t 0 -41 14 146 المملكة المغربية; v -67.5 11 17 84 90 ENTREE; t 0 -21 11 104 {country}; date fr dd_MMM_yyyy; t 1 9 21 106 {date}; t 1 46 13 106 police {city}; v 69 11 13 70 90 {code}',
  'MC':
      'ink D8303C; o 0 -6 108 108 3; a 0 -6 89 89 11.5 PRINCIPAUTÉ DE MONACO; i crown 0 -36 14; i shield 0 -10 36; f 0 40 132 38 0; r 0 40 132 38 0 3; ink FFFFFF; date fr dd_MMM._yyyy; t 0 47 19 116 {date}',
  'MD':
      'ink 3A2A30; r 0 0 158 106 0 1.8; o -60 -34 26 26 1.8; t -60 -29 13 20 MD; i jet 44 -34 48; ink D0505E; date en dd.MM.yy; t 0 8 23 116 {date}; ink 3A2A30; r -58 34 24 24 0 1.6; i right -58 34 16; t 28 34 14 90 {city}; t 28 47 11 50 {code}',
  'ME':
      'ink 25262A; r 0 0 158 98 0 3; o -54 -30 38 24 1.8; t -54 -25.5 12 28 MNE; t 24 -24 17 100 {city}; date en dd._MM._yy; t 6 8 24 110 {date}; tl -72 6 14 16 ul; i jet -48 32 42; tr 72 40 15 24 93',
  'MF':
      'ink 34322F; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    978; i jet 34 -36 44; ink C8525C; date en dd.MM.yy; t 0 9 23 120 {date}; ink 34322F; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'MG':
      'ink D0524A; o -44 6 76 76 2; o -44 6 52 52 1; a -44 6 58 58 7.5 POLICE NATIONALE; i sun -44 6 26; tl 2 -42 12 78 MADAGASCAR; tl 2 -28 9.5 78 NON IMMIGRANT; tl 2 -14 10 78 {city}, LE; date fr dd_MMM_yyyy; tl 2 5 16 80 {date}; tl 2 20 9 78 Police de l’Air; tl 2 31 9 78 et des Frontières; l 2 38 78 38 1; tl 2 50 10 60 ENTRÉE',
  'MH':
      'ink 2C64A4; r 0 0 158 104 6 2.4; t 0 -32 11 146 REPUBLIC OF THE MARSHALL ISLANDS; t 0 -18 12 100 IMMIGRATION; i sun -62 3 18; date en MMM_dd_yyyy; t 10 9 20 116 {date}; t 0 29 12 60 ENTRY; t 0 43 12 120 {city}',
  'MK':
      'ink 45494A; r 0 0 160 108 3 2; r 0 0 150 98 0 1; o -56 -32 24 24 1.6; t -56 -27.5 12 20 MK; i jet 44 -32 46; date en dd.MM.yy; t 0 9 23 120 {date}; r -54 33 26 22 0 1.4; i in -54 33 16; t 18 34 13 100 {city}; t 18 46 10 50 {code}',
  'ML':
      'ink DC6A90; r 0 0 160 100 0 2; r 0 0 152 92 0 1; t 0 -28 15 130 RÉPUBLIQUE DU MALI; t 0 -13 11 130 POLICE DES FRONTIÈRES; date fr dd/MM/yyyy; t 0 9 21 116 {date}; tl -68 26 11 40 VU À; tl -40 26 13 100 L’ENTRÉE; tl -68 40 11 40 VENANT DE; tr 68 40 13 70 {city}',
  'MM':
      'ink 3D5476; rd 0 0 160 104 0 2; t 0 -34 14 146 MYANMAR IMMIGRATION; t 0 -18 12 146 {city} INT. AIR PORT (4); tl -74 6 12 50 ADMITTED; date en dd_MMM_yyyy; t 26 7 19 94 {date}; tl -74 27 12 40 UNTIL; l -34 27 74 27 1.1; tl -74 46 12 50 SIGNED; l -28 46 74 46 1.1',
  'MN':
      'ink 2E9A70; rd 0 0 160 112 0 3.6; tl -70 -37 11.5 60 MONGOLIA; i jet 48 -40 34; r 0 -36 9 14 0 1.4; l 0 -29 -56 -14 1.2; l 0 -29 56 -14 1.2; r 0 4 124 34 0 1.6; rd -62 4 9 36 4 3; rd 62 4 9 36 4 3; date en dd_-MMM-yyyy; t -6 11 19 98 {date}; i right 50 4 11; t 0 44 14 138 {city} 552',
  'MO':
      'ink 3A5AA0; r 0 0 144 112 0 1.2; t 0 -44 7.5 140 P.E.304P.E.304P.E.304P.E.304; t 0 51 7.5 140 P.E.304P.E.304P.E.304P.E.304; v -65 0 7.5 82 -90 P.E.304P.E.304P.E.; v 65 0 7.5 82 90 P.E.304P.E.304P.E.; r 0 2 118 82 0 1.4; tl -52 -18 20 22 澳; t 0 -20 16 60 MACAU; tr 52 -18 20 22 門; t 0 -5 10 100 {city}; date en dd_MMM_yyyy; t 0 18 20 108 {date}; t 0 35 9 104 PERMITTED TO REMAIN',
  'MP':
      'ink 2F6F8F; o 0 0 164 118 2; a 0 2 146 100 8.6 U.S. CUSTOMS AND BORDER PROTECTION; t 0 -29 13 90 ADMITTED; ink C4343A; date en MMM_dd_yyyy; t 0 2 23 126 {date}; ink 2F6F8F; tl -46 21 10 40 CLASS; l -14 21 46 21 1; t 0 41 14 84 {city}; i star -66 26 9; i star 66 26 9',
  'MQ':
      'ink 34322F; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    972; i jet 34 -36 44; ink C8525C; date en dd.MM.yy; t 0 9 23 120 {date}; ink 34322F; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'MR':
      'ink 5A78B0; r 0 0 158 104 0 1.8; t 0 -35 12 146 RÉPUBLIQUE ISLAMIQUE DE MAURITANIE; t 0 -21 11 100 D.G.S.N; tl -72 -4 13 60 ARRIVÉE LE; date fr dd_-_MM_-_yyyy; t 0 15 19 130 {date}; tl -72 31 11 60 PROVENANCE; l -10 31 72 31 1; t 0 46 12 130 {city}',
  'MS':
      'ink 3A7E5C; o 0 0 160 112 2.4; o 0 0 112 64 1.4; a 0 0 128 80 13 MONTSERRAT; u 0 0 146 98 12 IMMIGRATION DEPARTMENT; t 0 -12 11 60 LANDED; date en dd_MMM_yyyy; t 0 6 18 100 {date}; t 0 21 10 70 {city}',
  'MT':
      'ink 3A3A44; r 0 0 150 88 0 2.4; tl -66 -26 12 20 56; t 0 -24 17 90 ARRIVAL; i shield 60 -29 20; date en dd_MMM_yyyy; t 0 5 22 130 {date}; t 0 24 12 120 IMMIGRATION; t 0 38 12 120 MALTA',
  'MU':
      'ink 27333C; r 0 0 156 114 11 2.6; tl -70 -36 14 104 IMMIGRATION OFFICE; tl -70 -20 15 24 125; tl -34 -20 14 70 MAURITIUS; i palm 58 -34 26; date en dd_MMM_yyyy; t 4 1 19 112 {date}; tl -70 18 12 44 STATUS; l -24 18 68 18 1.3; tl -70 32 12 54 DURATION; l -12 32 68 32 1.3; t 0 51 19 110 ARRIVAL',
  'MV':
      'ink 2C9A74; t 0 -34 14 96 DHIVEHI RAAJJE; i sun 63 -36 20; i palm -62 -34 24; ink C63C42; date en dd_MMM_yyyy; t 0 -6 24 130 {date}; ink 2C9A74; v -74 -4 10 40 -90 VIA {code}; v 74 -4 10 40 90 VIA {code}; t 0 17 13 126 MALDIVES IMMIGRATION; t 0 31 11 140 PERMITTED TO STAY 90 DAYS; w 0 46 90 3 5 1.6; w 0 52 60 3 4 1.2',
  'MW':
      'ink 6E5E84; o 0 0 122 122 2.4; o 0 0 88 88 1.4; a 0 0 96 96 13 REPUBLIC OF MALAWI; u 0 0 113 113 12 IMMIGRATION; t 0 -20 12 60 ENTRY; date en yyyy_-MM-_dd; t 0 0 15 82 {date}; t 0 16 9.5 70 {city}; t 0 28 9 64 AIRPORT; i star -53 0 8; i star 53 0 8',
  'MX':
      'ink 2E8B57; i eagle -58 -30 28; t 14 -38 8.5 118 ESTADOS UNIDOS MEXICANOS; t 14 -27 8.5 118 INSTITUTO NACIONAL DE MIGRACIÓN; t 14 -11 11 100 {city}; ink C4483F; date es dd_MMM_yyyy; t 0 14 23 140 {date}; ink 2E8B57; tl -74 29 11 60 MXG001; tl -74 48 18 80 MÉXICO; tr 74 48 13 60 {code}',
  'MY':
      'ink 35353F; rd 0 0 156 116 2 3.4; t 0 -38 10.5 130 MALAYSIA IMMIGRATION; t 0 -25 10 90 {city}; t 0 -12 8.5 80 VISIT PASS; r 0 5 104 24 0 1.6; date en dd_MMM_yyyy; t 0 11.5 17 96 {date}; o -64 -20 19 19 1.2; t -64 -16.5 9 16 P1; o 64 -20 19 19 1.2; t 64 -16.8 8 16 {code}; t 0 31 8 128 PERMITTED TO ENTER AND REMAIN; t 0 42 8 128 ON SOCIAL VISIT ONLY',
  'MZ':
      'ink 55524A; o 0 0 122 122 2.2; a 0 0 102 102 12.5 REPÚBLICA DE MOÇAMBIQUE; t 0 -20 9 80 SERVIÇO NACIONAL; t 0 -10 9 70 DE MIGRAÇÃO; date pt dd.MM.yy; t 0 9 19 86 {date}; t 0 25 11 30 4; u 0 0 112 112 14 {city}',
  'NA':
      'ink 33343A; r 24 -22 112 72 0 1.4; t 28 -46 10 100 VISITOR’S ENTRY PERMIT; t 28 -36 8 100 Immigration Control Act 7 of 1993; tl 12 -24 7.5 64 Admitted for tourism; tl 12 -15 7.5 64 Employment prohibited; l 26 -4 76 -4 1; tl 26 6 8 50 IMMIGRATION OFFICER; o -34 14 90 90 2.4; a -34 14 71 71 9.5 REPUBLIC OF NAMIBIA; u -34 14 83 83 9.5 IMMIGRATION CONTROL; date en yyyy_-MM-_dd; t -34 15 13 68 {date}; t -34 0 9 40 ENTRY; t -34 28 8.5 50 {city}; t -34 38 8 40 AIRPORT; tl 26 34 14 50 NAMIBIA; tl 26 48 11 40 {code}',
  'NC':
      'ink 3A6A9C; r 0 0 158 100 0 2.8; t 0 -31 12 120 POLICE NATIONALE; t 0 -16 13 130 SPAF - {city}; date fr dd_MMM._yyyy; t 0 10 23 130 {date}; t 0 40 14 146 N 992 NOUVELLE CALÉDONIE',
  'NE':
      'ink C46A34; r 0 0 158 106 0 2.4; t 0 -35 14 140 RÉPUBLIQUE DU NIGER; t 0 -21 10 146 DIRECTION DE LA SURVEILLANCE DU TERRITOIRE; r 0 3 118 32 0 1.8; date fr dd_MMM_yyyy; t 0 10 20 108 {date}; t 0 33 13 80 ARRIVÉE; t 0 46 11 130 AÉROPORT {city}',
  'NF':
      'ink 34343D; b 0 0 146 92 6 7 2.4; b 0 1 116 52 5 4 1.5; a 0 28 200 142 13 IMMIGRATION; u 0 -28 200 142 14 AUSTRALIA; t 0 -14 11.5 80 ARRIVED; date en dd_MMM_yyyy; t 0 5 20 108 {date}; t 0 21 11 104 {city} AIRPORT',
  'NG':
      'ink 1F7A48; r 0 0 158 108 0 2.6; t 0 -37 13 146 NIGERIA IMMIGRATION SERVICE; t 0 -22 12 140 {city} AIRPORT; r 0 1 118 32 0 1.8; date en dd_MMM_yyyy; t 0 8 20 108 {date}; t 0 30 13 80 ARRIVAL; tl -70 46 10 60 PERMITTED; l -22 46 40 46 1; tr 70 46 10 26 DAYS',
  'NI':
      'ink 3E72B4; r 0 0 160 106 0 2.2; tl -64 -36 13 100 REPÚBLICA DE NICARAGUA; r 60 -38 30 18 6 1.4; t 60 -33 13 24 A40; t -14 -22 11 60 ESTANCIA; tr 72 -22 11 30 DÍAS; l 16 -22 40 -22 1; v -70 0 13 80 90 ENTRADA; ink C8586A; date es dd_MMM_yyyy; t 4 6 21 116 {date}; ink 3E72B4; t 4 25 10 116 AEROPUERTO INTERNACIONAL; t 4 38 11 100 {city}; i right -58 42 16; i star 64 38 18',
  'NL':
      'ink 8E62AE; p 2 -70 -52 70 -52 78 -40 78 40 70 52 -70 52 -78 40 -78 -40; t 0 -33 11 134 KONINKLIJKE MARECHAUSSEE; t 0 -19 12 100 NEDERLAND; date en dd_MMM_yyyy; t -4 7 21 118 {date}; r 67 -4 13 44 0 1.2; v 67 -4 9 40 90 {code}; t 0 27 13 110 ★ {city} 01 ★; t 0 43 11 60 IN',
  'NO':
      'ink 1E3F45; r 0 0 154 108 0 2.4; t 0 -29 17 140 21 INNREIST 14; date en dd_MMM_yyyy; t 0 4 21 106 {date}; i star -66 -4 13; i star 66 -4 13; t 0 28 14 140 PASSKONTROLLEN; t 0 44 14 140 {city}, NORGE',
  'NP':
      'ink 3D50A8; tl -80 -46 14 20 00; t 0 -46 14 116 NEPAL IMMIGRATION; tr 80 -46 14 20 08; t 0 -22 23 116 ARRIVED; v -72 0 12 76 -90 NEPAL IMMIGRATION; v 72 0 12 76 90 NEPAL IMMIGRATION; ink D0383E; date en dd_MMM_yyyy; t 0 5 22 118 {date}; ink 3D50A8; t 0 30 22 80 नेपाल; tl -80 52 14 20 21; t 0 52 14 116 NEPAL IMMIGRATION; tr 80 52 14 20 46',
  'NR':
      'ink 2B3F94; r 0 0 156 100 0 2.4; t 0 -29 16 130 REPUBLIC OF NAURU; l -78 -20 78 -20 1.4; i star -62 2 16; date en dd_MMM_yyyy; t 10 7 21 116 {date}; t 0 27 12 100 IMMIGRATION; t 0 41 11 100 ARRIVAL {code}',
  'NU':
      'ink 25262A; r 0 0 158 98 0 2.8; i palm -58 -26 30; t 10 -28 18 80 NIUE; t 10 -12 15 100 ARRIVED; date en dd_MMM_yyyy; t 6 8 19 124 {date}; t 0 22 9.5 146 Visitor - Stay not to exceed 30 days.; t 0 32 9.5 120 Employment Prohibited.; t 0 42 9.5 120 Hanan International Airport',
  'NZ':
      'ink 3A5F63; r 0 0 160 96 2 2.2; t 0 -31 15 140 NEW ZEALAND ENTRY; t 0 -18 10 50 2094; date en dd_MMM_yyyy; t 0 9 22 132 {date}; tl -72 32 10.5 80 IMMIGRATION; tl -72 42 8.5 80 NEW ZEALAND; tr 72 37 13 70 {city}',
  'OM':
      'ink 5C74B4; o 0 0 122 122 2.6; o 0 0 112 112 1; t 0 -34 12 80 سلطنة عمان; l -40 -24 -40 24 1.4; l 40 -24 40 24 1.4; l -40 -24 -26 -24 1.4; l 26 -24 40 -24 1.4; date en dd_MMM_yyyy; t 0 2 15 76 {date}; t 0 18 13 60 ENTRY; t 0 31 9 76 {city} AIRPORT; u 0 0 109 109 11 SULTANATE OF OMAN',
  'PA':
      'ink 3A3A3E; o 0 0 120 120 2.2; o 0 0 88 88 1.2; a 0 0 95 95 10 REPÚBLICA DE PANAMÁ; u 0 0 110 110 9 SERVICIO NACIONAL DE MIGRACIÓN; t 0 -20 12 60 ENTRADA; l -40 -13 40 -13 1.2; date es dd_MMM_yyyy; t 0 6 16 82 {date}; l -40 14 40 14 1.2; t 0 25 8 66 AEROPUERTO; t 0 35 9 50 {city}',
  'PE':
      'ink D83C7C; p 2.6 -78 -50 24 -50 24 -32 78 -32 78 50 -40 50 -40 38 -78 38; tl -30 -38 13 50 PERÚ; t 50 -40 12 58 migraciones; v -64 -4 20 60 -90 115; f -51 -4 2.4 74 0; date es dd_MMM_yyyy; t 14 4 20 120 {date}; t 12 24 16 112 ADMITIDO; t 14 42 13 100 {city}; i sun 66 32 17',
  'PF':
      'ink 34322F; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    987; i jet 34 -36 44; ink C8525C; date en dd.MM.yy; t 0 9 23 120 {date}; ink 34322F; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'PG':
      'ink 33343C; p 2 -78 -30 -10 -56 78 -30 78 -14 -10 -40 -78 -14; v -46 -29 9 60 -21 PAPUA NEW GUINEA; v 36 -31 11 64 17 MIGRATION; l -66 -16 -66 50 1.6; l 66 -16 66 50 1.6; l -66 50 66 50 1.6; t 0 -14 13 100 ENTRY MADE; date en dd_MMM_yyyy; t 0 10 21 122 {date}; t 0 28 14 110 SINGLE ENTRY; t 0 43 11 110 {city}',
  'PH':
      'ink CC4152; t 4 -37 20 116 PILIPINAS; t 4 -20 13 90 ARRIVAL; date en MMM_dd_yyyy; t 0 7 25 122 {date}; tl -56 29 10 60 FLIGHT NO.; l -4 29 56 29 1; t 0 48 11 134 {city} INTERNATIONAL AIRPORT; v -72 0 9 100 -90 583•583•583•583•583; v 72 0 9 100 90 583•583•583•583•583; t 0 -52 9 130 •583•583•583•583•583•583•583•',
  'PK':
      'ink 2F3034; o 0 0 122 122 2; a 0 0 104 104 10 ISLAMIC REPUBLIC OF PAKISTAN; u 0 0 113 113 10 FIA IMMIGRATION OFFICER; r -20 -24 16 12 0 1.3; i moon -20 -24 9; t 10 -18 17 40 PAK; date en dd_MMM_yyyy; t 0 5 17 98 {date}; t 0 20 12 70 ARRIVAL; t 0 34 11 60 {code} 1109',
  'PL':
      'ink 1F93A0; r 0 0 158 108 8 2.4; tl -72 -34 14 56 SG★113; i eagle 0 -40 22; tr 72 -34 14 56 712★RP; l 44 -28 44 40 1.4; v -69 4 12 56 90 0262; v 64 2 12 58 90 202 912; date en dd._MM._yy; t -12 8 21 94 {date}; i plane -62 42 16; t 2 46 14 100 {city}',
  'PM':
      'ink 34322F; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    975; i jet 34 -36 44; ink C8525C; date en dd.MM.yy; t 0 9 23 120 {date}; ink 34322F; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'PR':
      'ink 2F6F8F; o 0 0 164 118 2; a 0 2 146 100 8.6 U.S. CUSTOMS AND BORDER PROTECTION; t 0 -29 13 90 ADMITTED; ink C4343A; date en MMM_dd_yyyy; t 0 2 23 126 {date}; ink 2F6F8F; tl -46 21 10 40 CLASS; l -14 21 46 21 1; t 0 41 14 84 {city}; i star -66 26 9; i star 66 26 9',
  'PW':
      'ink D03A52; r 0 0 160 108 0 2.6; t 4 -38 15 146 REPUBLIC OF PALAU; t 4 -24 13 110 IMMIGRATION; t 14 -10 13 80 ARRIVAL; p 2 -56 -24 -72 8 -40 8; r -56 14 24 10 0 1.6; i shield -56 0 12; date en MMM_dd_yyyy; t 20 11 20 102 {date}; tl -72 31 9 40 ADMITTED; tl -72 41 9 40 UNTIL; l -30 38 56 38 1.2; tl -72 50 9 40 CARRIER; l -30 49 56 49 1.2; t 67 48 14 20 18',
  'PY':
      'ink DA4E58; o 0 0 122 122 3; a 0 0 104 104 9.5 REPÚBLICA DEL PARAGUAY; t 0 -33 7 60 MINISTERIO DEL INTERIOR; t 0 -19 12 94 {city}; l -57 -13 57 -13 1.8; date es dd_MMM_yyyy; t 0 7 18 104 {date}; l -57 14 57 14 1.8; t 0 29 15 90 ENTRADA; t 0 41 8 60 Firma y Sello; u 0 0 114 114 8 Funcionario Migraciones',
  'QA':
      'ink 2B3F9E; r 0 0 156 98 0 2.4; tl -70 -30 15 80 State of Qatar; tr 70 -30 15 60 دولة قطر; p 1.4 -70 -20 48 -20 48 18 -70 18; date en dd_MMM_yyyy; t -11 6 20 110 {date}; v 62 -4 16 40 -90 972; i plane -52 33 16; t -4 39 17 74 Arrival; i globe 60 32 24',
  'RE':
      'ink C04258; r 0 0 158 104 0 2.4; t 0 -31 13 120 POLICE NATIONALE; i palm -64 28 20; date fr dd_MMM._yyyy; t 0 6 23 136 {date}; t 0 27 11 130 {city}; t 0 43 14 130 974 LA RÉUNION',
  'RO':
      'ink D05A68; r 0 0 160 104 0 2.2; r 0 0 118 54 0 2; t 0 -36 12.5 130 POLIȚIA DE FRONTIERĂ; date en dd_MM_yy; t -8 8 21 88 {date}; i left 48 0 15; v -70 0 12 60 -90 ROMÂNIA; v 70 0 13 30 90 13; t 0 45 11.5 120 {city}',
  'RS':
      'ink 26262A; r 0 0 160 100 0 3.2; t 0 -24 19 140 {city}; tl -68 9 17 24 УЛ; date en dd._MM._yy; t 12 10 24 112 {date}; i right -56 32 24; tr 72 41 19 34 207; t 6 41 11 50 СРБИЈА',
  'RU':
      'ink D0555F; r 0 0 160 104 0 2.4; r 0 6 118 42 0 1.8; i jet -48 -34 42; t 26 -34 14 80 РОССИЯ; t 26 -20 12 40 КПП; date en dd_MM_yy; t -6 14 22 86 {date}; i left 46 6 14; i star -70 6 10; i star 70 6 10; tl -72 45 14 112 {city}; tr 72 45 14 26 33',
  'RW':
      'ink 3D74B6; o 0 0 164 116 3; o 0 0 124 76 1.6; a 0 0 134 86 14 Republic of Rwanda; u 0 0 150 102 9.5 D.G. Immigration & Emigration; t 0 -16 13 70 ENTRY 0A2; ink 5A4AA0; date en dd_MMM_yyyy; t 0 7 20 112 {date}; ink 3D74B6; t 0 23 9.5 86 {city} Int. Airport',
  'SA':
      'ink 26262E; o 0 0 164 112 2.4; o 0 0 157 105 .9; t 0 -31 13.5 96 مطار {city}; r 0 -1 96 40 0 1.6; date en dd_MMM_yy; t 0 6 18 86 {date}; i plane -62 0 20; i palm 62 -4 20; t 62 15 7 20 K.S.A; t 0 38 14 80 ENTRY دخول',
  'SB':
      'ink 3E8CB8; r 0 0 158 108 0 2; t 0 -36 14 118 SOLOMON ISLANDS; t 0 -21 11 118 Permitted to enter and remain; v -69 0 10.5 90 -90 EMPLOYMENT; v 69 0 10.5 90 90 PROHIBITED; date en dd_MMM_yyyy; t 0 5 20 118 {date}; tl -56 25 11 28 until; l -26 25 56 25 1; t 0 45 11.5 118 IMMIGRATION {code}-03',
  'SC':
      'ink 57503F; o -39 0 82 114 2.2; o 39 0 82 114 2.2; t -38 -32 14 44 SEYCH; t 38 -32 14 44 ELLES; t -39 -18 8.5 60 Permitted to; t 39 -18 8.5 60 enter and remain; ink FFFFFF; f 0 8 124 30 0; ink 57503F; r 0 8 124 30 0 1.8; ink C4483C; date en dd_MMM_yyyy; t 0 15 20 102 {date}; ink 57503F; t -38 42 15 20 3; t 38 35 8 60 EMPLOYMENT; t 38 44 8 60 PROHIBITED',
  'SD':
      'ink 8E4A7C; o 0 0 164 114 3.6; od 0 0 154 104 1.4; t 0 -28 13 100 جوازات مطار الخرطوم; t 0 -14 10 60 ARRIVAL; ink C04A5C; date en dd_MMM_yyyy; t 0 8 21 124 {date}; ink 8E4A7C; t 0 24 12 40 C25; u 0 0 142 92 10 {city} AIRPORT PASSPORT',
  'SE':
      'ink 2F3438; r 0 0 160 108 14 2.6; i eu -58 -32 32; t -58 -27 14 20 S; l -34 -54 -34 -22 2; l -34 -22 -80 -22 2; i jet 42 -34 46; ink C4343A; date en dd-MM-yy; t 0 8 23 120 {date}; ink 2F3438; r -56 32 28 24 0 1.4; i in -56 32 20; t 14 32 15 110 {city}; t 14 46 12 60 {code}',
  'SG':
      'ink 2B2B33; p 4.5 -52 -56 52 -56 78 0 52 56 -52 56 -78 0; p 1 -46 -48 46 -48 69 0 46 48 -46 48 -69 0; t 0 -34 9.5 92 IMMIGRATION SINGAPORE; t 0 -20 13 100 VISIT PASS; date en dd_MMM_yyyy; t 0 5 20 126 {date}; t 0 20 7.6 110 PERMITTED TO ENTER AND; t 0 29 7.6 104 REMAIN IN SINGAPORE; t 0 41 9.5 80 {city} {code}',
  'SH':
      'ink 34393C; i crown 0 -46 18; p 1.8 -72 6 -34 -8 -10 -28 12 -28 34 -8 72 6; t 0 -2 10.5 44 ST HELENA; t 0 18 11 90 SOUTH ATLANTIC; date en dd_MMM_yyyy; t 0 38 20 124 {date}; t 0 53 10 140 PERMITTED TO STAY · {city}',
  'SK':
      'ink 3B3A92; r 0 0 160 104 0 2.8; l -80 -30 80 -30 2; l -36 -52 -36 -30 2; t -58 -36 16 34 CC; t 22 -36 14 104 {city}; l -66 -30 -66 30 2; l 66 -30 66 30 2; date en dd_MM_yy; t -8 8 23 92 {date}; i right 50 0 15; l -80 30 80 30 2; l -36 30 -36 52 2; l 30 30 30 52 2; t -58 46 15 34 SR; i jet -3 41 36; t 55 46 15 40 {code}',
  'SL':
      'ink 7A6CB0; r 0 0 150 114 0 1.4; r 0 0 142 106 0 .9; t 0 -36 13 130 SIERRA LEONE IMMIGRATION; t 0 -22 10 130 Permitted to enter Sierra Leone; tl -64 -4 11 40 Date; date en dd_MMM_yyyy; t 12 0 20 100 {date}; tl -64 17 11 44 Depart by; l -14 17 64 17 1; tl -64 31 11 44 Receipt No.; l -8 31 64 31 1; t 0 48 11 130 IMMIGRATION OFFICER {code}',
  'SM':
      'ink 3A5FA8; r 0 0 158 106 0 2.2; i crown -62 -38 18; t 10 -37 12 120 REPUBBLICA DI SAN MARINO; t 10 -23 11 100 UFFICIO DEL TURISMO; r 0 4 106 36 0 1.8; tl -70 0 12 12 D; tl -70 13 12 12 F; tl -70 26 12 12 R; v 67 6 12 40 90 1715; date en dd_MMM._yyyy; t 0 11 19 96 {date}; t 0 42 15 120 VISTO TURISTICO',
  'SN':
      'ink D078AC; r 0 0 160 106 5 2.2; t 0 -33 15 120 Secteur Frontalier; t 0 -16 14 130 {city}; t 0 5 19 110 ARRIVÉE; tl -72 24 12 14 N°; l -54 24 72 24 1.2; date fr dd_MMM._yyyy; t 8 44 17 104 {date}; tl -72 44 12 14 Le; l -54 48 72 48 1.2',
  'SO':
      'ink 34419C; o 0 0 164 108 2.4; a 0 0 144 88 11 IMMIGRATION OFFICER; u 0 0 152 96 9.5 {city} INTERNATIONAL AIRPORT; t 0 -20 10 50 MIA-301; ink C8505A; date en dd_MMM_yyyy; t 0 6 18 96 {date}; ink 34419C; t -63 4 8.5 22 GALID; t 64 4 10 20 دخول; t 0 22 9 80 SOMALIA; i plane 56 -20 10',
  'SR':
      'ink 2A3230; r 0 0 158 110 0 3.2; i shield -56 -34 26; i star 58 -34 22; t 0 -34 14 80 SURINAME; t 2 -13 14 84 KORT VERBLIJF; date en dd/MM/yyyy; tl -72 6 13 26 VAN:; tl -44 7 18 76 {date}; tl 36 6 13 26 TOT:; l 62 6 74 6 1; i right -58 32 24; t 18 27 11 104 IMMIGRATIE NO.: 33; t 18 41 11 104 {city} LUCHTHAVEN',
  'SS':
      'ink 4A4FA8; o 0 0 164 110 2.2; a 0 0 144 90 10.5 REPUBLIC OF SOUTH SUDAN; u 0 0 152 98 9.5 {city} INTERNATIONAL AIRPORT; t 0 -22 11 70 IMMIGRATION; t 0 -12 9 40 ENTRY; ink C8343C; date en dd_MMM_yyyy; t 0 9 21 112 {date}; ink 4A4FA8; t 0 24 11 20 07; i star -66 4 13; i star 66 4 13',
  'ST':
      'ink 2F7C5C; o 0 0 164 114 2.2; a 0 0 144 94 11 SÃO TOMÉ E PRÍNCIPE; u 0 0 152 102 9.5 SERVIÇO DE MIGRAÇÃO E FRONTEIRAS; t 0 -16 13 70 ENTRADA; date pt dd_MMM_yyyy; t 0 7 21 120 {date}; t 0 24 11 80 {city}',
  'SV':
      'ink 44688E; r 0 0 162 110 0 1.8; t 0 -43 9 150 DIRECCIÓN GENERAL DE MIGRACIÓN Y EXTRANJERÍA; t 0 -31 9 150 AEROPUERTO INTERNACIONAL DE EL SALVADOR; v -68 -2 15 56 -90 EL SALV; ink 2F3038; date es dd_MMM._yyyy; t 0 2 21 108 {date}; ink 44688E; o 64 -2 24 24 1.4; i shield 64 -2 15; t -14 27 9 80 PERMANENCIA; l 10 27 62 27 1; tr 68 24 9 20 DÍAS; t 0 46 11 130 {city}',
  'SX':
      'ink 454A8A; r 0 0 162 106 0 2.6; t 0 -34 17 110 SINT MAARTEN; t 0 -21 8 104 IMMIGRATION & BORDER PROTECTION; t 4 -8 12.5 100 ARRIVAL DATE; i globe -66 -34 20; i shield 66 -26 22; date en dd_MMM_yyyy; t 3 14 19 96 {date}; r 68 10 20 20 0 1.4; t 68 15 13 16 11; r -65 14 24 36 0 1.4; t -65 5 8 22 ENTRY; r -72 13 7 7 0 1; tl -66 16 8 14 AIR; r -72 25 7 7 0 1; tl -66 28 8 14 SEA; l -52 32 80 32 1.2; t 8 45 12 124 EMPLOYMENT PROHIBITED',
  'SY':
      'ink 3A56A8; r 0 0 160 108 0 1.8; t 0 -36 12 130 الجمهورية العربية السورية; t 0 -22 10 110 إدارة الهجرة والجوازات; l -80 -14 80 -14 1; tl -72 0 11 40 Entrance; t -62 19 18 24 76; date en dd_-_MM_-_yyyy; t 18 18 19 108 {date}; l -80 28 80 28 1; t 0 44 12 140 SYRIA · {city}',
  'SZ':
      'ink 35353A; o 0 0 122 122 2.4; a 0 0 104 104 14 SWAZILAND; u 0 0 115 115 13 IMMIGRATION; t 0 -21 11 92 {city}; date en yyyy_-MM-_dd; t 0 4 19 110 {date}; t 0 30 13 60 ENTRY',
  'TC':
      'ink 2E86A0; r 0 0 158 108 4 2.4; t 0 -36 14 146 TURKS & CAICOS ISLANDS; t 0 -21 11 100 IMMIGRATION DEPT.; date en dd_MMM_yyyy; t 0 4 22 130 {date}; tl -70 23 11 70 LEAVE TO REMAIN; l 8 23 70 23 1; t 0 41 11.5 130 EMPLOYMENT PROHIBITED',
  'TD':
      'ink CC5440; r 0 0 158 106 0 2.6; t 0 -36 14 130 RÉPUBLIQUE DU TCHAD; t 0 -22 12 70 ARRIVÉE; i plane -64 2 18; r 0 2 104 36 0 1.8; date fr dd_MMM._yyyy; t 0 9 18 94 {date}; v 66 3 15 54 90 P A F; t 0 34 11 140 AÉROPORT INTERNATIONAL; t 0 47 11 120 {city}',
  'TG':
      'ink CC4660; l -80 -50 80 -50 3; t 0 -29 17 146 RÉPUBLIQUE TOGOLAISE; t 0 -10 14 150 POSTE DE POLICE {city}; date fr dd/MM/yyyy; t 0 15 23 130 {date}; t 0 33 14 90 SÛRETÉ · {code}; l -80 44 80 44 3',
  'TH':
      'ink C03A40; w 0 0 160 106 3 2.2; w 0 0 140 84 3 1.3; a 0 330 700 748 7.5 A0313A0313A0313A0313A0313; v -75 0 7.5 78 -90 IMMIGRATION THAILAND; t 38 -29 9.5 60 VISA CLASS; tl -62 -20 9.5 60 ADMITTED; date en dd_MMM_yyyy; t 0 7 23 128 {date}; tl -62 27 9.5 40 UNTIL; l -34 27 60 24 1; t 14 38 9.5 90 {city} AIRPORT',
  'TJ':
      'ink C8483E; r 0 0 160 104 0 3; t 0 -34 13 130 ҶУМҲУРИИ ТОҶИКИСТОН; t 0 -20 11 110 ХАДАМОТИ САРҲАДӢ; l -80 -13 80 -13 1.6; t -66 10 17 18 4; date en dd_MM_yy; t 4 11 25 104 {date}; i left 64 2 15; l -80 20 80 20 1.6; tl -72 40 15 100 {city}; tr 72 40 13 36 {code}',
  'TL':
      'ink B8403C; r 0 0 158 108 0 2.6; r -58 -34 26 24 0 1.8; i left -58 -34 16; l -44 -34 -28 -34 2; o 0 -32 30 30 1.6; i star 0 -32 14; tr 74 -38 10.5 54 FRONTEIRA; tr 74 -26 10.5 54 AEROPORTO; date en dd_MMM_yyyy; t 0 9 22 124 {date}; tl -72 42 21 56 RDTL; t 4 40 11 60 {city}; tr 72 42 20 30 01',
  'TM':
      'ink B8384C; r 0 -2 126 52 0 2; i star -66 -40 10; i star -56 -46 8; i moon -74 -46 14; t 6 -36 16 110 TÜRKMENISTAN; date en dd._MM._yyyy; t 0 7 22 112 {date}; i star -73 0 13; i left 74 0 14; l -80 28 80 28 1.8; t 0 44 14 130 {city} 05; l -80 52 80 52 1.8',
  'TN':
      'ink CC4654; r 0 0 158 108 3 2.4; t -58 -26 21 26 45; t -4 -26 25 70 دخول; p 1.6 48 -34 54 -44 66 -44 72 -34 66 -24 54 -24; i star 60 -34 12; i up -64 2 20; date fr dd_MMM_yyyy; t 2 8 21 106 {date}; v 68 8 14 46 90 شرطة; p 1.6 -72 36 -66 26 -54 26 -48 36 -54 46 -66 46; i moon -60 36 12; t 8 34 14 90 TUNISIE; t 8 48 11 100 {city}',
  'TO':
      'ink 34373A; r 0 0 158 110 0 1.8; t 0 -39 13 120 IMMIGRATION CONTROL; t 0 -25 13 120 Kingdom of Tonga; t 0 -11 9.5 146 Permitted to enter as a visitor for 31 days from:; date en dd_MMM_yyyy; t 0 10 20 120 {date}; t 0 26 8.5 146 Not authorised to engage in any study, business; t 0 36 8.5 80 or employment.; t 0 49 12 130 {city} AIRPORT',
  'TR':
      'ink 202028; r 0 0 158 110 2 2.2; i eu -54 -30 36; t -54 -25.5 13 24 TR; t 18 -40 9.5 100 TÜRKİYE CUMHURİYETİ; t 18 -22 17 98 {city}; date en dd.MM.yy; t 0 10 24 124 {date}; i in -56 34 26; t -4 40 14 60 {code}; i jet 48 36 44; v 70 -10 9 50 90 TR TR',
  'TT':
      'ink DA5C48; o 0 0 122 122 2.6; o 0 0 86 86 1.4; a 0 0 95 95 10 REPUBLIC OF TRINIDAD & TOBAGO; u 0 0 113 113 11 IMMIGRATION OFFICER; i palm 0 -26 16; t 0 -8 9.5 60 LANDED; date en dd_MMM_yyyy; t 0 8 15 80 {date}; t 0 23 9.5 66 {city}; t 0 34 9 40 {code}',
  'TV':
      'ink 4A4C4C; r 0 0 158 106 0 2; t 0 -37 14 140 TUVALU IMMIGRATION; t 0 -23 11 130 Entry Permitted as a Visitor for; t 0 -11 11 90 ONE MONTH only; date en dd_MMM_yyyy; t 0 11 20 124 {date}; t 0 29 12.5 140 EMPLOYMENT PROHIBITED; l -79 34 79 34 1.6; t 0 48 12 130 {city} AIRPORT',
  'TW':
      'ink 2B3A86; r 0 0 128 108 9 2.4; rd 0 0 142 122 4 3.4; t 6 -31 17 104 中華民國; t 6 -17 9.5 90 R.O.C. (TAIWAN); ink D2492F; date en MMM_dd._yyyy; t 0 6 21 116 {date}; ink 2B3A86; tl -56 29 11 60 VISA; tl -56 43 11 60 EXEMPTED; t 34 36 25 40 90; t 36 47 8 40 DAYS; i left -7 25 17',
  'TZ':
      'ink 5A5AAE; rd 0 0 156 112 0 3.4; r 0 0 144 100 0 1.2; t 0 -30 12 110 IMMIGRATION OFFICER; i star0 -62 -34 9; i star0 62 -34 9; date en dd_MMM_yyyy; t 0 2 22 126 {date}; o -56 32 18 18 1.2; t -56 36.5 12 14 E; o 56 32 18 18 1.2; t 56 36 10 15 A1; t 0 24 11 80 {city}; t 0 41 15 84 TANZANIA',
  'UA':
      'ink 28292C; r 0 0 160 108 12 2.6; tl -70 -32 18 30 UA; r -58 6 20 40 0 1.6; v -58 6 14 34 -90 037; i jet 42 -34 46; ink D03C40; date en dd_MM_yyyy; i right -38 4 13; t 14 10 21 88 {date}; ink 28292C; v 69 4 15 30 -90 101; tl -70 45 13 84 {city}; tr 70 45 12 44 800100',
  'UG':
      'ink 4A3CB0; o 0 0 122 122 2; o 0 0 115 115 1; a 0 0 96 96 12 IMMIGRATION OFFICER; t 0 -20 11 50 (930); date en dd_MMM_yyyy; t 0 7 17 82 {date}; t -48 7 14 12 U; t 48 7 14 12 G; u 0 0 107 107 12 {city} - UGANDA',
  'UM':
      'ink 2F6F8F; o 0 0 164 118 2; a 0 2 146 100 8.6 U.S. CUSTOMS AND BORDER PROTECTION; t 0 -29 13 90 ADMITTED; ink C4343A; date en MMM_dd_yyyy; t 0 2 23 126 {date}; ink 2F6F8F; tl -46 21 10 40 CLASS; l -14 21 46 21 1; t 0 41 14 84 {city}; i star -66 26 9; i star 66 26 9',
  'US':
      'ink 2F6F8F; o 0 0 164 118 2; a 0 2 146 100 8.6 U.S. CUSTOMS AND BORDER PROTECTION; t 0 -29 13 90 ADMITTED; ink C4343A; date en MMM_dd_yyyy; t 0 2 23 126 {date}; ink 2F6F8F; tl -46 21 10 40 CLASS; l -14 21 46 21 1; t 0 41 14 84 {city}; i star -66 26 9; i star 66 26 9',
  'UY':
      'ink 6E5638; o 0 0 164 114 1.8; a 0 0 148 98 9 INMIGRACIÓN 781 INMIGRACIÓN; u 0 0 156 106 9 781 INMIGRACIÓN 781 INMIGRACIÓN; i sun -62 -2 24; t 0 -20 14 70 ENTRADA; r 6 0 98 28 0 1.6; date es dd_MMM_yyyy; t 6 7 18 88 {date}; t 0 28 15 110 Uruguay Natural',
  'UZ':
      'ink 1F7A68; r 0 0 160 112 0 2.6; i sun -66 -42 16; i sun 66 -42 16; t 0 -42 9.5 100 BORDER CONTROL; t 0 -28 15 110 O‘ZBEKISTON; v -69 4 13 50 90 S030; v 69 4 13 50 90 S030; r 0 1 116 40 0 2; date en dd_MM_yy; t -8 9 23 84 {date}; i left 46 1 15; t 0 37 14 124 {city} S030; t 0 50 9.5 110 CHEGARA NAZORATI',
  'VC':
      'ink 3D55AC; r 0 0 160 110 0 2.6; t 0 -37 12 148 ST. VINCENT & THE GRENADINES; t 0 -22 13 110 ENTRY BY AIR/SEA; ink 2B2E48; date en MMM_dd_yyyy; t 0 2 19 118 {date}; ink 3D55AC; t -66 12 13 20 31; t 66 12 13 20 31; tl -72 28 11 64 ADMITTED UNTIL; l -4 28 72 28 1; t 0 46 13 140 EMPLOYMENT PROHIBITED',
  'VE':
      'ink D84C74; r 0 0 162 112 12 4; t 0 -36 17 100 VENEZUELA; t 0 -22 11 60 (702-776); v -68 -10 19 64 90 DIEX; v 69 0 13 88 90 MIGRACIÓN; date es dd_MMM_yyyy; t 0 -1 21 112 {date}; t 4 17 10.5 104 AEROPUERTO GENERAL; t 4 31 12 100 {city}; i in -62 34 18; t -60 49 7.5 34 ENTRADA; t 8 47 12 60 {code}',
  'VG':
      'ink 2D6B52; r 0 0 158 108 0 2.4; i shield -62 -32 24; t 14 -36 13 116 BRITISH VIRGIN ISLANDS; t 14 -22 11 100 IMMIGRATION DEPARTMENT; date en dd_MMM_yyyy; t 0 5 22 126 {date}; t 0 24 11 130 {city}; t 0 42 11.5 130 EMPLOYMENT PROHIBITED',
  'VI':
      'ink 2F6F8F; o 0 0 164 118 2; a 0 2 146 100 8.6 U.S. CUSTOMS AND BORDER PROTECTION; t 0 -29 13 90 ADMITTED; ink C4343A; date en MMM_dd_yyyy; t 0 2 23 126 {date}; ink 2F6F8F; tl -46 21 10 40 CLASS; l -14 21 46 21 1; t 0 41 14 84 {city}; i star -66 26 9; i star 66 26 9',
  'VN':
      'ink 2B3CA8; r 0 0 158 112 2 2.4; t 0 -39 14.5 144 VIETNAM - IMMIGRATION; r 0 4 100 58 0 1.6; date en dd_MMM_yyyy; t 0 11 18 92 {date}; v -65 6 14 60 -90 {code}; v 65 -4 12 66 -90 {city}; i down 65 42 14; t 0 48 9 100 ENTRY',
  'VU':
      'ink 33489A; r 0 0 156 112 0 2.4; t 0 -42 13 140 VANUATU IMMIGRATION; l -78 -36 78 -36 1.4; t 0 -23 11.5 120 PERMIT TO ENTER AS; t 0 -11 11.5 70 VISITORS; date en dd_MMM_yyyy; t 0 9 20 120 {date}; t 0 24 12 90 {city}; t 0 37 8.5 146 VALID ONE MONTH UNLESS EXTENDED; t 0 49 10 130 EMPLOYMENT PROHIBITED',
  'WF':
      'ink 34322F; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    986; i jet 34 -36 44; ink C8525C; date en dd.MM.yy; t 0 9 23 120 {date}; ink 34322F; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'WS':
      'ink 6F8A86; r 0 0 154 110 0 2.4; t 0 -38 12 130 GOVERNMENT OF SAMOA; t 0 -24 11 100 Immigration 2064; t 0 -11 10.5 130 Faleolo International Airport; r 0 8 116 26 0 1.6; date en dd_MMM_yyyy; t 0 15 19 106 {date}; t 0 37 18 110 ARRIVED; t 0 49 10 100 Immigration Officer',
  'XK':
      'ink 3F5C9E; r 0 0 160 106 0 2; i shield -62 -36 22; t 14 -42 9.5 120 REPUBLIKA E KOSOVËS; t 14 -31 9.5 120 РЕПУБЛИКА КОСОВО; t 14 -20 9.5 120 REPUBLIC OF KOSOVO; l -80 -14 80 -14 1; date en dd_MMM_yyyy; t 0 9 22 112 {date}; t -68 9 15 14 4; t 68 9 15 14 4; l -80 18 80 18 1; i in -60 36 18; t 0 34 12 80 {city}; t 0 48 10 60 {code}; i jet 56 36 36',
  'YE':
      'ink 3E5AA8; p 2 -52 -56 52 -56 80 -26 80 26 52 56 -52 56 -80 26 -80 -26; r 0 0 116 34 0 1.6; l -58 -17 -58 -30 1.4; l 58 -17 58 -30 1.4; l -58 17 -58 30 1.4; l 58 17 58 30 1.4; l -44 -39 44 -39 1.4; l -44 39 44 39 1.4; t 0 -43 11 84 الجمهورية اليمنية; t 0 -24 11 90 {country}; v -69 0 13 46 -90 ENTRY; v 69 0 14 40 90 دخول; v -57 -37 11 22 46 217; v 57 37 11 22 46 217; ink C8606A; date en dd_MMM_yyyy; t 0 7.5 20 106 {date}; ink 3E5AA8; t 0 32 11.5 100 REP. OF YEMEN; t 0 51 10 88 {city} AIRPORT',
  'YT':
      'ink 34322F; p 2.4 -62 -54 62 -54 80 0 62 54 -62 54 -80 0; tl -56 -35 13 60 Outre-Mer; tl -56 -20 13 60 F    976; i jet 34 -36 44; ink C8525C; date en dd.MM.yy; t 0 9 23 120 {date}; ink 34322F; i in -48 34 24; t 18 34 14 90 {city}; t 18 47 11 50 001',
  'ZA':
      'ink 3A3A42; o 0 0 122 122 2; o 0 0 90 90 1; a 0 0 96 96 10.5 DEPARTMENT OF HOME AFFAIRS; u 0 0 112 112 10.5 REPUBLIC OF SOUTH AFRICA; t 0 -20 9 70 VISITORS PERMIT; date en yyyy-MM-dd; t 0 3 19 86 {date}; t 0 17 8 78 EMPLOYMENT PROHIBITED; t 0 31 11 60 {city}',
  'ZM':
      'ink 5B48B0; rd 0 0 156 116 0 3.4; r 0 0 145 105 0 1; t 0 -37 14 132 ZAMBIA IMMIGRATION; t 0 -26 8 132 {city} INTERNATIONAL AIRPORT; t 0 -13 13 60 ENTRY; r 0 5 116 28 0 2.4; date en -_dd_MMM_yyyy; t 0 12 19 106 {date}; tl -66 31 9 40 {code}003; tr 66 31 9 40 {code}003; tl -66 43 9.5 60 HOLDER OF; tr 66 43 9.5 40 PERMIT; l -20 43 26 43 1; t 0 53 8 100 VALID TO',
  'ZW':
      'ink 5E50B8; r 0 0 160 104 6 2; rd 0 0 146 90 0 3; t 0 -26 14 130 ZIMBABWE IMMIGRATION; t 0 -12 12 50 (A135); date en dd_MMM_yyyy; t 0 10 22 128 {date}; t 0 34 13.5 130 {city}',
};

const _plain = [
  'ink 2C62B8; r 0 0 148 86 4 2.4; l -74 -20 74 -20 1.2; l -74 20 74 20 1.2; date en dd_MMM_yyyy;'
      't 0 -27 13 134 {country}; t 0 8 21 134 {date}; t 0 36 13 70 {code}; i plane 52 31 14',
  'ink 673AB7; o 0 0 122 122 2.4; o 0 0 88 88 1.2; date en dd_MMM_yy; a 0 0 97 97 12 {country};'
      'u 0 0 113 113 11 {city}; t 0 -8 21 62 {code}; t 0 10 13 78 {date}; i plane 0 26 14',
  'ink 1B7A5A; p 2.4 -76 0 -48 -48 48 -48 76 0 48 48 -48 48; date en dd_MMM_yy; t 0 -27 12 94 {country};'
      't 0 0 25 90 {code}; t 0 19 14 110 {date}; i plane 0 34 14',
];
