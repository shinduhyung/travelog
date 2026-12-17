part of 'top_mosques_screen.dart';

// Callout anchors are in percent of the drawn artwork's WIDTH (both axes),
// read off each cut-out in assets/top_mosques/.
const _mosques = [
  _Mosque('Masjid al-Haram', 'Mecca, Saudi Arabia', 700, 517, [
    _Note(9, 18, 'Minarets', 'Slender towers ringing the mosque'),
    _Note(82, 44.5, 'Arcades', 'Galleries framing the courtyard'),
    _Note(47, 58, 'The Kaaba', 'Draped in the Kiswah, renewed every year'),
    _Note(60.5, 61, 'Maqam Ibrahim', 'A stone linked to the prophet Abraham'),
  ]),
  _Mosque('Blue Mosque', 'Istanbul, Türkiye', 700, 639, [
    _Note(6.8, 35, 'Six minarets', 'A rare number for an Ottoman mosque'),
    _Note(46, 37, 'Central dome', '23.5 m across and 43 m high'),
    _Note(46, 52, 'Cascading domes', 'Semi-domes step down from the centre'),
    _Note(22, 79, 'Courtyard front', 'A domed court lies before the prayer hall'),
  ]),
  _Mosque('Al-Masjid an-Nabawi', 'Medina, Saudi Arabia', 700, 435, [
    _Note(57.5, 34.5, 'Green Dome', 'Painted green since 1837'),
    _Note(70.8, 16, 'Minarets', 'Raised and rebuilt over many centuries'),
    _Note(13, 52.5, 'Giant umbrellas', 'Retractable shade, added from 2010'),
  ]),
  _Mosque('Hagia Sophia', 'Istanbul, Türkiye', 700, 455, [
    _Note(45, 22, 'Great dome', 'The basilica was completed in 537'),
    _Note(91.3, 33, 'Brick minaret', 'Minarets came after 1453'),
    _Note(39, 37, 'Buttresses', 'Added over centuries to hold it up'),
  ]),
  _Mosque('Sheikh Zayed Grand Mosque', 'Abu Dhabi, United Arab Emirates', 700, 464, [
    _Note(13.6, 26, '107 m minarets', 'Four, at the courtyard corners'),
    _Note(45.6, 34.5, '82 domes', 'White domes in many sizes'),
    _Note(27.5, 63.8, '1,000+ columns', 'They carry the long arcades'),
    _Note(54.5, 54.5, 'White marble', 'Cladding from North Macedonia'),
  ]),
  _Mosque('Al-Aqsa Mosque', 'Jerusalem', 700, 438, [
    _Note(44, 13, 'Lead dome', 'Lead replaced aluminium in 1983'),
    _Note(57, 29, 'Gabled centre', 'It fronts the wide central aisle'),
    _Note(18, 45, 'Seven arches', 'They open onto the front porch'),
    _Note(50, 56, 'Central door', 'It leads into the main aisle'),
  ]),
  _Mosque('Umayyad Mosque', 'Damascus, Syria', 700, 537, [
    _Note(28.5, 22, 'Minaret', 'One of three at the mosque'),
    _Note(44, 39, 'Dome of the Eagle', 'Over the middle of the prayer hall'),
    _Note(49.5, 52, 'Gold mosaics', 'Once about 4,000 m² of them'),
    _Note(81, 66, 'Arcaded court', 'Galleries wrap the courtyard'),
  ]),
  _Mosque('Hassan II Mosque', 'Casablanca, Morocco', 700, 646, [
    _Note(40, 27, 'Zellij tiles', 'Green mosaic tilework near the top'),
    _Note(31, 49, '210 m minaret', 'World\'s tallest when finished in 1993'),
    _Note(61, 68.5, 'Retractable roof', 'It opens the hall to the sky'),
    _Note(77, 81, 'Vast prayer hall', 'Room for about 25,000 worshippers'),
  ]),
  _Mosque('Great Mosque of Djenne', 'Djenné, Mali', 700, 479, [
    _Note(46.4, 1.6, 'Pinnacles', 'Cone-shaped spires crown the towers'),
    _Note(77.1, 26.7, 'Toron', 'Palm sticks that serve as scaffolding'),
    _Note(48, 22, 'Three towers', 'Box-like towers on the prayer wall'),
    _Note(61.5, 42, 'Buttresses', 'Ribs that strengthen the mud walls'),
  ]),
  _Mosque('Badshahi Mosque', 'Lahore, Pakistan', 700, 299, [
    _Note(6.6, 17, '60 m minarets', 'One at each of the four corners'),
    _Note(50.5, 14.5, 'Marble domes', 'Three, the largest in the middle'),
    _Note(30, 31, 'Red sandstone', 'Carved and inlaid with marble'),
    _Note(78, 41.7, 'Vast courtyard', 'Room for about 100,000 worshippers'),
  ]),
  _Mosque('Suleymaniye Mosque', 'Istanbul, Türkiye', 700, 635, [
    _Note(8.5, 28, 'Ten balconies', 'Spread over its four minarets'),
    _Note(46, 39, '53 m dome', '26.5 m across, half its height'),
    _Note(46, 54, 'Semi-domes', 'In front of and behind the great dome'),
    _Note(27, 83, 'Colonnaded court', 'Marble, granite and porphyry columns'),
  ]),
  _Mosque('Jama Masjid', 'Delhi, India', 700, 458, [
    _Note(4.4, 5, 'Chhatris', 'A marble kiosk tops each minaret'),
    _Note(49.5, 31.5, 'Marble domes', 'Three, with golden finials'),
    _Note(95.5, 39, '41 m minarets', 'Sandstone striped with white marble'),
    _Note(49, 51.5, 'Great arch', 'The central entrance to the prayer hall'),
  ]),
  _Mosque('Faisal Mosque', 'Islamabad, Pakistan', 700, 460, [
    _Note(12, 19, '90 m minarets', 'Four, inspired by Turkish design'),
    _Note(36, 47, 'Tent roof', 'Shaped like a Bedouin tent, no dome'),
    _Note(50, 52, 'Eight-sided hall', 'Room for about 10,000 worshippers'),
  ]),
  _Mosque('Nasir al-Mulk Mosque', 'Shiraz, Iran', 700, 583, [
    _Note(31, 43, 'Pink Mosque', 'Named for its rose-coloured tiles'),
    _Note(59, 37.7, 'Tiled inscriptions', 'Calligraphy runs above the great arch'),
    _Note(44, 52, 'Muqarnas', 'Honeycomb vaulting fills the arch'),
    _Note(49.5, 75, 'Qajar era', 'Built from 1876 to 1888'),
  ]),
  _Mosque('Sheikh Lotfollah Mosque', 'Isfahan, Iran', 700, 412, [
    _Note(52, 11, 'Single-shell dome', '13 m across, with floral arabesque'),
    _Note(43.5, 27, 'Grilled windows', 'They ring the drum of the dome'),
    _Note(46, 40, 'Offset portal', 'The dome sits off-axis behind it'),
  ]),
  _Mosque('Great Mosque of Kairouan', 'Kairouan, Tunisia', 700, 488, [
    _Note(12, 34, '31.5 m minaret', 'A square tower in three tiers'),
    _Note(50, 40, 'Ribbed dome', 'A hallmark of the prayer hall'),
    _Note(31, 61, 'Courtyard arcades', 'They surround a vast open court'),
  ]),
  _Mosque('Sultan Qaboos Grand Mosque', 'Muscat, Oman', 700, 615, [
    _Note(60.8, 27, '90 m minaret', 'The tallest of the mosque\'s five'),
    _Note(9.5, 66, '45.5 m minarets', 'Four of them flank the grounds'),
    _Note(45.5, 63, 'Central dome', '50 m above the prayer hall floor'),
    _Note(34, 79, 'Indian sandstone', 'About 270,000 tonnes were imported'),
  ]),
  _Mosque('Selimiye Mosque', 'Edirne, Türkiye', 700, 664, [
    _Note(24, 34, '71 m minarets', 'Four identical ones frame the dome'),
    _Note(46, 49, '31 m dome', 'Sinan\'s answer to Hagia Sophia'),
    _Note(50, 72, 'Window walls', 'Hidden buttresses leave room for light'),
    _Note(63, 87, 'Arched porticos', 'Built between the great buttresses'),
  ]),
  _Mosque('Istiqlal Mosque', 'Jakarta, Indonesia', 700, 536, [
    _Note(38, 30, 'Steel finial', 'A spire of stainless steel tops the dome'),
    _Note(70, 22, 'Single minaret', 'It stands for the oneness of God'),
    _Note(33, 41, '45 m dome', 'The number marks independence in 1945'),
    _Note(20, 62, 'Slender columns', 'They let light and air into the hall'),
  ]),
  _Mosque('Mosque of Muhammad Ali', 'Cairo, Egypt', 700, 755, [
    _Note(90, 43, 'Twin minarets', 'Over 80 m tall, in Ottoman style'),
    _Note(45, 46, '52 m dome', '21 m across, on four great pillars'),
    _Note(55, 63, 'Semi-domes', 'Four of them surround the main dome'),
    _Note(19, 90, 'Alabaster walls', 'Hence the name Alabaster Mosque'),
  ]),
];
