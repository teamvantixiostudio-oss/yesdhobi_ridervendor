import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yesdhobi_ridervendor/models/order_flow_model.dart';
import 'package:yesdhobi_ridervendor/models/vendor_order_model.dart';
import 'package:yesdhobi_ridervendor/screens/confirm_pickup_screen.dart';
import 'package:yesdhobi_ridervendor/screens/pickup_verification_screen.dart';
import 'package:yesdhobi_ridervendor/screens/order_status_screen.dart';
import 'package:yesdhobi_ridervendor/screens/rider_order_details_screen.dart';
import 'package:yesdhobi_ridervendor/screens/confirm_vendor_dropoff_screen.dart';
import 'package:yesdhobi_ridervendor/screens/dropoff_confirmed_screen.dart';
import 'package:yesdhobi_ridervendor/widgets/vendor_order_images_sheet.dart';

void main() {
  group('Pickup Verification, Payment Gate & Vendor Images Flow Tests', () {
    testWidgets('1. Order Details -> Doorstep Verification navigation',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      final orderState = OrderFlowState(
        orderId: '#YD-90823',
        customerName: 'Rahul Sharma',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RiderOrderDetailsScreen(orderState: orderState),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Order Details'), findsOneWidget);
      expect(find.text('PickUp Laundry'), findsOneWidget);

      await tester.tap(find.text('PickUp Laundry'));
      await tester.pumpAndSettle();

      expect(find.text('Doorstep Verification'), findsOneWidget);
      expect(find.text('Order #YD-90823'), findsOneWidget);
      expect(find.text('1. CLOTHES PHOTOS (MANDATORY)'), findsOneWidget);
    });

    testWidgets('2. Doorstep Verification renders mandatory photos + KG weight editor',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      final orderState = OrderFlowState(
        orderId: '#YD-90823',
        customerName: 'Rahul Sharma',
        estimatedPrice: 450.0,
        categoryWeights: [
          {
            'code': 'wash_fold',
            'name': 'Wash & Fold',
            'rateUnit': 'KG',
            'rate': 100,
            'estimatedWeightKg': 2.0,
          },
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PickupVerificationScreen(orderState: orderState),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Click Photo'), findsOneWidget);
      expect(find.text('Wash & Fold'), findsOneWidget);
      expect(find.text('₹100/kg'), findsOneWidget);
      expect(find.text('₹200'), findsWidgets);
      expect(find.text('Confirm Photos, Weight & Send Bill'), findsOneWidget);

      // Stepper increases weight by 0.5 kg -> 2.5 kg * 100 = ₹250
      await tester.tap(find.byIcon(Icons.add_circle_outline).first);
      await tester.pump();
      expect(find.text('₹250'), findsWidgets);
    });

    testWidgets('3. Confirming without photos shows mandatory photo validation',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      final orderState = OrderFlowState(
        orderId: '#YD-90823',
        customerName: 'Rahul Sharma',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PickupVerificationScreen(orderState: orderState),
        ),
      );
      await tester.pumpAndSettle();

      final submitBtn = find.text('Confirm Photos, Weight & Send Bill');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();

      expect(
        find.text('Mandatory: Please click at least 1 clear photo of the clothes.'),
        findsOneWidget,
      );
    });

    testWidgets('4. ConfirmPickupScreen renders Pay Online waiting gate & COD delivery collection',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      final unpaidOnlineOrder = OrderFlowState(
        orderId: '#YD-90823',
        paymentMethod: 'UPI',
        paymentStatus: 'PENDING',
        estimatedPrice: 300.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ConfirmPickupScreen(orderState: unpaidOnlineOrder),
        ),
      );
      await tester.pump();
      expect(find.text('Waiting for Customer Online Payment (₹300)'), findsOneWidget);
      expect(find.text('Check Payment Status'), findsOneWidget);

      final codDeliveryOrder = OrderFlowState(
        orderId: '#YD-90824',
        rawStatus: 'OUT_FOR_DELIVERY',
        myLeg: 'DELIVERY',
        paymentMethod: 'COD',
        paymentStatus: 'PENDING',
        codCashCollected: false,
        estimatedPrice: 280.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ConfirmPickupScreen(
            key: const ValueKey('cod_delivery'),
            orderState: codDeliveryOrder,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Collect Pay on Delivery: ₹280'), findsOneWidget);
      expect(find.text('Confirm Cash Received (₹280)'), findsOneWidget);
    });

    testWidgets('5. End-to-End Lifecycle screens + Vendor Order Images Sheet render cleanly',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      final orderState = OrderFlowState(
        orderId: '#YD-90823',
        customerName: 'Rahul Sharma',
        customerOtp: '5812',
        vendorOtp: '5812',
      );

      await tester.pumpWidget(
        MaterialApp(home: RiderOrderDetailsScreen(orderState: orderState)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Order Details'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: OrderStatusScreen(orderState: orderState)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Order Status'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: ConfirmVendorDropoffScreen(orderState: orderState)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirm Vendor Drop-off'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: DropoffConfirmedScreen(orderState: orderState)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Drop-off Confirmed!'), findsOneWidget);

      final vendorOrder = VendorOrderModel(
        orderId: '#YD-90823',
        customerName: 'Rahul Sharma',
        customerPhone: '9876543210',
        pickupPhotos: const [],
        vendorVerificationStatus: 'PENDING',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VendorOrderImagesSheet(order: vendorOrder),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Clothes Inspection • #YD-90823'), findsOneWidget);
      expect(find.text('No Clothes Photos Uploaded Yet'), findsOneWidget);
    });
  });
}
