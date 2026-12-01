import 'dart:convert';

class LoadCardModel {
  String? kind;
  int? tripId;
  int? fleetId;
  String? tripNumber;
  String? loadNumber;
  String? driverName;
  dynamic secondDriverName;
  String? startLocation;
  String? endLocation;
  String? truck;
  String? trailer;
  List<Stop>? stops;

  LoadCardModel({
    this.kind,
    this.tripId,
    this.fleetId,
    this.tripNumber,
    this.loadNumber,
    this.driverName,
    this.secondDriverName,
    this.startLocation,
    this.endLocation,
    this.truck,
    this.trailer,
    this.stops,
  });

  factory LoadCardModel.fromJson(Map<String, dynamic> json) => LoadCardModel(
    kind: json["kind"]?.toString(),
    tripId: int.tryParse('${json["tripId"] ?? ''}'),
    fleetId: int.tryParse('${json["fleetId"] ?? ''}'),
    tripNumber: json["tripNumber"]?.toString(),
    loadNumber: json["loadNumber"]?.toString(),
    driverName: json["driverName"]?.toString(),
    secondDriverName: json["secondDriverName"],
    startLocation: json["startLocation"]?.toString(),
    endLocation: json["endLocation"]?.toString(),
    truck: json["truck"]?.toString(),
    trailer: json["trailer"]?.toString(),
    stops: json["stops"] == null
        ? []
        : List<Stop>.from((json["stops"] as List).map((x) => Stop.fromJson(x))),
  );

  Map<String, dynamic> toJson() => {
    "kind": kind,
    "tripId": tripId,
    "fleetId": fleetId,
    "tripNumber": tripNumber,
    "loadNumber": loadNumber,
    "driverName": driverName,
    "secondDriverName": secondDriverName,
    "startLocation": startLocation,
    "endLocation": endLocation,
    "truck": truck,
    "trailer": trailer,
    "stops": stops == null
        ? []
        : List<dynamic>.from(stops!.map((x) => x.toJson())),
  };
}

class Stop {
  String? name;
  String? address;
  String? scheduleDate;
  String? date;
  dynamic time;
  List<Load>? loads;

  Stop({
    this.name,
    this.address,
    this.scheduleDate,
    this.date,
    this.time,
    this.loads,
  });

  factory Stop.fromJson(Map<String, dynamic> json) => Stop(
    name: json["name"],
    address: json["address"],
    scheduleDate: json["scheduleDate"],
    date: json["date"],
    time: json["time"],
    loads: json["loads"] == null
        ? []
        : List<Load>.from(json["loads"]!.map((x) => Load.fromJson(x))),
  );

  Map<String, dynamic> toJson() => {
    "name": name,
    "address": address,
    "scheduleDate": scheduleDate,
    "date": date,
    "time": time,
    "loads": loads == null
        ? []
        : List<dynamic>.from(loads!.map((x) => x.toJson())),
  };
}

class Load {
  String? loadNumber;
  String? loadId;
  dynamic type;

  Load({this.loadNumber, this.loadId, this.type});

  factory Load.fromJson(Map<String, dynamic> json) => Load(
    loadNumber: json["loadNumber"]?.toString(),
    loadId: json["loadId"]?.toString(),
    type: json["type"],
  );

  Map<String, dynamic> toJson() => {
    "loadNumber": loadNumber,
    "loadId": loadId,
    "type": type,
  };
}
