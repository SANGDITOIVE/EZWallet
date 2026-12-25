import 'dart:async';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Provider.of<AllWallets>(context).list
// Provider.of<AllWallets>(context).indexedByPk

// Examples: Get the current selected wallets decimals
// Provider.of<AllWallets>(context).indexedByPk[appStateSettings["selectedWalletPk"]]?.decimals

class WatchAllWallets extends StatefulWidget {
  const WatchAllWallets({required this.child, super.key});
  final Widget child;

  @override
  State<WatchAllWallets> createState() => _WatchAllWalletsState();
}

class _WatchAllWalletsState extends State<WatchAllWallets> {
  late FinanceDatabase _db = database;
  late Stream<AllWallets> _stream = _db.watchAllWalletsIndexed();

  @override
  Widget build(BuildContext context) {
    if (!identical(_db, database)) {
      _db = database;
      _stream = _db.watchAllWalletsIndexed();
    }
    return StreamProvider<AllWallets>.value(
      initialData: AllWallets(list: [], indexedByPk: {}),
      value: _stream,
      child: widget.child,
    );
  }
}

final selectedWalletPkController =
    StreamController<SelectedWalletPk>.broadcast();

class WatchSelectedWalletPk extends StatelessWidget {
  const WatchSelectedWalletPk({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return StreamProvider<SelectedWalletPk>.value(
      initialData: SelectedWalletPk(
          selectedWalletPk: appStateSettings["selectedWalletPk"] ?? "0"),
      value: selectedWalletPkController.stream,
      child: child,
    );
  }
}
