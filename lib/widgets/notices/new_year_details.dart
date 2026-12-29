import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/screens/city_changes_screen.dart';
import 'package:jidoapp/screens/countrydex_screen.dart';
import 'package:jidoapp/screens/state_art_screen.dart' show StateArt;
import 'package:jidoapp/screens/trip_log_list_screen.dart';
import 'package:jidoapp/screens/update_details_screen.dart';
import 'package:jidoapp/utils/city_changes.dart';
import 'package:provider/provider.dart';

// What "See details" opens from the New Year popups. The pictures are taken
// from the app itself: tool/new_year_notices/pictures.py.

void _open(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

Widget tripLogsDetails() => UpdateDetailsScreen(
  title: tr('The new Trip Logs'),
  line: tr('Everything about one trip in one place: the route, the days, the flights, the notes and the photos.'),
  color: const Color(0xFFD93A63),
  action: tr('Open Trip Logs'),
  onAction: (context) => _open(context, const TripLogListScreen()),
  parts: [
    UpdatePart(
      tr('One trip, one page'),
      tr('The map with your route is at the top, and the trip itself is below it: days, countries, places and distance, then every city in order.'),
      pictures: const ['trip_detail', 'trip_map', 'trip_days'],
      tall: true,
      points: [
        tr('Pull the page up or down to see more of the trip or more of the map.'),
        tr('Tap a city on the map to go to its days.'),
      ],
    ),
    UpdatePart(
      tr('Start a trip in a few lines'),
      tr('Write something like “3 days in Paris, then the train to Milan”. Trip Logs reads the cities, dates and transport and puts them on the map.'),
      points: [
        tr('Prefer tapping to typing? Choose the cities and the nights yourself.'),
        tr('You can change everything later: cities, nights, flags, text and photos.'),
        tr('Set where the trip started and ended. Your home is shown on the route but not counted as visited.'),
      ],
    ),
    UpdatePart(
      tr('Trips found in your visits'),
      tr('If you have saved cities with dates before, you do not have to start again. Visits that belong together are offered as ready-made trips.'),
      points: [
        tr('Tap Add trip for one, or Add all for every trip at once.'),
        tr('Landmarks and flights from the same dates come with them.'),
        tr('Hide the ones you do not want to see.'),
      ],
    ),
    UpdatePart(
      tr('Play your trip'),
      tr('Press Play and the trip runs across the map from the first city to the last, stopping at each one with its picture and dates.'),
      pictures: const ['trip_story_0', 'trip_story_1', 'trip_story_2', 'trip_story_3', 'trip_story_4', 'trip_story_5'],
      tall: true,
      points: [
        tr('Show one page for each city, or one page for each day.'),
        tr('Choose the photo for each page, from your own photos if you like.'),
        tr('Change the speed, or let longer stays play longer.'),
      ],
    ),
    UpdatePart(
      tr('Every day in its place'),
      tr('Open a city to see its days. What you did is listed under the day you did it, in the order it happened.'),
      pictures: const ['more_days'],
      points: [
        tr('Add landmarks, notes and photos to any day.'),
        tr('Day trips stay with the city you were sleeping in.'),
        tr('Save where you stayed, with a rating.'),
        tr('Something without a date waits under “Not on a day yet” until you set one.'),
      ],
    ),
    UpdatePart(
      tr('Flights, trains and all the rest'),
      tr('How you got from one city to the next is shown between them: flight, train, bus, ferry or car.'),
      pictures: const ['more_ride'],
      points: [
        tr('Flights you have saved in the app can be filled in with one tap.'),
        tr('Search by city, airport or flight number.'),
        tr('A city where you only changed planes can be marked as transit.'),
      ],
    ),
    UpdatePart(
      tr('Notes for the trip and for each day'),
      tr('Read the whole trip as one text, or go through it day by day. Each day has its own title, text and photos.'),
      pictures: const ['more_notes'],
    ),
    UpdatePart(
      tr('Make the map your own'),
      tr('Tap the layers button on a trip to change how its map looks. Map, pins and lines are chosen separately.'),
      pictures: const ['more_pin_photo', 'more_pin_sticker', 'more_pin_stamp', 'more_pin_arch', 'more_map_night', 'more_map_globe'],
      tall: true,
      points: [
        tr('10 maps, from white countries to a globe at night.'),
        tr('10 pins, such as photos, city stickers, stamps and flags.'),
        tr('10 lines, with or without transport icons.'),
      ],
    ),
    UpdatePart(
      tr('17 styles for the first page'),
      tr('All your trips together, on a globe, on a suitcase, in a calendar or in a collage. Tap the style button at the top of Trip Logs to choose.'),
      pictures: const ['trip_suitcase', 'trip_collage', 'more_look_stickers', 'more_look_strips', 'more_look_antique', 'more_look_calendar', 'more_look_foil', 'more_look_orbit'],
      tall: true,
      points: [
        tr('Leave it on Random to get a different globe each time.'),
      ],
    ),
    UpdatePart(
      tr('Share it, and add it to your visits'),
      tr('Share a trip as a picture with its map and figures. Cities, landmarks and flights from a trip can also be added to your visits, with their dates.'),
      points: [
        tr('You see the full list first and choose what to add.'),
        tr('Places you already have on the same dates start unticked, so nothing is counted twice.'),
        tr('Without Premium, each trip after the first one needs a short video.'),
      ],
    ),
  ],
);

Widget stateDexDetails() => UpdateDetailsScreen(
  title: tr('StateDex'),
  line: tr('CountryDex shows the countries you have been to. StateDex goes one step further, to the regions inside them.'),
  color: const Color(0xFF14808A),
  action: tr('Open StateDex'),
  onAction: (context) => _open(context, const CountryDexScreen(showStates: true)),
  parts: [
    UpdatePart(
      tr('Where to find it'),
      tr('Open CountryDex and tap StateDex at the top. Every country is there, the ones you have seen most of first.'),
      pictures: const ['more_state_list'],
      points: [
        tr('Tap a country to open its list of regions, and use the switch to mark one as visited.'),
        tr('Search by region, capital or country.'),
        tr('Show only the regions you have visited, or sort by name, population or landmarks.'),
      ],
    ),
    UpdatePart(
      tr('237 countries and territories'),
      tr('States, provinces, prefectures, cantons and more: over 3,400 regions, each with its real borders. The map of a country fills up as you visit them.'),
      pictures: const ['state_de', 'state_es', 'state_it', 'state_jp', 'state_us'],
      tall: true,
      points: [
        tr('See how many regions, landmarks and UNESCO sites you have in each country.'),
        tr('Tap a region on the map to open it.'),
        tr('Sort the regions by population, area, landmarks or progress.'),
      ],
    ),
    UpdatePart(
      tr('Art Maps'),
      tr('${StateArt.count} countries also have an Art Map, drawn for that country alone. South Korea is a folding screen, the United States are license plates, Portugal is a wall of blue tiles and Mexico is a metro map.'),
      pictures: const ['art_kr', 'art_us', 'art_pt', 'art_mx', 'art_it', 'art_jp', 'art_ch', 'art_eg', 'art_in', 'art_gr', 'art_nl'],
      tall: true,
      points: [
        tr('Every region has a picture of its own, such as its best known building, animal or dish.'),
        tr('Pictures are pale until you have been there. Tap one to mark it as visited.'),
        tr('Tap a colored picture to see the capital, population, area and landmarks.'),
        tr('Open it with the Art Map button on the map of the country.'),
      ],
    ),
    UpdatePart(
      tr('A page for every region'),
      tr('Open a region to see its shape on the map, its capital, population and area, and everything you have done there.'),
      pictures: const ['more_state_region'],
      tall: true,
      points: [
        tr('Its cities on a map and in a list. Marking a city marks the region, too.'),
        tr('Top Landmarks: the places best worth seeing there, up to seven.'),
        tr('UNESCO sites in the region.'),
        tr('Visit records with dates, notes and photos.'),
        tr('Flags for the regions of 14 countries.'),
      ],
    ),
    UpdatePart(
      tr('Works with what you have saved'),
      tr('Regions you have marked before are already filled in. What you mark in StateDex, on the map or on an Art Map is the same record everywhere.'),
      points: [
        tr('Many countries are free to open. Premium opens the regions of all of them.'),
      ],
    ),
  ],
);

/// The part about the traveller's own cities shows only to those who have places
/// that now count with a bigger one.
Widget cityListDetails() => Builder(
  builder: (context) {
    final provider = context.watch<CityProvider?>();
    final changes = provider?.cityChanges;
    return cityListPage(changes == null || changes.merged.isEmpty ? null : (changes, provider!));
  },
);

Widget cityListPage((CityChanges, CityProvider)? own) => UpdateDetailsScreen(
  title: tr('Cities, up to date'),
  line: tr('We went through the whole city list, country by country. This is what changed and what it means for your cities.'),
  color: const Color(0xFFD9701A),
  parts: [
    UpdatePart(
      tr('What counts as a city'),
      tr('The old list mixed cities with their own districts and suburbs. Brooklyn, Manhattan and Queens were three cities next to New York City. The new list follows official city boundaries, so each city is there once.'),
      pictures: const ['more_city_merge'],
      points: [
        tr('Districts and suburbs that belong to a bigger city count with that city.'),
        tr('Well known holiday towns stay on the list, even when they are officially part of another place.'),
        tr('Cities that were listed twice are now one.'),
      ],
    ),
    UpdatePart(
      tr('Missing cities added'),
      tr('Cities and towns with a local government of their own were checked against official lists, and the missing ones were added.'),
      points: [
        tr('Cities that were in the wrong place on the map have been moved.'),
      ],
    ),
    UpdatePart(
      tr('Updated populations'),
      tr('Populations were checked again and old figures were replaced. They now belong to the city inside its official boundary, so some are quite different from before.'),
    ),
    UpdatePart(
      tr('Names and search'),
      tr('Cities have their usual English name. Köln is Cologne and Sevilla is Seville.'),
      points: [
        tr('Search also finds other names and spellings of a city.'),
      ],
    ),
    UpdatePart(
      tr('Pictures for thousands of cities'),
      tr('More than 4,000 cities have their own picture, including most of the cities people visit. You see them in the city list, on city pages, on maps and in Trip Logs.'),
      pictures: const ['city_paris', 'city_kyoto', 'city_cape_town', 'city_rio_de_janeiro', 'city_istanbul', 'city_new_york_city', 'city_sydney', 'city_cairo', 'city_barcelona', 'city_dubai'],
    ),
    if (own != null)
    UpdatePart(
      tr('What happens to your cities'),
      tr('If one of your places is now part of a bigger city, its visits move to that city. Your number of cities can go down because places that were counted one by one are now one city.'),
      demo: CityChoices(
        changes: own.$1,
        provider: own.$2,
        isoOf: (key) => own.$2.getCityDetail(key)?.countryIsoA2,
      ),
      points: [
        tr('Before anything is final, you can look through every change.'),
        tr('Turn on Keep separate to keep a place as a city of its own.'),
        tr('When places are combined, some notes or photos may be deleted. Keep them separate if you want to be sure.'),
        tr('A place that left the list stays in your records if you have been there.'),
        tr('You can come back to this later from the Cities menu.'),
      ],
    ),
  ],
);
