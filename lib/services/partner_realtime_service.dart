import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:yesdhobi_ridervendor/models/pickup_request_notification_model.dart';
import 'package:yesdhobi_ridervendor/models/vendor_order_model.dart';
import 'package:yesdhobi_ridervendor/services/api_client.dart';
import 'package:yesdhobi_ridervendor/services/rider_notification_service.dart';
import 'package:yesdhobi_ridervendor/services/vendor_notification_service.dart';
import 'package:yesdhobi_ridervendor/services/vendor_order_service.dart';

/// Persistent Socket.IO client for both Rider and Vendor portals.
///
/// Delivers dispatch offers, expirations, cancellations, and order status
/// updates in sub-second real time instead of waiting for the next poll cycle.
class PartnerRealtimeService {
  PartnerRealtimeService._internal();
  static final PartnerRealtimeService instance =
      PartnerRealtimeService._internal();

  io.Socket? _socket;
  String? _connectedToken;
  bool _isConnected = false;
  final ValueNotifier<int> riderOrderUpdateNotifier = ValueNotifier<int>(0);

  bool get isConnected => _isConnected;

  void connect() {
    final token = ApiClient.instance.accessToken;
    if (token == null || token.isEmpty) return;
    if (_socket != null && _connectedToken == token) {
      if (!_socket!.connected) {
        _socket!.connect();
      }
      return;
    }

    disconnect();
    _connectedToken = token;

    final socket = io.io(
      ApiClient.instance.socketBaseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setPath('/socket.io')
          .setAuth({'token': token})
          .enableAutoConnect()
          .enableReconnection()
          .setReconnectionDelay(500)
          .setReconnectionDelayMax(3000)
          .build(),
    );

    socket.onConnect((_) {
      _isConnected = true;
      debugPrint('PartnerRealtimeService connected (${ApiClient.instance.activeRole})');
    });

    socket.onDisconnect((_) {
      _isConnected = false;
    });

    socket.onConnectError((err) {
      _isConnected = false;
      debugPrint('PartnerRealtimeService connect error: $err');
    });

    // ---- Leg 1 & Delivery: Rider real-time offer events ----
    socket.on('pickup_request:new', (data) {
      if (data is Map) {
        final model = PickupRequestNotificationModel.fromApiJson(
          Map<String, dynamic>.from(data),
        );
        RiderNotificationService.instance.triggerIncomingPickup(model);
      }
    });

    socket.on('pickup_request:expired', (data) {
      if (data is Map && data['requestId'] != null) {
        RiderNotificationService.instance.dismissIncomingByRequestId(
          data['requestId'].toString(),
        );
      }
    });

    socket.on('pickup_request:closed', (data) {
      if (data is Map && data['requestId'] != null) {
        RiderNotificationService.instance.dismissIncomingByRequestId(
          data['requestId'].toString(),
        );
      }
    });

    // ---- Leg 2: Vendor real-time offer events ----
    socket.on('vendor_request:new', (data) {
      if (data is Map) {
        final order = VendorOrderModel.fromApiJson(
          Map<String, dynamic>.from(data),
        );
        VendorOrderService.instance.handleRealtimeVendorOffer(order);
      }
    });

    socket.on('vendor_request:expired', (data) {
      if (data is Map && data['orderId'] != null) {
        VendorNotificationService.instance.dismissIncomingByOrderId(
          data['orderId'].toString(),
        );
      }
    });

    socket.on('vendor_request:closed', (data) {
      if (data is Map && data['orderId'] != null) {
        VendorNotificationService.instance.dismissIncomingByOrderId(
          data['orderId'].toString(),
        );
      }
    });

    // ---- Shared order updates ----
    socket.on('order:updated', (_) {
      if (ApiClient.instance.activeRole == 'VENDOR') {
        VendorOrderService.instance.fetchOrders();
      } else {
        riderOrderUpdateNotifier.value++;
      }
    });

    socket.on('order:dropoff_assigned', (_) {
      // Refresh vendor/rider view immediately when dropoff shop is confirmed
      if (ApiClient.instance.activeRole == 'VENDOR') {
        VendorOrderService.instance.fetchOrders();
      }
    });

    _socket = socket;
    socket.connect();
  }

  void disconnect() {
    _isConnected = false;
    _connectedToken = null;
    try {
      _socket?.dispose();
    } catch (_) {}
    _socket = null;
  }
}
