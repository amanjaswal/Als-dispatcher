class RecentTripModel {
  final int loadId;
  final String loadNumber;
  final int tripId;
  final String tripNumber;

  RecentTripModel({
    required this.loadId,
    required this.loadNumber,
    required this.tripId,
    required this.tripNumber,
  });

  factory RecentTripModel.fromJson(Map<String, dynamic> json) {
    return RecentTripModel(
      loadId: json['LoadID'] ?? 0,
      loadNumber: json['LoadNumber'] ?? '',
      tripId: json['TripID'] ?? 0,
      tripNumber: json['TripNumber'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'LoadID': loadId,
      'LoadNumber': loadNumber,
      'TripID': tripId,
      'TripNumber': tripNumber,
    };
  }
}
