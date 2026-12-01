import 'json_utils.dart';

class LoadElement {
  final int loadId;
  final String? loadNumber;

  const LoadElement({required this.loadId, this.loadNumber});

  factory LoadElement.fromJson(Map<String, dynamic> json) => LoadElement(
        loadId: (readKey(json, 'loadid') as num?)?.toInt() ?? 0,
        loadNumber: readKey(json, 'loadNumber') as String?,
      );

  Map<String, dynamic> toJson() => {
        'loadid': loadId,
        if (loadNumber != null) 'loadNumber': loadNumber,
      };
}
