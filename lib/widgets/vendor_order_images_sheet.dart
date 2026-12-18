import 'package:flutter/material.dart';
import 'package:yesdhobi_ridervendor/models/vendor_order_model.dart';
import 'package:yesdhobi_ridervendor/services/vendor_order_service.dart';

class VendorOrderImagesSheet extends StatefulWidget {
  final VendorOrderModel order;

  const VendorOrderImagesSheet({super.key, required this.order});

  static Future<void> show(BuildContext context, VendorOrderModel order) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VendorOrderImagesSheet(order: order),
    );
  }

  @override
  State<VendorOrderImagesSheet> createState() => _VendorOrderImagesSheetState();
}

class _VendorOrderImagesSheetState extends State<VendorOrderImagesSheet> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;
  bool _submitting = false;
  late String _verificationStatus;

  @override
  void initState() {
    super.initState();
    _verificationStatus = widget.order.vendorVerificationStatus.toUpperCase();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _submitVerification(String status, {String? note}) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await VendorOrderService.instance.verifyOrderImages(
        widget.order.rawId?.isNotEmpty == true
            ? widget.order.rawId!
            : widget.order.orderId,
        status: status,
        note: note,
      );
      if (!mounted) return;
      setState(() {
        _verificationStatus = status.toUpperCase();
        _submitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status.toUpperCase() == 'VERIFIED'
                ? 'Clothes photos marked VERIFIED & synced with Admin Panel.'
                : 'Issue flagged for Admin review.',
          ),
          backgroundColor: status.toUpperCase() == 'VERIFIED'
              ? const Color(0xFF10B981)
              : const Color(0xFFF59E0B),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update verification: $e'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _promptFlagNote() async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Flag Clothes Issue'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Describe mismatch, stain, or count difference...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: const Text('Flag Issue'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note != null) {
      await _submitVerification('FLAGGED', note: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoCategoryMap = <String, String>{};
    for (final cw in widget.order.categoryWeights) {
      final catName = cw['name']?.toString() ?? '';
      final cwPhotos = cw['photos'];
      if (catName.isNotEmpty && cwPhotos is List) {
        for (final p in cwPhotos) {
          final url = p.toString();
          if (url.isNotEmpty) photoCategoryMap.putIfAbsent(url, () => catName);
        }
      }
    }
    final photos = widget.order.pickupPhotos;
    final activeCategoryLabel = photos.isNotEmpty && _currentIndex < photos.length
        ? photoCategoryMap[photos[_currentIndex]]
        : null;
    final isVerified = _verificationStatus == 'VERIFIED';
    final isFlagged = _verificationStatus == 'FLAGGED';
    final weightVal = widget.order.actualWeightKg ?? widget.order.estimatedWeightKg;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.6,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Clothes Inspection • ${widget.order.orderId}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${widget.order.customerName}${weightVal != null ? " • ${weightVal.toStringAsFixed(1)} kg" : ""}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isVerified
                            ? const Color(0xFFECFDF5)
                            : (isFlagged ? const Color(0xFFFEF2F2) : const Color(0xFFFEF3C7)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isVerified
                            ? 'VERIFIED ✓'
                            : (isFlagged ? 'FLAGGED' : 'PENDING'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isVerified
                              ? const Color(0xFF059669)
                              : (isFlagged ? const Color(0xFFDC2626) : const Color(0xFFD97706)),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF475569)),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              Expanded(
                child: photos.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF1F5F9),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 32,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'No Clothes Photos Uploaded Yet',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Photos taken by the pickup rider at the customer doorstep appear here automatically once uploaded.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF64748B),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          Expanded(
                            child: Container(
                              color: const Color(0xFF0F172A),
                              child: Stack(
                                children: [
                                  PageView.builder(
                                    controller: _pageController,
                                    itemCount: photos.length,
                                    onPageChanged: (idx) => setState(() => _currentIndex = idx),
                                    itemBuilder: (ctx, idx) {
                                      return InteractiveViewer(
                                        minScale: 1.0,
                                        maxScale: 4.5,
                                        child: Center(
                                          child: Image.network(
                                            photos[idx],
                                            fit: BoxFit.contain,
                                            loadingBuilder: (_, child, prog) {
                                              if (prog == null) return child;
                                              return const Center(
                                                child: CircularProgressIndicator(
                                                  color: Colors.white,
                                                ),
                                              );
                                            },
                                            errorBuilder: (_, _, _) => const Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.broken_image_outlined,
                                                    color: Colors.white54, size: 42),
                                                SizedBox(height: 8),
                                                Text(
                                                  'Could not load photo',
                                                  style: TextStyle(color: Colors.white70),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  Positioned(
                                    top: 12,
                                    right: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Text(
                                        activeCategoryLabel != null
                                            ? '$activeCategoryLabel • ${_currentIndex + 1} / ${photos.length}'
                                            : '${_currentIndex + 1} / ${photos.length} • Pinch to Zoom',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 78,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              itemCount: photos.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 8),
                              itemBuilder: (ctx, idx) {
                                final active = idx == _currentIndex;
                                return GestureDetector(
                                  onTap: () => _pageController.animateToPage(
                                    idx,
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                  ),
                                  child: Container(
                                    width: 58,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: active
                                            ? const Color(0xFF2563EB)
                                            : const Color(0xFFE2E8F0),
                                        width: active ? 2.5 : 1,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Image.network(photos[idx], fit: BoxFit.cover),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
              ),
              if (photos.isNotEmpty)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _submitting ? null : _promptFlagNote,
                            icon: const Icon(Icons.flag_outlined, size: 18),
                            label: const Text(
                              'Flag Issue',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: _submitting || isVerified
                                ? null
                                : () => _submitVerification('VERIFIED'),
                            icon: _submitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.verified_rounded, size: 19),
                            label: Text(
                              isVerified ? 'Clothes Verified ✓' : 'Mark Clothes Verified',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isVerified
                                  ? const Color(0xFF059669)
                                  : const Color(0xFF10B981),
                              disabledBackgroundColor: isVerified
                                  ? const Color(0xFF059669).withValues(alpha: 0.85)
                                  : null,
                              disabledForegroundColor: Colors.white,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
