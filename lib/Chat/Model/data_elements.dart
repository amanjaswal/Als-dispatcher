import '../Messaging/json_utils.dart';
import '../Messaging/load_element.dart';
import '../Messaging/load_date_time_element.dart';
import '../Messaging/location.dart';
import '../Messaging/truck_trailer_info.dart';

class DataElements {
  final String? Message;
  final String? thumbnail;
  final String? mediaId;
  final String? mediaType;
  final String? tripNumber;
  final String? tripId;
  final LoadElement? load;
  final Location? startLocation;
  final Location? endLocation;
  final LoadDateTimeElement? pickUp;
  final LoadDateTimeElement? delivery;
  final TruckTrailerInfo? truckTrailerInfo;
  final String? messageType;
  final String? senderName;

  const DataElements({
    this.Message,
    this.thumbnail,
    this.mediaId,
    this.mediaType,
    this.tripNumber,
    this.tripId,
    this.load,
    this.startLocation,
    this.endLocation,
    this.pickUp,
    this.delivery,
    this.truckTrailerInfo,
    this.messageType,
    this.senderName,
  });

  factory DataElements.fromJson(Map<String, dynamic> json) {
    final load = asMap(readKey(json, 'load'));
    final start = asMap(readKey(json, 'startLocation'));
    final end = asMap(readKey(json, 'endLocation'));
    final pick = asMap(readKey(json, 'pickUp'));
    final deliv = asMap(readKey(json, 'delivery'));
    final truck = asMap(readKey(json, 'trucktrailerInfo'));

    return DataElements(
      Message: readKey(json, 'Message') as String?,
      thumbnail: readKey(json, 'thumbnail') as String?,
      mediaId:
          readKey(json, 'mediaID') as String? ??
          readKey(json, 'mediaId') as String?,
      mediaType: readKey(json, 'mediaType') as String?,
      tripNumber: readKey(json, 'tripNumber') as String?,
      tripId:
          readKey(json, 'tripID') as String? ??
          readKey(json, 'tripId') as String?,
      load: load == null ? null : LoadElement.fromJson(load),
      startLocation: start == null ? null : Location.fromJson(start),
      endLocation: end == null ? null : Location.fromJson(end),
      pickUp: pick == null ? null : LoadDateTimeElement.fromJson(pick),
      delivery: deliv == null ? null : LoadDateTimeElement.fromJson(deliv),
      truckTrailerInfo: truck == null ? null : TruckTrailerInfo.fromJson(truck),
      messageType: readKey(json, 'MessageType') as String?,
      senderName: readKey(json, 'SenderName') as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    if (Message != null) 'Message': Message,
    if (thumbnail != null) 'thumbnail': thumbnail,
    if (mediaId != null) 'mediaID': mediaId,
    if (mediaType != null) 'mediaType': mediaType,
    if (tripNumber != null) 'tripNumber': tripNumber,
    if (tripId != null) 'tripID': tripId,
    if (load != null) 'load': load!.toJson(),
    if (startLocation != null) 'startLocation': startLocation!.toJson(),
    if (endLocation != null) 'endLocation': endLocation!.toJson(),
    if (pickUp != null) 'pickUp': pickUp!.toJson(),
    if (delivery != null) 'delivery': delivery!.toJson(),
    if (truckTrailerInfo != null)
      'trucktrailerInfo': truckTrailerInfo!.toJson(),
    if (messageType != null) 'MessageType': messageType,
    if (senderName != null) 'SenderName': senderName,
  };
}
