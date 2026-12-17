enum DeliveryStage {
  accepted,
  pickedUp,
  outForDrop,
  delivered,
}

class LaundryItem {
  final String id;
  final String category;
  final double quantity;
  final double rate;
  final String unit;
  final String? imagePath;
  final String title;

  LaundryItem({
    required this.id,
    required this.category,
    required this.quantity,
    required this.rate,
    this.unit = 'kg',
    this.imagePath,
    required this.title,
  });

  // Backwards compatibility helpers
  double get weight => quantity;
  double get ratePerKg => rate;
  double get totalPrice => quantity * rate;
}

class OrderFlowState {
  String orderId;
  String? rawOrderId;
  String customerName;
  String customerAddress;
  String deliveryAddress;
  String customerInitials;
  String customerPhone;
  double customerRating;
  String customerAvatarUrl;
  String estimatedLoad;
  String travelDistance;
  String estimatedTime;
  String payout;
  double estimatedPrice;
  String vendorName;
  double vendorRating;
  String vendorTag;
  String vendorAddress;
  String vendorPhone;
  String itemsQuantityText;
  DeliveryStage stage;
  List<LaundryItem> items;
  String customerOtp;
  String vendorOtp;
  String dropoffTime;
  double? pickupLatitude;
  double? pickupLongitude;
  double? vendorLatitude;
  double? vendorLongitude;
  String rawStatus;
  String myLeg;
  String paymentMethod;
  String paymentStatus;
  bool codCashCollected;
  List<String> pickupPhotos;
  double? estimatedWeightKg;
  double? actualWeightKg;
  DateTime? weightConfirmedAt;
  List<Map<String, dynamic>> categoryWeights;
  List<Map<String, dynamic>> orderItemsRaw;

  bool get isDeliveryLeg => myLeg == 'DELIVERY';

  OrderFlowState({
    this.orderId = '#YD-90823',
    this.rawOrderId,
    this.customerName = 'Rahul Sharma',
    this.customerAddress = 'B-402, Shanti Vihar, Sector 45',
    this.deliveryAddress = 'Yes Dhobi Hub, Sector 44 Branch',
    this.customerInitials = 'RS',
    this.customerPhone = '+91 98765 43210',
    this.customerRating = 4.9,
    this.customerAvatarUrl = '',
    this.estimatedLoad = '12-15 Items (Approx. 4kg)',
    this.travelDistance = '2.8 km total',
    this.estimatedTime = '15-20 Mins',
    this.payout = '₹65.00',
    this.estimatedPrice = 450.0,
    this.vendorName = 'Star Bright Laundry',
    this.vendorRating = 4.9,
    this.vendorTag = 'Professional Partner',
    this.vendorAddress = 'Shop No. 12, Sector 15, HSR Layout, Bengaluru',
    this.vendorPhone = '+91 91234 56789',
    this.itemsQuantityText = '12-15 items (Wash & Fold)',
    this.stage = DeliveryStage.accepted,
    List<LaundryItem>? items,
    this.customerOtp = '5812',
    this.vendorOtp = '5812',
    this.dropoffTime = '10:45 AM',
    // Never default these. They used to sit at Koramangala and HSR Layout in
    // Bangalore, and fromApiJson never set the pickup pair at all, so every
    // order a Hyderabad rider opened navigated to Bangalore.
    this.pickupLatitude,
    this.pickupLongitude,
    this.vendorLatitude,
    this.vendorLongitude,
    this.rawStatus = 'ASSIGNED',
    this.myLeg = 'PICKUP',
    this.paymentMethod = 'COD',
    this.paymentStatus = 'PENDING',
    this.codCashCollected = false,
    this.pickupPhotos = const [],
    this.estimatedWeightKg,
    this.actualWeightKg,
    this.weightConfirmedAt,
    this.categoryWeights = const [],
    this.orderItemsRaw = const [],
  }) : items = items ?? [];

