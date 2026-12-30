import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yesdhobi_ridervendor/theme.dart';
import 'package:yesdhobi_ridervendor/models/order_flow_model.dart';
import 'package:yesdhobi_ridervendor/widgets/custom_back_button.dart';
import 'package:yesdhobi_ridervendor/widgets/app_bottom_nav.dart';
import 'package:yesdhobi_ridervendor/widgets/platform_image.dart';
import 'package:yesdhobi_ridervendor/screens/confirm_pickup_screen.dart';
import 'package:yesdhobi_ridervendor/services/partner_realtime_service.dart';
import 'package:yesdhobi_ridervendor/services/rider_api_service.dart';

class _PieceEntry {
  final String code;
  final String name;
  final double unitPrice;
  final String unit;
  int quantity;

  _PieceEntry({
    required this.code,
    required this.name,
    required this.unitPrice,
    required this.unit,
    required this.quantity,
  });

  double get subtotal => unitPrice * quantity;
}

class _VerifiedCategory {
  final int? serviceCategoryId;
  final String code;
  final String name;
  final String rateUnit;
  final double rate;
  double weightKg;
  int kgItemsCount = 0;
  final List<_PieceEntry> items;
  final List<String> checklistLabels;
  final List<String> existingPhotoUrls;
  final List<String> localPhotoPaths;

  _VerifiedCategory({
    this.serviceCategoryId,
    required this.code,
    required this.name,
    required this.rateUnit,
    required this.rate,
    this.weightKg = 1.0,
    List<_PieceEntry>? items,
    List<String>? checklistLabels,
    List<String>? existingPhotoUrls,
    List<String>? localPhotoPaths,
  })  : items = items ?? [],
        checklistLabels = checklistLabels ?? [],
        existingPhotoUrls = existingPhotoUrls ?? [],
        localPhotoPaths = localPhotoPaths ?? [];

  bool get isKg => rateUnit.toUpperCase() == 'KG';
  int get photoCount => existingPhotoUrls.length + localPhotoPaths.length;

  /// Dynamic per-category photo allowance matching the number of items in this category.
  int get maxPhotos {
    final count = isKg
        ? kgItemsCount
        : items.fold<int>(0, (sum, i) => sum + i.quantity);
    return count > 0 ? count : 1;
  }

  double get subtotal {
    if (isKg) return weightKg * rate;
    return items.fold(0.0, (sum, i) => sum + i.subtotal);
  }
}

class PickupVerificationScreen extends StatefulWidget {
  final OrderFlowState? orderState;

  const PickupVerificationScreen({
    super.key,
    this.orderState,
  });

  @override
  State<PickupVerificationScreen> createState() =>
      _PickupVerificationScreenState();
}

class _PickupVerificationScreenState extends State<PickupVerificationScreen> {
  static const List<Map<String, dynamic>> _fallbackCatalogServices = [
    {'code': 'wash_fold', 'name': 'Wash & Fold', 'rateUnit': 'KG', 'basePrice': 100.0},
    {'code': 'wash_iron', 'name': 'Wash & Iron', 'rateUnit': 'KG', 'basePrice': 130.0},
    {'code': 'steam_iron', 'name': 'Steam Iron', 'rateUnit': 'ITEM', 'basePrice': 25.0},
    {'code': 'dry_cleaning', 'name': 'Dry Cleaning', 'rateUnit': 'ITEM', 'basePrice': 109.0},
    {'code': 'shoe_cleaning', 'name': 'Shoe Cleaning', 'rateUnit': 'PAIR', 'basePrice': 249.0},
    {'code': 'households', 'name': 'Households', 'rateUnit': 'ITEM', 'basePrice': 199.0},
  ];

  final ImagePicker _picker = ImagePicker();
  final TextEditingController _noteController = TextEditingController();

