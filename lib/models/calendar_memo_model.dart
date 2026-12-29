// lib/models/calendar_memo_model.dart

import 'package:flutter/foundation.dart';

/// A note or an event of the user's own.
@immutable
class CalendarMemoModel {
  final String id;
  final String date; // 'yyyy-MM-dd' 형식
  final String? title;
  final String content;

  /// The first photo. Versions before photos came in numbers know only this.
  final String? imageUrl;

  /// The other photos.
  final List<String> photos;

  /// Last day, 'yyyy-MM-dd', of something that lasts days.
  final String? endDate;

  /// '19:30'
  final String? time;
  final String? emoji, place;
  final int? color;

  /// Id of the label.
  final String? tag;

  /// Comes back every year.
  final bool yearly;

  /// Counted down to on top of the calendar.
  final bool countdown;

  const CalendarMemoModel({
    required this.id,
    required this.date,
    this.title,
    required this.content,
    this.imageUrl,
    this.photos = const [],
    this.endDate,
    this.time,
    this.emoji,
    this.place,
    this.color,
    this.tag,
    this.yearly = false,
    this.countdown = false,
  });

  List<String> get allPhotos => [?imageUrl, ...photos];

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date,
      'title': title,
      'content': content,
      'imageUrl': imageUrl,
      if (photos.isNotEmpty) 'photos': photos,
      if (endDate != null) 'endDate': endDate,
      if (time != null) 'time': time,
      if (emoji != null) 'emoji': emoji,
      if (place != null) 'place': place,
      if (color != null) 'color': color,
      if (tag != null) 'tag': tag,
      if (yearly) 'yearly': true,
      if (countdown) 'countdown': true,
    };
  }

  factory CalendarMemoModel.fromJson(Map<String, dynamic> json) {
    return CalendarMemoModel(
      id: json['id'] as String,
      date: json['date'] as String,
      title: json['title'] as String?,
      content: json['content'] as String,
      imageUrl: json['imageUrl'] as String?,
      photos: [...?(json['photos'] as List?)?.whereType<String>()],
      endDate: json['endDate'] as String?,
      time: json['time'] as String?,
      emoji: json['emoji'] as String?,
      place: json['place'] as String?,
      color: json['color'] as int?,
      tag: json['tag'] as String?,
      yearly: json['yearly'] == true,
      countdown: json['countdown'] == true,
    );
  }

  /// The same note with other photos.
  CalendarMemoModel withPhotos(List<String> all) => CalendarMemoModel(
    id: id,
    date: date,
    title: title,
    content: content,
    imageUrl: all.firstOrNull,
    photos: all.skip(1).toList(),
    endDate: endDate,
    time: time,
    emoji: emoji,
    place: place,
    color: color,
    tag: tag,
    yearly: yearly,
    countdown: countdown,
  );

  @override
  String toString() {
    return 'CalendarMemoModel(id: $id, date: $date, title: $title, content: $content, imageUrl: $imageUrl)';
  }
}
