import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/commission_model.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../../shared/widgets/app_card.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../widgets/resubmit_receipt_sheet.dart';

/// Unified Employee / Courier Cash Custody, Bank Transfers & Commissions view.
/// - Used standalone at `/ops/custody` (with AppBar)
/// - Used embedded as Tab 3 inside `CourierScaffold` (`isCourierShell: true`)
class CustodyView extends StatefulWidget {
  final bool isCourierShell;
  final int? initialCollectionId;
  final String? initialTrackingNumber;
  final bool autoOpenResubmit;

  const CustodyView({
    super.key,
    this.isCourierShell = false,
    this.initialCollectionId,
    this.initialTrackingNumber,
    this.autoOpenResubmit = false,
  });

  @override
  State<CustodyView> createState() => _CustodyViewState();
}

class _CustodyViewState extends State<CustodyView> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _custodyData = {};
  CourierCommissionsResponse? _commissions;
  String? _commissionStateFilter; // null = all | 'pending' | 'in_settlement' | 'settled'
  bool _loadingCommissions = false;
  int _selectedSubTab = 0; // 0 = Cash Custody, 1 = Pending Bank, 2 = Commissions
  bool _handledAutoResubmit = false;

  bool get _showCommissions {
    final user = context.read<AuthViewModel>().user;
    return widget.isCourierShell ||
        user?.isCourier == true ||
        user?.canActAsCourier == true ||
        user?.permissions.canViewCommissions == true;
  }

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final repo = context.read<OperationsRepository>();
      final custodyFuture = repo.getCustodySummary();
      Future<CourierCommissionsResponse?>? commissionsFuture;
      if (_showCommissions) {
        commissionsFuture = repo
            .getCourierCommissions(state: _commissionStateFilter)
            .then<CourierCommissionsResponse?>((v) => v)
            .catchError((_) => null);
      }

      final custodyRes = await custodyFuture;
      final commRes = commissionsFuture != null ? await commissionsFuture : null;
      if (!mounted) return;
      setState(() {
        _custodyData = custodyRes;
        _commissions = commRes;
        _loading = false;
      });

      _maybeAutoOpenResubmit();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _reloadCommissions(String? stateFilter) async {
    setState(() {
      _commissionStateFilter = stateFilter;
      _loadingCommissions = true;
    });
    try {
      final res = await context
          .read<OperationsRepository>()
          .getCourierCommissions(state: stateFilter);
      if (!mounted) return;
      setState(() {
        _commissions = res;
        _loadingCommissions = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCommissions = false);
    }
  }

  void _maybeAutoOpenResubmit() {
    if (_handledAutoResubmit || !widget.autoOpenResubmit) return;
    if (widget.initialCollectionId == null &&
        (widget.initialTrackingNumber == null || widget.initialTrackingNumber!.isEmpty)) {
      return;
    }
    _handledAutoResubmit = true;

    final openCash =
        (_custodyData['open_cash_items'] as List?)?.whereType<Map>().toList() ?? [];
    Map? matched;
    for (final item in openCash) {
      final id = (item['id'] as num?)?.toInt();
      final trk = item['tracking_number']?.toString() ?? item['shipment_name']?.toString() ?? '';
      if (widget.initialCollectionId != null && id == widget.initialCollectionId) {
        matched = item;
        break;
      }
      if (widget.initialTrackingNumber != null &&
          widget.initialTrackingNumber!.isNotEmpty &&
          trk.toLowerCase() == widget.initialTrackingNumber!.toLowerCase()) {
        matched = item;
        break;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (matched != null) {
        _openResubmitForItem(matched);
      } else {
        ResubmitReceiptSheet.open(
          context,
          collectionId: widget.initialCollectionId,
          trackingNumber: widget.initialTrackingNumber,
          onResubmitted: _loadAll,
        );
      }
    });
  }

  void _openResubmitForItem(Map item) {
    ResubmitReceiptSheet.open(
      context,
      collectionId: (item['id'] as num?)?.toInt(),
      trackingNumber:
          item['tracking_number']?.toString() ?? item['shipment_name']?.toString(),
      amount: (item['amount'] as num?)?.toDouble(),
      currency: item['currency']?.toString() ?? _custodyData['currency']?.toString(),
      rejectionReason: item['rejection_reason']?.toString(),
      initialTransferRef: item['transfer_reference']?.toString(),
      onResubmitted: _loadAll,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showCommissions = _showCommissions;
    final currency = _custodyData['currency']?.toString() ??
        _commissions?.currency ??
        AppStrings.sar;

    final cashTotal =
        (_custodyData['open_cash_custody_total'] as num?)?.toDouble() ??
            _commissions?.summary.openCashCustodyTotal ??
            0.0;
    final cashCount =
        (_custodyData['open_cash_custody_count'] as num?)?.toInt() ??
            _commissions?.summary.openCashCustodyCount ??
            0;
    final bankTotal = (_custodyData['pending_bank_total'] as num?)?.toDouble() ?? 0.0;
    final bankCount = (_custodyData['pending_bank_count'] as num?)?.toInt() ?? 0;

    final openCashItems =
        (_custodyData['open_cash_items'] as List?)?.whereType<Map>().toList() ?? [];
    final pendingBankItems =
        (_custodyData['pending_bank_items'] as List?)?.whereType<Map>().toList() ?? [];
    final settledItems =
        (_custodyData['recent_settled_items'] as List?)?.whereType<Map>().toList() ?? [];

    final commSummary = _commissions?.summary ?? const CourierCommissionsSummary();

    final content = RefreshIndicator(
      onRefresh: _loadAll,
      color: AppColors.primary,
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _error != null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 48),
                    const Icon(Icons.error_outline, color: AppColors.error, size: 40),
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: GoogleFonts.cairo(
                        color: AppColors.error,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton.icon(
                        onPressed: _loadAll,
                        icon: const Icon(Icons.refresh),
                        label: Text(AppStrings.t('إعادة المحاولة', 'Retry'), style: GoogleFonts.cairo()),
                      ),
                    ),
                  ],
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    // 2 Prominent Top Summary Cards
                    Row(
                      children: [
                        Expanded(
                          child: _buildSummaryTile(
                            title: AppStrings.t('عهدة الكاش المفتوحة (عليّ)', 'Open Cash Custody'),
                            amount: '${cashTotal.toStringAsFixed(2)} $currency',
                            subtitle: '$cashCount ${AppStrings.t('شحنة', 'shipments')}',
                            color: Colors.amber.shade800,
                            icon: Icons.account_balance_wallet_outlined,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: showCommissions
                              ? _buildSummaryTile(
                                  title: AppStrings.t('عمولاتي المستحقة (لي)', 'Pending Commissions'),
                                  amount: '${commSummary.pendingTotal.toStringAsFixed(2)} $currency',
                                  subtitle:
                                      '${AppStrings.t('الإجمالي المكتسب:', 'Total earned:')} ${commSummary.totalEarned.toStringAsFixed(2)}',
                                  color: Colors.green.shade700,
                                  icon: Icons.payments_outlined,
                                  isDark: isDark,
                                )
                              : _buildSummaryTile(
                                  title: AppStrings.t('تحويلات قيد التشييك', 'Pending Bank Check'),
                                  amount: '${bankTotal.toStringAsFixed(2)} $currency',
                                  subtitle: '$bankCount ${AppStrings.t('سند', 'receipts')}',
                                  color: Colors.blue.shade700,
                                  icon: Icons.account_balance_outlined,
                                  isDark: isDark,
                                ),
                        ),
                      ],
                    ),

                    if (showCommissions && bankCount > 0) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: isDark ? 0.16 : 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.account_balance_outlined, size: 17, color: Colors.blue.shade700),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${AppStrings.t('تحويلات بانتظار مراجعة المالية:', 'Pending bank verification:')} $bankCount (${bankTotal.toStringAsFixed(2)} $currency)',
                                style: GoogleFonts.cairo(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.blue.shade200 : Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Sub-tabs Bar
                    _buildSubTabsBar(
                      isDark: isDark,
                      showCommissions: showCommissions,
                      cashCount: openCashItems.length,
                      bankCount: pendingBankItems.length,
                      commCount: _commissions?.lines.length ?? 0,
                    ),
                    const SizedBox(height: 14),

                    // Active Sub-tab Content
                    if (_selectedSubTab == 0)
                      _buildCollectionsSection(
                        title: AppStrings.t('العهد النقدية المفتوحة بذمتك', 'Open Cash Custody Items'),
                        items: openCashItems,
                        emptyText: AppStrings.t('لا توجد عهد نقدية مفتوحة حالياً', 'No open cash custody items'),
                        isDark: isDark,
                      )
                    else if (_selectedSubTab == 1) ...[
                      _buildCollectionsSection(
                        title: AppStrings.t('تحويلات بانتظار مراجعة المالية', 'Bank Transfers Pending Review'),
                        items: pendingBankItems,
                        emptyText: AppStrings.t('لا توجد حوالات بانتظار المراجعة', 'No bank transfers pending verification'),
                        isDark: isDark,
                      ),
                      if (settledItems.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _buildCollectionsSection(
                          title: AppStrings.t('آخر التحصيلات المُورَّدة / المعتمدة', 'Recently Settled / Verified'),
                          items: settledItems,
                          emptyText: '',
                          isDark: isDark,
                        ),
                      ],
                    ] else if (showCommissions)
                      _buildCommissionsSection(isDark, currency),
                  ],
                ),
    );

    if (widget.isCourierShell) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          showCommissions
              ? AppStrings.t('عهدتي وعمولاتي', 'My Custody & Commissions')
              : AppStrings.t('عهدتي وتحصيلاتي', 'My Custody & Collections'),
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadAll),
        ],
      ),
      body: content,
    );
  }

  Widget _buildSubTabsBar({
    required bool isDark,
    required bool showCommissions,
    required int cashCount,
    required int bankCount,
    required int commCount,
  }) {
    final tabs = <Map<String, dynamic>>[
      {'idx': 0, 'label': '${AppStrings.t('العهدة النقدية', 'Cash')} ($cashCount)'},
      {'idx': 1, 'label': '${AppStrings.t('التحويلات', 'Bank')} ($bankCount)'},
      if (showCommissions)
        {'idx': 2, 'label': '${AppStrings.t('عمولاتي', 'Commissions')} ($commCount)'},
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: tabs.map((t) {
          final idx = t['idx'] as int;
          final selected = _selectedSubTab == idx;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedSubTab = idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  t['label'] as String,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? Colors.white
                        : (isDark ? Colors.white70 : const Color(0xFF475569)),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryTile({
    required String title,
    required String amount,
    required String subtitle,
    required Color color,
    required IconData icon,
    required bool isDark,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.cairo(
              fontSize: 11,
              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            amount,
            style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w900, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            subtitle,
            style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionsSection({
    required String title,
    required List<Map> items,
    required String emptyText,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$title (${items.length})',
          style: GoogleFonts.cairo(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Text(
                emptyText,
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                ),
              ),
            ),
          )
        else
          ...items.map((item) {
            final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
            final goodsCod = (item['goods_cod_amount'] as num?)?.toDouble() ?? 0.0;
            final receiverFee = (item['receiver_fee_amount'] as num?)?.toDouble() ?? 0.0;
            final curr = item['currency']?.toString() ?? AppStrings.sar;
            final state = item['state']?.toString() ?? '';
            final wasRejected = item['was_bank_rejected'] == true;
            final rejectionReason = item['rejection_reason']?.toString() ?? '';
            final canResubmit = item['can_resubmit_receipt'] == true;
            final resubmissionCount = (item['resubmission_count'] as num?)?.toInt() ?? 0;
            final bankName = item['bank_name']?.toString() ?? '';
            final ref = item['transfer_reference']?.toString() ?? '';
            final tracking = item['tracking_number']?.toString() ??
                item['shipment_name']?.toString() ??
                '';

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          onTap: tracking.isNotEmpty
                              ? () => context.push(
                                    '/shipment-details/${Uri.encodeComponent(tracking)}',
                                  )
                              : null,
                          child: Text(
                            tracking,
                            style: GoogleFonts.cairo(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        Text(
                          '${amount.toStringAsFixed(2)} $curr',
                          style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item['name'] ?? ''}${bankName.isNotEmpty ? ' • $bankName' : ''}${ref.isNotEmpty ? ' ($ref)' : ''}',
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                      ),
                    ),
                    if (goodsCod > 0 || receiverFee > 0) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        children: [
                          if (goodsCod > 0)
                            Text(
                              '${AppStrings.t('قيمة البضاعة:', 'Goods COD:')} ${goodsCod.toStringAsFixed(2)} $curr',
                              style: GoogleFonts.cairo(fontSize: 10.5, color: Colors.grey.shade600),
                            ),
                          if (receiverFee > 0)
                            Text(
                              '${AppStrings.t('رسوم الشحن على المستلم:', 'Receiver Fee:')} ${receiverFee.toStringAsFixed(2)} $curr',
                              style: GoogleFonts.cairo(fontSize: 10.5, color: Colors.grey.shade600),
                            ),
                        ],
                      ),
                    ],
                    if (wasRejected) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rejectionReason.isNotEmpty
                                  ? '${AppStrings.t('تم رفض الإيصال البنكي:', 'Bank receipt rejected:')} $rejectionReason'
                                  : AppStrings.t('تم رفض الإيصال البنكي وتحويل المبلغ لعهدة نقدية', 'Bank receipt rejected and converted to cash custody'),
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: AppColors.error,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (resubmissionCount > 0)
                              Text(
                                '${AppStrings.t('عدد محاولات إعادة الرفع:', 'Resubmission attempts:')} $resubmissionCount',
                                style: GoogleFonts.cairo(fontSize: 10, color: AppColors.error),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (canResubmit) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _openResubmitForItem(item),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.blue.shade700,
                            side: BorderSide(color: Colors.blue.shade600),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                          ),
                          icon: const Icon(Icons.upload_file_rounded, size: 17),
                          label: Text(
                            AppStrings.t('إعادة رفع إيصال بنكي', 'Resubmit Bank Receipt'),
                            style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                    if (state == 'verified' || state == 'settled') ...[
                      const SizedBox(height: 6),
                      Text(
                        state == 'verified'
                            ? AppStrings.t('✔️ تم التشييك والترحيل للبنك', '✔️ Verified & Posted to Bank')
                            : AppStrings.t('✔️ تم التوريد للصندوق', '✔️ Settled to Cash Safe'),
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildCommissionsSection(bool isDark, String currency) {
    final comm = _commissions;
    final summary = comm?.summary ?? const CourierCommissionsSummary();
    final lines = comm?.lines ?? const <CommissionLineModel>[];
    final settlements = comm?.recentSettlements ?? const <CommissionSettlementModel>[];

    final filters = <Map<String, String?>>[
      {'key': null, 'label': AppStrings.t('الكل', 'All')},
      {'key': 'pending', 'label': AppStrings.t('معلق', 'Pending')},
      {'key': 'in_settlement', 'label': AppStrings.t('قيد التسوية', 'In Settlement')},
      {'key': 'settled', 'label': AppStrings.t('تم الصرف', 'Settled')},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Commission Breakdown Pills
        Row(
          children: [
            Expanded(
              child: _MiniStatChip(
                label: AppStrings.t('معلق', 'Pending'),
                value: '${summary.pendingTotal.toStringAsFixed(1)} $currency',
                color: Colors.amber.shade800,
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniStatChip(
                label: AppStrings.t('قيد التسوية', 'Settling'),
                value: '${summary.inSettlementTotal.toStringAsFixed(1)} $currency',
                color: Colors.blue.shade700,
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniStatChip(
                label: AppStrings.t('تم صرفه', 'Paid'),
                value: '${summary.settledTotal.toStringAsFixed(1)} $currency',
                color: Colors.green.shade700,
                isDark: isDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // State Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: filters.map((f) {
              final key = f['key'];
              final selected = _commissionStateFilter == key;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  selected: selected,
                  label: Text(
                    f['label']!,
                    style: GoogleFonts.cairo(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                    ),
                  ),
                  selectedColor: AppColors.primary,
                  onSelected: (_) => _reloadCommissions(key),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),

        Text(
          '${AppStrings.t('تفاصيل العمولات لكل شحنة', 'Commission Lines')} (${lines.length})',
          style: GoogleFonts.cairo(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),

        if (_loadingCommissions)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (lines.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Text(
                AppStrings.t('لا توجد عمولات مسجلة في هذا التصنيف', 'No commission lines found'),
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                ),
              ),
            ),
          )
        else
          ...lines.map((line) {
            final stateColor = line.state == 'settled'
                ? AppColors.success
                : (line.state == 'in_settlement' ? Colors.blue.shade700 : Colors.amber.shade800);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                onTap: line.trackingNumber.isNotEmpty
                    ? () => context.push(
                          '/shipment-details/${Uri.encodeComponent(line.trackingNumber)}',
                        )
                    : null,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line.shipmentName.isNotEmpty ? line.shipmentName : line.name,
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${line.operationTypeLabel}${line.date.isNotEmpty ? ' • ${line.date}' : ''}',
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                            ),
                          ),
                          if (line.settlementName.isNotEmpty)
                            Text(
                              '${AppStrings.t('التسوية:', 'Settlement:')} ${line.settlementName}',
                              style: GoogleFonts.cairo(fontSize: 10.5, color: Colors.grey),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '+${line.amount.toStringAsFixed(2)} ${line.currency}',
                          style: GoogleFonts.cairo(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.green.shade700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: stateColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            line.stateLabel.isNotEmpty ? line.stateLabel : line.state,
                            style: GoogleFonts.cairo(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: stateColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

        if (settlements.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            '${AppStrings.t('سجل التسويات الأخيرة', 'Recent Settlements')} (${settlements.length})',
            style: GoogleFonts.cairo(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...settlements.map((st) {
            final isPaid = st.paymentState == 'paid';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (isPaid ? AppColors.success : Colors.blue).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isPaid ? Icons.check_circle_outline : Icons.receipt_long_outlined,
                        color: isPaid ? AppColors.success : Colors.blue.shade700,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            st.name,
                            style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${st.date} • ${st.shipmentCount} ${AppStrings.t('شحنة', 'shipments')}',
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${st.totalAmount.toStringAsFixed(2)} $currency',
                          style: GoogleFonts.cairo(fontSize: 13.5, fontWeight: FontWeight.w900),
                        ),
                        Text(
                          isPaid
                              ? AppStrings.t('تم الصرف ✔️', 'Paid ✔️')
                              : AppStrings.t('مؤكدة', 'Confirmed'),
                          style: GoogleFonts.cairo(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: isPaid ? AppColors.success : Colors.blue.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _MiniStatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool isDark;

  const _MiniStatChip({
    required this.label,
    required this.value,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.cairo(fontSize: 10, color: isDark ? Colors.white70 : Colors.black54),
          ),
          Text(
            value,
            style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w900, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
