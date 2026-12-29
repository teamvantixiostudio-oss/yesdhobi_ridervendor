class VendorOrderModel {
  final String orderId;
  final String? rawId;
  final String customerName;
  final String customerPhone;
  final String customerInitials;
  final String serviceType;
  final int itemCount;
  final String itemsDescription;
  final String pickupPointName;
  final String pickupAddress;
  final String dropoffPointName;
  final String dropoffAddress;
  final String distanceText;
  final String estimatedTimeText;
  final String estimatedWeightText;
  bool isPackaged;
  bool isRiderBooked;
  bool isCompleted;
  String? assignedRiderName;
  String deliveryOption; // 'Standard' or 'Express'
  String? riderNotes;
  String pickupOtp;
  String dropoffOtp;
  String handoverOtp;
  String status;
  final List<Map<String, dynamic>> itemsList;
  final double totalAmount;
  final int remainingSeconds;
  final List<String> pickupPhotos;
  String vendorVerificationStatus;
  final double? actualWeightKg;
  final double? estimatedWeightKg;
  final List<Map<String, dynamic>> categoryWeights;

  VendorOrderModel({
    required this.orderId,
    this.rawId,
    required this.customerName,
    required this.customerPhone,
    String? customerInitials,
    this.serviceType = 'Premium Wash & Iron',
    this.itemCount = 6,
    this.itemsDescription = '6 Items • Premium Wash & Iron',
    this.pickupPointName = 'Yes Dhobi Partner Shop',
    this.pickupAddress = 'Shop Address',
    this.dropoffPointName = 'Customer Address',
    this.dropoffAddress = 'Customer Delivery Address',
    this.distanceText = '4.2 km',
    this.estimatedTimeText = '~15 min',
    this.estimatedWeightText = '~3.5 kg',
    this.isPackaged = false,
    this.isRiderBooked = false,
    this.isCompleted = false,
    this.assignedRiderName,
    this.deliveryOption = 'Standard',
    this.riderNotes,
    // Never a plausible-looking stand-in: every OTP display falls back to
    // this field, so a made-up code here is read out to the rider and the
    // handoff is rejected with "Incorrect vendor OTP".
    this.pickupOtp = '----',
    this.dropoffOtp = '',
    this.handoverOtp = '',
    this.status = 'IN_LAUNDRY',
    this.itemsList = const [],
    this.totalAmount = 0.0,
    this.remainingSeconds = 30,
    this.pickupPhotos = const [],
    this.vendorVerificationStatus = 'PENDING',
    this.actualWeightKg,
    this.estimatedWeightKg,
    this.categoryWeights = const [],
  }) : customerInitials = customerInitials ??
            (customerName.isNotEmpty
                ? customerName
                    .split(' ')
                    .where((e) => e.isNotEmpty)
                    .map((e) => e[0])
                    .take(2)
                    .join()
                    .toUpperCase()
                : 'C');

  factory VendorOrderModel.fromApiJson(Map<String, dynamic> json) {
    final rawId = json['id']?.toString() ?? '';
    final rawNum = json['orderNumber']?.toString() ?? '';
    final orderNum = rawNum.isNotEmpty
        ? (rawNum.startsWith('#') ? rawNum : (rawNum.startsWith('YD-') ? '#$rawNum' : '#YD-$rawNum'))
        : (rawId.isNotEmpty ? '#YD-${rawId.length > 8 ? rawId.substring(0, 8) : rawId}' : '#YD-10001');
    final customer = json['customer'] as Map<String, dynamic>?;
    final custUser = customer?['user'] as Map<String, dynamic>?;
    final custName = customer?['name']?.toString() ??
        custUser?['name']?.toString() ??
        json['customerName']?.toString() ??
        'Customer';
    final custPhone = customer?['phone']?.toString() ??
        custUser?['phone']?.toString() ??
        json['customerPhone']?.toString() ??
        '';

    final items = (json['items'] is List) ? (json['items'] as List) : [];
    final count = items.fold<int>(0, (sum, it) => sum + ((it['quantity'] as num?)?.toInt() ?? 1));
    final sSummary = json['serviceSummary']?.toString() ??
        (items.isNotEmpty
            ? (items[0]['serviceName']?.toString() ??
                items[0]['service']?.toString() ??
                'Laundry Care')
            : 'Laundry Care');

    final status = (json['status']?.toString() ?? 'IN_LAUNDRY').toUpperCase();
    final bool isPackaged = status == 'READY' || status == 'OUT_FOR_DELIVERY' || status == 'DELIVERED';
    final bool isRiderBooked = json['deliveryRiderId'] != null || json['deliveryRider'] != null || status == 'OUT_FOR_DELIVERY' || status == 'DELIVERED';
    final bool isCompleted = status == 'DELIVERED';

    String? extractRiderName(dynamic raw) {
      if (raw is! Map) return null;
      final user = raw['user'];
      if (user is Map && user['name'] != null && user['name'].toString().trim().isNotEmpty) {
        return user['name'].toString().trim();
      }
      if (raw['name'] != null && raw['name'].toString().trim().isNotEmpty) {
        return raw['name'].toString().trim();
      }
      return null;
    }

    final pickupRiderName = extractRiderName(json['pickupRider']);
    final deliveryRiderName = extractRiderName(json['deliveryRider']);
    final activeRiderName = extractRiderName(json['rider']);
    final bool isDeliveryLeg = status == 'READY' || status == 'OUT_FOR_DELIVERY' || status == 'DELIVERED';
    final riderName = isDeliveryLeg
        ? (deliveryRiderName ?? activeRiderName)
        : (pickupRiderName ?? activeRiderName ?? deliveryRiderName);

    final address = json['address'] as Map<String, dynamic>?;
    final dropAddr = address != null
        ? [address['line'], address['line1'], address['line2'], address['city']]
            .where((s) => s != null && s.toString().isNotEmpty)
            .join(', ')
        : 'Customer Delivery Address';

    final dropOtp = json['otps']?['riderDrop']?.toString() ??
                    json['vendorDropOtp']?.toString() ??
                    '';
    final handOtp = json['otps']?['riderHandover']?.toString() ??
                    json['vendorHandoverOtp']?.toString() ??
                    '';

    final isHandoverStage = isPackaged || isRiderBooked || status == 'READY' || status == 'OUT_FOR_DELIVERY';
    final activeOtp = isHandoverStage
        ? (handOtp.isNotEmpty ? handOtp : dropOtp)
        : (dropOtp.isNotEmpty ? dropOtp : handOtp);

    final rawAmount = json['pricing']?['total'] ?? json['total'] ?? json['amount'] ?? json['payout'] ?? 0;
    final parsedAmount = (rawAmount is num) ? rawAmount.toDouble() : double.tryParse(rawAmount.toString()) ?? 0.0;
    final remSecs = (json['offer']?['remainingSeconds'] as num?)?.toInt() ??
        (json['remainingSeconds'] as num?)?.toInt() ??
        50;
    final photos = (json['pickupPhotos'] is List)
        ? (json['pickupPhotos'] as List).map((e) => e.toString()).where((u) => u.isNotEmpty).toList()
        : <String>[];
    final catWeights = (json['categoryWeights'] is List)
        ? (json['categoryWeights'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    return VendorOrderModel(
      orderId: orderNum,
      rawId: rawId,
      customerName: custName,
      customerPhone: custPhone,
      serviceType: sSummary,
      itemCount: count > 0 ? count : 1,
      itemsDescription: '$count Items • $sSummary',
      pickupAddress: json['vendor']?['address']?.toString() ??
          json['vendor']?['shopAddress']?.toString() ??
          'Shop Address',
      dropoffAddress: dropAddr,
      isPackaged: isPackaged,
      isRiderBooked: isRiderBooked,
      isCompleted: isCompleted,
      assignedRiderName: riderName,
      dropoffOtp: dropOtp,
      handoverOtp: handOtp,
      pickupOtp: activeOtp.isNotEmpty ? activeOtp : '----',
      status: status,
      itemsList: items.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      totalAmount: parsedAmount,
      remainingSeconds: remSecs,
      pickupPhotos: photos,
      vendorVerificationStatus: json['vendorVerificationStatus']?.toString().toUpperCase() ?? 'PENDING',
      actualWeightKg: (json['actualWeightKg'] as num?)?.toDouble(),
      estimatedWeightKg: (json['estimatedWeightKg'] as num?)?.toDouble(),
      categoryWeights: catWeights,
    );
  }
}
