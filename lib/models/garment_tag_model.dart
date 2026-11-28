class GarmentTagItem {
  final String id;
  final String? orderItemId;
  final String tagId;
  final String serviceCode;
  final String serviceName;
  final String itemName;
  final int pieceNumber;
  final int totalPieces;
  final String rackSlot;
  final bool isTagged;
  final DateTime? taggedAt;
  final DateTime? printedAt;

  const GarmentTagItem({
    required this.id,
    this.orderItemId,
    required this.tagId,
    required this.serviceCode,
    required this.serviceName,
    required this.itemName,
    required this.pieceNumber,
    required this.totalPieces,
    required this.rackSlot,
    required this.isTagged,
    this.taggedAt,
    this.printedAt,
  });

  factory GarmentTagItem.fromJson(Map<String, dynamic> json) {
    return GarmentTagItem(
      id: json['id']?.toString() ?? '',
      orderItemId: json['orderItemId']?.toString(),
      tagId: json['tagId']?.toString() ?? '',
      serviceCode: json['serviceCode']?.toString() ?? '',
      serviceName: json['serviceName']?.toString() ?? '',
      itemName: json['itemName']?.toString() ?? 'Garment',
      pieceNumber: (json['pieceNumber'] as num?)?.toInt() ?? 1,
      totalPieces: (json['totalPieces'] as num?)?.toInt() ?? 1,
      rackSlot: json['rackSlot']?.toString() ?? 'Rack A (Slot 01)',
      isTagged: json['isTagged'] == true,
      taggedAt: json['taggedAt'] != null
          ? DateTime.tryParse(json['taggedAt'].toString())
          : null,
      printedAt: json['printedAt'] != null
          ? DateTime.tryParse(json['printedAt'].toString())
          : null,
    );
  }
}

class ServiceTagSummary {
  final String serviceCode;
  final String serviceName;
  final int totalPieces;
  final int taggedCount;
  final String rackName;

  const ServiceTagSummary({
    required this.serviceCode,
    required this.serviceName,
    required this.totalPieces,
    required this.taggedCount,
    required this.rackName,
  });

  factory ServiceTagSummary.fromJson(Map<String, dynamic> json) {
    return ServiceTagSummary(
      serviceCode: json['serviceCode']?.toString() ?? '',
      serviceName: json['serviceName']?.toString() ?? '',
      totalPieces: (json['totalPieces'] as num?)?.toInt() ?? 0,
      taggedCount: (json['taggedCount'] as num?)?.toInt() ?? 0,
      rackName: json['rackName']?.toString() ?? 'Rack A',
    );
  }
}

class OrderTaggingState {
  final String orderId;
  final String orderNumber;
  final String displayOrderId;
  final String customerName;
  final int totalPieces;
  final int taggedCount;
  final bool allTagged;
  final List<ServiceTagSummary> services;
  final List<GarmentTagItem> tags;

  const OrderTaggingState({
    required this.orderId,
    required this.orderNumber,
    required this.displayOrderId,
    required this.customerName,
    required this.totalPieces,
    required this.taggedCount,
    required this.allTagged,
    required this.services,
    required this.tags,
  });

  factory OrderTaggingState.fromJson(Map<String, dynamic> json) {
    final rawServices = (json['services'] as List?) ?? [];
    final rawTags = (json['tags'] as List?) ?? [];
    return OrderTaggingState(
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '0000',
      displayOrderId: json['displayOrderId']?.toString() ?? '#YD-0000',
      customerName: json['customerName']?.toString() ?? 'Customer',
      totalPieces: (json['totalPieces'] as num?)?.toInt() ?? rawTags.length,
      taggedCount: (json['taggedCount'] as num?)?.toInt() ?? 0,
      allTagged: json['allTagged'] == true,
      services: rawServices
          .whereType<Map<String, dynamic>>()
          .map(ServiceTagSummary.fromJson)
          .toList(),
      tags: rawTags
          .whereType<Map<String, dynamic>>()
          .map(GarmentTagItem.fromJson)
          .toList(),
    );
  }
}
