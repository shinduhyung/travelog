import 'package:flutter/material.dart';

/// The dress of one category's landmark map: a quiet palette, a title face and
/// one faint silhouette behind the title.
class LandmarkMapTheme {
  LandmarkMapTheme._(
    this.accent,
    this.art,
    this.icon, {
    this.font = 'Cinzel',
    bool water = false,
    Color? ink,
    Color? muted,
    Color? paper,
    Color? land,
    Color? sea,
    Color? line,
    Color? faint,
    Color? track,
    Color? skyline,
  })  : ink = ink ?? _mix(accent, const Color(0xFF1E2233), .72),
        muted = muted ?? _mix(const Color(0xFF85818A), accent, .22),
        paper = paper ?? _mix(Colors.white, accent, .035),
        land = land ??
            (water ? const Color(0xFFF0E7D6) : _mix(Colors.white, accent, .24)),
        sea = sea ?? _mix(Colors.white, accent, water ? .2 : .07),
        line = line ?? _mix(Colors.white, accent, .16),
        faint = faint ?? _mix(const Color(0xFFCBC8CC), accent, .2),
        track = track ?? _mix(Colors.white, accent, .11),
        skyline = skyline ?? _mix(Colors.white, accent, .19);

  final Color accent, ink, muted, paper, land, sea, line, faint, track, skyline;

  /// Shapes in a 120 x 80 box standing on y = 80, separated by ';'.
  /// M/L/Q/C/Z as in SVG, O cx cy r is a disc, R x y w h a block, and a
  /// leading S draws the outline instead of filling it.
  final String art;
  final IconData icon;
  final String font;

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  /// Wishlist pins stay apart from the accent.
  Color get wish {
    final hue = HSLColor.fromColor(accent).hue;
    return hue > 18 && hue < 65
        ? const Color(0xFFD9527A)
        : const Color(0xFFE7A93B);
  }

  /// The World Heritage map: the orange that marks UNESCO and a faint temple.
  static final unesco = LandmarkMapTheme._(
    const Color(0xFFEF7D12),
    'M 14 30 L 60 6 L 106 30 Z;R 18 33 84 6;R 24 41 8 30;R 44 41 8 30;R 68 41 8 30;R 88 41 8 30;R 14 72 92 8',
    Icons.account_balance_outlined,
    ink: const Color(0xFF1C1A17),
    muted: const Color(0xFF8D857B),
    paper: Colors.white,
    land: const Color(0xFFF2DFC6),
    sea: const Color(0xFFFDF6EC),
    line: const Color(0xFFF1EBE2),
    faint: const Color(0xFFD5CABB),
    track: const Color(0xFFFBEFE0),
    skyline: const Color(0xFFFBE4C8),
  );

  static LandmarkMapTheme of(String title) {
    final name = title.startsWith('Top ') ? title.substring(4) : title;
    return _themes[_aliases[name] ?? name] ?? _fallback;
  }

  /// Ranking lists that go by another name than their category.
  static const _aliases = {
    'Museums': 'Museums & Galleries',
    'Highest Buildings': 'Towers',
    'Highest Mountains': 'Mountains',
    'Longest Rivers': 'Rivers',
    'Largest Lakes': 'Lakes',
    'Highest Falls': 'Waterfalls',
    'Tallest Statues': 'Statues',
    'Best Public Squares': 'Squares & Old Towns',
  };

  static final _fallback = LandmarkMapTheme._(
    const Color(0xFF3F5E8C),
    'M 0 80 L 34 46 L 58 66 L 84 38 L 120 80 Z;O 98 20 9',
    Icons.place_outlined,
    font: 'Playfair Display',
  );

  static const _modern = 'Josefin Sans';
  static const _art = 'Playfair Display';
  static const _nature = 'Fraunces';

