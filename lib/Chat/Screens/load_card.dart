import 'package:flutter/material.dart';

import '../Model/loas_stop.dart';
import '../theme/theme.dart';

const _green = Color(0xff22C55E);
const _red = Color(0xffEF4444);
const _grey = Color(0xff9CA3AF);

// ============================================================
// LOAD CARD
// ============================================================
class LoadCard extends StatefulWidget {
  final LoadCardModel data;
  final VoidCallback? onTap;
  final Future<void> Function()? onViewDetails;

  const LoadCard({
    super.key,
    required this.data,
    this.onTap,
    this.onViewDetails,
  });

  @override
  State<LoadCard> createState() => _LoadCardState();
}

class _LoadCardState extends State<LoadCard> {
  bool _isLoading = false;

  /// Uses data.stops. Falls back to start/end locations.
  List<Stop> get _stops {
    final real = widget.data.stops ?? const <Stop>[];

    if (real.isNotEmpty) return real;

    return [
      if ((widget.data.startLocation ?? '').isNotEmpty)
        Stop(address: widget.data.startLocation),
      if ((widget.data.endLocation ?? '').isNotEmpty)
        Stop(address: widget.data.endLocation),
    ];
  }

  Future<void> _handleViewDetails() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      await widget.onViewDetails?.call();
    } catch (e, stackTrace) {
      debugPrint('View Trip Details error: $e');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.of(context).size.width * 0.82;
    final stops = _stops;
    final loadNo = widget.data.loadNumber ?? '';
    final driver = widget.data.driverName ?? '';

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: ChatUi.line),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---------- Header: trip ----------
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      ChatUi.brand,
                      Color.lerp(ChatUi.brand, Colors.white, .18)!,
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_shipping_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Trip ${widget.data.tripNumber ?? '-'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          // if (loadNo.isNotEmpty || driver.isNotEmpty)
                          //   Padding(
                          //     padding: const EdgeInsets.only(top: 2),
                          //     child: Text(
                          //       [
                          //         if (loadNo.isNotEmpty) 'Load $loadNo',
                          //         // if (driver.isNotEmpty) driver,
                          //       ].join('  •  '),
                          //       maxLines: 1,
                          //       overflow: TextOverflow.ellipsis,
                          //       style: const TextStyle(
                          //         color: Colors.white70,
                          //         fontSize: 12,
                          //       ),
                          //     ),
                          //   ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ---------- Timeline ----------
              if (stops.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < stops.length; i++)
                        _StopRow(
                          stop: stops[i],
                          isFirst: i == 0,
                          isLast: i == stops.length - 1,
                        ),
                    ],
                  ),
                ),

              // ---------- Equipment ----------
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: ChatUi.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _EquipmentItem(
                        icon: Icons.local_shipping_rounded,
                        label: 'Truck',
                        value: widget.data.truck ?? '-',
                      ),
                    ),
                    Container(width: 1, height: 32, color: ChatUi.line),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _EquipmentItem(
                        icon: Icons.rv_hookup_rounded,
                        label: 'Trailer',
                        value: widget.data.trailer ?? '-',
                      ),
                    ),
                  ],
                ),
              ),

              // ---------- Footer Button ----------
              // Padding(
              //   padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              //   child: SizedBox(
              //     width: double.infinity,
              //     height: 44,
              //     child: ElevatedButton.icon(
              //       onPressed: onViewDetails,
              //       icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              //       label: const Text(
              //         'View Trip Details',
              //         style: TextStyle(
              //           fontSize: 14,
              //           fontWeight: FontWeight.w700,
              //         ),
              //       ),
              //       style: ElevatedButton.styleFrom(
              //         backgroundColor: ChatUi.brand,
              //         foregroundColor: Colors.white,
              //         elevation: 0,
              //         shape: RoundedRectangleBorder(
              //           borderRadius: BorderRadius.circular(12),
              //         ),
              //       ),
              //     ),
              //   ),
              // ),

              // ---------- Footer Button ----------
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading || widget.onViewDetails == null
                        ? null
                        : _handleViewDetails,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(
                      _isLoading ? 'Loading...' : 'View Trip Details',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ChatUi.brand,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: ChatUi.brand.withOpacity(0.6),
                      disabledForegroundColor: Colors.white,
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
      ),
    );
  }
}

// ============================================================
// ONE STOP (dot + line on the left, text in the middle, date on the right)
// ============================================================
class _StopRow extends StatelessWidget {
  final Stop stop;
  final bool isFirst;
  final bool isLast;

  const _StopRow({
    required this.stop,
    required this.isFirst,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final Color dotColor = isFirst ? _green : (isLast ? _red : _grey);

    final name = (stop.name ?? '').trim();
    final address = (stop.address ?? '').trim();
    final date = (stop.date ?? '').trim();
    final loadNumbers = (stop.loads ?? const [])
        .map((l) => l.loadNumber)
        .whereType<String>()
        .where((n) => n.isNotEmpty)
        .toSet() // remove duplicates
        .join(', ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // dot + connecting line
          SizedBox(
            width: 14,
            child: Column(
              children: [
                const SizedBox(height: 2),
                Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: isFirst ? dotColor : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.only(top: 3),
                      color: ChatUi.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // name, address, load tag
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 6 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (name.isNotEmpty) ...[
                    Text(
                      name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: ChatUi.muted,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                  Text(
                    address.isEmpty ? '-' : address.toUpperCase(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: ChatUi.ink,
                      height: 1.3,
                    ),
                  ),
                  if (loadNumbers.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Text(
                        loadNumbers,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: ChatUi.ink,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // date on the right
          if (date.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              date,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: ChatUi.ink,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// TRUCK / TRAILER
// ============================================================
class _EquipmentItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _EquipmentItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: ChatUi.brand),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: ChatUi.muted),
              ),
              Text(
                value.isEmpty ? '-' : value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: ChatUi.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
