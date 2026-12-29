import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_style.dart';

class TripChoice<T> {
  const TripChoice(this.value, this.title, {this.subtitle, this.leading});

  final T value;
  final String title;
  final String? subtitle;
  final Widget? leading;
}

/// A sheet to search and pick one thing. With [custom] the words as typed can
/// be used, too.
Future<T?> showTripSearch<T>(
  BuildContext context, {
  required String hint,
  required List<TripChoice<T>> Function(String query) find,
  T Function(String text)? custom,
  String initial = '',
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (_) => _Search<T>(hint: hint, find: find, custom: custom, initial: initial),
);

class _Search<T> extends StatefulWidget {
  const _Search({required this.hint, required this.find, required this.custom, required this.initial});

  final String hint, initial;
  final List<TripChoice<T>> Function(String query) find;
  final T Function(String text)? custom;

  @override
  State<_Search<T>> createState() => _SearchState<T>();
}

class _SearchState<T> extends State<_Search<T>> {
  late final _query = TextEditingController(text: widget.initial);
  late var _found = widget.find(widget.initial);
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _found = widget.find(text.trim()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final typed = _query.text.trim();
    final custom = typed.isEmpty ? null : widget.custom;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .86,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            const TripHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: TextField(
                controller: _query,
                autofocus: true,
                onChanged: _typed,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: TripText.body.copyWith(color: tripMuted),
                  prefixIcon: const Icon(Icons.search_rounded, color: tripMuted),
                  filled: true,
                  fillColor: tripPaper,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(12, 4, 12, 20 + MediaQuery.viewInsetsOf(context).bottom),
                children: [
                  for (final c in _found)
                    ListTile(
                      onTap: () => Navigator.of(context).pop(c.value),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      leading: c.leading,
                      title: Text(c.title, style: TripText.title.copyWith(fontSize: 16.5)),
                      subtitle: c.subtitle == null ? null : Text(c.subtitle!, style: TripText.label.copyWith(fontSize: 13)),
                    ),
                  if (custom != null)
                    ListTile(
                      onTap: () => Navigator.of(context).pop(custom(typed)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      leading: const Icon(Icons.edit_outlined, color: tripAccent),
                      title: Text(typed, style: TripText.title.copyWith(fontSize: 16.5)),
                      subtitle: Text(tr('Use what I typed'), style: TripText.label.copyWith(fontSize: 13)),
                    ),
                  if (_found.isEmpty && custom == null && typed.isNotEmpty)
                    Padding(padding: const EdgeInsets.all(16), child: Text(tr('No results found'), style: TripText.meta)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
