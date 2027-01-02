import 'dart:io';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_features/cashflow/cashflow_event_repository.dart';
import 'package:budget/v2_features/cashflow/cashflow_forecast_engine.dart';
import 'package:budget/v2_features/cashflow/device_calendar_bridge.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CashFlowCalendarPage extends StatefulWidget {
  const CashFlowCalendarPage({super.key, this.initialHorizonDays = 30});

  final int initialHorizonDays;

  @override
  State<CashFlowCalendarPage> createState() => _CashFlowCalendarPageState();
}

class _CashFlowCalendarPageState extends State<CashFlowCalendarPage> {
  late int _horizonDays = widget.initialHorizonDays;
  late final CashFlowEventRepository _repo = CashFlowEventRepository(database);
  CashFlowForecastReport? _report;
  bool _loading = true;

  static final _vndFmt = NumberFormat('#,##0', 'vi_VN');

  String _fmtVnd(double v, {bool signed = false}) {
    final abs = _vndFmt.format(v.round().abs());
    if (signed) {
      return v >= 0 ? '+$abs ₫' : '-$abs ₫';
    }
    return v < 0 ? '-$abs ₫' : '$abs ₫';
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (mounted) setState(() => _loading = true);
    final report = await CashFlowForecastEngine.computeForecast(
      database,
      horizonDays: _horizonDays,
    );
    if (!mounted) return;
    setState(() {
      _report = report;
      _loading = false;
    });
  }

  Future<void> _exportIcs() async {
    final report = _report;
    final bool isVi = isVietnameseLocale(context);
    if (report == null || report.upcomingItems.isEmpty) {
      HapticService.instance.play(Haptic.warning);
      _toast(isVi ? 'Chưa có sự kiện nào để xuất' : 'No events to export');
      return;
    }
    HapticService.instance.play(Haptic.tap);
    final items = report.upcomingItems
        .map(
          (e) => CashFlowCalendarExportItem(
            uid: e.id,
            title: '${e.isIncome ? "+" : "-"}${_vndFmt.format(e.amount.round())}đ · ${e.title}',
            start: e.date,
            allDay: true,
            description: e.note.isNotEmpty
                ? e.note
                : (isVi ? 'Dự báo dòng tiền EZWallet' : 'EZWallet Cash Flow Forecast'),
          ),
        )
        .toList(growable: false);
    final ok = await DeviceCalendarBridge.exportIcsFile(
      items,
      fileName: 'ezwallet_cashflow_${_horizonDays}d.ics',
      calendarName: isVi ? 'Dòng tiền EZWallet' : 'EZWallet Cash Flow',
    );
    if (ok) {
      HapticService.instance.play(Haptic.success);
    }
  }

