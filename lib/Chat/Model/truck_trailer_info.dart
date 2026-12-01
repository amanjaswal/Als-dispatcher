import '../Constants/json_utils.dart';

class TruckTrailerInfo {
  final String? truck;
  final List<String>? trailer;

  const TruckTrailerInfo({this.truck, this.trailer});

  factory TruckTrailerInfo.fromJson(Map<String, dynamic> json) {
    final t = readKey(json, 'trailer') as List?;
    return TruckTrailerInfo(
      truck: readKey(json, 'truck') as String?,
      trailer: t?.map((e) => e as String).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (truck != null) 'truck': truck,
        if (trailer != null) 'trailer': trailer,
      };
}
