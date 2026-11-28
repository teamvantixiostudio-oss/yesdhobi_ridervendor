import 'package:flutter/material.dart';
import 'package:yesdhobi_ridervendor/models/garment_tag_model.dart';
import 'package:yesdhobi_ridervendor/models/vendor_order_model.dart';
import 'package:yesdhobi_ridervendor/screens/vendor_tagging_complete_screen.dart';
import 'package:yesdhobi_ridervendor/services/vendor_order_service.dart';
import 'package:yesdhobi_ridervendor/widgets/custom_back_button.dart';
import 'package:yesdhobi_ridervendor/widgets/garment_qr_matrix.dart';
import 'package:yesdhobi_ridervendor/widgets/vendor_bottom_nav.dart';

class VendorGenerateTagScreen extends StatefulWidget {
  final VendorOrderModel order;
  final OrderTaggingState taggingState;
  final int initialIndex;

  const VendorGenerateTagScreen({
    super.key,
    required this.order,
    required this.taggingState,
    this.initialIndex = 0,
  });

  @override
  State<VendorGenerateTagScreen> createState() =>
      _VendorGenerateTagScreenState();
}

class _VendorGenerateTagScreenState extends State<VendorGenerateTagScreen> {
  late OrderTaggingState _state;
  late int _currentIndex;
  late TextEditingController _rackController;
  bool _saving = false;

  String get _backendOrderId =>
      (widget.order.rawId != null && widget.order.rawId!.isNotEmpty)
          ? widget.order.rawId!
          : widget.order.orderId;

  GarmentTagItem get _currentTag => _state.tags[_currentIndex];

  @override
  void initState() {
    super.initState();
    _state = widget.taggingState;
    _currentIndex = widget.initialIndex.clamp(0, _state.tags.length - 1);
    _rackController = TextEditingController(text: _currentTag.rackSlot);
  }

  @override
  void dispose() {
    _rackController.dispose();
    super.dispose();
  }

  void _syncRackController() {
    _rackController.text = _currentTag.rackSlot;
  }

  Future<void> _handlePrintSingle() async {
    setState(() => _saving = true);
    try {
      final updated = await VendorOrderService.instance.printGarmentTags(
        _backendOrderId,
        tagIds: [_currentTag.id],
      );
      if (!mounted) return;
      setState(() {
        _state = updated;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tag ${_currentTag.tagId} sent to label printer!'),
          backgroundColor: const Color(0xFF2563EB),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Print error: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _handleSaveAndNext() async {
    setState(() => _saving = true);
    try {
      final updated = await VendorOrderService.instance.markGarmentTag(
        _backendOrderId,
        _currentTag.id,
        rackSlot: _rackController.text.trim(),
      );
      if (!mounted) return;

      // Find next untagged piece after current index, or any untagged piece
      int nextIdx = -1;
      for (int i = _currentIndex + 1; i < updated.tags.length; i++) {
        if (!updated.tags[i].isTagged) {
          nextIdx = i;
          break;
        }
      }
      if (nextIdx == -1) {
        for (int i = 0; i < updated.tags.length; i++) {
          if (!updated.tags[i].isTagged) {
            nextIdx = i;
            break;
          }
        }
      }

      if (nextIdx != -1) {
        setState(() {
          _state = updated;
          _currentIndex = nextIdx;
          _saving = false;
          _syncRackController();
        });
      } else {
        setState(() {
          _state = updated;
          _saving = false;
        });
        await Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => VendorTaggingCompleteScreen(
              order: widget.order,
              taggingState: updated,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save tag: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _editRackSlot() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rack / Bin Location'),
        content: TextField(
          controller: _rackController,
          decoration: const InputDecoration(
            hintText: 'e.g. Rack A (Slot 01)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tag = _currentTag;
    final itemCode = '#${(_currentIndex + 1).toString().padLeft(3, '0')}';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: Row(
                children: [
                  CustomBackButton(
                    onTap: () => Navigator.pop(context, _state),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Generate Tag',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Garment ${_currentIndex + 1} of ${_state.totalPieces}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  children: [
                    // Top Garment Summary Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.checkroom_outlined,
                              color: Color(0xFF334155),
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ITEM $itemCode',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF2563EB),
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tag.itemName,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${tag.serviceName} • ${_state.displayOrderId}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Center QR Barcode Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'PHYSICAL QR BARCODE',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 16),
                          GarmentQrMatrix(tagId: tag.tagId, size: 158),
                          const SizedBox(height: 18),
                          Text(
                            tag.tagId,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Yes Dhobi Unique Tag ID',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Details Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          _detailRow(
                            Icons.person_outline,
                            'Customer',
                            _state.customerName,
                          ),
                          const Divider(height: 22, color: Color(0xFFF1F5F9)),
                          _detailRow(
                            Icons.local_laundry_service_outlined,
                            'Service Type',
                            '${tag.serviceName} (${tag.serviceCode})',
                          ),
                          const Divider(height: 22, color: Color(0xFFF1F5F9)),
                          _detailRow(
                            Icons.confirmation_number_outlined,
                            'Piece Sequence',
                            'Piece ${tag.pieceNumber} of ${tag.totalPieces}',
                          ),
                          const Divider(height: 22, color: Color(0xFFF1F5F9)),
                          InkWell(
                            onTap: _editRackSlot,
                            child: Row(
                              children: [
                                const Icon(Icons.inventory_2_outlined,
                                    size: 19, color: Color(0xFF64748B)),
                                const SizedBox(width: 10),
                                const Text(
                                  'Rack Location',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  _rackController.text,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.edit_outlined,
                                    size: 15, color: Color(0xFF2563EB)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Action Buttons
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : _handlePrintSingle,
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: Text(
                        'Print Tag (Item ${_currentIndex + 1})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2563EB),
                        side: const BorderSide(
                            color: Color(0xFF2563EB), width: 1.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _handleSaveAndNext,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Save & Next Item',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const VendorBottomNav(currentIndex: 1),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 19, color: const Color(0xFF64748B)),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF64748B),
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }
}