  late OrderFlowState _orderState;
  List<Map<String, dynamic>> _catalogServices = List.from(_fallbackCatalogServices);
  final List<_VerifiedCategory> _activeCategories = [];
  final Map<String, TextEditingController> _weightControllers = {};
  final List<String> _existingPhotoUrls = [];
  final List<String> _localPhotoPaths = [];

  bool _loadingDetails = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _orderState = widget.orderState ??
        OrderFlowState(
          orderId: '#YD-90823',
          customerName: 'Rahul Sharma',
          customerAddress: 'B-402, Shanti Vihar, Sector 45',
          customerInitials: 'RS',
          estimatedPrice: 450.0,
          items: [],
        );
    _existingPhotoUrls.addAll(_orderState.pickupPhotos);
    _seedCategoriesFromOrderState();
    _loadLiveOrderAndCatalog();
    PartnerRealtimeService.instance.riderOrderUpdateNotifier.addListener(_onRealtimeOrderUpdated);
  }

  @override
  void dispose() {
    PartnerRealtimeService.instance.riderOrderUpdateNotifier.removeListener(_onRealtimeOrderUpdated);
    _noteController.dispose();
    for (final c in _weightControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _onRealtimeOrderUpdated() async {
    final id = _targetOrderId();
    if (id.isEmpty || !mounted) return;
    try {
      final freshOrder = await RiderApiService.instance.getRiderOrderDetails(id);
      if (freshOrder.isEmpty || !mounted) return;
      final parsed = OrderFlowState.fromApiJson(freshOrder);
      final prevMax = _maxTotalPhotos;

      // Save current local photos & weights before re-seeding
      final savedLocalPhotos = <String, List<String>>{};
      final savedExistingPhotos = <String, List<String>>{};
      final savedWeights = <String, double>{};
      for (final c in _activeCategories) {
        savedLocalPhotos[c.code] = List<String>.from(c.localPhotoPaths);
        savedExistingPhotos[c.code] = List<String>.from(c.existingPhotoUrls);
        if (c.isKg) savedWeights[c.code] = c.weightKg;
      }

      setState(() {
        _orderState = parsed;
        _seedCategoriesFromOrderState();
        for (final c in _activeCategories) {
          final local = savedLocalPhotos[c.code];
          if (local != null && local.isNotEmpty) {
            c.localPhotoPaths
              ..clear()
              ..addAll(local);
          }
          final existing = savedExistingPhotos[c.code];
          if (existing != null && existing.isNotEmpty) {
            for (final u in existing) {
              if (!c.existingPhotoUrls.contains(u)) c.existingPhotoUrls.add(u);
            }
          }
          if (c.isKg && savedWeights.containsKey(c.code)) {
            c.weightKg = savedWeights[c.code]!;
          }
        }
      });

      if (_maxTotalPhotos > prevMax && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Order updated: $_maxTotalPhotos items total — photo allowance updated!'),
            backgroundColor: const Color(0xFF0284C7),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {}
  }

  String _targetOrderId() {
    if (_orderState.rawOrderId != null && _orderState.rawOrderId!.isNotEmpty) {
      return _orderState.rawOrderId!;
    }
    return _orderState.orderId.replaceFirst('#', '');
  }

  void _ensureWeightController(String code, double weight) {
    final formatted = weight == weight.roundToDouble()
        ? weight.toStringAsFixed(1)
        : weight.toStringAsFixed(2);
    if (!_weightControllers.containsKey(code)) {
      _weightControllers[code] = TextEditingController(text: formatted);
    } else if (_weightControllers[code]!.text.isEmpty) {
      _weightControllers[code]!.text = formatted;
    }
  }

  void _seedCategoriesFromOrderState() {
    _activeCategories.clear();

    if (_orderState.categoryWeights.isNotEmpty) {
      for (final cw in _orderState.categoryWeights) {
        final code = cw['code']?.toString() ?? 'wash_fold';
        final rateUnit = cw['rateUnit']?.toString().toUpperCase() ??
            ((code == 'wash_fold' || code == 'wash_iron') ? 'KG' : 'ITEM');
        final rate = (cw['rate'] as num?)?.toDouble() ??
            (code == 'wash_iron' ? 130.0 : (code == 'wash_fold' ? 100.0 : 50.0));
        final w = (cw['actualWeightKg'] as num?)?.toDouble() ??
            (cw['estimatedWeightKg'] as num?)?.toDouble() ??
            1.0;
        final cwPhotos = (cw['photos'] is List)
            ? (cw['photos'] as List).map((e) => e.toString()).where((u) => u.isNotEmpty).toList()
            : <String>[];
        final cat = _VerifiedCategory(
          serviceCategoryId: (cw['serviceCategoryId'] as num?)?.toInt(),
          code: code,
          name: cw['name']?.toString() ?? _prettyCategoryName(code),
          rateUnit: rateUnit,
          rate: rate,
          weightKg: w > 0 ? w : 1.0,
          existingPhotoUrls: cwPhotos,
        );
        if (cat.isKg) _ensureWeightController(cat.code, cat.weightKg);
        _activeCategories.add(cat);
      }
    }

    for (final rawItem in _orderState.orderItemsRaw) {
      final svcCode = rawItem['serviceCode']?.toString() ??
          _guessServiceCode(rawItem['service']?.toString() ?? rawItem['serviceName']?.toString());
      final qty = (rawItem['quantity'] as num?)?.toInt() ?? 1;
      final itemCode = rawItem['code']?.toString() ?? '';
      final itemName = rawItem['name']?.toString() ?? 'Garment';
      final unitPrice = (rawItem['unitPrice'] as num?)?.toDouble() ??
          ((rawItem['price'] as num?)?.toDouble() ?? 0.0) / (qty > 0 ? qty : 1);
      final unit = rawItem['unit']?.toString() ?? 'pc';

      var existingCat = _activeCategories.where((c) => c.code == svcCode).firstOrNull;
      if (existingCat == null) {
        final isKg = svcCode == 'wash_fold' || svcCode == 'wash_iron' || unitPrice <= 0;
        existingCat = _VerifiedCategory(
          code: svcCode,
          name: rawItem['service']?.toString() ??
              rawItem['serviceName']?.toString() ??
              _prettyCategoryName(svcCode),
          rateUnit: isKg ? 'KG' : 'ITEM',
          rate: svcCode == 'wash_iron' ? 130.0 : (svcCode == 'wash_fold' ? 100.0 : unitPrice),
          weightKg: _orderState.estimatedWeightKg ?? 1.0,
        );
        if (existingCat.isKg) {
          _ensureWeightController(existingCat.code, existingCat.weightKg);
        }
        _activeCategories.add(existingCat);
      }

      if (existingCat.isKg) {
        existingCat.kgItemsCount += qty;
        existingCat.checklistLabels.add('$itemName x$qty');
      } else if (itemCode.isNotEmpty) {
        final existingPiece = existingCat.items.where((i) => i.code == itemCode).firstOrNull;
        if (existingPiece != null) {
          existingPiece.quantity += qty;
        } else {
          existingCat.items.add(_PieceEntry(
            code: itemCode,
            name: itemName,
            unitPrice: unitPrice > 0 ? unitPrice : 50.0,
            unit: unit,
            quantity: qty,
          ));
        }
      }
    }

    if (_activeCategories.isEmpty) {
      final fallback = _VerifiedCategory(
        code: 'wash_fold',
        name: 'Wash & Fold',
        rateUnit: 'KG',
        rate: 100.0,
        weightKg: _orderState.estimatedWeightKg ?? 1.0,
      );
      _ensureWeightController(fallback.code, fallback.weightKg);
      _activeCategories.add(fallback);
    }
  }

  String _guessServiceCode(String? serviceName) {
    final s = (serviceName ?? '').toLowerCase();
    if (s.contains('wash') && s.contains('iron')) return 'wash_iron';
    if (s.contains('wash') && s.contains('fold')) return 'wash_fold';
    if (s.contains('steam') || s.contains('press')) return 'steam_iron';
    if (s.contains('shoe')) return 'shoe_cleaning';
    if (s.contains('dry')) return 'dry_cleaning';
    if (s.contains('house')) return 'households';
    return 'wash_fold';
  }

  String _prettyCategoryName(String code) {
    switch (code) {
      case 'wash_fold':
        return 'Wash & Fold';
      case 'wash_iron':
        return 'Wash & Iron';
      case 'steam_iron':
        return 'Steam Iron';
      case 'dry_cleaning':
        return 'Dry Cleaning';
      case 'shoe_cleaning':
        return 'Shoe Cleaning';
      case 'households':
        return 'Households';
      default:
        return code.replaceAll('_', ' ').toUpperCase();
    }
  }

  Future<void> _loadLiveOrderAndCatalog() async {
    final id = _targetOrderId();
    setState(() => _loadingDetails = true);
    try {
      final results = await Future.wait([
        RiderApiService.instance.getCatalogServices(),
        id.isNotEmpty
            ? RiderApiService.instance.getRiderOrderDetails(id).catchError((_) => <String, dynamic>{})
            : Future.value(<String, dynamic>{}),
      ]);

      if (!mounted) return;
      final services = results[0] as List<Map<String, dynamic>>;
      final freshOrder = results[1] as Map<String, dynamic>;

      setState(() {
        if (services.isNotEmpty) {
          _catalogServices = services;
        }
        if (freshOrder.isNotEmpty) {
          final parsed = OrderFlowState.fromApiJson(freshOrder);
          _orderState = parsed;
          _seedCategoriesFromOrderState();
          final catAssignedUrls = _activeCategories.expand((c) => c.existingPhotoUrls).toSet();
          final ungrouped = parsed.pickupPhotos.where((u) => !catAssignedUrls.contains(u)).toList();
          if (_existingPhotoUrls.isEmpty && ungrouped.isNotEmpty) {
            _existingPhotoUrls.addAll(ungrouped);
          }
        }
      });
    } finally {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  Future<void> _captureCategoryPhoto(_VerifiedCategory cat, ImageSource source) async {
    final catMax = cat.maxPhotos;
    if (cat.photoCount >= catMax) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$catMax/$catMax photos already added for ${cat.name}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    try {
      final XFile? photo = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 90,
      );
      if (photo == null || !mounted) return;
      setState(() {
        cat.localPhotoPaths.add(photo.path);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not capture photo: $e'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _addOrSelectCategory(Map<String, dynamic> svc) {
    final code = svc['code']?.toString() ?? 'wash_fold';
    if (_activeCategories.any((c) => c.code == code)) return;
    final rateUnit = svc['rateUnit']?.toString().toUpperCase() ?? 'ITEM';
    final rate = (svc['basePrice'] as num?)?.toDouble() ??
        (svc['fromPrice'] as num?)?.toDouble() ??
        (code == 'wash_iron' ? 130.0 : (code == 'wash_fold' ? 100.0 : 50.0));
    final cat = _VerifiedCategory(
      serviceCategoryId: (svc['id'] as num?)?.toInt(),
      code: code,
      name: svc['name']?.toString() ?? _prettyCategoryName(code),
      rateUnit: rateUnit,
      rate: rate,
      weightKg: 1.0,
    );
    if (cat.isKg) {
      _ensureWeightController(cat.code, cat.weightKg);
    }
    setState(() {
      _activeCategories.add(cat);
    });
  }

  Future<void> _openPieceItemPicker(_VerifiedCategory category) async {
    final svc = _catalogServices
        .where((s) => s['code']?.toString() == category.code)
        .firstOrNull;
    final catalogItems = (svc?['items'] is List)
        ? List<Map<String, dynamic>>.from(
            (svc!['items'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
          )
        : <Map<String, dynamic>>[];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.65,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Add ${category.name} Item',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: catalogItems.isEmpty
                      ? const Center(
                          child: Text('No items returned for this category.'),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: catalogItems.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final item = catalogItems[idx];
                            final code = item['code']?.toString() ?? '';
                            final name = item['name']?.toString() ?? 'Item';
                            final price = (item['price'] as num?)?.toDouble() ?? 0.0;
                            final unit = item['unit']?.toString() ?? 'pc';
                            return ListTile(
                              title: Text(
                                name,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text('₹${price.toInt()} / $unit'),
                              trailing: ElevatedButton(
                                onPressed: () {
                                  setState(() {
                                    final existing = category.items
                                        .where((i) => i.code == code)
                                        .firstOrNull;
                                    if (existing != null) {
                                      existing.quantity += 1;
                                    } else {
                                      category.items.add(_PieceEntry(
                                        code: code,
                                        name: name,
                                        unitPrice: price,
                                        unit: unit,
                                        quantity: 1,
                                      ));
                                    }
                                  });
                                  Navigator.of(ctx).pop();
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryColor,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Add'),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _stepWeight(_VerifiedCategory cat, double delta) {
    final next = (cat.weightKg + delta).clamp(0.5, 100.0);
    setState(() {
      cat.weightKg = double.parse(next.toStringAsFixed(2));
      _weightControllers[cat.code]?.text = cat.weightKg.toStringAsFixed(1);
    });
  }

  double get _computedVerifiedSubtotal =>
      _activeCategories.fold(0.0, (sum, c) => sum + c.subtotal);

  int get _totalPhotos {
    final catPhotos = _activeCategories.fold<int>(0, (sum, c) => sum + c.photoCount);
    return catPhotos + _existingPhotoUrls.length + _localPhotoPaths.length;
  }

  int get _maxTotalPhotos =>
      _activeCategories.fold<int>(0, (sum, c) => sum + c.maxPhotos);

  Future<void> _submitVerificationAndProceed() async {
    if (_submitting) return;

    if (_activeCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please verify at least one service category.'),
          backgroundColor: Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    for (final cat in _activeCategories) {
      if (cat.photoCount == 0 && _existingPhotoUrls.isEmpty && _localPhotoPaths.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please upload at least 1 photo for ${cat.name}.'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    if (_totalPhotos == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mandatory: Please click at least 1 clear photo of the clothes.'),
          backgroundColor: Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final categoriesDraft = <Map<String, dynamic>>[];
    double totalKg = 0.0;
    int totalCount = 0;

    for (final cat in _activeCategories) {
      if (cat.isKg) {
        if (cat.weightKg <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Please enter valid weight (kg) for ${cat.name}.'),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }
        totalKg += cat.weightKg;
        categoriesDraft.add({
          'cat': cat,
          'payload': {
            'code': cat.code,
            if (cat.serviceCategoryId != null) 'serviceCategoryId': cat.serviceCategoryId,
            'weightKg': cat.weightKg,
          },
        });
      } else {
        final activePieces = cat.items.where((i) => i.quantity > 0).toList();
        if (activePieces.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Add at least one item in ${cat.name} or remove the category.'),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }
        for (final p in activePieces) {
          totalCount += p.quantity;
        }
        categoriesDraft.add({
          'cat': cat,
          'payload': {
            'code': cat.code,
            if (cat.serviceCategoryId != null) 'serviceCategoryId': cat.serviceCategoryId,
            'items': activePieces
                .map((i) => {'code': i.code, 'quantity': i.quantity})
                .toList(),
          },
        });
      }
    }

    setState(() => _submitting = true);
    try {
      final targetId = _targetOrderId();
      final allPhotoSet = <String>{..._existingPhotoUrls};
      if (_localPhotoPaths.isNotEmpty) {
        final extraUrls = await RiderApiService.instance.uploadOrderPhotos(_localPhotoPaths);
        allPhotoSet.addAll(extraUrls);
      }

      final categoriesPayload = <Map<String, dynamic>>[];
      for (final entry in categoriesDraft) {
        final cat = entry['cat'] as _VerifiedCategory;
        final payload = Map<String, dynamic>.from(entry['payload'] as Map<String, dynamic>);
        final uploadedCatUrls = cat.localPhotoPaths.isNotEmpty
            ? await RiderApiService.instance.uploadOrderPhotos(cat.localPhotoPaths)
            : <String>[];
        final catPhotos = <String>{...cat.existingPhotoUrls, ...uploadedCatUrls}.toList();
        if (catPhotos.isNotEmpty) {
          payload['photos'] = catPhotos;
          allPhotoSet.addAll(catPhotos);
        }
        categoriesPayload.add(payload);
      }

      final allPhotos = allPhotoSet.toList();
      if (allPhotos.isEmpty) {
        throw Exception('Photo upload did not return any image URL. Please try again.');
      }

      final res = await RiderApiService.instance.submitVerificationAndWeight(
        targetId,
        photos: allPhotos,
        categories: categoriesPayload,
        weightKg: totalKg > 0 ? totalKg : null,
        itemsCount: totalCount > 0 ? totalCount : null,
        note: _noteController.text.trim(),
      );

      if (!mounted) return;
      final dynamic pricingTotal = res['pricing']?['total'] ?? res['total'];
      if (pricingTotal is num) {
        _orderState.estimatedPrice = pricingTotal.toDouble();
      } else if (pricingTotal != null) {
        _orderState.estimatedPrice =
            double.tryParse(pricingTotal.toString()) ?? _orderState.estimatedPrice;
      }
      _orderState.pickupPhotos = allPhotos;
      _orderState.actualWeightKg = totalKg > 0 ? totalKg : _orderState.actualWeightKg;
      _orderState.weightConfirmedAt = DateTime.now();
      if (res['paymentMethod'] != null) {
        _orderState.paymentMethod = res['paymentMethod'].toString().toUpperCase();
      }
      if (res['paymentStatus'] != null) {
        _orderState.paymentStatus = res['paymentStatus'].toString().toUpperCase();
      }

      _orderState.items
        ..clear()
        ..addAll(_activeCategories.map((c) => LaundryItem(
              id: c.code,
              category: c.name,
              quantity: c.isKg ? c.weightKg : c.items.fold(0, (s, i) => s + i.quantity).toDouble(),
              rate: c.rate,
              unit: c.isKg ? 'kg' : 'pc',
              title: c.name,
            )));

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photos & exact bill sent to customer! Proceed with Pickup OTP.'),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ConfirmPickupScreen(orderState: _orderState),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception:', '').trim()),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableToAdd = _catalogServices
        .where((s) => !_activeCategories.any((c) => c.code == s['code']?.toString()))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const CustomBackButton(),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Doorstep Verification',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              'Order ${_orderState.orderId}',
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        actions: [
          if (_loadingDetails)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Customer banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xFFEEF2FF),
                      child: Text(
                        _orderState.customerInitials,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _orderState.customerName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Payment Mode: ${_orderState.paymentMethod == 'COD' ? 'Pay on Delivery (COD)' : 'Pay Online'}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Category-wise Photos & Verification Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'VERIFY CATEGORIES & UPLOAD PHOTOS',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _totalPhotos > 0
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _totalPhotos > 0
                          ? '$_totalPhotos/${_maxTotalPhotos > 0 ? _maxTotalPhotos : _totalPhotos} Photos ✓'
                          : 'Photos Required',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _totalPhotos > 0
                            ? const Color(0xFF059669)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (availableToAdd.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: availableToAdd.map((svc) {
                      final rateUnit = svc['rateUnit']?.toString().toUpperCase() ?? 'ITEM';
                      final base = (svc['basePrice'] as num?)?.toInt() ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ActionChip(
                          avatar: const Icon(Icons.add, size: 16, color: Color(0xFF2563EB)),
                          label: Text(
                            '${svc['name']} (${rateUnit == 'KG' ? '₹$base/kg' : 'By Piece'})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          onPressed: () => _addOrSelectCategory(svc),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              ..._activeCategories.map(_buildCategoryCard),

              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                decoration: InputDecoration(
                  labelText: 'Rider Verification Note (Optional)',
                  hintText: 'e.g. Heavy blankets weighed separately',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Summary card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Customer Estimate Total',
                          style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
                        ),
                        Text(
                          '₹${_orderState.estimatedPrice.toInt()}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Verified Subtotal (before tax/delivery)',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '₹${_computedVerifiedSubtotal.toInt()}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _submitVerificationAndProceed,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 22),
                  label: Text(
                    _submitting
                        ? 'Uploading Photos & Calculating...'
                        : 'Confirm Photos, Weight & Send Bill',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
    );
  }

  Widget _photoTile({required Widget child, required VoidCallback onRemove}) {
    return Container(
      width: 84,
      margin: const EdgeInsets.only(right: 10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: child,
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(_VerifiedCategory cat) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDBEAFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cat.name,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      cat.isKg ? '₹${cat.rate.toInt()}/kg' : 'Per Piece / Item',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '₹${cat.subtotal.toInt()}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF059669),
                ),
              ),
              if (_activeCategories.length > 1)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444), size: 20),
                  onPressed: () => setState(() => _activeCategories.remove(cat)),
                ),
            ],
          ),
          if (cat.checklistLabels.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Items in bag: ${cat.checklistLabels.join(", ")}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
          const Divider(height: 18),
          if (cat.isKg)
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Actual Weight (kg):',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: () => _stepWeight(cat, -0.5),
                  icon: const Icon(Icons.remove_circle_outline),
                  color: const Color(0xFF2563EB),
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 68,
                  child: TextFormField(
                    controller: _weightControllers[cat.code],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.center,
                    onChanged: (val) {
                      final parsed = double.tryParse(val.trim());
                      if (parsed != null && parsed > 0) {
                        setState(() => cat.weightKg = parsed);
                      }
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: () => _stepWeight(cat, 0.5),
                  icon: const Icon(Icons.add_circle_outline),
                  color: const Color(0xFF2563EB),
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(),
                ),
              ],
            )
          else ...[
            ...cat.items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                            ),
                            Text(
                              '₹${item.unitPrice.toInt()} / ${item.unit}',
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, size: 20),
                        onPressed: () {
                          setState(() {
                            if (item.quantity > 1) {
                              item.quantity -= 1;
                            } else {
                              cat.items.remove(item);
                            }
                          });
                        },
                      ),
                      Text(
                        '${item.quantity}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, size: 20),
                        onPressed: () => setState(() => item.quantity += 1),
                      ),
                    ],
                  ),
                )),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _openPieceItemPicker(cat),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Item'),
              ),
            ),
          ],
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${cat.name} Photos',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: cat.photoCount > 0
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  cat.photoCount > 0
                      ? '${cat.photoCount}/${cat.maxPhotos} Added ✓'
                      : '0/${cat.maxPhotos} Required',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: cat.photoCount > 0
                        ? const Color(0xFF059669)
                        : const Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _captureCategoryPhoto(cat, ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded, size: 16),
                  label: const Text('Click Photo', style: TextStyle(fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _captureCategoryPhoto(cat, ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 16),
                label: const Text('Gallery', style: TextStyle(fontSize: 12.5)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF334155),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          if (cat.photoCount > 0) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 78,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ...cat.existingPhotoUrls.asMap().entries.map((entry) => _photoTile(
                        child: Image.network(entry.value, fit: BoxFit.cover),
                        onRemove: () => setState(() {
                          cat.existingPhotoUrls.removeAt(entry.key);
                        }),
                      )),
                  ...cat.localPhotoPaths.asMap().entries.map((entry) => _photoTile(
                        child: PlatformImage(path: entry.value, fit: BoxFit.cover),
                        onRemove: () => setState(() {
                          cat.localPhotoPaths.removeAt(entry.key);
                        }),
                      )),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
