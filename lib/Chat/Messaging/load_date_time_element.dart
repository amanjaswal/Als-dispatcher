import 'json_utils.dart';

class LoadDateTimeElement {
  final DateTime? start;
  final DateTime? end;

  const LoadDateTimeElement({this.start, this.end});

  factory LoadDateTimeElement.fromJson(Map<String, dynamic> json) =>
      LoadDateTimeElement(
        start: parseUtc(readKey(json, 'start')),
        end: parseUtc(readKey(json, 'end')),
      );

  Map<String, dynamic> toJson() => {
        if (start != null) 'start': start!.toUtc().toIso8601String(),
        if (end != null) 'end': end!.toUtc().toIso8601String(),
      };
}