  static final Map<String, LandmarkMapTheme> _themes = {
    // --- Culture ---
    'Ancient & Medieval': LandmarkMapTheme._(
      const Color(0xFF9A6A35),
      'R 8 72 104 8;R 18 28 10 44;R 40 28 10 44;R 62 28 10 44;R 84 40 10 32;R 14 20 62 8;M 14 20 L 45 4 L 76 20 Z',
      Icons.account_balance_outlined,
    ),
    'Modern History': LandmarkMapTheme._(
      const Color(0xFF6B5B4E),
      'R 56 8 3 72;M 59 10 L 98 16 L 59 34 Z;R 24 62 68 18;R 38 52 40 10',
      Icons.flag_outlined,
      font: _art,
    ),
    'Archaeological Sites': LandmarkMapTheme._(
      const Color(0xFFA8622C),
      'M 6 80 L 46 20 L 86 80 Z;M 60 80 L 90 40 L 118 80 Z;O 102 16 8',
      Icons.terrain_outlined,
    ),
    'Traditional Villages': LandmarkMapTheme._(
      const Color(0xFF5E7048),
      'R 14 52 34 28;M 8 54 L 31 32 L 54 54 Z;R 58 58 30 22;M 53 60 L 73 40 L 93 60 Z;R 100 62 4 18;O 102 54 12',
      Icons.cottage_outlined,
      font: _art,
    ),
    'Castles & Forts': LandmarkMapTheme._(
      const Color(0xFF9E2B25),
      'R 10 56 82 24;R 4 42 16 38;R 38 36 14 44;R 72 24 20 56;M 2 42 L 12 25 L 22 42 Z;M 36 36 L 45 17 L 54 36 Z;M 70 24 L 82 1 L 94 24 Z',
      Icons.fort_outlined,
      ink: const Color(0xFF2E3142),
      muted: const Color(0xFF8D7B70),
      paper: const Color(0xFFFBF6EC),
      land: const Color(0xFFE4D3B2),
      sea: const Color(0xFFF4ECDA),
      line: const Color(0xFFEADFCB),
      faint: const Color(0xFFCDBFA8),
      track: const Color(0xFFF1E8D6),
      skyline: const Color(0xFFEADBC4),
    ),
    'Palaces': LandmarkMapTheme._(
      const Color(0xFF8A3A6B),
      'R 6 54 108 26;R 40 40 40 14;M 38 40 Q 60 4 82 40 Z;R 59 8 2 14;M 6 54 Q 16 36 26 54 Z;M 94 54 Q 104 36 114 54 Z',
      Icons.museum_outlined,
    ),
    'Modern Architecture': LandmarkMapTheme._(
      const Color(0xFF3E6680),
      'M 8 80 C 14 30 44 18 62 80 Z;M 40 80 C 56 6 92 10 96 80 Z;R 100 34 14 46',
      Icons.architecture,
      font: _modern,
    ),
    'Towers': LandmarkMapTheme._(
      const Color(0xFF3B4F7D),
      'R 14 40 20 40;R 40 56 18 24;M 66 80 L 72 4 L 78 80 Z;O 72 26 8;R 88 28 18 52;R 96 16 2 12',
      Icons.cell_tower,
      font: _modern,
    ),
    'Bridges': LandmarkMapTheme._(
      const Color(0xFF9C4A32),
      'R 0 60 120 6;R 28 14 7 66;R 85 14 7 66;S M 0 56 Q 16 50 31 16 Q 60 82 89 16 Q 104 50 120 56',
      Icons.water_outlined,
      font: _modern,
    ),
    'Arches & Gates': LandmarkMapTheme._(
      const Color(0xFF8C6A3F),
      'M 24 80 L 24 20 L 100 20 L 100 80 L 80 80 L 80 56 C 80 30 44 30 44 56 L 44 80 Z;R 18 12 88 8;R 32 4 60 8',
      Icons.door_sliding_outlined,
    ),
    'Christian': LandmarkMapTheme._(
      const Color(0xFF4A4E8F),
      'R 30 46 54 34;M 26 48 L 57 26 L 88 48 Z;R 86 30 18 50;M 83 32 L 95 8 L 107 32 Z;R 94 0 2 10;R 91 2 8 2',
      Icons.church_outlined,
      font: _art,
    ),
    'Islamic': LandmarkMapTheme._(
      const Color(0xFF1F6F6B),
      'R 30 54 60 26;M 34 54 C 24 34 56 30 60 12 C 64 30 96 34 86 54 Z;R 12 24 8 56;M 10 24 L 16 8 L 22 24 Z;R 100 24 8 56;M 98 24 L 104 8 L 110 24 Z',
      Icons.mosque_outlined,
      font: _art,
    ),
    'Buddhist': LandmarkMapTheme._(
      const Color(0xFFA9691E),
      'R 30 66 60 14;M 28 58 Q 60 48 92 58 L 80 66 L 40 66 Z;M 36 42 Q 60 32 84 42 L 74 58 L 46 58 Z;M 44 26 Q 60 18 76 26 L 68 42 L 52 42 Z;R 58 4 4 20',
      Icons.temple_buddhist_outlined,
      font: _art,
    ),
    'Hindu': LandmarkMapTheme._(
      const Color(0xFFB4532A),
      'R 18 66 88 14;M 40 66 Q 48 20 62 10 Q 76 20 84 66 Z;M 18 66 Q 24 44 30 36 Q 36 44 42 66 Z;M 82 66 Q 88 44 94 36 Q 100 44 106 66 Z;O 62 8 4',
      Icons.temple_hindu_outlined,
      font: _art,
    ),
    'Other Religions': LandmarkMapTheme._(
      const Color(0xFF6D4C86),
      'R 22 68 80 12;R 28 38 6 30;R 46 38 6 30;R 72 38 6 30;R 90 38 6 30;M 14 40 Q 62 8 110 40 Z',
      Icons.temple_buddhist_outlined,
      font: _art,
    ),
    'Tombs & Cemeteries': LandmarkMapTheme._(
      const Color(0xFF586064),
      'M 20 80 L 20 46 Q 34 30 48 46 L 48 80 Z;R 72 34 8 46;R 62 44 28 8;M 98 80 Q 92 30 104 12 Q 116 30 110 80 Z',
      Icons.church_outlined,
      font: _art,
    ),
    'Museums & Galleries': LandmarkMapTheme._(
      const Color(0xFF7B3F4A),
      'M 14 32 L 60 8 L 106 32 Z;R 18 34 84 6;R 24 42 8 28;R 44 42 8 28;R 68 42 8 28;R 88 42 8 28;R 14 72 92 8',
      Icons.museum_outlined,
      font: _art,
    ),
    'Squares & Old Towns': LandmarkMapTheme._(
      const Color(0xFFA0533C),
      'R 8 46 26 34;M 6 46 L 21 30 L 36 46 Z;R 38 30 22 50;M 36 30 L 49 14 L 62 30 Z;R 64 52 24 28;M 62 52 L 76 40 L 90 52 Z;R 94 40 20 40;M 92 40 L 104 24 L 116 40 Z',
      Icons.location_city_outlined,
      font: _art,
    ),
    'Urban Hubs': LandmarkMapTheme._(
      const Color(0xFF51548C),
      'R 6 46 16 34;R 24 22 18 58;R 44 54 14 26;R 60 10 16 70;R 78 38 18 42;R 98 28 14 52',
      Icons.apartment,
      font: _modern,
    ),
    'Universities': LandmarkMapTheme._(
      const Color(0xFF2F5D46),
      'R 14 48 94 32;R 50 26 22 22;M 46 28 L 61 6 L 76 28 Z;M 10 50 L 30 36 L 50 50 Z;M 72 50 L 92 36 L 112 50 Z',
      Icons.school_outlined,
      font: _art,
    ),
    'Markets': LandmarkMapTheme._(
      const Color(0xFFB4622A),
      'M 10 36 L 24 18 L 96 18 L 110 36 Z;O 20 36 9;O 38 36 9;O 56 36 9;O 74 36 9;O 92 36 9;O 104 36 8;R 18 40 4 40;R 98 40 4 40;R 24 58 72 22',
      Icons.storefront_outlined,
      font: _art,
    ),
    'Statues': LandmarkMapTheme._(
      const Color(0xFF4F7A6B),
      'R 42 66 40 14;R 48 52 28 14;M 52 52 L 58 28 L 68 28 L 72 52 Z;O 63 21 7;S M 66 32 L 82 12;O 83 9 4',
      Icons.accessibility_new,
    ),
    'Parks & Gardens': LandmarkMapTheme._(
      const Color(0xFF4C7A3D),
      'R 28 50 4 30;O 30 40 18;R 68 58 4 22;O 70 52 13;R 97 44 4 36;O 99 32 16;R 0 76 120 4',
      Icons.park_outlined,
      font: _nature,
    ),
    'Harbors & Waterfronts': LandmarkMapTheme._(
      const Color(0xFF2D6A8F),
      'M 40 8 L 40 56 L 12 56 Z;M 46 18 L 46 56 L 68 56 Z;M 8 62 L 72 62 L 60 74 L 20 74 Z;M 92 80 L 96 32 L 104 32 L 108 80 Z;O 100 26 7',
      Icons.sailing_outlined,
      font: _art,
      water: true,
    ),

    // --- Nature ---
    'Seas': LandmarkMapTheme._(
      const Color(0xFF1F6FA3),
      'S M 4 46 Q 18 34 32 46 Q 46 58 60 46 Q 74 34 88 46 Q 102 58 116 46;S M 4 64 Q 18 52 32 64 Q 46 76 60 64 Q 74 52 88 64 Q 102 76 116 64;O 92 18 11',
      Icons.waves,
      font: _nature,
      water: true,
    ),
    'Beaches': LandmarkMapTheme._(
      const Color(0xFF1E8A96),
      'M 0 80 Q 50 56 120 70 L 120 80 Z;S M 78 72 Q 74 46 84 28;M 84 28 Q 64 18 54 34 Q 70 26 84 28 Z;M 84 28 Q 102 14 114 28 Q 98 24 84 28 Z;M 84 28 Q 80 8 64 6 Q 78 14 84 28 Z;O 24 22 10',
      Icons.beach_access_outlined,
      font: _nature,
      water: true,
    ),
    'Rivers': LandmarkMapTheme._(
      const Color(0xFF2C7FA8),
      'M 0 80 L 28 34 L 52 62 L 56 80 Z;M 66 80 L 92 40 L 120 80 Z;M 58 40 Q 76 56 52 80 L 70 80 Q 92 56 62 40 Z',
      Icons.waves,
      font: _nature,
      water: true,
    ),
    'Lakes': LandmarkMapTheme._(
      const Color(0xFF356E9C),
      'M 2 58 L 36 14 L 62 58 Z;M 48 58 L 80 24 L 114 58 Z;R 14 62 92 4;R 30 70 60 4;R 46 77 28 3',
      Icons.water_outlined,
      font: _nature,
      water: true,
    ),
    'Waterfalls': LandmarkMapTheme._(
      const Color(0xFF1F7F8C),
      'M 4 80 L 4 20 L 40 16 L 42 80 Z;M 78 80 L 80 16 L 116 22 L 116 80 Z;R 46 18 5 52;R 56 18 7 56;R 68 18 5 50;O 50 74 7;O 62 76 9;O 72 73 6',
      Icons.water,
      font: _nature,
      water: true,
    ),
    'Islands': LandmarkMapTheme._(
      const Color(0xFF13828A),
      'M 16 66 Q 60 36 104 66 Z;S M 62 52 Q 58 34 68 22;M 68 22 Q 48 14 40 28 Q 56 20 68 22 Z;M 68 22 Q 86 10 96 24 Q 82 20 68 22 Z;S M 6 74 Q 20 68 34 74 Q 48 80 62 74 Q 76 68 90 74 Q 104 80 116 74',
      Icons.landscape_outlined,
      font: _nature,
      water: true,
    ),
    'Mountains': LandmarkMapTheme._(
      const Color(0xFF4B6478),
      'M 0 80 L 42 10 L 72 58 L 88 34 L 120 80 Z',
      Icons.filter_hdr_outlined,
      font: _nature,
    ),
    'Deserts': LandmarkMapTheme._(
      const Color(0xFFB0701F),
      'M 0 80 Q 34 40 70 72 Q 92 52 120 66 L 120 80 Z;O 90 22 12;R 24 36 6 30;S M 27 52 L 18 52 L 18 42',
      Icons.wb_sunny_outlined,
      font: _nature,
    ),
    'Volcanic & Lava': LandmarkMapTheme._(
      const Color(0xFFA8402B),
      'M 6 80 L 46 30 L 58 38 L 72 30 L 114 80 Z;O 58 20 8;O 68 11 9;O 82 7 7',
      Icons.volcano_outlined,
      font: _nature,
    ),
    'Canyons & Cliffs': LandmarkMapTheme._(
      const Color(0xFFA4532F),
      'M 0 80 L 0 22 L 30 22 L 34 40 L 46 42 L 50 80 Z;M 70 80 L 74 46 L 86 44 L 90 16 L 120 16 L 120 80 Z',
      Icons.landscape_outlined,
      font: _nature,
    ),
    'Caves & Underground': LandmarkMapTheme._(
      const Color(0xFF5C5270),
      'M 4 80 Q 10 6 62 6 Q 112 6 118 80 L 92 80 Q 88 34 62 34 Q 34 34 30 80 Z;M 46 33 L 52 52 L 58 34 Z;M 66 34 L 71 46 L 76 36 Z',
      Icons.dark_mode_outlined,
      font: _nature,
    ),
    'Geothermal': LandmarkMapTheme._(
      const Color(0xFF9B5B3C),
      'M 24 80 Q 60 62 96 80 Z;R 56 32 8 40;O 60 30 10;O 48 20 9;O 74 18 10;O 62 9 8',
      Icons.hot_tub_outlined,
      font: _nature,
    ),
    'Glaciers': LandmarkMapTheme._(
      const Color(0xFF3F7FA6),
      'M 2 80 L 20 40 L 34 52 L 50 14 L 66 46 L 74 36 L 92 80 Z;M 92 80 L 104 56 L 118 80 Z',
      Icons.ac_unit,
      font: _nature,
      water: true,
    ),
    'Forests & Jungles': LandmarkMapTheme._(
      const Color(0xFF2F6B47),
      'M 6 80 L 24 30 L 42 80 Z;M 30 80 L 54 8 L 78 80 Z;M 66 80 L 86 26 L 106 80 Z;M 92 80 L 106 44 L 120 80 Z',
      Icons.forest_outlined,
      font: _nature,
    ),
    'Unique Landscapes': LandmarkMapTheme._(
      const Color(0xFF7A5A8C),
      'M 20 80 L 28 40 L 16 30 L 30 20 L 46 30 L 36 40 L 42 80 Z;M 66 80 L 72 52 L 62 44 L 78 34 L 96 44 L 82 52 L 88 80 Z;O 104 16 8;R 0 77 120 3',
      Icons.landscape_outlined,
      font: _nature,
    ),

    // --- Activities ---
    'Painting & Artworks': LandmarkMapTheme._(
      const Color(0xFF8B3A62),
      'S R 28 14 66 48;M 34 56 L 52 34 L 64 48 L 72 40 L 88 56 Z;O 76 28 6;S M 44 80 L 56 62;S M 78 80 L 66 62',
      Icons.palette_outlined,
      font: _art,
    ),
    'Libraries & Bookstores': LandmarkMapTheme._(
      const Color(0xFF6E4A32),
      'R 14 76 94 4;R 20 28 12 48;R 34 16 10 60;R 46 36 14 40;R 62 22 9 54;R 73 32 12 44;M 88 76 L 100 30 L 110 33 L 98 76 Z',
      Icons.menu_book_outlined,
      font: _art,
    ),
    'Filming Locations': LandmarkMapTheme._(
      const Color(0xFF454A5E),
      'R 22 40 76 40;M 20 38 L 92 16 L 96 28 L 24 50 Z;O 38 18 10;O 62 11 12',
      Icons.movie_outlined,
      font: _modern,
    ),
    'Theaters': LandmarkMapTheme._(
      const Color(0xFF8E2F45),
      'R 6 6 108 9;M 10 15 L 46 15 Q 40 52 12 80 L 10 80 Z;M 110 15 L 74 15 Q 80 52 108 80 L 110 80 Z;R 14 75 92 5',
      Icons.theater_comedy_outlined,
      font: _art,
    ),
    'Restaurants': LandmarkMapTheme._(
      const Color(0xFF9E4A2A),
      'M 22 66 Q 24 24 62 24 Q 100 24 102 66 Z;O 62 21 6;R 14 68 96 6',
      Icons.restaurant,
      font: _art,
    ),
    'Breweries': LandmarkMapTheme._(
      const Color(0xFFA8711C),
      'R 34 30 40 50;S M 74 40 Q 98 40 96 56 Q 94 68 74 68;O 40 28 9;O 54 23 11;O 69 28 9',
      Icons.sports_bar_outlined,
      font: _art,
    ),
    'Starbucks Reserve': LandmarkMapTheme._(
      const Color(0xFF1E5B45),
      'M 30 40 L 86 40 Q 86 74 58 74 Q 30 74 30 40 Z;S M 86 46 Q 104 46 100 56 Q 96 64 82 62;R 22 76 74 4;S M 46 32 Q 38 22 46 14 Q 54 8 48 2;S M 66 32 Q 58 22 66 14',
      Icons.local_cafe_outlined,
      font: _art,
    ),
    'Fast Food': LandmarkMapTheme._(
      const Color(0xFFB8452E),
      'M 24 42 Q 26 14 62 14 Q 98 14 100 42 Z;R 20 46 84 7;R 24 56 76 10;M 24 69 L 100 69 Q 98 80 88 80 L 36 80 Q 26 80 24 69 Z',
      Icons.fastfood_outlined,
      font: _modern,
    ),
    'Festivals & Events': LandmarkMapTheme._(
      const Color(0xFFA23A78),
      'S M 0 12 Q 60 40 120 12;M 14 20 L 30 24 L 20 40 Z;M 40 28 L 56 30 L 47 48 Z;M 66 30 L 82 28 L 75 48 Z;M 92 24 L 108 18 L 102 40 Z;O 30 62 4;O 66 68 3;O 96 58 4',
      Icons.celebration_outlined,
      font: _art,
    ),
    'Amusement Parks': LandmarkMapTheme._(
      const Color(0xFF7446A0),
      'S O 62 38 30;S M 62 8 L 62 68;S M 32 38 L 92 38;S M 41 17 L 83 59;S M 83 17 L 41 59;M 44 80 L 62 38 L 80 80 L 72 80 L 62 56 L 52 80 Z;O 62 8 5;O 92 38 5;O 62 68 5;O 32 38 5',
      Icons.attractions_outlined,
      font: _modern,
    ),
    'Football Stadiums': LandmarkMapTheme._(
      const Color(0xFF2E7040),
      'M 8 80 L 16 46 Q 60 32 104 46 L 112 80 Z;R 20 16 3 34;R 12 10 19 9;R 97 16 3 34;R 89 10 19 9',
      Icons.stadium_outlined,
      font: _modern,
    ),
    'Zoos': LandmarkMapTheme._(
      const Color(0xFF7A6A2C),
      'R 40 44 40 20;R 42 60 6 20;R 54 60 6 20;R 66 60 6 20;M 70 50 L 82 10 L 90 12 L 80 54 Z;R 80 6 18 10;R 84 0 2 7;S M 40 48 L 30 62;R 108 46 4 34;O 110 40 12',
      Icons.pets_outlined,
      font: _nature,
    ),
    'Aquariums': LandmarkMapTheme._(
      const Color(0xFF1B6E8E),
      'M 30 44 Q 54 18 82 44 Q 54 70 30 44 Z;M 80 44 L 104 26 L 100 44 L 104 62 Z;O 20 24 5;O 12 10 3;O 110 74 4',
      Icons.set_meal_outlined,
      font: _nature,
      water: true,
    ),
    'Cruise Tours': LandmarkMapTheme._(
      const Color(0xFF26568C),
      'M 6 56 L 114 56 L 100 74 L 20 74 Z;R 26 42 70 12;R 38 30 46 10;R 52 16 9 12;R 68 16 9 12',
      Icons.directions_boat_outlined,
      font: _art,
      water: true,
    ),
    'Cable Cars': LandmarkMapTheme._(
      const Color(0xFF2F6F7E),
      'S M 0 30 L 120 6;R 58 18 3 20;M 40 36 L 80 36 Q 86 40 84 62 Q 82 66 76 66 L 44 66 Q 38 66 36 62 Q 34 40 40 36 Z;M 0 80 L 24 60 L 46 80 Z;M 80 80 L 102 54 L 120 80 Z',
      Icons.directions_subway_outlined,
      font: _modern,
    ),
  };
}

/// Draws [LandmarkMapTheme.art] at the right end of the title.
class LandmarkSkylinePainter extends CustomPainter {
  const LandmarkSkylinePainter(this.theme);

  final LandmarkMapTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width - 118, size.height - 80);
    final fill = Paint()..color = theme.skyline;
    final stroke = Paint()
      ..color = theme.skyline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    for (final shape in theme.art.split(';')) {
      final t = shape.trim().split(' ');
      var i = 0;
      var paint = fill;
      if (t[0] == 'S') {
        paint = stroke;
        i = 1;
      }
      double n() => double.parse(t[++i]);
      final path = Path();
      for (; i < t.length; i++) {
        switch (t[i]) {
          case 'M':
            path.moveTo(n(), n());
          case 'L':
            path.lineTo(n(), n());
          case 'Q':
            path.quadraticBezierTo(n(), n(), n(), n());
          case 'C':
            path.cubicTo(n(), n(), n(), n(), n(), n());
          case 'Z':
            path.close();
          case 'O':
            path.addOval(
                Rect.fromCircle(center: Offset(n(), n()), radius: n()));
          case 'R':
            path.addRect(Rect.fromLTWH(n(), n(), n(), n()));
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(LandmarkSkylinePainter old) => old.theme != theme;
}
