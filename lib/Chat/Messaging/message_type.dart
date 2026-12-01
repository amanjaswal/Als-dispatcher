enum MessageType {
  normalMessage(0), // Normal chat message
  mediaMessage(1), // Media message
  mediaMessageWithTripLoad(2), // Media message with Trip/Load
  normalMessageWithTripLoad(3), // Normal message with Trip/Load
  tripCreation(4); // Trip creation pre-defined message

  final int value;
  const MessageType(this.value);

  static MessageType fromValue(dynamic v) {
    if (v is int) {
      return MessageType.values.firstWhere(
        (e) => e.value == v,
        orElse: () => MessageType.normalMessage,
      );
    }
    if (v is String) {
      final asInt = int.tryParse(v);
      if (asInt != null) return fromValue(asInt);
      return MessageType.values.firstWhere(
        (e) => e.name.toLowerCase() == v.toLowerCase(),
        orElse: () => MessageType.normalMessage,
      );
    }
    return MessageType.normalMessage;
  }

  int toJson() => value;
}