  factory OrderFlowState.fromApiJson(Map<String, dynamic> json) {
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

    final address = json['address'] as Map<String, dynamic>?;
    final custAddr = address != null
        ? [address['line'], address['line1'], address['line2'], address['city']]
            .where((s) => s != null && s.toString().isNotEmpty)
            .join(', ')
        : 'Customer Address';
    final pLat = (address?['lat'] as num?)?.toDouble();
    final pLng = (address?['lng'] as num?)?.toDouble();

    final vendor = json['vendor'] as Map<String, dynamic>?;
    final vName = vendor?['name']?.toString() ?? vendor?['shopName']?.toString() ?? 'Star Bright Laundry';
    final vAddr = vendor?['address']?.toString() ?? vendor?['shopAddress']?.toString() ?? 'Partner Shop Address';
    final vPhone = vendor?['phone']?.toString() ?? '+91 91234 56789';
    final vRating = (vendor?['rating'] as num?)?.toDouble() ?? 4.9;
    final vLat = (vendor?['lat'] as num?)?.toDouble() ?? (vendor?['latitude'] as num?)?.toDouble();
    final vLng = (vendor?['lng'] as num?)?.toDouble() ?? (vendor?['longitude'] as num?)?.toDouble();

    final itemsList = (json['items'] is List) ? (json['items'] as List) : [];
    final count = itemsList.fold<int>(0, (sum, it) => sum + ((it['quantity'] as num?)?.toInt() ?? 1));
    final sSummary = json['serviceSummary']?.toString() ??
        (itemsList.isNotEmpty
            ? (itemsList[0]['serviceName']?.toString() ??
                itemsList[0]['service']?.toString() ??
                'Wash & Care')
            : 'Wash & Care');

    final status = (json['status']?.toString() ?? 'ASSIGNED').toUpperCase();
    final myLegs = json['myLegs'] as Map<String, dynamic>?;
    final String leg;
    final explicitLeg = json['myLeg']?.toString().toUpperCase();
    if (explicitLeg == 'PICKUP' || explicitLeg == 'DELIVERY') {
      leg = explicitLeg!;
    } else if (myLegs != null) {
      final hasDelivery = myLegs['delivery'] == true;
      final hasPickup = myLegs['pickup'] == true;
      if (hasDelivery && (!hasPickup || ['READY', 'OUT_FOR_DELIVERY', 'DELIVERED'].contains(status))) {
        leg = 'DELIVERY';
      } else {
        leg = 'PICKUP';
      }
    } else {
      leg = ['READY', 'OUT_FOR_DELIVERY', 'DELIVERED'].contains(status) ? 'DELIVERY' : 'PICKUP';
    }

    DeliveryStage st = DeliveryStage.accepted;
    if (leg == 'DELIVERY') {
      if (status == 'OUT_FOR_DELIVERY') {
        st = DeliveryStage.outForDrop;
      } else if (status == 'DELIVERED') {
        st = DeliveryStage.delivered;
      } else {
        st = DeliveryStage.accepted;
      }
    } else {
      if (status == 'PICKED_UP' || status == 'IN_LAUNDRY') {
        st = DeliveryStage.pickedUp;
      } else if (status == 'READY' || status == 'OUT_FOR_DELIVERY') {
        st = DeliveryStage.outForDrop;
      } else if (status == 'DELIVERED') {
        st = DeliveryStage.delivered;
      }
    }

    final total = json['amount'] ??
        json['pricing']?['total'] ??
        json['finalAmount'] ??
        json['totalAmount'] ??
        json['total'] ??
        0;

    final mine = json['myPayout'];
    double payoutAmt = 0;
    if (mine is num) {
      payoutAmt = mine.toDouble();
    } else {
      final payoutRaw = json['payout'];
      if (payoutRaw is num) {
        payoutAmt = payoutRaw.toDouble();
      } else if (payoutRaw is Map) {
        final pickup = (payoutRaw['pickup'] as num?)?.toDouble() ?? 0;
        final delivery = (payoutRaw['delivery'] as num?)?.toDouble() ?? 0;
        payoutAmt = leg == 'PICKUP' ? pickup : delivery;
      }
    }
    final payoutStr = payoutAmt > 0 ? '₹${payoutAmt.toStringAsFixed(2)}' : '₹65.00';

    final photosRaw = (json['pickupPhotos'] is List)
        ? (json['pickupPhotos'] as List).map((e) => e.toString()).where((u) => u.isNotEmpty).toList()
        : <String>[];
    final catWeightsRaw = (json['categoryWeights'] is List)
        ? (json['categoryWeights'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final rawItemsCopy = itemsList.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final payMethod = json['paymentMethod']?.toString().toUpperCase() ?? 'COD';
    final payStatus = json['paymentStatus']?.toString().toUpperCase() ?? 'PENDING';
    final confirmedAtStr = json['weightConfirmedAt']?.toString();

    return OrderFlowState(
      orderId: orderNum,
      rawOrderId: rawId.isNotEmpty ? rawId : (rawNum.isNotEmpty ? rawNum : null),
      customerName: custName,
      customerAddress: custAddr,
      deliveryAddress: leg == 'DELIVERY' ? custAddr : vAddr,
      customerPhone: custPhone,
      customerInitials: custName.isNotEmpty ? custName.split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase() : 'C',
      estimatedLoad: '$count Items ($sSummary)',
      vendorName: vName,
      vendorAddress: vAddr,
      vendorPhone: vPhone,
      vendorRating: vRating,
      pickupLatitude: pLat,
      pickupLongitude: pLng,
      vendorLatitude: vLat,
      vendorLongitude: vLng,
      payout: payoutStr,
      estimatedPrice: (total as num).toDouble(),
      stage: st,
      customerOtp: json['customerPickupOtp']?.toString() ?? json['customerDeliveryOtp']?.toString() ?? '1234',
      vendorOtp: json['vendorDropOtp']?.toString() ?? json['vendorHandoverOtp']?.toString() ?? '1234',
      rawStatus: status,
      myLeg: leg,
      paymentMethod: payMethod,
      paymentStatus: payStatus,
      codCashCollected: json['codCashCollected'] == true || payStatus == 'PAID',
      pickupPhotos: photosRaw,
      estimatedWeightKg: (json['estimatedWeightKg'] as num?)?.toDouble(),
      actualWeightKg: (json['actualWeightKg'] as num?)?.toDouble(),
      weightConfirmedAt: confirmedAtStr != null ? DateTime.tryParse(confirmedAtStr) : null,
      categoryWeights: catWeightsRaw,
      orderItemsRaw: rawItemsCopy,
    );
  }

  double get totalWeight =>
      items.where((item) => item.unit == 'kg').fold(0.0, (sum, item) => sum + item.quantity);

  double get totalPrice =>
      items.fold(0.0, (sum, item) => sum + item.totalPrice);

  double get totalActualPrice => totalPrice;

  double get washAndFoldTotal => items
      .where((item) => item.category == 'Wash & Fold')
      .fold(0.0, (sum, item) => sum + item.totalPrice);

  double get shoesTotal => items
      .where((item) => item.category == 'Shoes')
      .fold(0.0, (sum, item) => sum + item.totalPrice);

  double get dryCleanTotal => items
      .where((item) => item.category == 'Dry Clean')
      .fold(0.0, (sum, item) => sum + item.totalPrice);
}