  Future<void> _importIcs() async {
    final bool isVi = isVietnameseLocale(context);
    HapticService.instance.play(Haptic.tap);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['ics'],
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.single.path;
      if (path == null) return;
      final raw = await File(path).readAsString();
      final parsed = DeviceCalendarBridge.parseIcsEvents(raw);
      final today = DateTime.now();
      final start = DateTime(today.year, today.month, today.day);
      final limit = start.add(const Duration(days: 90));
      final upcoming = parsed
          .where((e) => !e.date.isBefore(start) && !e.date.isAfter(limit))
          .toList(growable: false);
      if (upcoming.isEmpty) {
        HapticService.instance.play(Haptic.warning);
        _toast(isVi
            ? 'Không tìm thấy sự kiện trong 90 ngày tới'
            : 'No events found in the next 90 days');
        return;
      }
      if (!mounted) return;
      await _showIcsImportSheet(upcoming);
    } catch (_) {
      HapticService.instance.play(Haptic.error);
      _toast(isVi ? 'Không đọc được file .ics' : 'Failed to read .ics file');
    }
  }

  Future<void> _showIcsImportSheet(List<ParsedIcsEvent> events) async {
    final t = SettingsVisualTokens.of(context);
    final isVi = isVietnameseLocale(context);
    final selected = <String>{for (final e in events) e.uid};
    final amountCtrls = <String, TextEditingController>{
      for (final e in events) e.uid: TextEditingController(text: '500000'),
    };

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surface,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final inset = MediaQuery.of(ctx).viewInsets.bottom;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.82,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + inset),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isVi
                          ? 'Nhập ${events.length} sự kiện từ lịch'
                          : 'Import ${events.length} calendar events',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: events.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 0.75,
                          thickness: 0.75,
                          color: t.borderSubtle,
                        ),
                        itemBuilder: (_, idx) {
                          final ev = events[idx];
                          final checked = selected.contains(ev.uid);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: checked,
                                  onChanged: (v) {
                                    HapticService.instance.play(Haptic.toggle);
                                    setSheet(() {
                                      if (v == true) {
                                        selected.add(ev.uid);
                                      } else {
                                        selected.remove(ev.uid);
                                      }
                                    });
                                  },
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ev.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: t.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        DateFormat('dd/MM/yyyy').format(ev.date),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: t.textSecondary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 104,
                                  child: TextField(
                                    controller: amountCtrls[ev.uid],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: t.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      hintText: isVi ? 'Số tiền' : 'Amount',
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 8,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: t.primaryButtonBg,
                          foregroundColor: t.primaryButtonFg,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () async {
                          for (final ev in events) {
                            if (!selected.contains(ev.uid)) continue;
                            final rawAmt = (amountCtrls[ev.uid]?.text ?? '')
                                .replaceAll(RegExp(r'[^0-9]'), '');
                            final amt = int.tryParse(rawAmt) ?? 0;
                            if (amt <= 0) continue;
                            await _repo.saveEvent(
                              title: ev.title,
                              amountMinor: amt,
                              isIncome: false,
                              date: ev.date,
                              note: ev.description,
                              source: 'ics',
                            );
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        },
                        child: Text(
                          isVi ? 'Lưu sự kiện đã chọn' : 'Save selected',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      for (final c in amountCtrls.values) {
        c.dispose();
      }
    });

    if (saved == true) {
      HapticService.instance.play(Haptic.success);
      await _reload();
    }
  }

  Future<void> _showAddEventSheet() async {
    final t = SettingsVisualTokens.of(context);
    final isVi = isVietnameseLocale(context);
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool isIncome = false;
    bool monthly = false;
    bool pushToCalendar = false;
    DateTime pickedDate = DateTime.now().add(const Duration(days: 3));

    final created = await showModalBottomSheet<CashFlowCustomEvent>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surface,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final inset = MediaQuery.of(ctx).viewInsets.bottom;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + inset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isVi ? 'Thêm sự kiện dự kiến' : 'Add planned event',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Text(isVi ? 'Khoản chi' : 'Expense'),
                          selected: !isIncome,
                          onSelected: (_) {
                            HapticService.instance.play(Haptic.select);
                            setSheet(() => isIncome = false);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: Text(isVi ? 'Khoản thu' : 'Income'),
                          selected: isIncome,
                          onSelected: (_) {
                            HapticService.instance.play(Haptic.select);
                            setSheet(() => isIncome = true);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Tên sự kiện' : 'Title',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Số tiền (₫)' : 'Amount (₫)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      HapticService.instance.play(Haptic.tap);
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: pickedDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 1)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setSheet(() => pickedDate = picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.borderSubtle),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(isVi ? 'Ngày dự kiến' : 'Date',
                              style: TextStyle(color: t.textSecondary)),
                          Text(
                            DateFormat('dd/MM/yyyy').format(pickedDate),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isVi ? 'Lặp hàng tháng' : 'Repeat monthly',
                      style: TextStyle(fontSize: 13.5, color: t.textPrimary),
                    ),
                    value: monthly,
                    onChanged: (v) {
                      HapticService.instance.play(Haptic.toggle);
                      setSheet(() => monthly = v);
                    },
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isVi
                          ? 'Thêm luôn vào Lịch thiết bị'
                          : 'Also add to device Calendar',
                      style: TextStyle(fontSize: 13.5, color: t.textPrimary),
                    ),
                    value: pushToCalendar,
                    onChanged: (v) {
                      HapticService.instance.play(Haptic.toggle);
                      setSheet(() => pushToCalendar = v == true);
                    },
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.primaryButtonBg,
                        foregroundColor: t.primaryButtonFg,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () async {
                        final name = titleCtrl.text.trim();
                        final amt = int.tryParse(
                              amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                            ) ??
                            0;
                        if (name.isEmpty || amt <= 0) {
                          HapticService.instance.play(Haptic.warning);
                          return;
                        }
                        final ev = await _repo.saveEvent(
                          title: name,
                          amountMinor: amt,
                          isIncome: isIncome,
                          date: pickedDate,
                          note: noteCtrl.text.trim(),
                          recurrence: monthly ? 'monthly' : 'none',
                        );
                        if (pushToCalendar) {
                          await DeviceCalendarBridge.openInsertEvent(
                            title: '${isIncome ? "+" : "-"}${_vndFmt.format(amt)}đ · $name',
                            start: pickedDate,
                            allDay: true,
                            description: noteCtrl.text.trim(),
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop(ev);
                      },
                      child: Text(
                        isVi ? 'Lưu sự kiện' : 'Save event',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      titleCtrl.dispose();
      amountCtrl.dispose();
      noteCtrl.dispose();
    });

    if (created != null) {
      HapticService.instance.play(Haptic.success);
      await _reload();
    }
  }

  Future<void> _deleteCustomEvent(CashFlowScheduledItem item) async {
    final isVi = isVietnameseLocale(context);
    final rawId = item.id.contains('_') ? item.id.split('_').first : item.id;
    final all = await _repo.listEvents();
    CashFlowCustomEvent? backup;
    for (final ev in all) {
      if (ev.id == rawId || ev.id == item.id) {
        backup = ev;
        break;
      }
    }
    if (backup == null) return;
    await _repo.deleteEvent(backup.id);
    HapticService.instance.play(Haptic.warning);
    await _reload();
    if (!mounted) return;
    final savedBackup = backup;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isVi ? 'Đã xóa "${savedBackup.title}"' : 'Deleted "${savedBackup.title}"',
        ),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: isVi ? 'Hoàn tác' : 'Undo',
          onPressed: () async {
            await _repo.upsertRaw(savedBackup);
            HapticService.instance.play(Haptic.success);
            await _reload();
          },
        ),
      ),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = SettingsVisualTokens.of(context);
    final isVi = isVietnameseLocale(context);
    final report = _report;

    return Scaffold(
      backgroundColor: t.bgBase,
      appBar: AppBar(
        backgroundColor: t.bgBase,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          isVi ? 'Lịch dòng tiền' : 'Cash Flow Calendar',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isVi ? 'Nhập .ics' : 'Import .ics',
            icon: Icon(Icons.file_download_outlined, color: t.textPrimary),
            onPressed: _importIcs,
          ),
          IconButton(
            tooltip: isVi ? 'Xuất .ics' : 'Export .ics',
            icon: Icon(Icons.ios_share_rounded, color: t.textPrimary),
            onPressed: _exportIcs,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: t.primaryButtonBg,
        foregroundColor: t.primaryButtonFg,
        onPressed: () {
          HapticService.instance.play(Haptic.tap);
          _showAddEventSheet();
        },
        icon: const Icon(Icons.add_rounded),
        label: Text(isVi ? 'Sự kiện' : 'Event'),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Row(
              children: [
                for (final days in const [30, 60, 90])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        isVi ? '$days ngày' : '${days}d',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _horizonDays == days
                              ? t.primaryButtonFg
                              : t.textPrimary,
                        ),
                      ),
                      selected: _horizonDays == days,
                      selectedColor: t.primaryButtonBg,
                      backgroundColor: t.surface,
                      side: BorderSide(color: t.borderSubtle, width: 0.75),
                      onSelected: (_) {
                        HapticService.instance.play(Haptic.select);
                        if (_horizonDays != days) {
                          setState(() => _horizonDays = days);
                          _reload();
                        }
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading || report == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              t.buildCardSurface(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isVi
                          ? 'Số dư dự kiến sau $_horizonDays ngày'
                          : 'Projected balance in ${_horizonDays}d',
                      style: TextStyle(fontSize: 12.5, color: t.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _fmtVnd(report.endingBalance),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: report.endingBalance < 0 ? t.danger : t.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 132,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _BalanceCurvePainter(
                          points: report.dailyPoints,
                          lineColor: report.hasDeficit ? t.danger : t.healthy,
                          zeroLineColor: t.borderSubtle,
                          dotColor: report.hasDeficit ? t.danger : t.warning,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _miniStat(
                            t,
                            isVi ? 'Thu dự kiến' : 'Inflow',
                            _fmtVnd(report.totalInflow, signed: true),
                            t.healthy,
                          ),
                        ),
                        Expanded(
                          child: _miniStat(
                            t,
                            isVi ? 'Chi dự kiến' : 'Outflow',
                            _fmtVnd(-report.totalOutflow, signed: true),
                            t.danger,
                          ),
                        ),
                        Expanded(
                          child: _miniStat(
                            t,
                            isVi ? 'Thấp nhất' : 'Lowest',
                            _fmtVnd(report.lowestBalance),
                            report.hasDeficit ? t.danger : t.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    if (report.hasDeficit && report.firstDeficitDate != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: t.danger.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isVi
                              ? 'Dự kiến âm tiền từ ${DateFormat('dd/MM').format(report.firstDeficitDate!)} (${report.deficitDaysCount} ngày).'
                              : 'Projected negative from ${DateFormat('dd/MM').format(report.firstDeficitDate!)} (${report.deficitDaysCount} days).',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: t.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isVi
                    ? 'Lịch trình sắp tới (${report.upcomingItems.length})'
                    : 'Upcoming items (${report.upcomingItems.length})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              if (report.upcomingItems.isEmpty)
                t.buildCardSurface(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    isVi
                        ? 'Chưa có khoản thu/chi định kỳ hay sự kiện nào trong $_horizonDays ngày tới.'
                        : 'No recurring items or events in the next $_horizonDays days.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: t.textSecondary),
                  ),
                )
              else
                t.buildCardSurface(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (int i = 0; i < report.upcomingItems.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 0.75,
                            thickness: 0.75,
                            color: t.borderSubtle,
                          ),
                        _buildItemRow(t, report.upcomingItems[i], isVi),
                      ],
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _miniStat(
    SettingsVisualTokens t,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: t.textSecondary)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildItemRow(
    SettingsVisualTokens t,
    CashFlowScheduledItem item,
    bool isVi,
  ) {
    final sourceLabel = switch (item.source) {
      'recurring' => isVi ? 'Định kỳ' : 'Recurring',
      'upcoming' => isVi ? 'Sắp tới' : 'Upcoming',
      'ics' => 'Calendar',
      _ => isVi ? 'Sự kiện' : 'Event',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 44,
            alignment: Alignment.centerLeft,
            child: Text(
              DateFormat('dd/MM').format(item.date),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: t.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
                Text(
                  sourceLabel,
                  style: TextStyle(fontSize: 11, color: t.textSecondary),
                ),
              ],
            ),
          ),
          Text(
            _fmtVnd(item.signedAmount, signed: true),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: item.isIncome ? t.healthy : t.danger,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: isVi ? 'Thêm vào Lịch' : 'Add to Calendar',
            icon: Icon(
              Icons.event_available_outlined,
              size: 18,
              color: t.textSecondary,
            ),
            onPressed: () async {
              HapticService.instance.play(Haptic.tap);
              final ok = await DeviceCalendarBridge.openInsertEvent(
                title:
                    '${item.isIncome ? "+" : "-"}${_vndFmt.format(item.amount.round())}đ · ${item.title}',
                start: item.date,
                allDay: true,
                description: item.note,
              );
              if (!ok) {
                _toast(isVi
                    ? 'Không mở được ứng dụng Lịch'
                    : 'Could not open Calendar app');
              }
            },
          ),
          if (item.canDelete)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: isVi ? 'Xóa' : 'Delete',
              icon: Icon(Icons.close_rounded, size: 17, color: t.textSecondary),
              onPressed: () => _deleteCustomEvent(item),
            ),
        ],
      ),
    );
  }
}

class _BalanceCurvePainter extends CustomPainter {
  final List<CashFlowDayPoint> points;
  final Color lineColor;
  final Color zeroLineColor;
  final Color dotColor;

  _BalanceCurvePainter({
    required this.points,
    required this.lineColor,
    required this.zeroLineColor,
    required this.dotColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    double minV = points.first.runningBalance;
    double maxV = points.first.runningBalance;
    int lowIdx = 0;
    for (int i = 0; i < points.length; i++) {
      final v = points[i].runningBalance;
      if (v < minV) {
        minV = v;
        lowIdx = i;
      }
      if (v > maxV) maxV = v;
    }
    if (minV > 0 && maxV > 0) minV = 0;
    if (maxV - minV < 1) maxV = minV + 1;

    const padY = 10.0;
    final usableH = size.height - padY * 2;
    double yFor(double v) =>
        padY + usableH * (1 - ((v - minV) / (maxV - minV)).clamp(0.0, 1.0));
    double xFor(int idx) => size.width * (idx / (points.length - 1));

    // Zero baseline
    if (minV <= 0 && maxV >= 0) {
      final zy = yFor(0);
      final dashPaint = Paint()
        ..color = zeroLineColor
        ..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, zy), Offset((x + 4).clamp(0, size.width), zy), dashPaint);
      }
    }

    final path = Path()..moveTo(xFor(0), yFor(points.first.runningBalance));
    for (int i = 1; i < points.length; i++) {
      path.lineTo(xFor(i), yFor(points[i].runningBalance));
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lineColor.withOpacity(0.22), lineColor.withOpacity(0.0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Lowest point dot
    final lx = xFor(lowIdx);
    final ly = yFor(points[lowIdx].runningBalance);
    canvas.drawCircle(Offset(lx, ly), 5, Paint()..color = dotColor);
    canvas.drawCircle(
      Offset(lx, ly),
      2.2,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _BalanceCurvePainter old) =>
      old.points != points || old.lineColor != lineColor;
}
