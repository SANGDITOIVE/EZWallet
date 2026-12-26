// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tables.dart';

// ignore_for_file: type=lint
class $WalletsTable extends Wallets
    with TableInfo<$WalletsTable, TransactionWallet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WalletsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _walletPkMeta =
      const VerificationMeta('walletPk');
  @override
  late final GeneratedColumn<String> walletPk = GeneratedColumn<String>(
      'wallet_pk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      clientDefault: () => uuid.v4());
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _colourMeta = const VerificationMeta('colour');
  @override
  late final GeneratedColumn<String> colour = GeneratedColumn<String>(
      'colour', aliasedName, true,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _iconNameMeta =
      const VerificationMeta('iconName');
  @override
  late final GeneratedColumn<String> iconName = GeneratedColumn<String>(
      'icon_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _dateCreatedMeta =
      const VerificationMeta('dateCreated');
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
      'date_created', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _currencyMeta =
      const VerificationMeta('currency');
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
      'currency', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _currencyFormatMeta =
      const VerificationMeta('currencyFormat');
  @override
  late final GeneratedColumn<String> currencyFormat = GeneratedColumn<String>(
      'currency_format', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _decimalsMeta =
      const VerificationMeta('decimals');
  @override
  late final GeneratedColumn<int> decimals = GeneratedColumn<int>(
      'decimals', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: Constant(2));
  static const VerificationMeta _homePageWidgetDisplayMeta =
      const VerificationMeta('homePageWidgetDisplay');
  @override
  late final GeneratedColumnWithTypeConverter<List<HomePageWidgetDisplay>?,
      String> homePageWidgetDisplay = GeneratedColumn<String>(
          'home_page_widget_display', aliasedName, true,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant(null))
      .withConverter<List<HomePageWidgetDisplay>?>(
          $WalletsTable.$converterhomePageWidgetDisplayn);
  @override
  List<GeneratedColumn> get $columns => [
        walletPk,
        name,
        colour,
        iconName,
        dateCreated,
        dateTimeModified,
        order,
        currency,
        currencyFormat,
        decimals,
        homePageWidgetDisplay
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'wallets';
  @override
  VerificationContext validateIntegrity(Insertable<TransactionWallet> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('wallet_pk')) {
      context.handle(_walletPkMeta,
          walletPk.isAcceptableOrUnknown(data['wallet_pk']!, _walletPkMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('colour')) {
      context.handle(_colourMeta,
          colour.isAcceptableOrUnknown(data['colour']!, _colourMeta));
    }
    if (data.containsKey('icon_name')) {
      context.handle(_iconNameMeta,
          iconName.isAcceptableOrUnknown(data['icon_name']!, _iconNameMeta));
    }
    if (data.containsKey('date_created')) {
      context.handle(
          _dateCreatedMeta,
          dateCreated.isAcceptableOrUnknown(
              data['date_created']!, _dateCreatedMeta));
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(_currencyMeta,
          currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta));
    }
    if (data.containsKey('currency_format')) {
      context.handle(
          _currencyFormatMeta,
          currencyFormat.isAcceptableOrUnknown(
              data['currency_format']!, _currencyFormatMeta));
    }
    if (data.containsKey('decimals')) {
      context.handle(_decimalsMeta,
          decimals.isAcceptableOrUnknown(data['decimals']!, _decimalsMeta));
    }
    context.handle(
        _homePageWidgetDisplayMeta, const VerificationResult.success());
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {walletPk};
  @override
  TransactionWallet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionWallet(
      walletPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_pk'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      colour: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}colour']),
      iconName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}icon_name']),
      dateCreated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_created'])!,
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      currency: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}currency']),
      currencyFormat: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}currency_format']),
      decimals: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}decimals'])!,
      homePageWidgetDisplay: $WalletsTable.$converterhomePageWidgetDisplayn
          .fromSql(attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}home_page_widget_display'])),
    );
  }

  @override
  $WalletsTable createAlias(String alias) {
    return $WalletsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<HomePageWidgetDisplay>, String>
      $converterhomePageWidgetDisplay =
      const HomePageWidgetDisplayListInColumnConverter();
  static TypeConverter<List<HomePageWidgetDisplay>?, String?>
      $converterhomePageWidgetDisplayn =
      NullAwareTypeConverter.wrap($converterhomePageWidgetDisplay);
}

class TransactionWallet extends DataClass
    implements Insertable<TransactionWallet> {
  final String walletPk;
  final String name;
  final String? colour;
  final String? iconName;
  final DateTime dateCreated;
  final DateTime? dateTimeModified;
  final int order;
  final String? currency;
  final String? currencyFormat;
  final int decimals;
  final List<HomePageWidgetDisplay>? homePageWidgetDisplay;
  const TransactionWallet(
      {required this.walletPk,
      required this.name,
      this.colour,
      this.iconName,
      required this.dateCreated,
      this.dateTimeModified,
      required this.order,
      this.currency,
      this.currencyFormat,
      required this.decimals,
      this.homePageWidgetDisplay});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['wallet_pk'] = Variable<String>(walletPk);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || colour != null) {
      map['colour'] = Variable<String>(colour);
    }
    if (!nullToAbsent || iconName != null) {
      map['icon_name'] = Variable<String>(iconName);
    }
    map['date_created'] = Variable<DateTime>(dateCreated);
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    map['order'] = Variable<int>(order);
    if (!nullToAbsent || currency != null) {
      map['currency'] = Variable<String>(currency);
    }
    if (!nullToAbsent || currencyFormat != null) {
      map['currency_format'] = Variable<String>(currencyFormat);
    }
    map['decimals'] = Variable<int>(decimals);
    if (!nullToAbsent || homePageWidgetDisplay != null) {
      map['home_page_widget_display'] = Variable<String>($WalletsTable
          .$converterhomePageWidgetDisplayn
          .toSql(homePageWidgetDisplay));
    }
    return map;
  }

  WalletsCompanion toCompanion(bool nullToAbsent) {
    return WalletsCompanion(
      walletPk: Value(walletPk),
      name: Value(name),
      colour:
          colour == null && nullToAbsent ? const Value.absent() : Value(colour),
      iconName: iconName == null && nullToAbsent
          ? const Value.absent()
          : Value(iconName),
      dateCreated: Value(dateCreated),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      order: Value(order),
      currency: currency == null && nullToAbsent
          ? const Value.absent()
          : Value(currency),
      currencyFormat: currencyFormat == null && nullToAbsent
          ? const Value.absent()
          : Value(currencyFormat),
      decimals: Value(decimals),
      homePageWidgetDisplay: homePageWidgetDisplay == null && nullToAbsent
          ? const Value.absent()
          : Value(homePageWidgetDisplay),
    );
  }

  factory TransactionWallet.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionWallet(
      walletPk: serializer.fromJson<String>(json['walletPk']),
      name: serializer.fromJson<String>(json['name']),
      colour: serializer.fromJson<String?>(json['colour']),
      iconName: serializer.fromJson<String?>(json['iconName']),
      dateCreated: serializer.fromJson<DateTime>(json['dateCreated']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      order: serializer.fromJson<int>(json['order']),
      currency: serializer.fromJson<String?>(json['currency']),
      currencyFormat: serializer.fromJson<String?>(json['currencyFormat']),
      decimals: serializer.fromJson<int>(json['decimals']),
      homePageWidgetDisplay: serializer.fromJson<List<HomePageWidgetDisplay>?>(
          json['homePageWidgetDisplay']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'walletPk': serializer.toJson<String>(walletPk),
      'name': serializer.toJson<String>(name),
      'colour': serializer.toJson<String?>(colour),
      'iconName': serializer.toJson<String?>(iconName),
      'dateCreated': serializer.toJson<DateTime>(dateCreated),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'order': serializer.toJson<int>(order),
      'currency': serializer.toJson<String?>(currency),
      'currencyFormat': serializer.toJson<String?>(currencyFormat),
      'decimals': serializer.toJson<int>(decimals),
      'homePageWidgetDisplay': serializer
          .toJson<List<HomePageWidgetDisplay>?>(homePageWidgetDisplay),
    };
  }

  TransactionWallet copyWith(
          {String? walletPk,
          String? name,
          Value<String?> colour = const Value.absent(),
          Value<String?> iconName = const Value.absent(),
          DateTime? dateCreated,
          Value<DateTime?> dateTimeModified = const Value.absent(),
          int? order,
          Value<String?> currency = const Value.absent(),
          Value<String?> currencyFormat = const Value.absent(),
          int? decimals,
          Value<List<HomePageWidgetDisplay>?> homePageWidgetDisplay =
              const Value.absent()}) =>
      TransactionWallet(
        walletPk: walletPk ?? this.walletPk,
        name: name ?? this.name,
        colour: colour.present ? colour.value : this.colour,
        iconName: iconName.present ? iconName.value : this.iconName,
        dateCreated: dateCreated ?? this.dateCreated,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        order: order ?? this.order,
        currency: currency.present ? currency.value : this.currency,
        currencyFormat:
            currencyFormat.present ? currencyFormat.value : this.currencyFormat,
        decimals: decimals ?? this.decimals,
        homePageWidgetDisplay: homePageWidgetDisplay.present
            ? homePageWidgetDisplay.value
            : this.homePageWidgetDisplay,
      );
  @override
  String toString() {
    return (StringBuffer('TransactionWallet(')
          ..write('walletPk: $walletPk, ')
          ..write('name: $name, ')
          ..write('colour: $colour, ')
          ..write('iconName: $iconName, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('order: $order, ')
          ..write('currency: $currency, ')
          ..write('currencyFormat: $currencyFormat, ')
          ..write('decimals: $decimals, ')
          ..write('homePageWidgetDisplay: $homePageWidgetDisplay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      walletPk,
      name,
      colour,
      iconName,
      dateCreated,
      dateTimeModified,
      order,
      currency,
      currencyFormat,
      decimals,
      homePageWidgetDisplay);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionWallet &&
          other.walletPk == this.walletPk &&
          other.name == this.name &&
          other.colour == this.colour &&
          other.iconName == this.iconName &&
          other.dateCreated == this.dateCreated &&
          other.dateTimeModified == this.dateTimeModified &&
          other.order == this.order &&
          other.currency == this.currency &&
          other.currencyFormat == this.currencyFormat &&
          other.decimals == this.decimals &&
          other.homePageWidgetDisplay == this.homePageWidgetDisplay);
}

class WalletsCompanion extends UpdateCompanion<TransactionWallet> {
  final Value<String> walletPk;
  final Value<String> name;
  final Value<String?> colour;
  final Value<String?> iconName;
  final Value<DateTime> dateCreated;
  final Value<DateTime?> dateTimeModified;
  final Value<int> order;
  final Value<String?> currency;
  final Value<String?> currencyFormat;
  final Value<int> decimals;
  final Value<List<HomePageWidgetDisplay>?> homePageWidgetDisplay;
  final Value<int> rowid;
  const WalletsCompanion({
    this.walletPk = const Value.absent(),
    this.name = const Value.absent(),
    this.colour = const Value.absent(),
    this.iconName = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.order = const Value.absent(),
    this.currency = const Value.absent(),
    this.currencyFormat = const Value.absent(),
    this.decimals = const Value.absent(),
    this.homePageWidgetDisplay = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WalletsCompanion.insert({
    this.walletPk = const Value.absent(),
    required String name,
    this.colour = const Value.absent(),
    this.iconName = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    required int order,
    this.currency = const Value.absent(),
    this.currencyFormat = const Value.absent(),
    this.decimals = const Value.absent(),
    this.homePageWidgetDisplay = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : name = Value(name),
        order = Value(order);
  static Insertable<TransactionWallet> custom({
    Expression<String>? walletPk,
    Expression<String>? name,
    Expression<String>? colour,
    Expression<String>? iconName,
    Expression<DateTime>? dateCreated,
    Expression<DateTime>? dateTimeModified,
    Expression<int>? order,
    Expression<String>? currency,
    Expression<String>? currencyFormat,
    Expression<int>? decimals,
    Expression<String>? homePageWidgetDisplay,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (walletPk != null) 'wallet_pk': walletPk,
      if (name != null) 'name': name,
      if (colour != null) 'colour': colour,
      if (iconName != null) 'icon_name': iconName,
      if (dateCreated != null) 'date_created': dateCreated,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (order != null) 'order': order,
      if (currency != null) 'currency': currency,
      if (currencyFormat != null) 'currency_format': currencyFormat,
      if (decimals != null) 'decimals': decimals,
      if (homePageWidgetDisplay != null)
        'home_page_widget_display': homePageWidgetDisplay,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WalletsCompanion copyWith(
      {Value<String>? walletPk,
      Value<String>? name,
      Value<String?>? colour,
      Value<String?>? iconName,
      Value<DateTime>? dateCreated,
      Value<DateTime?>? dateTimeModified,
      Value<int>? order,
      Value<String?>? currency,
      Value<String?>? currencyFormat,
      Value<int>? decimals,
      Value<List<HomePageWidgetDisplay>?>? homePageWidgetDisplay,
      Value<int>? rowid}) {
    return WalletsCompanion(
      walletPk: walletPk ?? this.walletPk,
      name: name ?? this.name,
      colour: colour ?? this.colour,
      iconName: iconName ?? this.iconName,
      dateCreated: dateCreated ?? this.dateCreated,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      order: order ?? this.order,
      currency: currency ?? this.currency,
      currencyFormat: currencyFormat ?? this.currencyFormat,
      decimals: decimals ?? this.decimals,
      homePageWidgetDisplay:
          homePageWidgetDisplay ?? this.homePageWidgetDisplay,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (walletPk.present) {
      map['wallet_pk'] = Variable<String>(walletPk.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (colour.present) {
      map['colour'] = Variable<String>(colour.value);
    }
    if (iconName.present) {
      map['icon_name'] = Variable<String>(iconName.value);
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (currencyFormat.present) {
      map['currency_format'] = Variable<String>(currencyFormat.value);
    }
    if (decimals.present) {
      map['decimals'] = Variable<int>(decimals.value);
    }
    if (homePageWidgetDisplay.present) {
      map['home_page_widget_display'] = Variable<String>($WalletsTable
          .$converterhomePageWidgetDisplayn
          .toSql(homePageWidgetDisplay.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WalletsCompanion(')
          ..write('walletPk: $walletPk, ')
          ..write('name: $name, ')
          ..write('colour: $colour, ')
          ..write('iconName: $iconName, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('order: $order, ')
          ..write('currency: $currency, ')
          ..write('currencyFormat: $currencyFormat, ')
          ..write('decimals: $decimals, ')
          ..write('homePageWidgetDisplay: $homePageWidgetDisplay, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, TransactionCategory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _categoryPkMeta =
      const VerificationMeta('categoryPk');
  @override
  late final GeneratedColumn<String> categoryPk = GeneratedColumn<String>(
      'category_pk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      clientDefault: () => uuid.v4());
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _colourMeta = const VerificationMeta('colour');
  @override
  late final GeneratedColumn<String> colour = GeneratedColumn<String>(
      'colour', aliasedName, true,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _iconNameMeta =
      const VerificationMeta('iconName');
  @override
  late final GeneratedColumn<String> iconName = GeneratedColumn<String>(
      'icon_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _emojiIconNameMeta =
      const VerificationMeta('emojiIconName');
  @override
  late final GeneratedColumn<String> emojiIconName = GeneratedColumn<String>(
      'emoji_icon_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _dateCreatedMeta =
      const VerificationMeta('dateCreated');
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
      'date_created', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _incomeMeta = const VerificationMeta('income');
  @override
  late final GeneratedColumn<bool> income = GeneratedColumn<bool>(
      'income', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("income" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _methodAddedMeta =
      const VerificationMeta('methodAdded');
  @override
  late final GeneratedColumnWithTypeConverter<MethodAdded?, int> methodAdded =
      GeneratedColumn<int>('method_added', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<MethodAdded?>($CategoriesTable.$convertermethodAddedn);
  static const VerificationMeta _mainCategoryPkMeta =
      const VerificationMeta('mainCategoryPk');
  @override
  late final GeneratedColumn<String> mainCategoryPk = GeneratedColumn<String>(
      'main_category_pk', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES categories (category_pk)'),
      defaultValue: const Constant(null));
  @override
  List<GeneratedColumn> get $columns => [
        categoryPk,
        name,
        colour,
        iconName,
        emojiIconName,
        dateCreated,
        dateTimeModified,
        order,
        income,
        methodAdded,
        mainCategoryPk
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
      Insertable<TransactionCategory> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('category_pk')) {
      context.handle(
          _categoryPkMeta,
          categoryPk.isAcceptableOrUnknown(
              data['category_pk']!, _categoryPkMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('colour')) {
      context.handle(_colourMeta,
          colour.isAcceptableOrUnknown(data['colour']!, _colourMeta));
    }
    if (data.containsKey('icon_name')) {
      context.handle(_iconNameMeta,
          iconName.isAcceptableOrUnknown(data['icon_name']!, _iconNameMeta));
    }
    if (data.containsKey('emoji_icon_name')) {
      context.handle(
          _emojiIconNameMeta,
          emojiIconName.isAcceptableOrUnknown(
              data['emoji_icon_name']!, _emojiIconNameMeta));
    }
    if (data.containsKey('date_created')) {
      context.handle(
          _dateCreatedMeta,
          dateCreated.isAcceptableOrUnknown(
              data['date_created']!, _dateCreatedMeta));
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('income')) {
      context.handle(_incomeMeta,
          income.isAcceptableOrUnknown(data['income']!, _incomeMeta));
    }
    context.handle(_methodAddedMeta, const VerificationResult.success());
    if (data.containsKey('main_category_pk')) {
      context.handle(
          _mainCategoryPkMeta,
          mainCategoryPk.isAcceptableOrUnknown(
              data['main_category_pk']!, _mainCategoryPkMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {categoryPk};
  @override
  TransactionCategory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionCategory(
      categoryPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_pk'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      colour: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}colour']),
      iconName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}icon_name']),
      emojiIconName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}emoji_icon_name']),
      dateCreated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_created'])!,
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      income: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}income'])!,
      methodAdded: $CategoriesTable.$convertermethodAddedn.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}method_added'])),
      mainCategoryPk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}main_category_pk']),
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MethodAdded, int, int> $convertermethodAdded =
      const EnumIndexConverter<MethodAdded>(MethodAdded.values);
  static JsonTypeConverter2<MethodAdded?, int?, int?> $convertermethodAddedn =
      JsonTypeConverter2.asNullable($convertermethodAdded);
}

class TransactionCategory extends DataClass
    implements Insertable<TransactionCategory> {
  final String categoryPk;
  final String name;
  final String? colour;
  final String? iconName;
  final String? emojiIconName;
  final DateTime dateCreated;
  final DateTime? dateTimeModified;
  final int order;
  final bool income;
  final MethodAdded? methodAdded;
  final String? mainCategoryPk;
  const TransactionCategory(
      {required this.categoryPk,
      required this.name,
      this.colour,
      this.iconName,
      this.emojiIconName,
      required this.dateCreated,
      this.dateTimeModified,
      required this.order,
      required this.income,
      this.methodAdded,
      this.mainCategoryPk});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['category_pk'] = Variable<String>(categoryPk);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || colour != null) {
      map['colour'] = Variable<String>(colour);
    }
    if (!nullToAbsent || iconName != null) {
      map['icon_name'] = Variable<String>(iconName);
    }
    if (!nullToAbsent || emojiIconName != null) {
      map['emoji_icon_name'] = Variable<String>(emojiIconName);
    }
    map['date_created'] = Variable<DateTime>(dateCreated);
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    map['order'] = Variable<int>(order);
    map['income'] = Variable<bool>(income);
    if (!nullToAbsent || methodAdded != null) {
      map['method_added'] = Variable<int>(
          $CategoriesTable.$convertermethodAddedn.toSql(methodAdded));
    }
    if (!nullToAbsent || mainCategoryPk != null) {
      map['main_category_pk'] = Variable<String>(mainCategoryPk);
    }
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      categoryPk: Value(categoryPk),
      name: Value(name),
      colour:
          colour == null && nullToAbsent ? const Value.absent() : Value(colour),
      iconName: iconName == null && nullToAbsent
          ? const Value.absent()
          : Value(iconName),
      emojiIconName: emojiIconName == null && nullToAbsent
          ? const Value.absent()
          : Value(emojiIconName),
      dateCreated: Value(dateCreated),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      order: Value(order),
      income: Value(income),
      methodAdded: methodAdded == null && nullToAbsent
          ? const Value.absent()
          : Value(methodAdded),
      mainCategoryPk: mainCategoryPk == null && nullToAbsent
          ? const Value.absent()
          : Value(mainCategoryPk),
    );
  }

  factory TransactionCategory.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionCategory(
      categoryPk: serializer.fromJson<String>(json['categoryPk']),
      name: serializer.fromJson<String>(json['name']),
      colour: serializer.fromJson<String?>(json['colour']),
      iconName: serializer.fromJson<String?>(json['iconName']),
      emojiIconName: serializer.fromJson<String?>(json['emojiIconName']),
      dateCreated: serializer.fromJson<DateTime>(json['dateCreated']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      order: serializer.fromJson<int>(json['order']),
      income: serializer.fromJson<bool>(json['income']),
      methodAdded: $CategoriesTable.$convertermethodAddedn
          .fromJson(serializer.fromJson<int?>(json['methodAdded'])),
      mainCategoryPk: serializer.fromJson<String?>(json['mainCategoryPk']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'categoryPk': serializer.toJson<String>(categoryPk),
      'name': serializer.toJson<String>(name),
      'colour': serializer.toJson<String?>(colour),
      'iconName': serializer.toJson<String?>(iconName),
      'emojiIconName': serializer.toJson<String?>(emojiIconName),
      'dateCreated': serializer.toJson<DateTime>(dateCreated),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'order': serializer.toJson<int>(order),
      'income': serializer.toJson<bool>(income),
      'methodAdded': serializer.toJson<int?>(
          $CategoriesTable.$convertermethodAddedn.toJson(methodAdded)),
      'mainCategoryPk': serializer.toJson<String?>(mainCategoryPk),
    };
  }

  TransactionCategory copyWith(
          {String? categoryPk,
          String? name,
          Value<String?> colour = const Value.absent(),
          Value<String?> iconName = const Value.absent(),
          Value<String?> emojiIconName = const Value.absent(),
          DateTime? dateCreated,
          Value<DateTime?> dateTimeModified = const Value.absent(),
          int? order,
          bool? income,
          Value<MethodAdded?> methodAdded = const Value.absent(),
          Value<String?> mainCategoryPk = const Value.absent()}) =>
      TransactionCategory(
        categoryPk: categoryPk ?? this.categoryPk,
        name: name ?? this.name,
        colour: colour.present ? colour.value : this.colour,
        iconName: iconName.present ? iconName.value : this.iconName,
        emojiIconName:
            emojiIconName.present ? emojiIconName.value : this.emojiIconName,
        dateCreated: dateCreated ?? this.dateCreated,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        order: order ?? this.order,
        income: income ?? this.income,
        methodAdded: methodAdded.present ? methodAdded.value : this.methodAdded,
        mainCategoryPk:
            mainCategoryPk.present ? mainCategoryPk.value : this.mainCategoryPk,
      );
  @override
  String toString() {
    return (StringBuffer('TransactionCategory(')
          ..write('categoryPk: $categoryPk, ')
          ..write('name: $name, ')
          ..write('colour: $colour, ')
          ..write('iconName: $iconName, ')
          ..write('emojiIconName: $emojiIconName, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('order: $order, ')
          ..write('income: $income, ')
          ..write('methodAdded: $methodAdded, ')
          ..write('mainCategoryPk: $mainCategoryPk')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      categoryPk,
      name,
      colour,
      iconName,
      emojiIconName,
      dateCreated,
      dateTimeModified,
      order,
      income,
      methodAdded,
      mainCategoryPk);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionCategory &&
          other.categoryPk == this.categoryPk &&
          other.name == this.name &&
          other.colour == this.colour &&
          other.iconName == this.iconName &&
          other.emojiIconName == this.emojiIconName &&
          other.dateCreated == this.dateCreated &&
          other.dateTimeModified == this.dateTimeModified &&
          other.order == this.order &&
          other.income == this.income &&
          other.methodAdded == this.methodAdded &&
          other.mainCategoryPk == this.mainCategoryPk);
}

class CategoriesCompanion extends UpdateCompanion<TransactionCategory> {
  final Value<String> categoryPk;
  final Value<String> name;
  final Value<String?> colour;
  final Value<String?> iconName;
  final Value<String?> emojiIconName;
  final Value<DateTime> dateCreated;
  final Value<DateTime?> dateTimeModified;
  final Value<int> order;
  final Value<bool> income;
  final Value<MethodAdded?> methodAdded;
  final Value<String?> mainCategoryPk;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.categoryPk = const Value.absent(),
    this.name = const Value.absent(),
    this.colour = const Value.absent(),
    this.iconName = const Value.absent(),
    this.emojiIconName = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.order = const Value.absent(),
    this.income = const Value.absent(),
    this.methodAdded = const Value.absent(),
    this.mainCategoryPk = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    this.categoryPk = const Value.absent(),
    required String name,
    this.colour = const Value.absent(),
    this.iconName = const Value.absent(),
    this.emojiIconName = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    required int order,
    this.income = const Value.absent(),
    this.methodAdded = const Value.absent(),
    this.mainCategoryPk = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : name = Value(name),
        order = Value(order);
  static Insertable<TransactionCategory> custom({
    Expression<String>? categoryPk,
    Expression<String>? name,
    Expression<String>? colour,
    Expression<String>? iconName,
    Expression<String>? emojiIconName,
    Expression<DateTime>? dateCreated,
    Expression<DateTime>? dateTimeModified,
    Expression<int>? order,
    Expression<bool>? income,
    Expression<int>? methodAdded,
    Expression<String>? mainCategoryPk,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (categoryPk != null) 'category_pk': categoryPk,
      if (name != null) 'name': name,
      if (colour != null) 'colour': colour,
      if (iconName != null) 'icon_name': iconName,
      if (emojiIconName != null) 'emoji_icon_name': emojiIconName,
      if (dateCreated != null) 'date_created': dateCreated,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (order != null) 'order': order,
      if (income != null) 'income': income,
      if (methodAdded != null) 'method_added': methodAdded,
      if (mainCategoryPk != null) 'main_category_pk': mainCategoryPk,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith(
      {Value<String>? categoryPk,
      Value<String>? name,
      Value<String?>? colour,
      Value<String?>? iconName,
      Value<String?>? emojiIconName,
      Value<DateTime>? dateCreated,
      Value<DateTime?>? dateTimeModified,
      Value<int>? order,
      Value<bool>? income,
      Value<MethodAdded?>? methodAdded,
      Value<String?>? mainCategoryPk,
      Value<int>? rowid}) {
    return CategoriesCompanion(
      categoryPk: categoryPk ?? this.categoryPk,
      name: name ?? this.name,
      colour: colour ?? this.colour,
      iconName: iconName ?? this.iconName,
      emojiIconName: emojiIconName ?? this.emojiIconName,
      dateCreated: dateCreated ?? this.dateCreated,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      order: order ?? this.order,
      income: income ?? this.income,
      methodAdded: methodAdded ?? this.methodAdded,
      mainCategoryPk: mainCategoryPk ?? this.mainCategoryPk,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (categoryPk.present) {
      map['category_pk'] = Variable<String>(categoryPk.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (colour.present) {
      map['colour'] = Variable<String>(colour.value);
    }
    if (iconName.present) {
      map['icon_name'] = Variable<String>(iconName.value);
    }
    if (emojiIconName.present) {
      map['emoji_icon_name'] = Variable<String>(emojiIconName.value);
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (income.present) {
      map['income'] = Variable<bool>(income.value);
    }
    if (methodAdded.present) {
      map['method_added'] = Variable<int>(
          $CategoriesTable.$convertermethodAddedn.toSql(methodAdded.value));
    }
    if (mainCategoryPk.present) {
      map['main_category_pk'] = Variable<String>(mainCategoryPk.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('categoryPk: $categoryPk, ')
          ..write('name: $name, ')
          ..write('colour: $colour, ')
          ..write('iconName: $iconName, ')
          ..write('emojiIconName: $emojiIconName, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('order: $order, ')
          ..write('income: $income, ')
          ..write('methodAdded: $methodAdded, ')
          ..write('mainCategoryPk: $mainCategoryPk, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ObjectivesTable extends Objectives
    with TableInfo<$ObjectivesTable, Objective> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ObjectivesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _objectivePkMeta =
      const VerificationMeta('objectivePk');
  @override
  late final GeneratedColumn<String> objectivePk = GeneratedColumn<String>(
      'objective_pk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      clientDefault: () => uuid.v4());
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumnWithTypeConverter<ObjectiveType, int> type =
      GeneratedColumn<int>('type', aliasedName, false,
              type: DriftSqlType.int,
              requiredDuringInsert: false,
              defaultValue: Constant(0))
          .withConverter<ObjectiveType>($ObjectivesTable.$convertertype);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
      'amount', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _colourMeta = const VerificationMeta('colour');
  @override
  late final GeneratedColumn<String> colour = GeneratedColumn<String>(
      'colour', aliasedName, true,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _dateCreatedMeta =
      const VerificationMeta('dateCreated');
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
      'date_created', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  static const VerificationMeta _endDateMeta =
      const VerificationMeta('endDate');
  @override
  late final GeneratedColumn<DateTime> endDate = GeneratedColumn<DateTime>(
      'end_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _iconNameMeta =
      const VerificationMeta('iconName');
  @override
  late final GeneratedColumn<String> iconName = GeneratedColumn<String>(
      'icon_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _emojiIconNameMeta =
      const VerificationMeta('emojiIconName');
  @override
  late final GeneratedColumn<String> emojiIconName = GeneratedColumn<String>(
      'emoji_icon_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _incomeMeta = const VerificationMeta('income');
  @override
  late final GeneratedColumn<bool> income = GeneratedColumn<bool>(
      'income', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("income" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
      'pinned', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("pinned" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _archivedMeta =
      const VerificationMeta('archived');
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
      'archived', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("archived" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _walletFkMeta =
      const VerificationMeta('walletFk');
  @override
  late final GeneratedColumn<String> walletFk = GeneratedColumn<String>(
      'wallet_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES wallets (wallet_pk)'),
      defaultValue: const Constant("0"));
  @override
  List<GeneratedColumn> get $columns => [
        objectivePk,
        type,
        name,
        amount,
        order,
        colour,
        dateCreated,
        endDate,
        dateTimeModified,
        iconName,
        emojiIconName,
        income,
        pinned,
        archived,
        walletFk
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'objectives';
  @override
  VerificationContext validateIntegrity(Insertable<Objective> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('objective_pk')) {
      context.handle(
          _objectivePkMeta,
          objectivePk.isAcceptableOrUnknown(
              data['objective_pk']!, _objectivePkMeta));
    }
    context.handle(_typeMeta, const VerificationResult.success());
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta,
          amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('colour')) {
      context.handle(_colourMeta,
          colour.isAcceptableOrUnknown(data['colour']!, _colourMeta));
    }
    if (data.containsKey('date_created')) {
      context.handle(
          _dateCreatedMeta,
          dateCreated.isAcceptableOrUnknown(
              data['date_created']!, _dateCreatedMeta));
    }
    if (data.containsKey('end_date')) {
      context.handle(_endDateMeta,
          endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta));
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('icon_name')) {
      context.handle(_iconNameMeta,
          iconName.isAcceptableOrUnknown(data['icon_name']!, _iconNameMeta));
    }
    if (data.containsKey('emoji_icon_name')) {
      context.handle(
          _emojiIconNameMeta,
          emojiIconName.isAcceptableOrUnknown(
              data['emoji_icon_name']!, _emojiIconNameMeta));
    }
    if (data.containsKey('income')) {
      context.handle(_incomeMeta,
          income.isAcceptableOrUnknown(data['income']!, _incomeMeta));
    }
    if (data.containsKey('pinned')) {
      context.handle(_pinnedMeta,
          pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta));
    }
    if (data.containsKey('archived')) {
      context.handle(_archivedMeta,
          archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta));
    }
    if (data.containsKey('wallet_fk')) {
      context.handle(_walletFkMeta,
          walletFk.isAcceptableOrUnknown(data['wallet_fk']!, _walletFkMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {objectivePk};
  @override
  Objective map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Objective(
      objectivePk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}objective_pk'])!,
      type: $ObjectivesTable.$convertertype.fromSql(attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}type'])!),
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      amount: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}amount'])!,
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      colour: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}colour']),
      dateCreated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_created'])!,
      endDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_date']),
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      iconName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}icon_name']),
      emojiIconName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}emoji_icon_name']),
      income: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}income'])!,
      pinned: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}pinned'])!,
      archived: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}archived'])!,
      walletFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_fk'])!,
    );
  }

  @override
  $ObjectivesTable createAlias(String alias) {
    return $ObjectivesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ObjectiveType, int, int> $convertertype =
      const EnumIndexConverter<ObjectiveType>(ObjectiveType.values);
}

class Objective extends DataClass implements Insertable<Objective> {
  final String objectivePk;
  final ObjectiveType type;
  final String name;
  final double amount;
  final int order;
  final String? colour;
  final DateTime dateCreated;
  final DateTime? endDate;
  final DateTime? dateTimeModified;
  final String? iconName;
  final String? emojiIconName;
  final bool income;
  final bool pinned;
  final bool archived;
  final String walletFk;
  const Objective(
      {required this.objectivePk,
      required this.type,
      required this.name,
      required this.amount,
      required this.order,
      this.colour,
      required this.dateCreated,
      this.endDate,
      this.dateTimeModified,
      this.iconName,
      this.emojiIconName,
      required this.income,
      required this.pinned,
      required this.archived,
      required this.walletFk});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['objective_pk'] = Variable<String>(objectivePk);
    {
      map['type'] = Variable<int>($ObjectivesTable.$convertertype.toSql(type));
    }
    map['name'] = Variable<String>(name);
    map['amount'] = Variable<double>(amount);
    map['order'] = Variable<int>(order);
    if (!nullToAbsent || colour != null) {
      map['colour'] = Variable<String>(colour);
    }
    map['date_created'] = Variable<DateTime>(dateCreated);
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<DateTime>(endDate);
    }
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    if (!nullToAbsent || iconName != null) {
      map['icon_name'] = Variable<String>(iconName);
    }
    if (!nullToAbsent || emojiIconName != null) {
      map['emoji_icon_name'] = Variable<String>(emojiIconName);
    }
    map['income'] = Variable<bool>(income);
    map['pinned'] = Variable<bool>(pinned);
    map['archived'] = Variable<bool>(archived);
    map['wallet_fk'] = Variable<String>(walletFk);
    return map;
  }

  ObjectivesCompanion toCompanion(bool nullToAbsent) {
    return ObjectivesCompanion(
      objectivePk: Value(objectivePk),
      type: Value(type),
      name: Value(name),
      amount: Value(amount),
      order: Value(order),
      colour:
          colour == null && nullToAbsent ? const Value.absent() : Value(colour),
      dateCreated: Value(dateCreated),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      iconName: iconName == null && nullToAbsent
          ? const Value.absent()
          : Value(iconName),
      emojiIconName: emojiIconName == null && nullToAbsent
          ? const Value.absent()
          : Value(emojiIconName),
      income: Value(income),
      pinned: Value(pinned),
      archived: Value(archived),
      walletFk: Value(walletFk),
    );
  }

  factory Objective.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Objective(
      objectivePk: serializer.fromJson<String>(json['objectivePk']),
      type: $ObjectivesTable.$convertertype
          .fromJson(serializer.fromJson<int>(json['type'])),
      name: serializer.fromJson<String>(json['name']),
      amount: serializer.fromJson<double>(json['amount']),
      order: serializer.fromJson<int>(json['order']),
      colour: serializer.fromJson<String?>(json['colour']),
      dateCreated: serializer.fromJson<DateTime>(json['dateCreated']),
      endDate: serializer.fromJson<DateTime?>(json['endDate']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      iconName: serializer.fromJson<String?>(json['iconName']),
      emojiIconName: serializer.fromJson<String?>(json['emojiIconName']),
      income: serializer.fromJson<bool>(json['income']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      archived: serializer.fromJson<bool>(json['archived']),
      walletFk: serializer.fromJson<String>(json['walletFk']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'objectivePk': serializer.toJson<String>(objectivePk),
      'type':
          serializer.toJson<int>($ObjectivesTable.$convertertype.toJson(type)),
      'name': serializer.toJson<String>(name),
      'amount': serializer.toJson<double>(amount),
      'order': serializer.toJson<int>(order),
      'colour': serializer.toJson<String?>(colour),
      'dateCreated': serializer.toJson<DateTime>(dateCreated),
      'endDate': serializer.toJson<DateTime?>(endDate),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'iconName': serializer.toJson<String?>(iconName),
      'emojiIconName': serializer.toJson<String?>(emojiIconName),
      'income': serializer.toJson<bool>(income),
      'pinned': serializer.toJson<bool>(pinned),
      'archived': serializer.toJson<bool>(archived),
      'walletFk': serializer.toJson<String>(walletFk),
    };
  }

  Objective copyWith(
          {String? objectivePk,
          ObjectiveType? type,
          String? name,
          double? amount,
          int? order,
          Value<String?> colour = const Value.absent(),
          DateTime? dateCreated,
          Value<DateTime?> endDate = const Value.absent(),
          Value<DateTime?> dateTimeModified = const Value.absent(),
          Value<String?> iconName = const Value.absent(),
          Value<String?> emojiIconName = const Value.absent(),
          bool? income,
          bool? pinned,
          bool? archived,
          String? walletFk}) =>
      Objective(
        objectivePk: objectivePk ?? this.objectivePk,
        type: type ?? this.type,
        name: name ?? this.name,
        amount: amount ?? this.amount,
        order: order ?? this.order,
        colour: colour.present ? colour.value : this.colour,
        dateCreated: dateCreated ?? this.dateCreated,
        endDate: endDate.present ? endDate.value : this.endDate,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        iconName: iconName.present ? iconName.value : this.iconName,
        emojiIconName:
            emojiIconName.present ? emojiIconName.value : this.emojiIconName,
        income: income ?? this.income,
        pinned: pinned ?? this.pinned,
        archived: archived ?? this.archived,
        walletFk: walletFk ?? this.walletFk,
      );
  @override
  String toString() {
    return (StringBuffer('Objective(')
          ..write('objectivePk: $objectivePk, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('order: $order, ')
          ..write('colour: $colour, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('endDate: $endDate, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('iconName: $iconName, ')
          ..write('emojiIconName: $emojiIconName, ')
          ..write('income: $income, ')
          ..write('pinned: $pinned, ')
          ..write('archived: $archived, ')
          ..write('walletFk: $walletFk')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      objectivePk,
      type,
      name,
      amount,
      order,
      colour,
      dateCreated,
      endDate,
      dateTimeModified,
      iconName,
      emojiIconName,
      income,
      pinned,
      archived,
      walletFk);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Objective &&
          other.objectivePk == this.objectivePk &&
          other.type == this.type &&
          other.name == this.name &&
          other.amount == this.amount &&
          other.order == this.order &&
          other.colour == this.colour &&
          other.dateCreated == this.dateCreated &&
          other.endDate == this.endDate &&
          other.dateTimeModified == this.dateTimeModified &&
          other.iconName == this.iconName &&
          other.emojiIconName == this.emojiIconName &&
          other.income == this.income &&
          other.pinned == this.pinned &&
          other.archived == this.archived &&
          other.walletFk == this.walletFk);
}

class ObjectivesCompanion extends UpdateCompanion<Objective> {
  final Value<String> objectivePk;
  final Value<ObjectiveType> type;
  final Value<String> name;
  final Value<double> amount;
  final Value<int> order;
  final Value<String?> colour;
  final Value<DateTime> dateCreated;
  final Value<DateTime?> endDate;
  final Value<DateTime?> dateTimeModified;
  final Value<String?> iconName;
  final Value<String?> emojiIconName;
  final Value<bool> income;
  final Value<bool> pinned;
  final Value<bool> archived;
  final Value<String> walletFk;
  final Value<int> rowid;
  const ObjectivesCompanion({
    this.objectivePk = const Value.absent(),
    this.type = const Value.absent(),
    this.name = const Value.absent(),
    this.amount = const Value.absent(),
    this.order = const Value.absent(),
    this.colour = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.endDate = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.iconName = const Value.absent(),
    this.emojiIconName = const Value.absent(),
    this.income = const Value.absent(),
    this.pinned = const Value.absent(),
    this.archived = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ObjectivesCompanion.insert({
    this.objectivePk = const Value.absent(),
    this.type = const Value.absent(),
    required String name,
    required double amount,
    required int order,
    this.colour = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.endDate = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.iconName = const Value.absent(),
    this.emojiIconName = const Value.absent(),
    this.income = const Value.absent(),
    this.pinned = const Value.absent(),
    this.archived = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : name = Value(name),
        amount = Value(amount),
        order = Value(order);
  static Insertable<Objective> custom({
    Expression<String>? objectivePk,
    Expression<int>? type,
    Expression<String>? name,
    Expression<double>? amount,
    Expression<int>? order,
    Expression<String>? colour,
    Expression<DateTime>? dateCreated,
    Expression<DateTime>? endDate,
    Expression<DateTime>? dateTimeModified,
    Expression<String>? iconName,
    Expression<String>? emojiIconName,
    Expression<bool>? income,
    Expression<bool>? pinned,
    Expression<bool>? archived,
    Expression<String>? walletFk,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (objectivePk != null) 'objective_pk': objectivePk,
      if (type != null) 'type': type,
      if (name != null) 'name': name,
      if (amount != null) 'amount': amount,
      if (order != null) 'order': order,
      if (colour != null) 'colour': colour,
      if (dateCreated != null) 'date_created': dateCreated,
      if (endDate != null) 'end_date': endDate,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (iconName != null) 'icon_name': iconName,
      if (emojiIconName != null) 'emoji_icon_name': emojiIconName,
      if (income != null) 'income': income,
      if (pinned != null) 'pinned': pinned,
      if (archived != null) 'archived': archived,
      if (walletFk != null) 'wallet_fk': walletFk,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ObjectivesCompanion copyWith(
      {Value<String>? objectivePk,
      Value<ObjectiveType>? type,
      Value<String>? name,
      Value<double>? amount,
      Value<int>? order,
      Value<String?>? colour,
      Value<DateTime>? dateCreated,
      Value<DateTime?>? endDate,
      Value<DateTime?>? dateTimeModified,
      Value<String?>? iconName,
      Value<String?>? emojiIconName,
      Value<bool>? income,
      Value<bool>? pinned,
      Value<bool>? archived,
      Value<String>? walletFk,
      Value<int>? rowid}) {
    return ObjectivesCompanion(
      objectivePk: objectivePk ?? this.objectivePk,
      type: type ?? this.type,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      order: order ?? this.order,
      colour: colour ?? this.colour,
      dateCreated: dateCreated ?? this.dateCreated,
      endDate: endDate ?? this.endDate,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      iconName: iconName ?? this.iconName,
      emojiIconName: emojiIconName ?? this.emojiIconName,
      income: income ?? this.income,
      pinned: pinned ?? this.pinned,
      archived: archived ?? this.archived,
      walletFk: walletFk ?? this.walletFk,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (objectivePk.present) {
      map['objective_pk'] = Variable<String>(objectivePk.value);
    }
    if (type.present) {
      map['type'] =
          Variable<int>($ObjectivesTable.$convertertype.toSql(type.value));
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (colour.present) {
      map['colour'] = Variable<String>(colour.value);
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<DateTime>(endDate.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (iconName.present) {
      map['icon_name'] = Variable<String>(iconName.value);
    }
    if (emojiIconName.present) {
      map['emoji_icon_name'] = Variable<String>(emojiIconName.value);
    }
    if (income.present) {
      map['income'] = Variable<bool>(income.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (walletFk.present) {
      map['wallet_fk'] = Variable<String>(walletFk.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ObjectivesCompanion(')
          ..write('objectivePk: $objectivePk, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('order: $order, ')
          ..write('colour: $colour, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('endDate: $endDate, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('iconName: $iconName, ')
          ..write('emojiIconName: $emojiIconName, ')
          ..write('income: $income, ')
          ..write('pinned: $pinned, ')
          ..write('archived: $archived, ')
          ..write('walletFk: $walletFk, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, Transaction> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _transactionPkMeta =
      const VerificationMeta('transactionPk');
  @override
  late final GeneratedColumn<String> transactionPk = GeneratedColumn<String>(
      'transaction_pk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      clientDefault: () => uuid.v4());
  static const VerificationMeta _pairedTransactionFkMeta =
      const VerificationMeta('pairedTransactionFk');
  @override
  late final GeneratedColumn<String> pairedTransactionFk =
      GeneratedColumn<String>('paired_transaction_fk', aliasedName, true,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'REFERENCES transactions (transaction_pk)'),
          defaultValue: const Constant(null));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
      'amount', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _categoryFkMeta =
      const VerificationMeta('categoryFk');
  @override
  late final GeneratedColumn<String> categoryFk = GeneratedColumn<String>(
      'category_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES categories (category_pk)'));
  static const VerificationMeta _subCategoryFkMeta =
      const VerificationMeta('subCategoryFk');
  @override
  late final GeneratedColumn<String> subCategoryFk = GeneratedColumn<String>(
      'sub_category_fk', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES categories (category_pk)'),
      defaultValue: const Constant(null));
  static const VerificationMeta _walletFkMeta =
      const VerificationMeta('walletFk');
  @override
  late final GeneratedColumn<String> walletFk = GeneratedColumn<String>(
      'wallet_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES wallets (wallet_pk)'),
      defaultValue: const Constant("0"));
  static const VerificationMeta _dateCreatedMeta =
      const VerificationMeta('dateCreated');
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
      'date_created', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _originalDateDueMeta =
      const VerificationMeta('originalDateDue');
  @override
  late final GeneratedColumn<DateTime> originalDateDue =
      GeneratedColumn<DateTime>('original_date_due', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _incomeMeta = const VerificationMeta('income');
  @override
  late final GeneratedColumn<bool> income = GeneratedColumn<bool>(
      'income', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("income" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _periodLengthMeta =
      const VerificationMeta('periodLength');
  @override
  late final GeneratedColumn<int> periodLength = GeneratedColumn<int>(
      'period_length', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _reoccurrenceMeta =
      const VerificationMeta('reoccurrence');
  @override
  late final GeneratedColumnWithTypeConverter<BudgetReoccurence?, int>
      reoccurrence = GeneratedColumn<int>('reoccurrence', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<BudgetReoccurence?>(
              $TransactionsTable.$converterreoccurrencen);
  static const VerificationMeta _endDateMeta =
      const VerificationMeta('endDate');
  @override
  late final GeneratedColumn<DateTime> endDate = GeneratedColumn<DateTime>(
      'end_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _upcomingTransactionNotificationMeta =
      const VerificationMeta('upcomingTransactionNotification');
  @override
  late final GeneratedColumn<bool> upcomingTransactionNotification =
      GeneratedColumn<bool>(
          'upcoming_transaction_notification', aliasedName, true,
          type: DriftSqlType.bool,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'CHECK ("upcoming_transaction_notification" IN (0, 1))'),
          defaultValue: const Constant(true));
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumnWithTypeConverter<TransactionSpecialType?, int>
      type = GeneratedColumn<int>('type', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<TransactionSpecialType?>(
              $TransactionsTable.$convertertypen);
  static const VerificationMeta _paidMeta = const VerificationMeta('paid');
  @override
  late final GeneratedColumn<bool> paid = GeneratedColumn<bool>(
      'paid', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("paid" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _createdAnotherFutureTransactionMeta =
      const VerificationMeta('createdAnotherFutureTransaction');
  @override
  late final GeneratedColumn<bool> createdAnotherFutureTransaction =
      GeneratedColumn<bool>(
          'created_another_future_transaction', aliasedName, true,
          type: DriftSqlType.bool,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'CHECK ("created_another_future_transaction" IN (0, 1))'),
          defaultValue: const Constant(false));
  static const VerificationMeta _skipPaidMeta =
      const VerificationMeta('skipPaid');
  @override
  late final GeneratedColumn<bool> skipPaid = GeneratedColumn<bool>(
      'skip_paid', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("skip_paid" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _methodAddedMeta =
      const VerificationMeta('methodAdded');
  @override
  late final GeneratedColumnWithTypeConverter<MethodAdded?, int> methodAdded =
      GeneratedColumn<int>('method_added', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<MethodAdded?>(
              $TransactionsTable.$convertermethodAddedn);
  static const VerificationMeta _transactionOwnerEmailMeta =
      const VerificationMeta('transactionOwnerEmail');
  @override
  late final GeneratedColumn<String> transactionOwnerEmail =
      GeneratedColumn<String>('transaction_owner_email', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _transactionOriginalOwnerEmailMeta =
      const VerificationMeta('transactionOriginalOwnerEmail');
  @override
  late final GeneratedColumn<String> transactionOriginalOwnerEmail =
      GeneratedColumn<String>(
          'transaction_original_owner_email', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sharedKeyMeta =
      const VerificationMeta('sharedKey');
  @override
  late final GeneratedColumn<String> sharedKey = GeneratedColumn<String>(
      'shared_key', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sharedOldKeyMeta =
      const VerificationMeta('sharedOldKey');
  @override
  late final GeneratedColumn<String> sharedOldKey = GeneratedColumn<String>(
      'shared_old_key', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sharedStatusMeta =
      const VerificationMeta('sharedStatus');
  @override
  late final GeneratedColumnWithTypeConverter<SharedStatus?, int> sharedStatus =
      GeneratedColumn<int>('shared_status', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<SharedStatus?>(
              $TransactionsTable.$convertersharedStatusn);
  static const VerificationMeta _sharedDateUpdatedMeta =
      const VerificationMeta('sharedDateUpdated');
  @override
  late final GeneratedColumn<DateTime> sharedDateUpdated =
      GeneratedColumn<DateTime>('shared_date_updated', aliasedName, true,
          type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _sharedReferenceBudgetPkMeta =
      const VerificationMeta('sharedReferenceBudgetPk');
  @override
  late final GeneratedColumn<String> sharedReferenceBudgetPk =
      GeneratedColumn<String>('shared_reference_budget_pk', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _objectiveFkMeta =
      const VerificationMeta('objectiveFk');
  @override
  late final GeneratedColumn<String> objectiveFk = GeneratedColumn<String>(
      'objective_fk', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES objectives (objective_pk)'));
  static const VerificationMeta _objectiveLoanFkMeta =
      const VerificationMeta('objectiveLoanFk');
  @override
  late final GeneratedColumn<String> objectiveLoanFk = GeneratedColumn<String>(
      'objective_loan_fk', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES objectives (objective_pk)'));
  static const VerificationMeta _budgetFksExcludeMeta =
      const VerificationMeta('budgetFksExclude');
  @override
  late final GeneratedColumnWithTypeConverter<List<String>?, String>
      budgetFksExclude = GeneratedColumn<String>(
              'budget_fks_exclude', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<List<String>?>(
              $TransactionsTable.$converterbudgetFksExcluden);
  @override
  List<GeneratedColumn> get $columns => [
        transactionPk,
        pairedTransactionFk,
        name,
        amount,
        note,
        categoryFk,
        subCategoryFk,
        walletFk,
        dateCreated,
        dateTimeModified,
        originalDateDue,
        income,
        periodLength,
        reoccurrence,
        endDate,
        upcomingTransactionNotification,
        type,
        paid,
        createdAnotherFutureTransaction,
        skipPaid,
        methodAdded,
        transactionOwnerEmail,
        transactionOriginalOwnerEmail,
        sharedKey,
        sharedOldKey,
        sharedStatus,
        sharedDateUpdated,
        sharedReferenceBudgetPk,
        objectiveFk,
        objectiveLoanFk,
        budgetFksExclude
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(Insertable<Transaction> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('transaction_pk')) {
      context.handle(
          _transactionPkMeta,
          transactionPk.isAcceptableOrUnknown(
              data['transaction_pk']!, _transactionPkMeta));
    }
    if (data.containsKey('paired_transaction_fk')) {
      context.handle(
          _pairedTransactionFkMeta,
          pairedTransactionFk.isAcceptableOrUnknown(
              data['paired_transaction_fk']!, _pairedTransactionFkMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta,
          amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    if (data.containsKey('category_fk')) {
      context.handle(
          _categoryFkMeta,
          categoryFk.isAcceptableOrUnknown(
              data['category_fk']!, _categoryFkMeta));
    } else if (isInserting) {
      context.missing(_categoryFkMeta);
    }
    if (data.containsKey('sub_category_fk')) {
      context.handle(
          _subCategoryFkMeta,
          subCategoryFk.isAcceptableOrUnknown(
              data['sub_category_fk']!, _subCategoryFkMeta));
    }
    if (data.containsKey('wallet_fk')) {
      context.handle(_walletFkMeta,
          walletFk.isAcceptableOrUnknown(data['wallet_fk']!, _walletFkMeta));
    }
    if (data.containsKey('date_created')) {
      context.handle(
          _dateCreatedMeta,
          dateCreated.isAcceptableOrUnknown(
              data['date_created']!, _dateCreatedMeta));
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('original_date_due')) {
      context.handle(
          _originalDateDueMeta,
          originalDateDue.isAcceptableOrUnknown(
              data['original_date_due']!, _originalDateDueMeta));
    }
    if (data.containsKey('income')) {
      context.handle(_incomeMeta,
          income.isAcceptableOrUnknown(data['income']!, _incomeMeta));
    }
    if (data.containsKey('period_length')) {
      context.handle(
          _periodLengthMeta,
          periodLength.isAcceptableOrUnknown(
              data['period_length']!, _periodLengthMeta));
    }
    context.handle(_reoccurrenceMeta, const VerificationResult.success());
    if (data.containsKey('end_date')) {
      context.handle(_endDateMeta,
          endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta));
    }
    if (data.containsKey('upcoming_transaction_notification')) {
      context.handle(
          _upcomingTransactionNotificationMeta,
          upcomingTransactionNotification.isAcceptableOrUnknown(
              data['upcoming_transaction_notification']!,
              _upcomingTransactionNotificationMeta));
    }
    context.handle(_typeMeta, const VerificationResult.success());
    if (data.containsKey('paid')) {
      context.handle(
          _paidMeta, paid.isAcceptableOrUnknown(data['paid']!, _paidMeta));
    }
    if (data.containsKey('created_another_future_transaction')) {
      context.handle(
          _createdAnotherFutureTransactionMeta,
          createdAnotherFutureTransaction.isAcceptableOrUnknown(
              data['created_another_future_transaction']!,
              _createdAnotherFutureTransactionMeta));
    }
    if (data.containsKey('skip_paid')) {
      context.handle(_skipPaidMeta,
          skipPaid.isAcceptableOrUnknown(data['skip_paid']!, _skipPaidMeta));
    }
    context.handle(_methodAddedMeta, const VerificationResult.success());
    if (data.containsKey('transaction_owner_email')) {
      context.handle(
          _transactionOwnerEmailMeta,
          transactionOwnerEmail.isAcceptableOrUnknown(
              data['transaction_owner_email']!, _transactionOwnerEmailMeta));
    }
    if (data.containsKey('transaction_original_owner_email')) {
      context.handle(
          _transactionOriginalOwnerEmailMeta,
          transactionOriginalOwnerEmail.isAcceptableOrUnknown(
              data['transaction_original_owner_email']!,
              _transactionOriginalOwnerEmailMeta));
    }
    if (data.containsKey('shared_key')) {
      context.handle(_sharedKeyMeta,
          sharedKey.isAcceptableOrUnknown(data['shared_key']!, _sharedKeyMeta));
    }
    if (data.containsKey('shared_old_key')) {
      context.handle(
          _sharedOldKeyMeta,
          sharedOldKey.isAcceptableOrUnknown(
              data['shared_old_key']!, _sharedOldKeyMeta));
    }
    context.handle(_sharedStatusMeta, const VerificationResult.success());
    if (data.containsKey('shared_date_updated')) {
      context.handle(
          _sharedDateUpdatedMeta,
          sharedDateUpdated.isAcceptableOrUnknown(
              data['shared_date_updated']!, _sharedDateUpdatedMeta));
    }
    if (data.containsKey('shared_reference_budget_pk')) {
      context.handle(
          _sharedReferenceBudgetPkMeta,
          sharedReferenceBudgetPk.isAcceptableOrUnknown(
              data['shared_reference_budget_pk']!,
              _sharedReferenceBudgetPkMeta));
    }
    if (data.containsKey('objective_fk')) {
      context.handle(
          _objectiveFkMeta,
          objectiveFk.isAcceptableOrUnknown(
              data['objective_fk']!, _objectiveFkMeta));
    }
    if (data.containsKey('objective_loan_fk')) {
      context.handle(
          _objectiveLoanFkMeta,
          objectiveLoanFk.isAcceptableOrUnknown(
              data['objective_loan_fk']!, _objectiveLoanFkMeta));
    }
    context.handle(_budgetFksExcludeMeta, const VerificationResult.success());
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {transactionPk};
  @override
  Transaction map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Transaction(
      transactionPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}transaction_pk'])!,
      pairedTransactionFk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}paired_transaction_fk']),
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      amount: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}amount'])!,
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note'])!,
      categoryFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_fk'])!,
      subCategoryFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sub_category_fk']),
      walletFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_fk'])!,
      dateCreated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_created'])!,
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      originalDateDue: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}original_date_due']),
      income: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}income'])!,
      periodLength: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}period_length']),
      reoccurrence: $TransactionsTable.$converterreoccurrencen.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}reoccurrence'])),
      endDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_date']),
      upcomingTransactionNotification: attachedDatabase.typeMapping.read(
          DriftSqlType.bool,
          data['${effectivePrefix}upcoming_transaction_notification']),
      type: $TransactionsTable.$convertertypen.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}type'])),
      paid: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}paid'])!,
      createdAnotherFutureTransaction: attachedDatabase.typeMapping.read(
          DriftSqlType.bool,
          data['${effectivePrefix}created_another_future_transaction']),
      skipPaid: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}skip_paid'])!,
      methodAdded: $TransactionsTable.$convertermethodAddedn.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}method_added'])),
      transactionOwnerEmail: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}transaction_owner_email']),
      transactionOriginalOwnerEmail: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}transaction_original_owner_email']),
      sharedKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}shared_key']),
      sharedOldKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}shared_old_key']),
      sharedStatus: $TransactionsTable.$convertersharedStatusn.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}shared_status'])),
      sharedDateUpdated: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}shared_date_updated']),
      sharedReferenceBudgetPk: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}shared_reference_budget_pk']),
      objectiveFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}objective_fk']),
      objectiveLoanFk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}objective_loan_fk']),
      budgetFksExclude: $TransactionsTable.$converterbudgetFksExcluden.fromSql(
          attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}budget_fks_exclude'])),
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<BudgetReoccurence, int, int>
      $converterreoccurrence =
      const EnumIndexConverter<BudgetReoccurence>(BudgetReoccurence.values);
  static JsonTypeConverter2<BudgetReoccurence?, int?, int?>
      $converterreoccurrencen =
      JsonTypeConverter2.asNullable($converterreoccurrence);
  static JsonTypeConverter2<TransactionSpecialType, int, int> $convertertype =
      const EnumIndexConverter<TransactionSpecialType>(
          TransactionSpecialType.values);
  static JsonTypeConverter2<TransactionSpecialType?, int?, int?>
      $convertertypen = JsonTypeConverter2.asNullable($convertertype);
  static JsonTypeConverter2<MethodAdded, int, int> $convertermethodAdded =
      const EnumIndexConverter<MethodAdded>(MethodAdded.values);
  static JsonTypeConverter2<MethodAdded?, int?, int?> $convertermethodAddedn =
      JsonTypeConverter2.asNullable($convertermethodAdded);
  static JsonTypeConverter2<SharedStatus, int, int> $convertersharedStatus =
      const EnumIndexConverter<SharedStatus>(SharedStatus.values);
  static JsonTypeConverter2<SharedStatus?, int?, int?> $convertersharedStatusn =
      JsonTypeConverter2.asNullable($convertersharedStatus);
  static TypeConverter<List<String>, String> $converterbudgetFksExclude =
      const StringListInColumnConverter();
  static TypeConverter<List<String>?, String?> $converterbudgetFksExcluden =
      NullAwareTypeConverter.wrap($converterbudgetFksExclude);
}

class Transaction extends DataClass implements Insertable<Transaction> {
  final String transactionPk;
  final String? pairedTransactionFk;
  final String name;
  final double amount;
  final String note;
  final String categoryFk;
  final String? subCategoryFk;
  final String walletFk;
  final DateTime dateCreated;
  final DateTime? dateTimeModified;
  final DateTime? originalDateDue;
  final bool income;
  final int? periodLength;
  final BudgetReoccurence? reoccurrence;
  final DateTime? endDate;
  final bool? upcomingTransactionNotification;
  final TransactionSpecialType? type;
  final bool paid;
  final bool? createdAnotherFutureTransaction;
  final bool skipPaid;
  final MethodAdded? methodAdded;
  final String? transactionOwnerEmail;
  final String? transactionOriginalOwnerEmail;
  final String? sharedKey;
  final String? sharedOldKey;
  final SharedStatus? sharedStatus;
  final DateTime? sharedDateUpdated;
  final String? sharedReferenceBudgetPk;
  final String? objectiveFk;
  final String? objectiveLoanFk;
  final List<String>? budgetFksExclude;
  const Transaction(
      {required this.transactionPk,
      this.pairedTransactionFk,
      required this.name,
      required this.amount,
      required this.note,
      required this.categoryFk,
      this.subCategoryFk,
      required this.walletFk,
      required this.dateCreated,
      this.dateTimeModified,
      this.originalDateDue,
      required this.income,
      this.periodLength,
      this.reoccurrence,
      this.endDate,
      this.upcomingTransactionNotification,
      this.type,
      required this.paid,
      this.createdAnotherFutureTransaction,
      required this.skipPaid,
      this.methodAdded,
      this.transactionOwnerEmail,
      this.transactionOriginalOwnerEmail,
      this.sharedKey,
      this.sharedOldKey,
      this.sharedStatus,
      this.sharedDateUpdated,
      this.sharedReferenceBudgetPk,
      this.objectiveFk,
      this.objectiveLoanFk,
      this.budgetFksExclude});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['transaction_pk'] = Variable<String>(transactionPk);
    if (!nullToAbsent || pairedTransactionFk != null) {
      map['paired_transaction_fk'] = Variable<String>(pairedTransactionFk);
    }
    map['name'] = Variable<String>(name);
    map['amount'] = Variable<double>(amount);
    map['note'] = Variable<String>(note);
    map['category_fk'] = Variable<String>(categoryFk);
    if (!nullToAbsent || subCategoryFk != null) {
      map['sub_category_fk'] = Variable<String>(subCategoryFk);
    }
    map['wallet_fk'] = Variable<String>(walletFk);
    map['date_created'] = Variable<DateTime>(dateCreated);
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    if (!nullToAbsent || originalDateDue != null) {
      map['original_date_due'] = Variable<DateTime>(originalDateDue);
    }
    map['income'] = Variable<bool>(income);
    if (!nullToAbsent || periodLength != null) {
      map['period_length'] = Variable<int>(periodLength);
    }
    if (!nullToAbsent || reoccurrence != null) {
      map['reoccurrence'] = Variable<int>(
          $TransactionsTable.$converterreoccurrencen.toSql(reoccurrence));
    }
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<DateTime>(endDate);
    }
    if (!nullToAbsent || upcomingTransactionNotification != null) {
      map['upcoming_transaction_notification'] =
          Variable<bool>(upcomingTransactionNotification);
    }
    if (!nullToAbsent || type != null) {
      map['type'] =
          Variable<int>($TransactionsTable.$convertertypen.toSql(type));
    }
    map['paid'] = Variable<bool>(paid);
    if (!nullToAbsent || createdAnotherFutureTransaction != null) {
      map['created_another_future_transaction'] =
          Variable<bool>(createdAnotherFutureTransaction);
    }
    map['skip_paid'] = Variable<bool>(skipPaid);
    if (!nullToAbsent || methodAdded != null) {
      map['method_added'] = Variable<int>(
          $TransactionsTable.$convertermethodAddedn.toSql(methodAdded));
    }
    if (!nullToAbsent || transactionOwnerEmail != null) {
      map['transaction_owner_email'] = Variable<String>(transactionOwnerEmail);
    }
    if (!nullToAbsent || transactionOriginalOwnerEmail != null) {
      map['transaction_original_owner_email'] =
          Variable<String>(transactionOriginalOwnerEmail);
    }
    if (!nullToAbsent || sharedKey != null) {
      map['shared_key'] = Variable<String>(sharedKey);
    }
    if (!nullToAbsent || sharedOldKey != null) {
      map['shared_old_key'] = Variable<String>(sharedOldKey);
    }
    if (!nullToAbsent || sharedStatus != null) {
      map['shared_status'] = Variable<int>(
          $TransactionsTable.$convertersharedStatusn.toSql(sharedStatus));
    }
    if (!nullToAbsent || sharedDateUpdated != null) {
      map['shared_date_updated'] = Variable<DateTime>(sharedDateUpdated);
    }
    if (!nullToAbsent || sharedReferenceBudgetPk != null) {
      map['shared_reference_budget_pk'] =
          Variable<String>(sharedReferenceBudgetPk);
    }
    if (!nullToAbsent || objectiveFk != null) {
      map['objective_fk'] = Variable<String>(objectiveFk);
    }
    if (!nullToAbsent || objectiveLoanFk != null) {
      map['objective_loan_fk'] = Variable<String>(objectiveLoanFk);
    }
    if (!nullToAbsent || budgetFksExclude != null) {
      map['budget_fks_exclude'] = Variable<String>($TransactionsTable
          .$converterbudgetFksExcluden
          .toSql(budgetFksExclude));
    }
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      transactionPk: Value(transactionPk),
      pairedTransactionFk: pairedTransactionFk == null && nullToAbsent
          ? const Value.absent()
          : Value(pairedTransactionFk),
      name: Value(name),
      amount: Value(amount),
      note: Value(note),
      categoryFk: Value(categoryFk),
      subCategoryFk: subCategoryFk == null && nullToAbsent
          ? const Value.absent()
          : Value(subCategoryFk),
      walletFk: Value(walletFk),
      dateCreated: Value(dateCreated),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      originalDateDue: originalDateDue == null && nullToAbsent
          ? const Value.absent()
          : Value(originalDateDue),
      income: Value(income),
      periodLength: periodLength == null && nullToAbsent
          ? const Value.absent()
          : Value(periodLength),
      reoccurrence: reoccurrence == null && nullToAbsent
          ? const Value.absent()
          : Value(reoccurrence),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      upcomingTransactionNotification:
          upcomingTransactionNotification == null && nullToAbsent
              ? const Value.absent()
              : Value(upcomingTransactionNotification),
      type: type == null && nullToAbsent ? const Value.absent() : Value(type),
      paid: Value(paid),
      createdAnotherFutureTransaction:
          createdAnotherFutureTransaction == null && nullToAbsent
              ? const Value.absent()
              : Value(createdAnotherFutureTransaction),
      skipPaid: Value(skipPaid),
      methodAdded: methodAdded == null && nullToAbsent
          ? const Value.absent()
          : Value(methodAdded),
      transactionOwnerEmail: transactionOwnerEmail == null && nullToAbsent
          ? const Value.absent()
          : Value(transactionOwnerEmail),
      transactionOriginalOwnerEmail:
          transactionOriginalOwnerEmail == null && nullToAbsent
              ? const Value.absent()
              : Value(transactionOriginalOwnerEmail),
      sharedKey: sharedKey == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedKey),
      sharedOldKey: sharedOldKey == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedOldKey),
      sharedStatus: sharedStatus == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedStatus),
      sharedDateUpdated: sharedDateUpdated == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedDateUpdated),
      sharedReferenceBudgetPk: sharedReferenceBudgetPk == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedReferenceBudgetPk),
      objectiveFk: objectiveFk == null && nullToAbsent
          ? const Value.absent()
          : Value(objectiveFk),
      objectiveLoanFk: objectiveLoanFk == null && nullToAbsent
          ? const Value.absent()
          : Value(objectiveLoanFk),
      budgetFksExclude: budgetFksExclude == null && nullToAbsent
          ? const Value.absent()
          : Value(budgetFksExclude),
    );
  }

  factory Transaction.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Transaction(
      transactionPk: serializer.fromJson<String>(json['transactionPk']),
      pairedTransactionFk:
          serializer.fromJson<String?>(json['pairedTransactionFk']),
      name: serializer.fromJson<String>(json['name']),
      amount: serializer.fromJson<double>(json['amount']),
      note: serializer.fromJson<String>(json['note']),
      categoryFk: serializer.fromJson<String>(json['categoryFk']),
      subCategoryFk: serializer.fromJson<String?>(json['subCategoryFk']),
      walletFk: serializer.fromJson<String>(json['walletFk']),
      dateCreated: serializer.fromJson<DateTime>(json['dateCreated']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      originalDateDue: serializer.fromJson<DateTime?>(json['originalDateDue']),
      income: serializer.fromJson<bool>(json['income']),
      periodLength: serializer.fromJson<int?>(json['periodLength']),
      reoccurrence: $TransactionsTable.$converterreoccurrencen
          .fromJson(serializer.fromJson<int?>(json['reoccurrence'])),
      endDate: serializer.fromJson<DateTime?>(json['endDate']),
      upcomingTransactionNotification:
          serializer.fromJson<bool?>(json['upcomingTransactionNotification']),
      type: $TransactionsTable.$convertertypen
          .fromJson(serializer.fromJson<int?>(json['type'])),
      paid: serializer.fromJson<bool>(json['paid']),
      createdAnotherFutureTransaction:
          serializer.fromJson<bool?>(json['createdAnotherFutureTransaction']),
      skipPaid: serializer.fromJson<bool>(json['skipPaid']),
      methodAdded: $TransactionsTable.$convertermethodAddedn
          .fromJson(serializer.fromJson<int?>(json['methodAdded'])),
      transactionOwnerEmail:
          serializer.fromJson<String?>(json['transactionOwnerEmail']),
      transactionOriginalOwnerEmail:
          serializer.fromJson<String?>(json['transactionOriginalOwnerEmail']),
      sharedKey: serializer.fromJson<String?>(json['sharedKey']),
      sharedOldKey: serializer.fromJson<String?>(json['sharedOldKey']),
      sharedStatus: $TransactionsTable.$convertersharedStatusn
          .fromJson(serializer.fromJson<int?>(json['sharedStatus'])),
      sharedDateUpdated:
          serializer.fromJson<DateTime?>(json['sharedDateUpdated']),
      sharedReferenceBudgetPk:
          serializer.fromJson<String?>(json['sharedReferenceBudgetPk']),
      objectiveFk: serializer.fromJson<String?>(json['objectiveFk']),
      objectiveLoanFk: serializer.fromJson<String?>(json['objectiveLoanFk']),
      budgetFksExclude:
          serializer.fromJson<List<String>?>(json['budgetFksExclude']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'transactionPk': serializer.toJson<String>(transactionPk),
      'pairedTransactionFk': serializer.toJson<String?>(pairedTransactionFk),
      'name': serializer.toJson<String>(name),
      'amount': serializer.toJson<double>(amount),
      'note': serializer.toJson<String>(note),
      'categoryFk': serializer.toJson<String>(categoryFk),
      'subCategoryFk': serializer.toJson<String?>(subCategoryFk),
      'walletFk': serializer.toJson<String>(walletFk),
      'dateCreated': serializer.toJson<DateTime>(dateCreated),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'originalDateDue': serializer.toJson<DateTime?>(originalDateDue),
      'income': serializer.toJson<bool>(income),
      'periodLength': serializer.toJson<int?>(periodLength),
      'reoccurrence': serializer.toJson<int?>(
          $TransactionsTable.$converterreoccurrencen.toJson(reoccurrence)),
      'endDate': serializer.toJson<DateTime?>(endDate),
      'upcomingTransactionNotification':
          serializer.toJson<bool?>(upcomingTransactionNotification),
      'type': serializer
          .toJson<int?>($TransactionsTable.$convertertypen.toJson(type)),
      'paid': serializer.toJson<bool>(paid),
      'createdAnotherFutureTransaction':
          serializer.toJson<bool?>(createdAnotherFutureTransaction),
      'skipPaid': serializer.toJson<bool>(skipPaid),
      'methodAdded': serializer.toJson<int?>(
          $TransactionsTable.$convertermethodAddedn.toJson(methodAdded)),
      'transactionOwnerEmail':
          serializer.toJson<String?>(transactionOwnerEmail),
      'transactionOriginalOwnerEmail':
          serializer.toJson<String?>(transactionOriginalOwnerEmail),
      'sharedKey': serializer.toJson<String?>(sharedKey),
      'sharedOldKey': serializer.toJson<String?>(sharedOldKey),
      'sharedStatus': serializer.toJson<int?>(
          $TransactionsTable.$convertersharedStatusn.toJson(sharedStatus)),
      'sharedDateUpdated': serializer.toJson<DateTime?>(sharedDateUpdated),
      'sharedReferenceBudgetPk':
          serializer.toJson<String?>(sharedReferenceBudgetPk),
      'objectiveFk': serializer.toJson<String?>(objectiveFk),
      'objectiveLoanFk': serializer.toJson<String?>(objectiveLoanFk),
      'budgetFksExclude': serializer.toJson<List<String>?>(budgetFksExclude),
    };
  }

  Transaction copyWith(
          {String? transactionPk,
          Value<String?> pairedTransactionFk = const Value.absent(),
          String? name,
          double? amount,
          String? note,
          String? categoryFk,
          Value<String?> subCategoryFk = const Value.absent(),
          String? walletFk,
          DateTime? dateCreated,
          Value<DateTime?> dateTimeModified = const Value.absent(),
          Value<DateTime?> originalDateDue = const Value.absent(),
          bool? income,
          Value<int?> periodLength = const Value.absent(),
          Value<BudgetReoccurence?> reoccurrence = const Value.absent(),
          Value<DateTime?> endDate = const Value.absent(),
          Value<bool?> upcomingTransactionNotification = const Value.absent(),
          Value<TransactionSpecialType?> type = const Value.absent(),
          bool? paid,
          Value<bool?> createdAnotherFutureTransaction = const Value.absent(),
          bool? skipPaid,
          Value<MethodAdded?> methodAdded = const Value.absent(),
          Value<String?> transactionOwnerEmail = const Value.absent(),
          Value<String?> transactionOriginalOwnerEmail = const Value.absent(),
          Value<String?> sharedKey = const Value.absent(),
          Value<String?> sharedOldKey = const Value.absent(),
          Value<SharedStatus?> sharedStatus = const Value.absent(),
          Value<DateTime?> sharedDateUpdated = const Value.absent(),
          Value<String?> sharedReferenceBudgetPk = const Value.absent(),
          Value<String?> objectiveFk = const Value.absent(),
          Value<String?> objectiveLoanFk = const Value.absent(),
          Value<List<String>?> budgetFksExclude = const Value.absent()}) =>
      Transaction(
        transactionPk: transactionPk ?? this.transactionPk,
        pairedTransactionFk: pairedTransactionFk.present
            ? pairedTransactionFk.value
            : this.pairedTransactionFk,
        name: name ?? this.name,
        amount: amount ?? this.amount,
        note: note ?? this.note,
        categoryFk: categoryFk ?? this.categoryFk,
        subCategoryFk:
            subCategoryFk.present ? subCategoryFk.value : this.subCategoryFk,
        walletFk: walletFk ?? this.walletFk,
        dateCreated: dateCreated ?? this.dateCreated,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        originalDateDue: originalDateDue.present
            ? originalDateDue.value
            : this.originalDateDue,
        income: income ?? this.income,
        periodLength:
            periodLength.present ? periodLength.value : this.periodLength,
        reoccurrence:
            reoccurrence.present ? reoccurrence.value : this.reoccurrence,
        endDate: endDate.present ? endDate.value : this.endDate,
        upcomingTransactionNotification: upcomingTransactionNotification.present
            ? upcomingTransactionNotification.value
            : this.upcomingTransactionNotification,
        type: type.present ? type.value : this.type,
        paid: paid ?? this.paid,
        createdAnotherFutureTransaction: createdAnotherFutureTransaction.present
            ? createdAnotherFutureTransaction.value
            : this.createdAnotherFutureTransaction,
        skipPaid: skipPaid ?? this.skipPaid,
        methodAdded: methodAdded.present ? methodAdded.value : this.methodAdded,
        transactionOwnerEmail: transactionOwnerEmail.present
            ? transactionOwnerEmail.value
            : this.transactionOwnerEmail,
        transactionOriginalOwnerEmail: transactionOriginalOwnerEmail.present
            ? transactionOriginalOwnerEmail.value
            : this.transactionOriginalOwnerEmail,
        sharedKey: sharedKey.present ? sharedKey.value : this.sharedKey,
        sharedOldKey:
            sharedOldKey.present ? sharedOldKey.value : this.sharedOldKey,
        sharedStatus:
            sharedStatus.present ? sharedStatus.value : this.sharedStatus,
        sharedDateUpdated: sharedDateUpdated.present
            ? sharedDateUpdated.value
            : this.sharedDateUpdated,
        sharedReferenceBudgetPk: sharedReferenceBudgetPk.present
            ? sharedReferenceBudgetPk.value
            : this.sharedReferenceBudgetPk,
        objectiveFk: objectiveFk.present ? objectiveFk.value : this.objectiveFk,
        objectiveLoanFk: objectiveLoanFk.present
            ? objectiveLoanFk.value
            : this.objectiveLoanFk,
        budgetFksExclude: budgetFksExclude.present
            ? budgetFksExclude.value
            : this.budgetFksExclude,
      );
  @override
  String toString() {
    return (StringBuffer('Transaction(')
          ..write('transactionPk: $transactionPk, ')
          ..write('pairedTransactionFk: $pairedTransactionFk, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('note: $note, ')
          ..write('categoryFk: $categoryFk, ')
          ..write('subCategoryFk: $subCategoryFk, ')
          ..write('walletFk: $walletFk, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('originalDateDue: $originalDateDue, ')
          ..write('income: $income, ')
          ..write('periodLength: $periodLength, ')
          ..write('reoccurrence: $reoccurrence, ')
          ..write('endDate: $endDate, ')
          ..write(
              'upcomingTransactionNotification: $upcomingTransactionNotification, ')
          ..write('type: $type, ')
          ..write('paid: $paid, ')
          ..write(
              'createdAnotherFutureTransaction: $createdAnotherFutureTransaction, ')
          ..write('skipPaid: $skipPaid, ')
          ..write('methodAdded: $methodAdded, ')
          ..write('transactionOwnerEmail: $transactionOwnerEmail, ')
          ..write(
              'transactionOriginalOwnerEmail: $transactionOriginalOwnerEmail, ')
          ..write('sharedKey: $sharedKey, ')
          ..write('sharedOldKey: $sharedOldKey, ')
          ..write('sharedStatus: $sharedStatus, ')
          ..write('sharedDateUpdated: $sharedDateUpdated, ')
          ..write('sharedReferenceBudgetPk: $sharedReferenceBudgetPk, ')
          ..write('objectiveFk: $objectiveFk, ')
          ..write('objectiveLoanFk: $objectiveLoanFk, ')
          ..write('budgetFksExclude: $budgetFksExclude')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        transactionPk,
        pairedTransactionFk,
        name,
        amount,
        note,
        categoryFk,
        subCategoryFk,
        walletFk,
        dateCreated,
        dateTimeModified,
        originalDateDue,
        income,
        periodLength,
        reoccurrence,
        endDate,
        upcomingTransactionNotification,
        type,
        paid,
        createdAnotherFutureTransaction,
        skipPaid,
        methodAdded,
        transactionOwnerEmail,
        transactionOriginalOwnerEmail,
        sharedKey,
        sharedOldKey,
        sharedStatus,
        sharedDateUpdated,
        sharedReferenceBudgetPk,
        objectiveFk,
        objectiveLoanFk,
        budgetFksExclude
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Transaction &&
          other.transactionPk == this.transactionPk &&
          other.pairedTransactionFk == this.pairedTransactionFk &&
          other.name == this.name &&
          other.amount == this.amount &&
          other.note == this.note &&
          other.categoryFk == this.categoryFk &&
          other.subCategoryFk == this.subCategoryFk &&
          other.walletFk == this.walletFk &&
          other.dateCreated == this.dateCreated &&
          other.dateTimeModified == this.dateTimeModified &&
          other.originalDateDue == this.originalDateDue &&
          other.income == this.income &&
          other.periodLength == this.periodLength &&
          other.reoccurrence == this.reoccurrence &&
          other.endDate == this.endDate &&
          other.upcomingTransactionNotification ==
              this.upcomingTransactionNotification &&
          other.type == this.type &&
          other.paid == this.paid &&
          other.createdAnotherFutureTransaction ==
              this.createdAnotherFutureTransaction &&
          other.skipPaid == this.skipPaid &&
          other.methodAdded == this.methodAdded &&
          other.transactionOwnerEmail == this.transactionOwnerEmail &&
          other.transactionOriginalOwnerEmail ==
              this.transactionOriginalOwnerEmail &&
          other.sharedKey == this.sharedKey &&
          other.sharedOldKey == this.sharedOldKey &&
          other.sharedStatus == this.sharedStatus &&
          other.sharedDateUpdated == this.sharedDateUpdated &&
          other.sharedReferenceBudgetPk == this.sharedReferenceBudgetPk &&
          other.objectiveFk == this.objectiveFk &&
          other.objectiveLoanFk == this.objectiveLoanFk &&
          other.budgetFksExclude == this.budgetFksExclude);
}

class TransactionsCompanion extends UpdateCompanion<Transaction> {
  final Value<String> transactionPk;
  final Value<String?> pairedTransactionFk;
  final Value<String> name;
  final Value<double> amount;
  final Value<String> note;
  final Value<String> categoryFk;
  final Value<String?> subCategoryFk;
  final Value<String> walletFk;
  final Value<DateTime> dateCreated;
  final Value<DateTime?> dateTimeModified;
  final Value<DateTime?> originalDateDue;
  final Value<bool> income;
  final Value<int?> periodLength;
  final Value<BudgetReoccurence?> reoccurrence;
  final Value<DateTime?> endDate;
  final Value<bool?> upcomingTransactionNotification;
  final Value<TransactionSpecialType?> type;
  final Value<bool> paid;
  final Value<bool?> createdAnotherFutureTransaction;
  final Value<bool> skipPaid;
  final Value<MethodAdded?> methodAdded;
  final Value<String?> transactionOwnerEmail;
  final Value<String?> transactionOriginalOwnerEmail;
  final Value<String?> sharedKey;
  final Value<String?> sharedOldKey;
  final Value<SharedStatus?> sharedStatus;
  final Value<DateTime?> sharedDateUpdated;
  final Value<String?> sharedReferenceBudgetPk;
  final Value<String?> objectiveFk;
  final Value<String?> objectiveLoanFk;
  final Value<List<String>?> budgetFksExclude;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.transactionPk = const Value.absent(),
    this.pairedTransactionFk = const Value.absent(),
    this.name = const Value.absent(),
    this.amount = const Value.absent(),
    this.note = const Value.absent(),
    this.categoryFk = const Value.absent(),
    this.subCategoryFk = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.originalDateDue = const Value.absent(),
    this.income = const Value.absent(),
    this.periodLength = const Value.absent(),
    this.reoccurrence = const Value.absent(),
    this.endDate = const Value.absent(),
    this.upcomingTransactionNotification = const Value.absent(),
    this.type = const Value.absent(),
    this.paid = const Value.absent(),
    this.createdAnotherFutureTransaction = const Value.absent(),
    this.skipPaid = const Value.absent(),
    this.methodAdded = const Value.absent(),
    this.transactionOwnerEmail = const Value.absent(),
    this.transactionOriginalOwnerEmail = const Value.absent(),
    this.sharedKey = const Value.absent(),
    this.sharedOldKey = const Value.absent(),
    this.sharedStatus = const Value.absent(),
    this.sharedDateUpdated = const Value.absent(),
    this.sharedReferenceBudgetPk = const Value.absent(),
    this.objectiveFk = const Value.absent(),
    this.objectiveLoanFk = const Value.absent(),
    this.budgetFksExclude = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    this.transactionPk = const Value.absent(),
    this.pairedTransactionFk = const Value.absent(),
    required String name,
    required double amount,
    required String note,
    required String categoryFk,
    this.subCategoryFk = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.originalDateDue = const Value.absent(),
    this.income = const Value.absent(),
    this.periodLength = const Value.absent(),
    this.reoccurrence = const Value.absent(),
    this.endDate = const Value.absent(),
    this.upcomingTransactionNotification = const Value.absent(),
    this.type = const Value.absent(),
    this.paid = const Value.absent(),
    this.createdAnotherFutureTransaction = const Value.absent(),
    this.skipPaid = const Value.absent(),
    this.methodAdded = const Value.absent(),
    this.transactionOwnerEmail = const Value.absent(),
    this.transactionOriginalOwnerEmail = const Value.absent(),
    this.sharedKey = const Value.absent(),
    this.sharedOldKey = const Value.absent(),
    this.sharedStatus = const Value.absent(),
    this.sharedDateUpdated = const Value.absent(),
    this.sharedReferenceBudgetPk = const Value.absent(),
    this.objectiveFk = const Value.absent(),
    this.objectiveLoanFk = const Value.absent(),
    this.budgetFksExclude = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : name = Value(name),
        amount = Value(amount),
        note = Value(note),
        categoryFk = Value(categoryFk);
  static Insertable<Transaction> custom({
    Expression<String>? transactionPk,
    Expression<String>? pairedTransactionFk,
    Expression<String>? name,
    Expression<double>? amount,
    Expression<String>? note,
    Expression<String>? categoryFk,
    Expression<String>? subCategoryFk,
    Expression<String>? walletFk,
    Expression<DateTime>? dateCreated,
    Expression<DateTime>? dateTimeModified,
    Expression<DateTime>? originalDateDue,
    Expression<bool>? income,
    Expression<int>? periodLength,
    Expression<int>? reoccurrence,
    Expression<DateTime>? endDate,
    Expression<bool>? upcomingTransactionNotification,
    Expression<int>? type,
    Expression<bool>? paid,
    Expression<bool>? createdAnotherFutureTransaction,
    Expression<bool>? skipPaid,
    Expression<int>? methodAdded,
    Expression<String>? transactionOwnerEmail,
    Expression<String>? transactionOriginalOwnerEmail,
    Expression<String>? sharedKey,
    Expression<String>? sharedOldKey,
    Expression<int>? sharedStatus,
    Expression<DateTime>? sharedDateUpdated,
    Expression<String>? sharedReferenceBudgetPk,
    Expression<String>? objectiveFk,
    Expression<String>? objectiveLoanFk,
    Expression<String>? budgetFksExclude,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (transactionPk != null) 'transaction_pk': transactionPk,
      if (pairedTransactionFk != null)
        'paired_transaction_fk': pairedTransactionFk,
      if (name != null) 'name': name,
      if (amount != null) 'amount': amount,
      if (note != null) 'note': note,
      if (categoryFk != null) 'category_fk': categoryFk,
      if (subCategoryFk != null) 'sub_category_fk': subCategoryFk,
      if (walletFk != null) 'wallet_fk': walletFk,
      if (dateCreated != null) 'date_created': dateCreated,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (originalDateDue != null) 'original_date_due': originalDateDue,
      if (income != null) 'income': income,
      if (periodLength != null) 'period_length': periodLength,
      if (reoccurrence != null) 'reoccurrence': reoccurrence,
      if (endDate != null) 'end_date': endDate,
      if (upcomingTransactionNotification != null)
        'upcoming_transaction_notification': upcomingTransactionNotification,
      if (type != null) 'type': type,
      if (paid != null) 'paid': paid,
      if (createdAnotherFutureTransaction != null)
        'created_another_future_transaction': createdAnotherFutureTransaction,
      if (skipPaid != null) 'skip_paid': skipPaid,
      if (methodAdded != null) 'method_added': methodAdded,
      if (transactionOwnerEmail != null)
        'transaction_owner_email': transactionOwnerEmail,
      if (transactionOriginalOwnerEmail != null)
        'transaction_original_owner_email': transactionOriginalOwnerEmail,
      if (sharedKey != null) 'shared_key': sharedKey,
      if (sharedOldKey != null) 'shared_old_key': sharedOldKey,
      if (sharedStatus != null) 'shared_status': sharedStatus,
      if (sharedDateUpdated != null) 'shared_date_updated': sharedDateUpdated,
      if (sharedReferenceBudgetPk != null)
        'shared_reference_budget_pk': sharedReferenceBudgetPk,
      if (objectiveFk != null) 'objective_fk': objectiveFk,
      if (objectiveLoanFk != null) 'objective_loan_fk': objectiveLoanFk,
      if (budgetFksExclude != null) 'budget_fks_exclude': budgetFksExclude,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith(
      {Value<String>? transactionPk,
      Value<String?>? pairedTransactionFk,
      Value<String>? name,
      Value<double>? amount,
      Value<String>? note,
      Value<String>? categoryFk,
      Value<String?>? subCategoryFk,
      Value<String>? walletFk,
      Value<DateTime>? dateCreated,
      Value<DateTime?>? dateTimeModified,
      Value<DateTime?>? originalDateDue,
      Value<bool>? income,
      Value<int?>? periodLength,
      Value<BudgetReoccurence?>? reoccurrence,
      Value<DateTime?>? endDate,
      Value<bool?>? upcomingTransactionNotification,
      Value<TransactionSpecialType?>? type,
      Value<bool>? paid,
      Value<bool?>? createdAnotherFutureTransaction,
      Value<bool>? skipPaid,
      Value<MethodAdded?>? methodAdded,
      Value<String?>? transactionOwnerEmail,
      Value<String?>? transactionOriginalOwnerEmail,
      Value<String?>? sharedKey,
      Value<String?>? sharedOldKey,
      Value<SharedStatus?>? sharedStatus,
      Value<DateTime?>? sharedDateUpdated,
      Value<String?>? sharedReferenceBudgetPk,
      Value<String?>? objectiveFk,
      Value<String?>? objectiveLoanFk,
      Value<List<String>?>? budgetFksExclude,
      Value<int>? rowid}) {
    return TransactionsCompanion(
      transactionPk: transactionPk ?? this.transactionPk,
      pairedTransactionFk: pairedTransactionFk ?? this.pairedTransactionFk,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      categoryFk: categoryFk ?? this.categoryFk,
      subCategoryFk: subCategoryFk ?? this.subCategoryFk,
      walletFk: walletFk ?? this.walletFk,
      dateCreated: dateCreated ?? this.dateCreated,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      originalDateDue: originalDateDue ?? this.originalDateDue,
      income: income ?? this.income,
      periodLength: periodLength ?? this.periodLength,
      reoccurrence: reoccurrence ?? this.reoccurrence,
      endDate: endDate ?? this.endDate,
      upcomingTransactionNotification: upcomingTransactionNotification ??
          this.upcomingTransactionNotification,
      type: type ?? this.type,
      paid: paid ?? this.paid,
      createdAnotherFutureTransaction: createdAnotherFutureTransaction ??
          this.createdAnotherFutureTransaction,
      skipPaid: skipPaid ?? this.skipPaid,
      methodAdded: methodAdded ?? this.methodAdded,
      transactionOwnerEmail:
          transactionOwnerEmail ?? this.transactionOwnerEmail,
      transactionOriginalOwnerEmail:
          transactionOriginalOwnerEmail ?? this.transactionOriginalOwnerEmail,
      sharedKey: sharedKey ?? this.sharedKey,
      sharedOldKey: sharedOldKey ?? this.sharedOldKey,
      sharedStatus: sharedStatus ?? this.sharedStatus,
      sharedDateUpdated: sharedDateUpdated ?? this.sharedDateUpdated,
      sharedReferenceBudgetPk:
          sharedReferenceBudgetPk ?? this.sharedReferenceBudgetPk,
      objectiveFk: objectiveFk ?? this.objectiveFk,
      objectiveLoanFk: objectiveLoanFk ?? this.objectiveLoanFk,
      budgetFksExclude: budgetFksExclude ?? this.budgetFksExclude,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (transactionPk.present) {
      map['transaction_pk'] = Variable<String>(transactionPk.value);
    }
    if (pairedTransactionFk.present) {
      map['paired_transaction_fk'] =
          Variable<String>(pairedTransactionFk.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (categoryFk.present) {
      map['category_fk'] = Variable<String>(categoryFk.value);
    }
    if (subCategoryFk.present) {
      map['sub_category_fk'] = Variable<String>(subCategoryFk.value);
    }
    if (walletFk.present) {
      map['wallet_fk'] = Variable<String>(walletFk.value);
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (originalDateDue.present) {
      map['original_date_due'] = Variable<DateTime>(originalDateDue.value);
    }
    if (income.present) {
      map['income'] = Variable<bool>(income.value);
    }
    if (periodLength.present) {
      map['period_length'] = Variable<int>(periodLength.value);
    }
    if (reoccurrence.present) {
      map['reoccurrence'] = Variable<int>(
          $TransactionsTable.$converterreoccurrencen.toSql(reoccurrence.value));
    }
    if (endDate.present) {
      map['end_date'] = Variable<DateTime>(endDate.value);
    }
    if (upcomingTransactionNotification.present) {
      map['upcoming_transaction_notification'] =
          Variable<bool>(upcomingTransactionNotification.value);
    }
    if (type.present) {
      map['type'] =
          Variable<int>($TransactionsTable.$convertertypen.toSql(type.value));
    }
    if (paid.present) {
      map['paid'] = Variable<bool>(paid.value);
    }
    if (createdAnotherFutureTransaction.present) {
      map['created_another_future_transaction'] =
          Variable<bool>(createdAnotherFutureTransaction.value);
    }
    if (skipPaid.present) {
      map['skip_paid'] = Variable<bool>(skipPaid.value);
    }
    if (methodAdded.present) {
      map['method_added'] = Variable<int>(
          $TransactionsTable.$convertermethodAddedn.toSql(methodAdded.value));
    }
    if (transactionOwnerEmail.present) {
      map['transaction_owner_email'] =
          Variable<String>(transactionOwnerEmail.value);
    }
    if (transactionOriginalOwnerEmail.present) {
      map['transaction_original_owner_email'] =
          Variable<String>(transactionOriginalOwnerEmail.value);
    }
    if (sharedKey.present) {
      map['shared_key'] = Variable<String>(sharedKey.value);
    }
    if (sharedOldKey.present) {
      map['shared_old_key'] = Variable<String>(sharedOldKey.value);
    }
    if (sharedStatus.present) {
      map['shared_status'] = Variable<int>(
          $TransactionsTable.$convertersharedStatusn.toSql(sharedStatus.value));
    }
    if (sharedDateUpdated.present) {
      map['shared_date_updated'] = Variable<DateTime>(sharedDateUpdated.value);
    }
    if (sharedReferenceBudgetPk.present) {
      map['shared_reference_budget_pk'] =
          Variable<String>(sharedReferenceBudgetPk.value);
    }
    if (objectiveFk.present) {
      map['objective_fk'] = Variable<String>(objectiveFk.value);
    }
    if (objectiveLoanFk.present) {
      map['objective_loan_fk'] = Variable<String>(objectiveLoanFk.value);
    }
    if (budgetFksExclude.present) {
      map['budget_fks_exclude'] = Variable<String>($TransactionsTable
          .$converterbudgetFksExcluden
          .toSql(budgetFksExclude.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('transactionPk: $transactionPk, ')
          ..write('pairedTransactionFk: $pairedTransactionFk, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('note: $note, ')
          ..write('categoryFk: $categoryFk, ')
          ..write('subCategoryFk: $subCategoryFk, ')
          ..write('walletFk: $walletFk, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('originalDateDue: $originalDateDue, ')
          ..write('income: $income, ')
          ..write('periodLength: $periodLength, ')
          ..write('reoccurrence: $reoccurrence, ')
          ..write('endDate: $endDate, ')
          ..write(
              'upcomingTransactionNotification: $upcomingTransactionNotification, ')
          ..write('type: $type, ')
          ..write('paid: $paid, ')
          ..write(
              'createdAnotherFutureTransaction: $createdAnotherFutureTransaction, ')
          ..write('skipPaid: $skipPaid, ')
          ..write('methodAdded: $methodAdded, ')
          ..write('transactionOwnerEmail: $transactionOwnerEmail, ')
          ..write(
              'transactionOriginalOwnerEmail: $transactionOriginalOwnerEmail, ')
          ..write('sharedKey: $sharedKey, ')
          ..write('sharedOldKey: $sharedOldKey, ')
          ..write('sharedStatus: $sharedStatus, ')
          ..write('sharedDateUpdated: $sharedDateUpdated, ')
          ..write('sharedReferenceBudgetPk: $sharedReferenceBudgetPk, ')
          ..write('objectiveFk: $objectiveFk, ')
          ..write('objectiveLoanFk: $objectiveLoanFk, ')
          ..write('budgetFksExclude: $budgetFksExclude, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BudgetsTable extends Budgets with TableInfo<$BudgetsTable, Budget> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BudgetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _budgetPkMeta =
      const VerificationMeta('budgetPk');
  @override
  late final GeneratedColumn<String> budgetPk = GeneratedColumn<String>(
      'budget_pk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      clientDefault: () => uuid.v4());
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
      'amount', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _colourMeta = const VerificationMeta('colour');
  @override
  late final GeneratedColumn<String> colour = GeneratedColumn<String>(
      'colour', aliasedName, true,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _startDateMeta =
      const VerificationMeta('startDate');
  @override
  late final GeneratedColumn<DateTime> startDate = GeneratedColumn<DateTime>(
      'start_date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endDateMeta =
      const VerificationMeta('endDate');
  @override
  late final GeneratedColumn<DateTime> endDate = GeneratedColumn<DateTime>(
      'end_date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _walletFksMeta =
      const VerificationMeta('walletFks');
  @override
  late final GeneratedColumnWithTypeConverter<List<String>?, String> walletFks =
      GeneratedColumn<String>('wallet_fks', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<List<String>?>($BudgetsTable.$converterwalletFksn);
  static const VerificationMeta _categoryFksMeta =
      const VerificationMeta('categoryFks');
  @override
  late final GeneratedColumnWithTypeConverter<List<String>?, String>
      categoryFks = GeneratedColumn<String>('category_fks', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<List<String>?>($BudgetsTable.$convertercategoryFksn);
  static const VerificationMeta _categoryFksExcludeMeta =
      const VerificationMeta('categoryFksExclude');
  @override
  late final GeneratedColumnWithTypeConverter<List<String>?, String>
      categoryFksExclude = GeneratedColumn<String>(
              'category_fks_exclude', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<List<String>?>(
              $BudgetsTable.$convertercategoryFksExcluden);
  static const VerificationMeta _incomeMeta = const VerificationMeta('income');
  @override
  late final GeneratedColumn<bool> income = GeneratedColumn<bool>(
      'income', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("income" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _archivedMeta =
      const VerificationMeta('archived');
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
      'archived', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("archived" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _addedTransactionsOnlyMeta =
      const VerificationMeta('addedTransactionsOnly');
  @override
  late final GeneratedColumn<bool> addedTransactionsOnly =
      GeneratedColumn<bool>('added_transactions_only', aliasedName, false,
          type: DriftSqlType.bool,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'CHECK ("added_transactions_only" IN (0, 1))'),
          defaultValue: const Constant(false));
  static const VerificationMeta _periodLengthMeta =
      const VerificationMeta('periodLength');
  @override
  late final GeneratedColumn<int> periodLength = GeneratedColumn<int>(
      'period_length', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _reoccurrenceMeta =
      const VerificationMeta('reoccurrence');
  @override
  late final GeneratedColumnWithTypeConverter<BudgetReoccurence?, int>
      reoccurrence = GeneratedColumn<int>('reoccurrence', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<BudgetReoccurence?>(
              $BudgetsTable.$converterreoccurrencen);
  static const VerificationMeta _dateCreatedMeta =
      const VerificationMeta('dateCreated');
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
      'date_created', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
      'pinned', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("pinned" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _walletFkMeta =
      const VerificationMeta('walletFk');
  @override
  late final GeneratedColumn<String> walletFk = GeneratedColumn<String>(
      'wallet_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES wallets (wallet_pk)'),
      defaultValue: const Constant("0"));
  static const VerificationMeta _budgetTransactionFiltersMeta =
      const VerificationMeta('budgetTransactionFilters');
  @override
  late final GeneratedColumnWithTypeConverter<List<BudgetTransactionFilters>?,
      String> budgetTransactionFilters = GeneratedColumn<String>(
          'budget_transaction_filters', aliasedName, true,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant(null))
      .withConverter<List<BudgetTransactionFilters>?>(
          $BudgetsTable.$converterbudgetTransactionFiltersn);
  static const VerificationMeta _memberTransactionFiltersMeta =
      const VerificationMeta('memberTransactionFilters');
  @override
  late final GeneratedColumnWithTypeConverter<List<String>?, String>
      memberTransactionFilters = GeneratedColumn<String>(
              'member_transaction_filters', aliasedName, true,
              type: DriftSqlType.string,
              requiredDuringInsert: false,
              defaultValue: const Constant(null))
          .withConverter<List<String>?>(
              $BudgetsTable.$convertermemberTransactionFiltersn);
  static const VerificationMeta _sharedKeyMeta =
      const VerificationMeta('sharedKey');
  @override
  late final GeneratedColumn<String> sharedKey = GeneratedColumn<String>(
      'shared_key', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sharedOwnerMemberMeta =
      const VerificationMeta('sharedOwnerMember');
  @override
  late final GeneratedColumnWithTypeConverter<SharedOwnerMember?, int>
      sharedOwnerMember = GeneratedColumn<int>(
              'shared_owner_member', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<SharedOwnerMember?>(
              $BudgetsTable.$convertersharedOwnerMembern);
  static const VerificationMeta _sharedDateUpdatedMeta =
      const VerificationMeta('sharedDateUpdated');
  @override
  late final GeneratedColumn<DateTime> sharedDateUpdated =
      GeneratedColumn<DateTime>('shared_date_updated', aliasedName, true,
          type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _sharedMembersMeta =
      const VerificationMeta('sharedMembers');
  @override
  late final GeneratedColumnWithTypeConverter<List<String>?, String>
      sharedMembers = GeneratedColumn<String>(
              'shared_members', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<List<String>?>($BudgetsTable.$convertersharedMembersn);
  static const VerificationMeta _sharedAllMembersEverMeta =
      const VerificationMeta('sharedAllMembersEver');
  @override
  late final GeneratedColumnWithTypeConverter<List<String>?, String>
      sharedAllMembersEver = GeneratedColumn<String>(
              'shared_all_members_ever', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<List<String>?>(
              $BudgetsTable.$convertersharedAllMembersEvern);
  static const VerificationMeta _isAbsoluteSpendingLimitMeta =
      const VerificationMeta('isAbsoluteSpendingLimit');
  @override
  late final GeneratedColumn<bool> isAbsoluteSpendingLimit =
      GeneratedColumn<bool>('is_absolute_spending_limit', aliasedName, false,
          type: DriftSqlType.bool,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'CHECK ("is_absolute_spending_limit" IN (0, 1))'),
          defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        budgetPk,
        name,
        amount,
        colour,
        startDate,
        endDate,
        walletFks,
        categoryFks,
        categoryFksExclude,
        income,
        archived,
        addedTransactionsOnly,
        periodLength,
        reoccurrence,
        dateCreated,
        dateTimeModified,
        pinned,
        order,
        walletFk,
        budgetTransactionFilters,
        memberTransactionFilters,
        sharedKey,
        sharedOwnerMember,
        sharedDateUpdated,
        sharedMembers,
        sharedAllMembersEver,
        isAbsoluteSpendingLimit
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'budgets';
  @override
  VerificationContext validateIntegrity(Insertable<Budget> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('budget_pk')) {
      context.handle(_budgetPkMeta,
          budgetPk.isAcceptableOrUnknown(data['budget_pk']!, _budgetPkMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta,
          amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('colour')) {
      context.handle(_colourMeta,
          colour.isAcceptableOrUnknown(data['colour']!, _colourMeta));
    }
    if (data.containsKey('start_date')) {
      context.handle(_startDateMeta,
          startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta));
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('end_date')) {
      context.handle(_endDateMeta,
          endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta));
    } else if (isInserting) {
      context.missing(_endDateMeta);
    }
    context.handle(_walletFksMeta, const VerificationResult.success());
    context.handle(_categoryFksMeta, const VerificationResult.success());
    context.handle(_categoryFksExcludeMeta, const VerificationResult.success());
    if (data.containsKey('income')) {
      context.handle(_incomeMeta,
          income.isAcceptableOrUnknown(data['income']!, _incomeMeta));
    }
    if (data.containsKey('archived')) {
      context.handle(_archivedMeta,
          archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta));
    }
    if (data.containsKey('added_transactions_only')) {
      context.handle(
          _addedTransactionsOnlyMeta,
          addedTransactionsOnly.isAcceptableOrUnknown(
              data['added_transactions_only']!, _addedTransactionsOnlyMeta));
    }
    if (data.containsKey('period_length')) {
      context.handle(
          _periodLengthMeta,
          periodLength.isAcceptableOrUnknown(
              data['period_length']!, _periodLengthMeta));
    } else if (isInserting) {
      context.missing(_periodLengthMeta);
    }
    context.handle(_reoccurrenceMeta, const VerificationResult.success());
    if (data.containsKey('date_created')) {
      context.handle(
          _dateCreatedMeta,
          dateCreated.isAcceptableOrUnknown(
              data['date_created']!, _dateCreatedMeta));
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('pinned')) {
      context.handle(_pinnedMeta,
          pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta));
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('wallet_fk')) {
      context.handle(_walletFkMeta,
          walletFk.isAcceptableOrUnknown(data['wallet_fk']!, _walletFkMeta));
    }
    context.handle(
        _budgetTransactionFiltersMeta, const VerificationResult.success());
    context.handle(
        _memberTransactionFiltersMeta, const VerificationResult.success());
    if (data.containsKey('shared_key')) {
      context.handle(_sharedKeyMeta,
          sharedKey.isAcceptableOrUnknown(data['shared_key']!, _sharedKeyMeta));
    }
    context.handle(_sharedOwnerMemberMeta, const VerificationResult.success());
    if (data.containsKey('shared_date_updated')) {
      context.handle(
          _sharedDateUpdatedMeta,
          sharedDateUpdated.isAcceptableOrUnknown(
              data['shared_date_updated']!, _sharedDateUpdatedMeta));
    }
    context.handle(_sharedMembersMeta, const VerificationResult.success());
    context.handle(
        _sharedAllMembersEverMeta, const VerificationResult.success());
    if (data.containsKey('is_absolute_spending_limit')) {
      context.handle(
          _isAbsoluteSpendingLimitMeta,
          isAbsoluteSpendingLimit.isAcceptableOrUnknown(
              data['is_absolute_spending_limit']!,
              _isAbsoluteSpendingLimitMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {budgetPk};
  @override
  Budget map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Budget(
      budgetPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}budget_pk'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      amount: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}amount'])!,
      colour: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}colour']),
      startDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_date'])!,
      endDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_date'])!,
      walletFks: $BudgetsTable.$converterwalletFksn.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_fks'])),
      categoryFks: $BudgetsTable.$convertercategoryFksn.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_fks'])),
      categoryFksExclude: $BudgetsTable.$convertercategoryFksExcluden.fromSql(
          attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}category_fks_exclude'])),
      income: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}income'])!,
      archived: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}archived'])!,
      addedTransactionsOnly: attachedDatabase.typeMapping.read(
          DriftSqlType.bool,
          data['${effectivePrefix}added_transactions_only'])!,
      periodLength: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}period_length'])!,
      reoccurrence: $BudgetsTable.$converterreoccurrencen.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}reoccurrence'])),
      dateCreated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_created'])!,
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      pinned: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}pinned'])!,
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      walletFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_fk'])!,
      budgetTransactionFilters: $BudgetsTable
          .$converterbudgetTransactionFiltersn
          .fromSql(attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}budget_transaction_filters'])),
      memberTransactionFilters: $BudgetsTable
          .$convertermemberTransactionFiltersn
          .fromSql(attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}member_transaction_filters'])),
      sharedKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}shared_key']),
      sharedOwnerMember: $BudgetsTable.$convertersharedOwnerMembern.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.int, data['${effectivePrefix}shared_owner_member'])),
      sharedDateUpdated: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}shared_date_updated']),
      sharedMembers: $BudgetsTable.$convertersharedMembersn.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}shared_members'])),
      sharedAllMembersEver: $BudgetsTable.$convertersharedAllMembersEvern
          .fromSql(attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}shared_all_members_ever'])),
      isAbsoluteSpendingLimit: attachedDatabase.typeMapping.read(
          DriftSqlType.bool,
          data['${effectivePrefix}is_absolute_spending_limit'])!,
    );
  }

  @override
  $BudgetsTable createAlias(String alias) {
    return $BudgetsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<String>, String> $converterwalletFks =
      const StringListInColumnConverter();
  static TypeConverter<List<String>?, String?> $converterwalletFksn =
      NullAwareTypeConverter.wrap($converterwalletFks);
  static TypeConverter<List<String>, String> $convertercategoryFks =
      const StringListInColumnConverter();
  static TypeConverter<List<String>?, String?> $convertercategoryFksn =
      NullAwareTypeConverter.wrap($convertercategoryFks);
  static TypeConverter<List<String>, String> $convertercategoryFksExclude =
      const StringListInColumnConverter();
  static TypeConverter<List<String>?, String?> $convertercategoryFksExcluden =
      NullAwareTypeConverter.wrap($convertercategoryFksExclude);
  static JsonTypeConverter2<BudgetReoccurence, int, int>
      $converterreoccurrence =
      const EnumIndexConverter<BudgetReoccurence>(BudgetReoccurence.values);
  static JsonTypeConverter2<BudgetReoccurence?, int?, int?>
      $converterreoccurrencen =
      JsonTypeConverter2.asNullable($converterreoccurrence);
  static TypeConverter<List<BudgetTransactionFilters>, String>
      $converterbudgetTransactionFilters =
      const BudgetTransactionFiltersListInColumnConverter();
  static TypeConverter<List<BudgetTransactionFilters>?, String?>
      $converterbudgetTransactionFiltersn =
      NullAwareTypeConverter.wrap($converterbudgetTransactionFilters);
  static TypeConverter<List<String>, String>
      $convertermemberTransactionFilters = const StringListInColumnConverter();
  static TypeConverter<List<String>?, String?>
      $convertermemberTransactionFiltersn =
      NullAwareTypeConverter.wrap($convertermemberTransactionFilters);
  static JsonTypeConverter2<SharedOwnerMember, int, int>
      $convertersharedOwnerMember =
      const EnumIndexConverter<SharedOwnerMember>(SharedOwnerMember.values);
  static JsonTypeConverter2<SharedOwnerMember?, int?, int?>
      $convertersharedOwnerMembern =
      JsonTypeConverter2.asNullable($convertersharedOwnerMember);
  static TypeConverter<List<String>, String> $convertersharedMembers =
      const StringListInColumnConverter();
  static TypeConverter<List<String>?, String?> $convertersharedMembersn =
      NullAwareTypeConverter.wrap($convertersharedMembers);
  static TypeConverter<List<String>, String> $convertersharedAllMembersEver =
      const StringListInColumnConverter();
  static TypeConverter<List<String>?, String?> $convertersharedAllMembersEvern =
      NullAwareTypeConverter.wrap($convertersharedAllMembersEver);
}

class Budget extends DataClass implements Insertable<Budget> {
  final String budgetPk;
  final String name;
  final double amount;
  final String? colour;
  final DateTime startDate;
  final DateTime endDate;
  final List<String>? walletFks;
  final List<String>? categoryFks;
  final List<String>? categoryFksExclude;
  final bool income;
  final bool archived;
  final bool addedTransactionsOnly;
  final int periodLength;
  final BudgetReoccurence? reoccurrence;
  final DateTime dateCreated;
  final DateTime? dateTimeModified;
  final bool pinned;
  final int order;
  final String walletFk;
  final List<BudgetTransactionFilters>? budgetTransactionFilters;
  final List<String>? memberTransactionFilters;
  final String? sharedKey;
  final SharedOwnerMember? sharedOwnerMember;
  final DateTime? sharedDateUpdated;
  final List<String>? sharedMembers;
  final List<String>? sharedAllMembersEver;
  final bool isAbsoluteSpendingLimit;
  const Budget(
      {required this.budgetPk,
      required this.name,
      required this.amount,
      this.colour,
      required this.startDate,
      required this.endDate,
      this.walletFks,
      this.categoryFks,
      this.categoryFksExclude,
      required this.income,
      required this.archived,
      required this.addedTransactionsOnly,
      required this.periodLength,
      this.reoccurrence,
      required this.dateCreated,
      this.dateTimeModified,
      required this.pinned,
      required this.order,
      required this.walletFk,
      this.budgetTransactionFilters,
      this.memberTransactionFilters,
      this.sharedKey,
      this.sharedOwnerMember,
      this.sharedDateUpdated,
      this.sharedMembers,
      this.sharedAllMembersEver,
      required this.isAbsoluteSpendingLimit});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['budget_pk'] = Variable<String>(budgetPk);
    map['name'] = Variable<String>(name);
    map['amount'] = Variable<double>(amount);
    if (!nullToAbsent || colour != null) {
      map['colour'] = Variable<String>(colour);
    }
    map['start_date'] = Variable<DateTime>(startDate);
    map['end_date'] = Variable<DateTime>(endDate);
    if (!nullToAbsent || walletFks != null) {
      map['wallet_fks'] =
          Variable<String>($BudgetsTable.$converterwalletFksn.toSql(walletFks));
    }
    if (!nullToAbsent || categoryFks != null) {
      map['category_fks'] = Variable<String>(
          $BudgetsTable.$convertercategoryFksn.toSql(categoryFks));
    }
    if (!nullToAbsent || categoryFksExclude != null) {
      map['category_fks_exclude'] = Variable<String>($BudgetsTable
          .$convertercategoryFksExcluden
          .toSql(categoryFksExclude));
    }
    map['income'] = Variable<bool>(income);
    map['archived'] = Variable<bool>(archived);
    map['added_transactions_only'] = Variable<bool>(addedTransactionsOnly);
    map['period_length'] = Variable<int>(periodLength);
    if (!nullToAbsent || reoccurrence != null) {
      map['reoccurrence'] = Variable<int>(
          $BudgetsTable.$converterreoccurrencen.toSql(reoccurrence));
    }
    map['date_created'] = Variable<DateTime>(dateCreated);
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    map['pinned'] = Variable<bool>(pinned);
    map['order'] = Variable<int>(order);
    map['wallet_fk'] = Variable<String>(walletFk);
    if (!nullToAbsent || budgetTransactionFilters != null) {
      map['budget_transaction_filters'] = Variable<String>($BudgetsTable
          .$converterbudgetTransactionFiltersn
          .toSql(budgetTransactionFilters));
    }
    if (!nullToAbsent || memberTransactionFilters != null) {
      map['member_transaction_filters'] = Variable<String>($BudgetsTable
          .$convertermemberTransactionFiltersn
          .toSql(memberTransactionFilters));
    }
    if (!nullToAbsent || sharedKey != null) {
      map['shared_key'] = Variable<String>(sharedKey);
    }
    if (!nullToAbsent || sharedOwnerMember != null) {
      map['shared_owner_member'] = Variable<int>(
          $BudgetsTable.$convertersharedOwnerMembern.toSql(sharedOwnerMember));
    }
    if (!nullToAbsent || sharedDateUpdated != null) {
      map['shared_date_updated'] = Variable<DateTime>(sharedDateUpdated);
    }
    if (!nullToAbsent || sharedMembers != null) {
      map['shared_members'] = Variable<String>(
          $BudgetsTable.$convertersharedMembersn.toSql(sharedMembers));
    }
    if (!nullToAbsent || sharedAllMembersEver != null) {
      map['shared_all_members_ever'] = Variable<String>($BudgetsTable
          .$convertersharedAllMembersEvern
          .toSql(sharedAllMembersEver));
    }
    map['is_absolute_spending_limit'] = Variable<bool>(isAbsoluteSpendingLimit);
    return map;
  }

  BudgetsCompanion toCompanion(bool nullToAbsent) {
    return BudgetsCompanion(
      budgetPk: Value(budgetPk),
      name: Value(name),
      amount: Value(amount),
      colour:
          colour == null && nullToAbsent ? const Value.absent() : Value(colour),
      startDate: Value(startDate),
      endDate: Value(endDate),
      walletFks: walletFks == null && nullToAbsent
          ? const Value.absent()
          : Value(walletFks),
      categoryFks: categoryFks == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryFks),
      categoryFksExclude: categoryFksExclude == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryFksExclude),
      income: Value(income),
      archived: Value(archived),
      addedTransactionsOnly: Value(addedTransactionsOnly),
      periodLength: Value(periodLength),
      reoccurrence: reoccurrence == null && nullToAbsent
          ? const Value.absent()
          : Value(reoccurrence),
      dateCreated: Value(dateCreated),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      pinned: Value(pinned),
      order: Value(order),
      walletFk: Value(walletFk),
      budgetTransactionFilters: budgetTransactionFilters == null && nullToAbsent
          ? const Value.absent()
          : Value(budgetTransactionFilters),
      memberTransactionFilters: memberTransactionFilters == null && nullToAbsent
          ? const Value.absent()
          : Value(memberTransactionFilters),
      sharedKey: sharedKey == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedKey),
      sharedOwnerMember: sharedOwnerMember == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedOwnerMember),
      sharedDateUpdated: sharedDateUpdated == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedDateUpdated),
      sharedMembers: sharedMembers == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedMembers),
      sharedAllMembersEver: sharedAllMembersEver == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedAllMembersEver),
      isAbsoluteSpendingLimit: Value(isAbsoluteSpendingLimit),
    );
  }

  factory Budget.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Budget(
      budgetPk: serializer.fromJson<String>(json['budgetPk']),
      name: serializer.fromJson<String>(json['name']),
      amount: serializer.fromJson<double>(json['amount']),
      colour: serializer.fromJson<String?>(json['colour']),
      startDate: serializer.fromJson<DateTime>(json['startDate']),
      endDate: serializer.fromJson<DateTime>(json['endDate']),
      walletFks: serializer.fromJson<List<String>?>(json['walletFks']),
      categoryFks: serializer.fromJson<List<String>?>(json['categoryFks']),
      categoryFksExclude:
          serializer.fromJson<List<String>?>(json['categoryFksExclude']),
      income: serializer.fromJson<bool>(json['income']),
      archived: serializer.fromJson<bool>(json['archived']),
      addedTransactionsOnly:
          serializer.fromJson<bool>(json['addedTransactionsOnly']),
      periodLength: serializer.fromJson<int>(json['periodLength']),
      reoccurrence: $BudgetsTable.$converterreoccurrencen
          .fromJson(serializer.fromJson<int?>(json['reoccurrence'])),
      dateCreated: serializer.fromJson<DateTime>(json['dateCreated']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      order: serializer.fromJson<int>(json['order']),
      walletFk: serializer.fromJson<String>(json['walletFk']),
      budgetTransactionFilters:
          serializer.fromJson<List<BudgetTransactionFilters>?>(
              json['budgetTransactionFilters']),
      memberTransactionFilters:
          serializer.fromJson<List<String>?>(json['memberTransactionFilters']),
      sharedKey: serializer.fromJson<String?>(json['sharedKey']),
      sharedOwnerMember: $BudgetsTable.$convertersharedOwnerMembern
          .fromJson(serializer.fromJson<int?>(json['sharedOwnerMember'])),
      sharedDateUpdated:
          serializer.fromJson<DateTime?>(json['sharedDateUpdated']),
      sharedMembers: serializer.fromJson<List<String>?>(json['sharedMembers']),
      sharedAllMembersEver:
          serializer.fromJson<List<String>?>(json['sharedAllMembersEver']),
      isAbsoluteSpendingLimit:
          serializer.fromJson<bool>(json['isAbsoluteSpendingLimit']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'budgetPk': serializer.toJson<String>(budgetPk),
      'name': serializer.toJson<String>(name),
      'amount': serializer.toJson<double>(amount),
      'colour': serializer.toJson<String?>(colour),
      'startDate': serializer.toJson<DateTime>(startDate),
      'endDate': serializer.toJson<DateTime>(endDate),
      'walletFks': serializer.toJson<List<String>?>(walletFks),
      'categoryFks': serializer.toJson<List<String>?>(categoryFks),
      'categoryFksExclude':
          serializer.toJson<List<String>?>(categoryFksExclude),
      'income': serializer.toJson<bool>(income),
      'archived': serializer.toJson<bool>(archived),
      'addedTransactionsOnly': serializer.toJson<bool>(addedTransactionsOnly),
      'periodLength': serializer.toJson<int>(periodLength),
      'reoccurrence': serializer.toJson<int?>(
          $BudgetsTable.$converterreoccurrencen.toJson(reoccurrence)),
      'dateCreated': serializer.toJson<DateTime>(dateCreated),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'pinned': serializer.toJson<bool>(pinned),
      'order': serializer.toJson<int>(order),
      'walletFk': serializer.toJson<String>(walletFk),
      'budgetTransactionFilters': serializer
          .toJson<List<BudgetTransactionFilters>?>(budgetTransactionFilters),
      'memberTransactionFilters':
          serializer.toJson<List<String>?>(memberTransactionFilters),
      'sharedKey': serializer.toJson<String?>(sharedKey),
      'sharedOwnerMember': serializer.toJson<int?>(
          $BudgetsTable.$convertersharedOwnerMembern.toJson(sharedOwnerMember)),
      'sharedDateUpdated': serializer.toJson<DateTime?>(sharedDateUpdated),
      'sharedMembers': serializer.toJson<List<String>?>(sharedMembers),
      'sharedAllMembersEver':
          serializer.toJson<List<String>?>(sharedAllMembersEver),
      'isAbsoluteSpendingLimit':
          serializer.toJson<bool>(isAbsoluteSpendingLimit),
    };
  }

  Budget copyWith(
          {String? budgetPk,
          String? name,
          double? amount,
          Value<String?> colour = const Value.absent(),
          DateTime? startDate,
          DateTime? endDate,
          Value<List<String>?> walletFks = const Value.absent(),
          Value<List<String>?> categoryFks = const Value.absent(),
          Value<List<String>?> categoryFksExclude = const Value.absent(),
          bool? income,
          bool? archived,
          bool? addedTransactionsOnly,
          int? periodLength,
          Value<BudgetReoccurence?> reoccurrence = const Value.absent(),
          DateTime? dateCreated,
          Value<DateTime?> dateTimeModified = const Value.absent(),
          bool? pinned,
          int? order,
          String? walletFk,
          Value<List<BudgetTransactionFilters>?> budgetTransactionFilters =
              const Value.absent(),
          Value<List<String>?> memberTransactionFilters = const Value.absent(),
          Value<String?> sharedKey = const Value.absent(),
          Value<SharedOwnerMember?> sharedOwnerMember = const Value.absent(),
          Value<DateTime?> sharedDateUpdated = const Value.absent(),
          Value<List<String>?> sharedMembers = const Value.absent(),
          Value<List<String>?> sharedAllMembersEver = const Value.absent(),
          bool? isAbsoluteSpendingLimit}) =>
      Budget(
        budgetPk: budgetPk ?? this.budgetPk,
        name: name ?? this.name,
        amount: amount ?? this.amount,
        colour: colour.present ? colour.value : this.colour,
        startDate: startDate ?? this.startDate,
        endDate: endDate ?? this.endDate,
        walletFks: walletFks.present ? walletFks.value : this.walletFks,
        categoryFks: categoryFks.present ? categoryFks.value : this.categoryFks,
        categoryFksExclude: categoryFksExclude.present
            ? categoryFksExclude.value
            : this.categoryFksExclude,
        income: income ?? this.income,
        archived: archived ?? this.archived,
        addedTransactionsOnly:
            addedTransactionsOnly ?? this.addedTransactionsOnly,
        periodLength: periodLength ?? this.periodLength,
        reoccurrence:
            reoccurrence.present ? reoccurrence.value : this.reoccurrence,
        dateCreated: dateCreated ?? this.dateCreated,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        pinned: pinned ?? this.pinned,
        order: order ?? this.order,
        walletFk: walletFk ?? this.walletFk,
        budgetTransactionFilters: budgetTransactionFilters.present
            ? budgetTransactionFilters.value
            : this.budgetTransactionFilters,
        memberTransactionFilters: memberTransactionFilters.present
            ? memberTransactionFilters.value
            : this.memberTransactionFilters,
        sharedKey: sharedKey.present ? sharedKey.value : this.sharedKey,
        sharedOwnerMember: sharedOwnerMember.present
            ? sharedOwnerMember.value
            : this.sharedOwnerMember,
        sharedDateUpdated: sharedDateUpdated.present
            ? sharedDateUpdated.value
            : this.sharedDateUpdated,
        sharedMembers:
            sharedMembers.present ? sharedMembers.value : this.sharedMembers,
        sharedAllMembersEver: sharedAllMembersEver.present
            ? sharedAllMembersEver.value
            : this.sharedAllMembersEver,
        isAbsoluteSpendingLimit:
            isAbsoluteSpendingLimit ?? this.isAbsoluteSpendingLimit,
      );
  @override
  String toString() {
    return (StringBuffer('Budget(')
          ..write('budgetPk: $budgetPk, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('colour: $colour, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('walletFks: $walletFks, ')
          ..write('categoryFks: $categoryFks, ')
          ..write('categoryFksExclude: $categoryFksExclude, ')
          ..write('income: $income, ')
          ..write('archived: $archived, ')
          ..write('addedTransactionsOnly: $addedTransactionsOnly, ')
          ..write('periodLength: $periodLength, ')
          ..write('reoccurrence: $reoccurrence, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('pinned: $pinned, ')
          ..write('order: $order, ')
          ..write('walletFk: $walletFk, ')
          ..write('budgetTransactionFilters: $budgetTransactionFilters, ')
          ..write('memberTransactionFilters: $memberTransactionFilters, ')
          ..write('sharedKey: $sharedKey, ')
          ..write('sharedOwnerMember: $sharedOwnerMember, ')
          ..write('sharedDateUpdated: $sharedDateUpdated, ')
          ..write('sharedMembers: $sharedMembers, ')
          ..write('sharedAllMembersEver: $sharedAllMembersEver, ')
          ..write('isAbsoluteSpendingLimit: $isAbsoluteSpendingLimit')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        budgetPk,
        name,
        amount,
        colour,
        startDate,
        endDate,
        walletFks,
        categoryFks,
        categoryFksExclude,
        income,
        archived,
        addedTransactionsOnly,
        periodLength,
        reoccurrence,
        dateCreated,
        dateTimeModified,
        pinned,
        order,
        walletFk,
        budgetTransactionFilters,
        memberTransactionFilters,
        sharedKey,
        sharedOwnerMember,
        sharedDateUpdated,
        sharedMembers,
        sharedAllMembersEver,
        isAbsoluteSpendingLimit
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Budget &&
          other.budgetPk == this.budgetPk &&
          other.name == this.name &&
          other.amount == this.amount &&
          other.colour == this.colour &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate &&
          other.walletFks == this.walletFks &&
          other.categoryFks == this.categoryFks &&
          other.categoryFksExclude == this.categoryFksExclude &&
          other.income == this.income &&
          other.archived == this.archived &&
          other.addedTransactionsOnly == this.addedTransactionsOnly &&
          other.periodLength == this.periodLength &&
          other.reoccurrence == this.reoccurrence &&
          other.dateCreated == this.dateCreated &&
          other.dateTimeModified == this.dateTimeModified &&
          other.pinned == this.pinned &&
          other.order == this.order &&
          other.walletFk == this.walletFk &&
          other.budgetTransactionFilters == this.budgetTransactionFilters &&
          other.memberTransactionFilters == this.memberTransactionFilters &&
          other.sharedKey == this.sharedKey &&
          other.sharedOwnerMember == this.sharedOwnerMember &&
          other.sharedDateUpdated == this.sharedDateUpdated &&
          other.sharedMembers == this.sharedMembers &&
          other.sharedAllMembersEver == this.sharedAllMembersEver &&
          other.isAbsoluteSpendingLimit == this.isAbsoluteSpendingLimit);
}

class BudgetsCompanion extends UpdateCompanion<Budget> {
  final Value<String> budgetPk;
  final Value<String> name;
  final Value<double> amount;
  final Value<String?> colour;
  final Value<DateTime> startDate;
  final Value<DateTime> endDate;
  final Value<List<String>?> walletFks;
  final Value<List<String>?> categoryFks;
  final Value<List<String>?> categoryFksExclude;
  final Value<bool> income;
  final Value<bool> archived;
  final Value<bool> addedTransactionsOnly;
  final Value<int> periodLength;
  final Value<BudgetReoccurence?> reoccurrence;
  final Value<DateTime> dateCreated;
  final Value<DateTime?> dateTimeModified;
  final Value<bool> pinned;
  final Value<int> order;
  final Value<String> walletFk;
  final Value<List<BudgetTransactionFilters>?> budgetTransactionFilters;
  final Value<List<String>?> memberTransactionFilters;
  final Value<String?> sharedKey;
  final Value<SharedOwnerMember?> sharedOwnerMember;
  final Value<DateTime?> sharedDateUpdated;
  final Value<List<String>?> sharedMembers;
  final Value<List<String>?> sharedAllMembersEver;
  final Value<bool> isAbsoluteSpendingLimit;
  final Value<int> rowid;
  const BudgetsCompanion({
    this.budgetPk = const Value.absent(),
    this.name = const Value.absent(),
    this.amount = const Value.absent(),
    this.colour = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.walletFks = const Value.absent(),
    this.categoryFks = const Value.absent(),
    this.categoryFksExclude = const Value.absent(),
    this.income = const Value.absent(),
    this.archived = const Value.absent(),
    this.addedTransactionsOnly = const Value.absent(),
    this.periodLength = const Value.absent(),
    this.reoccurrence = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.pinned = const Value.absent(),
    this.order = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.budgetTransactionFilters = const Value.absent(),
    this.memberTransactionFilters = const Value.absent(),
    this.sharedKey = const Value.absent(),
    this.sharedOwnerMember = const Value.absent(),
    this.sharedDateUpdated = const Value.absent(),
    this.sharedMembers = const Value.absent(),
    this.sharedAllMembersEver = const Value.absent(),
    this.isAbsoluteSpendingLimit = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BudgetsCompanion.insert({
    this.budgetPk = const Value.absent(),
    required String name,
    required double amount,
    this.colour = const Value.absent(),
    required DateTime startDate,
    required DateTime endDate,
    this.walletFks = const Value.absent(),
    this.categoryFks = const Value.absent(),
    this.categoryFksExclude = const Value.absent(),
    this.income = const Value.absent(),
    this.archived = const Value.absent(),
    this.addedTransactionsOnly = const Value.absent(),
    required int periodLength,
    this.reoccurrence = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.pinned = const Value.absent(),
    required int order,
    this.walletFk = const Value.absent(),
    this.budgetTransactionFilters = const Value.absent(),
    this.memberTransactionFilters = const Value.absent(),
    this.sharedKey = const Value.absent(),
    this.sharedOwnerMember = const Value.absent(),
    this.sharedDateUpdated = const Value.absent(),
    this.sharedMembers = const Value.absent(),
    this.sharedAllMembersEver = const Value.absent(),
    this.isAbsoluteSpendingLimit = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : name = Value(name),
        amount = Value(amount),
        startDate = Value(startDate),
        endDate = Value(endDate),
        periodLength = Value(periodLength),
        order = Value(order);
  static Insertable<Budget> custom({
    Expression<String>? budgetPk,
    Expression<String>? name,
    Expression<double>? amount,
    Expression<String>? colour,
    Expression<DateTime>? startDate,
    Expression<DateTime>? endDate,
    Expression<String>? walletFks,
    Expression<String>? categoryFks,
    Expression<String>? categoryFksExclude,
    Expression<bool>? income,
    Expression<bool>? archived,
    Expression<bool>? addedTransactionsOnly,
    Expression<int>? periodLength,
    Expression<int>? reoccurrence,
    Expression<DateTime>? dateCreated,
    Expression<DateTime>? dateTimeModified,
    Expression<bool>? pinned,
    Expression<int>? order,
    Expression<String>? walletFk,
    Expression<String>? budgetTransactionFilters,
    Expression<String>? memberTransactionFilters,
    Expression<String>? sharedKey,
    Expression<int>? sharedOwnerMember,
    Expression<DateTime>? sharedDateUpdated,
    Expression<String>? sharedMembers,
    Expression<String>? sharedAllMembersEver,
    Expression<bool>? isAbsoluteSpendingLimit,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (budgetPk != null) 'budget_pk': budgetPk,
      if (name != null) 'name': name,
      if (amount != null) 'amount': amount,
      if (colour != null) 'colour': colour,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (walletFks != null) 'wallet_fks': walletFks,
      if (categoryFks != null) 'category_fks': categoryFks,
      if (categoryFksExclude != null)
        'category_fks_exclude': categoryFksExclude,
      if (income != null) 'income': income,
      if (archived != null) 'archived': archived,
      if (addedTransactionsOnly != null)
        'added_transactions_only': addedTransactionsOnly,
      if (periodLength != null) 'period_length': periodLength,
      if (reoccurrence != null) 'reoccurrence': reoccurrence,
      if (dateCreated != null) 'date_created': dateCreated,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (pinned != null) 'pinned': pinned,
      if (order != null) 'order': order,
      if (walletFk != null) 'wallet_fk': walletFk,
      if (budgetTransactionFilters != null)
        'budget_transaction_filters': budgetTransactionFilters,
      if (memberTransactionFilters != null)
        'member_transaction_filters': memberTransactionFilters,
      if (sharedKey != null) 'shared_key': sharedKey,
      if (sharedOwnerMember != null) 'shared_owner_member': sharedOwnerMember,
      if (sharedDateUpdated != null) 'shared_date_updated': sharedDateUpdated,
      if (sharedMembers != null) 'shared_members': sharedMembers,
      if (sharedAllMembersEver != null)
        'shared_all_members_ever': sharedAllMembersEver,
      if (isAbsoluteSpendingLimit != null)
        'is_absolute_spending_limit': isAbsoluteSpendingLimit,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BudgetsCompanion copyWith(
      {Value<String>? budgetPk,
      Value<String>? name,
      Value<double>? amount,
      Value<String?>? colour,
      Value<DateTime>? startDate,
      Value<DateTime>? endDate,
      Value<List<String>?>? walletFks,
      Value<List<String>?>? categoryFks,
      Value<List<String>?>? categoryFksExclude,
      Value<bool>? income,
      Value<bool>? archived,
      Value<bool>? addedTransactionsOnly,
      Value<int>? periodLength,
      Value<BudgetReoccurence?>? reoccurrence,
      Value<DateTime>? dateCreated,
      Value<DateTime?>? dateTimeModified,
      Value<bool>? pinned,
      Value<int>? order,
      Value<String>? walletFk,
      Value<List<BudgetTransactionFilters>?>? budgetTransactionFilters,
      Value<List<String>?>? memberTransactionFilters,
      Value<String?>? sharedKey,
      Value<SharedOwnerMember?>? sharedOwnerMember,
      Value<DateTime?>? sharedDateUpdated,
      Value<List<String>?>? sharedMembers,
      Value<List<String>?>? sharedAllMembersEver,
      Value<bool>? isAbsoluteSpendingLimit,
      Value<int>? rowid}) {
    return BudgetsCompanion(
      budgetPk: budgetPk ?? this.budgetPk,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      colour: colour ?? this.colour,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      walletFks: walletFks ?? this.walletFks,
      categoryFks: categoryFks ?? this.categoryFks,
      categoryFksExclude: categoryFksExclude ?? this.categoryFksExclude,
      income: income ?? this.income,
      archived: archived ?? this.archived,
      addedTransactionsOnly:
          addedTransactionsOnly ?? this.addedTransactionsOnly,
      periodLength: periodLength ?? this.periodLength,
      reoccurrence: reoccurrence ?? this.reoccurrence,
      dateCreated: dateCreated ?? this.dateCreated,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      pinned: pinned ?? this.pinned,
      order: order ?? this.order,
      walletFk: walletFk ?? this.walletFk,
      budgetTransactionFilters:
          budgetTransactionFilters ?? this.budgetTransactionFilters,
      memberTransactionFilters:
          memberTransactionFilters ?? this.memberTransactionFilters,
      sharedKey: sharedKey ?? this.sharedKey,
      sharedOwnerMember: sharedOwnerMember ?? this.sharedOwnerMember,
      sharedDateUpdated: sharedDateUpdated ?? this.sharedDateUpdated,
      sharedMembers: sharedMembers ?? this.sharedMembers,
      sharedAllMembersEver: sharedAllMembersEver ?? this.sharedAllMembersEver,
      isAbsoluteSpendingLimit:
          isAbsoluteSpendingLimit ?? this.isAbsoluteSpendingLimit,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (budgetPk.present) {
      map['budget_pk'] = Variable<String>(budgetPk.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (colour.present) {
      map['colour'] = Variable<String>(colour.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<DateTime>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<DateTime>(endDate.value);
    }
    if (walletFks.present) {
      map['wallet_fks'] = Variable<String>(
          $BudgetsTable.$converterwalletFksn.toSql(walletFks.value));
    }
    if (categoryFks.present) {
      map['category_fks'] = Variable<String>(
          $BudgetsTable.$convertercategoryFksn.toSql(categoryFks.value));
    }
    if (categoryFksExclude.present) {
      map['category_fks_exclude'] = Variable<String>($BudgetsTable
          .$convertercategoryFksExcluden
          .toSql(categoryFksExclude.value));
    }
    if (income.present) {
      map['income'] = Variable<bool>(income.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (addedTransactionsOnly.present) {
      map['added_transactions_only'] =
          Variable<bool>(addedTransactionsOnly.value);
    }
    if (periodLength.present) {
      map['period_length'] = Variable<int>(periodLength.value);
    }
    if (reoccurrence.present) {
      map['reoccurrence'] = Variable<int>(
          $BudgetsTable.$converterreoccurrencen.toSql(reoccurrence.value));
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (walletFk.present) {
      map['wallet_fk'] = Variable<String>(walletFk.value);
    }
    if (budgetTransactionFilters.present) {
      map['budget_transaction_filters'] = Variable<String>($BudgetsTable
          .$converterbudgetTransactionFiltersn
          .toSql(budgetTransactionFilters.value));
    }
    if (memberTransactionFilters.present) {
      map['member_transaction_filters'] = Variable<String>($BudgetsTable
          .$convertermemberTransactionFiltersn
          .toSql(memberTransactionFilters.value));
    }
    if (sharedKey.present) {
      map['shared_key'] = Variable<String>(sharedKey.value);
    }
    if (sharedOwnerMember.present) {
      map['shared_owner_member'] = Variable<int>($BudgetsTable
          .$convertersharedOwnerMembern
          .toSql(sharedOwnerMember.value));
    }
    if (sharedDateUpdated.present) {
      map['shared_date_updated'] = Variable<DateTime>(sharedDateUpdated.value);
    }
    if (sharedMembers.present) {
      map['shared_members'] = Variable<String>(
          $BudgetsTable.$convertersharedMembersn.toSql(sharedMembers.value));
    }
    if (sharedAllMembersEver.present) {
      map['shared_all_members_ever'] = Variable<String>($BudgetsTable
          .$convertersharedAllMembersEvern
          .toSql(sharedAllMembersEver.value));
    }
    if (isAbsoluteSpendingLimit.present) {
      map['is_absolute_spending_limit'] =
          Variable<bool>(isAbsoluteSpendingLimit.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BudgetsCompanion(')
          ..write('budgetPk: $budgetPk, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('colour: $colour, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('walletFks: $walletFks, ')
          ..write('categoryFks: $categoryFks, ')
          ..write('categoryFksExclude: $categoryFksExclude, ')
          ..write('income: $income, ')
          ..write('archived: $archived, ')
          ..write('addedTransactionsOnly: $addedTransactionsOnly, ')
          ..write('periodLength: $periodLength, ')
          ..write('reoccurrence: $reoccurrence, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('pinned: $pinned, ')
          ..write('order: $order, ')
          ..write('walletFk: $walletFk, ')
          ..write('budgetTransactionFilters: $budgetTransactionFilters, ')
          ..write('memberTransactionFilters: $memberTransactionFilters, ')
          ..write('sharedKey: $sharedKey, ')
          ..write('sharedOwnerMember: $sharedOwnerMember, ')
          ..write('sharedDateUpdated: $sharedDateUpdated, ')
          ..write('sharedMembers: $sharedMembers, ')
          ..write('sharedAllMembersEver: $sharedAllMembersEver, ')
          ..write('isAbsoluteSpendingLimit: $isAbsoluteSpendingLimit, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoryBudgetLimitsTable extends CategoryBudgetLimits
    with TableInfo<$CategoryBudgetLimitsTable, CategoryBudgetLimit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryBudgetLimitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _categoryLimitPkMeta =
      const VerificationMeta('categoryLimitPk');
  @override
  late final GeneratedColumn<String> categoryLimitPk = GeneratedColumn<String>(
      'category_limit_pk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      clientDefault: () => uuid.v4());
  static const VerificationMeta _categoryFkMeta =
      const VerificationMeta('categoryFk');
  @override
  late final GeneratedColumn<String> categoryFk = GeneratedColumn<String>(
      'category_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES categories (category_pk)'));
  static const VerificationMeta _budgetFkMeta =
      const VerificationMeta('budgetFk');
  @override
  late final GeneratedColumn<String> budgetFk = GeneratedColumn<String>(
      'budget_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES budgets (budget_pk)'));
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
      'amount', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _walletFkMeta =
      const VerificationMeta('walletFk');
  @override
  late final GeneratedColumn<String> walletFk = GeneratedColumn<String>(
      'wallet_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES wallets (wallet_pk)'),
      defaultValue: const Constant("0"));
  @override
  List<GeneratedColumn> get $columns => [
        categoryLimitPk,
        categoryFk,
        budgetFk,
        amount,
        dateTimeModified,
        walletFk
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category_budget_limits';
  @override
  VerificationContext validateIntegrity(
      Insertable<CategoryBudgetLimit> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('category_limit_pk')) {
      context.handle(
          _categoryLimitPkMeta,
          categoryLimitPk.isAcceptableOrUnknown(
              data['category_limit_pk']!, _categoryLimitPkMeta));
    }
    if (data.containsKey('category_fk')) {
      context.handle(
          _categoryFkMeta,
          categoryFk.isAcceptableOrUnknown(
              data['category_fk']!, _categoryFkMeta));
    } else if (isInserting) {
      context.missing(_categoryFkMeta);
    }
    if (data.containsKey('budget_fk')) {
      context.handle(_budgetFkMeta,
          budgetFk.isAcceptableOrUnknown(data['budget_fk']!, _budgetFkMeta));
    } else if (isInserting) {
      context.missing(_budgetFkMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta,
          amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('wallet_fk')) {
      context.handle(_walletFkMeta,
          walletFk.isAcceptableOrUnknown(data['wallet_fk']!, _walletFkMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {categoryLimitPk};
  @override
  CategoryBudgetLimit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryBudgetLimit(
      categoryLimitPk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}category_limit_pk'])!,
      categoryFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_fk'])!,
      budgetFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}budget_fk'])!,
      amount: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}amount'])!,
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      walletFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_fk'])!,
    );
  }

  @override
  $CategoryBudgetLimitsTable createAlias(String alias) {
    return $CategoryBudgetLimitsTable(attachedDatabase, alias);
  }
}

class CategoryBudgetLimit extends DataClass
    implements Insertable<CategoryBudgetLimit> {
  final String categoryLimitPk;
  final String categoryFk;
  final String budgetFk;
  final double amount;
  final DateTime? dateTimeModified;
  final String walletFk;
  const CategoryBudgetLimit(
      {required this.categoryLimitPk,
      required this.categoryFk,
      required this.budgetFk,
      required this.amount,
      this.dateTimeModified,
      required this.walletFk});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['category_limit_pk'] = Variable<String>(categoryLimitPk);
    map['category_fk'] = Variable<String>(categoryFk);
    map['budget_fk'] = Variable<String>(budgetFk);
    map['amount'] = Variable<double>(amount);
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    map['wallet_fk'] = Variable<String>(walletFk);
    return map;
  }

  CategoryBudgetLimitsCompanion toCompanion(bool nullToAbsent) {
    return CategoryBudgetLimitsCompanion(
      categoryLimitPk: Value(categoryLimitPk),
      categoryFk: Value(categoryFk),
      budgetFk: Value(budgetFk),
      amount: Value(amount),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      walletFk: Value(walletFk),
    );
  }

  factory CategoryBudgetLimit.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryBudgetLimit(
      categoryLimitPk: serializer.fromJson<String>(json['categoryLimitPk']),
      categoryFk: serializer.fromJson<String>(json['categoryFk']),
      budgetFk: serializer.fromJson<String>(json['budgetFk']),
      amount: serializer.fromJson<double>(json['amount']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      walletFk: serializer.fromJson<String>(json['walletFk']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'categoryLimitPk': serializer.toJson<String>(categoryLimitPk),
      'categoryFk': serializer.toJson<String>(categoryFk),
      'budgetFk': serializer.toJson<String>(budgetFk),
      'amount': serializer.toJson<double>(amount),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'walletFk': serializer.toJson<String>(walletFk),
    };
  }

  CategoryBudgetLimit copyWith(
          {String? categoryLimitPk,
          String? categoryFk,
          String? budgetFk,
          double? amount,
          Value<DateTime?> dateTimeModified = const Value.absent(),
          String? walletFk}) =>
      CategoryBudgetLimit(
        categoryLimitPk: categoryLimitPk ?? this.categoryLimitPk,
        categoryFk: categoryFk ?? this.categoryFk,
        budgetFk: budgetFk ?? this.budgetFk,
        amount: amount ?? this.amount,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        walletFk: walletFk ?? this.walletFk,
      );
  @override
  String toString() {
    return (StringBuffer('CategoryBudgetLimit(')
          ..write('categoryLimitPk: $categoryLimitPk, ')
          ..write('categoryFk: $categoryFk, ')
          ..write('budgetFk: $budgetFk, ')
          ..write('amount: $amount, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('walletFk: $walletFk')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(categoryLimitPk, categoryFk, budgetFk, amount,
      dateTimeModified, walletFk);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryBudgetLimit &&
          other.categoryLimitPk == this.categoryLimitPk &&
          other.categoryFk == this.categoryFk &&
          other.budgetFk == this.budgetFk &&
          other.amount == this.amount &&
          other.dateTimeModified == this.dateTimeModified &&
          other.walletFk == this.walletFk);
}

class CategoryBudgetLimitsCompanion
    extends UpdateCompanion<CategoryBudgetLimit> {
  final Value<String> categoryLimitPk;
  final Value<String> categoryFk;
  final Value<String> budgetFk;
  final Value<double> amount;
  final Value<DateTime?> dateTimeModified;
  final Value<String> walletFk;
  final Value<int> rowid;
  const CategoryBudgetLimitsCompanion({
    this.categoryLimitPk = const Value.absent(),
    this.categoryFk = const Value.absent(),
    this.budgetFk = const Value.absent(),
    this.amount = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryBudgetLimitsCompanion.insert({
    this.categoryLimitPk = const Value.absent(),
    required String categoryFk,
    required String budgetFk,
    required double amount,
    this.dateTimeModified = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : categoryFk = Value(categoryFk),
        budgetFk = Value(budgetFk),
        amount = Value(amount);
  static Insertable<CategoryBudgetLimit> custom({
    Expression<String>? categoryLimitPk,
    Expression<String>? categoryFk,
    Expression<String>? budgetFk,
    Expression<double>? amount,
    Expression<DateTime>? dateTimeModified,
    Expression<String>? walletFk,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (categoryLimitPk != null) 'category_limit_pk': categoryLimitPk,
      if (categoryFk != null) 'category_fk': categoryFk,
      if (budgetFk != null) 'budget_fk': budgetFk,
      if (amount != null) 'amount': amount,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (walletFk != null) 'wallet_fk': walletFk,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryBudgetLimitsCompanion copyWith(
      {Value<String>? categoryLimitPk,
      Value<String>? categoryFk,
      Value<String>? budgetFk,
      Value<double>? amount,
      Value<DateTime?>? dateTimeModified,
      Value<String>? walletFk,
      Value<int>? rowid}) {
    return CategoryBudgetLimitsCompanion(
      categoryLimitPk: categoryLimitPk ?? this.categoryLimitPk,
      categoryFk: categoryFk ?? this.categoryFk,
      budgetFk: budgetFk ?? this.budgetFk,
      amount: amount ?? this.amount,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      walletFk: walletFk ?? this.walletFk,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (categoryLimitPk.present) {
      map['category_limit_pk'] = Variable<String>(categoryLimitPk.value);
    }
    if (categoryFk.present) {
      map['category_fk'] = Variable<String>(categoryFk.value);
    }
    if (budgetFk.present) {
      map['budget_fk'] = Variable<String>(budgetFk.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (walletFk.present) {
      map['wallet_fk'] = Variable<String>(walletFk.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryBudgetLimitsCompanion(')
          ..write('categoryLimitPk: $categoryLimitPk, ')
          ..write('categoryFk: $categoryFk, ')
          ..write('budgetFk: $budgetFk, ')
          ..write('amount: $amount, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('walletFk: $walletFk, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AssociatedTitlesTable extends AssociatedTitles
    with TableInfo<$AssociatedTitlesTable, TransactionAssociatedTitle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AssociatedTitlesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _associatedTitlePkMeta =
      const VerificationMeta('associatedTitlePk');
  @override
  late final GeneratedColumn<String> associatedTitlePk =
      GeneratedColumn<String>('associated_title_pk', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          clientDefault: () => uuid.v4());
  static const VerificationMeta _categoryFkMeta =
      const VerificationMeta('categoryFk');
  @override
  late final GeneratedColumn<String> categoryFk = GeneratedColumn<String>(
      'category_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES categories (category_pk)'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _dateCreatedMeta =
      const VerificationMeta('dateCreated');
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
      'date_created', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _isExactMatchMeta =
      const VerificationMeta('isExactMatch');
  @override
  late final GeneratedColumn<bool> isExactMatch = GeneratedColumn<bool>(
      'is_exact_match', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_exact_match" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        associatedTitlePk,
        categoryFk,
        title,
        dateCreated,
        dateTimeModified,
        order,
        isExactMatch
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'associated_titles';
  @override
  VerificationContext validateIntegrity(
      Insertable<TransactionAssociatedTitle> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('associated_title_pk')) {
      context.handle(
          _associatedTitlePkMeta,
          associatedTitlePk.isAcceptableOrUnknown(
              data['associated_title_pk']!, _associatedTitlePkMeta));
    }
    if (data.containsKey('category_fk')) {
      context.handle(
          _categoryFkMeta,
          categoryFk.isAcceptableOrUnknown(
              data['category_fk']!, _categoryFkMeta));
    } else if (isInserting) {
      context.missing(_categoryFkMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('date_created')) {
      context.handle(
          _dateCreatedMeta,
          dateCreated.isAcceptableOrUnknown(
              data['date_created']!, _dateCreatedMeta));
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('is_exact_match')) {
      context.handle(
          _isExactMatchMeta,
          isExactMatch.isAcceptableOrUnknown(
              data['is_exact_match']!, _isExactMatchMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {associatedTitlePk};
  @override
  TransactionAssociatedTitle map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionAssociatedTitle(
      associatedTitlePk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}associated_title_pk'])!,
      categoryFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_fk'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      dateCreated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_created'])!,
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      isExactMatch: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_exact_match'])!,
    );
  }

  @override
  $AssociatedTitlesTable createAlias(String alias) {
    return $AssociatedTitlesTable(attachedDatabase, alias);
  }
}

class TransactionAssociatedTitle extends DataClass
    implements Insertable<TransactionAssociatedTitle> {
  final String associatedTitlePk;
  final String categoryFk;
  final String title;
  final DateTime dateCreated;
  final DateTime? dateTimeModified;
  final int order;
  final bool isExactMatch;
  const TransactionAssociatedTitle(
      {required this.associatedTitlePk,
      required this.categoryFk,
      required this.title,
      required this.dateCreated,
      this.dateTimeModified,
      required this.order,
      required this.isExactMatch});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['associated_title_pk'] = Variable<String>(associatedTitlePk);
    map['category_fk'] = Variable<String>(categoryFk);
    map['title'] = Variable<String>(title);
    map['date_created'] = Variable<DateTime>(dateCreated);
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    map['order'] = Variable<int>(order);
    map['is_exact_match'] = Variable<bool>(isExactMatch);
    return map;
  }

  AssociatedTitlesCompanion toCompanion(bool nullToAbsent) {
    return AssociatedTitlesCompanion(
      associatedTitlePk: Value(associatedTitlePk),
      categoryFk: Value(categoryFk),
      title: Value(title),
      dateCreated: Value(dateCreated),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      order: Value(order),
      isExactMatch: Value(isExactMatch),
    );
  }

  factory TransactionAssociatedTitle.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionAssociatedTitle(
      associatedTitlePk: serializer.fromJson<String>(json['associatedTitlePk']),
      categoryFk: serializer.fromJson<String>(json['categoryFk']),
      title: serializer.fromJson<String>(json['title']),
      dateCreated: serializer.fromJson<DateTime>(json['dateCreated']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      order: serializer.fromJson<int>(json['order']),
      isExactMatch: serializer.fromJson<bool>(json['isExactMatch']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'associatedTitlePk': serializer.toJson<String>(associatedTitlePk),
      'categoryFk': serializer.toJson<String>(categoryFk),
      'title': serializer.toJson<String>(title),
      'dateCreated': serializer.toJson<DateTime>(dateCreated),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'order': serializer.toJson<int>(order),
      'isExactMatch': serializer.toJson<bool>(isExactMatch),
    };
  }

  TransactionAssociatedTitle copyWith(
          {String? associatedTitlePk,
          String? categoryFk,
          String? title,
          DateTime? dateCreated,
          Value<DateTime?> dateTimeModified = const Value.absent(),
          int? order,
          bool? isExactMatch}) =>
      TransactionAssociatedTitle(
        associatedTitlePk: associatedTitlePk ?? this.associatedTitlePk,
        categoryFk: categoryFk ?? this.categoryFk,
        title: title ?? this.title,
        dateCreated: dateCreated ?? this.dateCreated,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        order: order ?? this.order,
        isExactMatch: isExactMatch ?? this.isExactMatch,
      );
  @override
  String toString() {
    return (StringBuffer('TransactionAssociatedTitle(')
          ..write('associatedTitlePk: $associatedTitlePk, ')
          ..write('categoryFk: $categoryFk, ')
          ..write('title: $title, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('order: $order, ')
          ..write('isExactMatch: $isExactMatch')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(associatedTitlePk, categoryFk, title,
      dateCreated, dateTimeModified, order, isExactMatch);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionAssociatedTitle &&
          other.associatedTitlePk == this.associatedTitlePk &&
          other.categoryFk == this.categoryFk &&
          other.title == this.title &&
          other.dateCreated == this.dateCreated &&
          other.dateTimeModified == this.dateTimeModified &&
          other.order == this.order &&
          other.isExactMatch == this.isExactMatch);
}

class AssociatedTitlesCompanion
    extends UpdateCompanion<TransactionAssociatedTitle> {
  final Value<String> associatedTitlePk;
  final Value<String> categoryFk;
  final Value<String> title;
  final Value<DateTime> dateCreated;
  final Value<DateTime?> dateTimeModified;
  final Value<int> order;
  final Value<bool> isExactMatch;
  final Value<int> rowid;
  const AssociatedTitlesCompanion({
    this.associatedTitlePk = const Value.absent(),
    this.categoryFk = const Value.absent(),
    this.title = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.order = const Value.absent(),
    this.isExactMatch = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AssociatedTitlesCompanion.insert({
    this.associatedTitlePk = const Value.absent(),
    required String categoryFk,
    required String title,
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    required int order,
    this.isExactMatch = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : categoryFk = Value(categoryFk),
        title = Value(title),
        order = Value(order);
  static Insertable<TransactionAssociatedTitle> custom({
    Expression<String>? associatedTitlePk,
    Expression<String>? categoryFk,
    Expression<String>? title,
    Expression<DateTime>? dateCreated,
    Expression<DateTime>? dateTimeModified,
    Expression<int>? order,
    Expression<bool>? isExactMatch,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (associatedTitlePk != null) 'associated_title_pk': associatedTitlePk,
      if (categoryFk != null) 'category_fk': categoryFk,
      if (title != null) 'title': title,
      if (dateCreated != null) 'date_created': dateCreated,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (order != null) 'order': order,
      if (isExactMatch != null) 'is_exact_match': isExactMatch,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AssociatedTitlesCompanion copyWith(
      {Value<String>? associatedTitlePk,
      Value<String>? categoryFk,
      Value<String>? title,
      Value<DateTime>? dateCreated,
      Value<DateTime?>? dateTimeModified,
      Value<int>? order,
      Value<bool>? isExactMatch,
      Value<int>? rowid}) {
    return AssociatedTitlesCompanion(
      associatedTitlePk: associatedTitlePk ?? this.associatedTitlePk,
      categoryFk: categoryFk ?? this.categoryFk,
      title: title ?? this.title,
      dateCreated: dateCreated ?? this.dateCreated,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      order: order ?? this.order,
      isExactMatch: isExactMatch ?? this.isExactMatch,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (associatedTitlePk.present) {
      map['associated_title_pk'] = Variable<String>(associatedTitlePk.value);
    }
    if (categoryFk.present) {
      map['category_fk'] = Variable<String>(categoryFk.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (isExactMatch.present) {
      map['is_exact_match'] = Variable<bool>(isExactMatch.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AssociatedTitlesCompanion(')
          ..write('associatedTitlePk: $associatedTitlePk, ')
          ..write('categoryFk: $categoryFk, ')
          ..write('title: $title, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('order: $order, ')
          ..write('isExactMatch: $isExactMatch, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _settingsPkMeta =
      const VerificationMeta('settingsPk');
  @override
  late final GeneratedColumn<int> settingsPk = GeneratedColumn<int>(
      'settings_pk', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _settingsJSONMeta =
      const VerificationMeta('settingsJSON');
  @override
  late final GeneratedColumn<String> settingsJSON = GeneratedColumn<String>(
      'settings_j_s_o_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _dateUpdatedMeta =
      const VerificationMeta('dateUpdated');
  @override
  late final GeneratedColumn<DateTime> dateUpdated = GeneratedColumn<DateTime>(
      'date_updated', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  @override
  List<GeneratedColumn> get $columns => [settingsPk, settingsJSON, dateUpdated];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(Insertable<AppSetting> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('settings_pk')) {
      context.handle(
          _settingsPkMeta,
          settingsPk.isAcceptableOrUnknown(
              data['settings_pk']!, _settingsPkMeta));
    }
    if (data.containsKey('settings_j_s_o_n')) {
      context.handle(
          _settingsJSONMeta,
          settingsJSON.isAcceptableOrUnknown(
              data['settings_j_s_o_n']!, _settingsJSONMeta));
    } else if (isInserting) {
      context.missing(_settingsJSONMeta);
    }
    if (data.containsKey('date_updated')) {
      context.handle(
          _dateUpdatedMeta,
          dateUpdated.isAcceptableOrUnknown(
              data['date_updated']!, _dateUpdatedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {settingsPk};
  @override
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
      settingsPk: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}settings_pk'])!,
      settingsJSON: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}settings_j_s_o_n'])!,
      dateUpdated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_updated'])!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final int settingsPk;
  final String settingsJSON;
  final DateTime dateUpdated;
  const AppSetting(
      {required this.settingsPk,
      required this.settingsJSON,
      required this.dateUpdated});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['settings_pk'] = Variable<int>(settingsPk);
    map['settings_j_s_o_n'] = Variable<String>(settingsJSON);
    map['date_updated'] = Variable<DateTime>(dateUpdated);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(
      settingsPk: Value(settingsPk),
      settingsJSON: Value(settingsJSON),
      dateUpdated: Value(dateUpdated),
    );
  }

  factory AppSetting.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
      settingsPk: serializer.fromJson<int>(json['settingsPk']),
      settingsJSON: serializer.fromJson<String>(json['settingsJSON']),
      dateUpdated: serializer.fromJson<DateTime>(json['dateUpdated']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'settingsPk': serializer.toJson<int>(settingsPk),
      'settingsJSON': serializer.toJson<String>(settingsJSON),
      'dateUpdated': serializer.toJson<DateTime>(dateUpdated),
    };
  }

  AppSetting copyWith(
          {int? settingsPk, String? settingsJSON, DateTime? dateUpdated}) =>
      AppSetting(
        settingsPk: settingsPk ?? this.settingsPk,
        settingsJSON: settingsJSON ?? this.settingsJSON,
        dateUpdated: dateUpdated ?? this.dateUpdated,
      );
  @override
  String toString() {
    return (StringBuffer('AppSetting(')
          ..write('settingsPk: $settingsPk, ')
          ..write('settingsJSON: $settingsJSON, ')
          ..write('dateUpdated: $dateUpdated')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(settingsPk, settingsJSON, dateUpdated);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSetting &&
          other.settingsPk == this.settingsPk &&
          other.settingsJSON == this.settingsJSON &&
          other.dateUpdated == this.dateUpdated);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<int> settingsPk;
  final Value<String> settingsJSON;
  final Value<DateTime> dateUpdated;
  const AppSettingsCompanion({
    this.settingsPk = const Value.absent(),
    this.settingsJSON = const Value.absent(),
    this.dateUpdated = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    this.settingsPk = const Value.absent(),
    required String settingsJSON,
    this.dateUpdated = const Value.absent(),
  }) : settingsJSON = Value(settingsJSON);
  static Insertable<AppSetting> custom({
    Expression<int>? settingsPk,
    Expression<String>? settingsJSON,
    Expression<DateTime>? dateUpdated,
  }) {
    return RawValuesInsertable({
      if (settingsPk != null) 'settings_pk': settingsPk,
      if (settingsJSON != null) 'settings_j_s_o_n': settingsJSON,
      if (dateUpdated != null) 'date_updated': dateUpdated,
    });
  }

  AppSettingsCompanion copyWith(
      {Value<int>? settingsPk,
      Value<String>? settingsJSON,
      Value<DateTime>? dateUpdated}) {
    return AppSettingsCompanion(
      settingsPk: settingsPk ?? this.settingsPk,
      settingsJSON: settingsJSON ?? this.settingsJSON,
      dateUpdated: dateUpdated ?? this.dateUpdated,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (settingsPk.present) {
      map['settings_pk'] = Variable<int>(settingsPk.value);
    }
    if (settingsJSON.present) {
      map['settings_j_s_o_n'] = Variable<String>(settingsJSON.value);
    }
    if (dateUpdated.present) {
      map['date_updated'] = Variable<DateTime>(dateUpdated.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('settingsPk: $settingsPk, ')
          ..write('settingsJSON: $settingsJSON, ')
          ..write('dateUpdated: $dateUpdated')
          ..write(')'))
        .toString();
  }
}

class $ScannerTemplatesTable extends ScannerTemplates
    with TableInfo<$ScannerTemplatesTable, ScannerTemplate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScannerTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scannerTemplatePkMeta =
      const VerificationMeta('scannerTemplatePk');
  @override
  late final GeneratedColumn<String> scannerTemplatePk =
      GeneratedColumn<String>('scanner_template_pk', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          clientDefault: () => uuid.v4());
  static const VerificationMeta _dateCreatedMeta =
      const VerificationMeta('dateCreated');
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
      'date_created', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      clientDefault: () => new DateTime.now());
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, true,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  static const VerificationMeta _templateNameMeta =
      const VerificationMeta('templateName');
  @override
  late final GeneratedColumn<String> templateName = GeneratedColumn<String>(
      'template_name', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _containsMeta =
      const VerificationMeta('contains');
  @override
  late final GeneratedColumn<String> contains = GeneratedColumn<String>(
      'contains', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _titleTransactionBeforeMeta =
      const VerificationMeta('titleTransactionBefore');
  @override
  late final GeneratedColumn<String> titleTransactionBefore =
      GeneratedColumn<String>('title_transaction_before', aliasedName, false,
          additionalChecks: GeneratedColumn.checkTextLength(),
          type: DriftSqlType.string,
          requiredDuringInsert: true);
  static const VerificationMeta _titleTransactionAfterMeta =
      const VerificationMeta('titleTransactionAfter');
  @override
  late final GeneratedColumn<String> titleTransactionAfter =
      GeneratedColumn<String>('title_transaction_after', aliasedName, false,
          additionalChecks: GeneratedColumn.checkTextLength(),
          type: DriftSqlType.string,
          requiredDuringInsert: true);
  static const VerificationMeta _amountTransactionBeforeMeta =
      const VerificationMeta('amountTransactionBefore');
  @override
  late final GeneratedColumn<String> amountTransactionBefore =
      GeneratedColumn<String>('amount_transaction_before', aliasedName, false,
          additionalChecks: GeneratedColumn.checkTextLength(),
          type: DriftSqlType.string,
          requiredDuringInsert: true);
  static const VerificationMeta _amountTransactionAfterMeta =
      const VerificationMeta('amountTransactionAfter');
  @override
  late final GeneratedColumn<String> amountTransactionAfter =
      GeneratedColumn<String>('amount_transaction_after', aliasedName, false,
          additionalChecks: GeneratedColumn.checkTextLength(),
          type: DriftSqlType.string,
          requiredDuringInsert: true);
  static const VerificationMeta _defaultCategoryFkMeta =
      const VerificationMeta('defaultCategoryFk');
  @override
  late final GeneratedColumn<String> defaultCategoryFk =
      GeneratedColumn<String>('default_category_fk', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: true,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'REFERENCES categories (category_pk)'));
  static const VerificationMeta _walletFkMeta =
      const VerificationMeta('walletFk');
  @override
  late final GeneratedColumn<String> walletFk = GeneratedColumn<String>(
      'wallet_fk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES wallets (wallet_pk)'),
      defaultValue: const Constant("0"));
  static const VerificationMeta _ignoreMeta = const VerificationMeta('ignore');
  @override
  late final GeneratedColumn<bool> ignore = GeneratedColumn<bool>(
      'ignore', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("ignore" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        scannerTemplatePk,
        dateCreated,
        dateTimeModified,
        templateName,
        contains,
        titleTransactionBefore,
        titleTransactionAfter,
        amountTransactionBefore,
        amountTransactionAfter,
        defaultCategoryFk,
        walletFk,
        ignore
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scanner_templates';
  @override
  VerificationContext validateIntegrity(Insertable<ScannerTemplate> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('scanner_template_pk')) {
      context.handle(
          _scannerTemplatePkMeta,
          scannerTemplatePk.isAcceptableOrUnknown(
              data['scanner_template_pk']!, _scannerTemplatePkMeta));
    }
    if (data.containsKey('date_created')) {
      context.handle(
          _dateCreatedMeta,
          dateCreated.isAcceptableOrUnknown(
              data['date_created']!, _dateCreatedMeta));
    }
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    if (data.containsKey('template_name')) {
      context.handle(
          _templateNameMeta,
          templateName.isAcceptableOrUnknown(
              data['template_name']!, _templateNameMeta));
    } else if (isInserting) {
      context.missing(_templateNameMeta);
    }
    if (data.containsKey('contains')) {
      context.handle(_containsMeta,
          contains.isAcceptableOrUnknown(data['contains']!, _containsMeta));
    } else if (isInserting) {
      context.missing(_containsMeta);
    }
    if (data.containsKey('title_transaction_before')) {
      context.handle(
          _titleTransactionBeforeMeta,
          titleTransactionBefore.isAcceptableOrUnknown(
              data['title_transaction_before']!, _titleTransactionBeforeMeta));
    } else if (isInserting) {
      context.missing(_titleTransactionBeforeMeta);
    }
    if (data.containsKey('title_transaction_after')) {
      context.handle(
          _titleTransactionAfterMeta,
          titleTransactionAfter.isAcceptableOrUnknown(
              data['title_transaction_after']!, _titleTransactionAfterMeta));
    } else if (isInserting) {
      context.missing(_titleTransactionAfterMeta);
    }
    if (data.containsKey('amount_transaction_before')) {
      context.handle(
          _amountTransactionBeforeMeta,
          amountTransactionBefore.isAcceptableOrUnknown(
              data['amount_transaction_before']!,
              _amountTransactionBeforeMeta));
    } else if (isInserting) {
      context.missing(_amountTransactionBeforeMeta);
    }
    if (data.containsKey('amount_transaction_after')) {
      context.handle(
          _amountTransactionAfterMeta,
          amountTransactionAfter.isAcceptableOrUnknown(
              data['amount_transaction_after']!, _amountTransactionAfterMeta));
    } else if (isInserting) {
      context.missing(_amountTransactionAfterMeta);
    }
    if (data.containsKey('default_category_fk')) {
      context.handle(
          _defaultCategoryFkMeta,
          defaultCategoryFk.isAcceptableOrUnknown(
              data['default_category_fk']!, _defaultCategoryFkMeta));
    } else if (isInserting) {
      context.missing(_defaultCategoryFkMeta);
    }
    if (data.containsKey('wallet_fk')) {
      context.handle(_walletFkMeta,
          walletFk.isAcceptableOrUnknown(data['wallet_fk']!, _walletFkMeta));
    }
    if (data.containsKey('ignore')) {
      context.handle(_ignoreMeta,
          ignore.isAcceptableOrUnknown(data['ignore']!, _ignoreMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scannerTemplatePk};
  @override
  ScannerTemplate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScannerTemplate(
      scannerTemplatePk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}scanner_template_pk'])!,
      dateCreated: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date_created'])!,
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified']),
      templateName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}template_name'])!,
      contains: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}contains'])!,
      titleTransactionBefore: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}title_transaction_before'])!,
      titleTransactionAfter: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}title_transaction_after'])!,
      amountTransactionBefore: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}amount_transaction_before'])!,
      amountTransactionAfter: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}amount_transaction_after'])!,
      defaultCategoryFk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}default_category_fk'])!,
      walletFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_fk'])!,
      ignore: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}ignore'])!,
    );
  }

  @override
  $ScannerTemplatesTable createAlias(String alias) {
    return $ScannerTemplatesTable(attachedDatabase, alias);
  }
}

class ScannerTemplate extends DataClass implements Insertable<ScannerTemplate> {
  final String scannerTemplatePk;
  final DateTime dateCreated;
  final DateTime? dateTimeModified;
  final String templateName;
  final String contains;
  final String titleTransactionBefore;
  final String titleTransactionAfter;
  final String amountTransactionBefore;
  final String amountTransactionAfter;
  final String defaultCategoryFk;
  final String walletFk;
  final bool ignore;
  const ScannerTemplate(
      {required this.scannerTemplatePk,
      required this.dateCreated,
      this.dateTimeModified,
      required this.templateName,
      required this.contains,
      required this.titleTransactionBefore,
      required this.titleTransactionAfter,
      required this.amountTransactionBefore,
      required this.amountTransactionAfter,
      required this.defaultCategoryFk,
      required this.walletFk,
      required this.ignore});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['scanner_template_pk'] = Variable<String>(scannerTemplatePk);
    map['date_created'] = Variable<DateTime>(dateCreated);
    if (!nullToAbsent || dateTimeModified != null) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    }
    map['template_name'] = Variable<String>(templateName);
    map['contains'] = Variable<String>(contains);
    map['title_transaction_before'] = Variable<String>(titleTransactionBefore);
    map['title_transaction_after'] = Variable<String>(titleTransactionAfter);
    map['amount_transaction_before'] =
        Variable<String>(amountTransactionBefore);
    map['amount_transaction_after'] = Variable<String>(amountTransactionAfter);
    map['default_category_fk'] = Variable<String>(defaultCategoryFk);
    map['wallet_fk'] = Variable<String>(walletFk);
    map['ignore'] = Variable<bool>(ignore);
    return map;
  }

  ScannerTemplatesCompanion toCompanion(bool nullToAbsent) {
    return ScannerTemplatesCompanion(
      scannerTemplatePk: Value(scannerTemplatePk),
      dateCreated: Value(dateCreated),
      dateTimeModified: dateTimeModified == null && nullToAbsent
          ? const Value.absent()
          : Value(dateTimeModified),
      templateName: Value(templateName),
      contains: Value(contains),
      titleTransactionBefore: Value(titleTransactionBefore),
      titleTransactionAfter: Value(titleTransactionAfter),
      amountTransactionBefore: Value(amountTransactionBefore),
      amountTransactionAfter: Value(amountTransactionAfter),
      defaultCategoryFk: Value(defaultCategoryFk),
      walletFk: Value(walletFk),
      ignore: Value(ignore),
    );
  }

  factory ScannerTemplate.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScannerTemplate(
      scannerTemplatePk: serializer.fromJson<String>(json['scannerTemplatePk']),
      dateCreated: serializer.fromJson<DateTime>(json['dateCreated']),
      dateTimeModified:
          serializer.fromJson<DateTime?>(json['dateTimeModified']),
      templateName: serializer.fromJson<String>(json['templateName']),
      contains: serializer.fromJson<String>(json['contains']),
      titleTransactionBefore:
          serializer.fromJson<String>(json['titleTransactionBefore']),
      titleTransactionAfter:
          serializer.fromJson<String>(json['titleTransactionAfter']),
      amountTransactionBefore:
          serializer.fromJson<String>(json['amountTransactionBefore']),
      amountTransactionAfter:
          serializer.fromJson<String>(json['amountTransactionAfter']),
      defaultCategoryFk: serializer.fromJson<String>(json['defaultCategoryFk']),
      walletFk: serializer.fromJson<String>(json['walletFk']),
      ignore: serializer.fromJson<bool>(json['ignore']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scannerTemplatePk': serializer.toJson<String>(scannerTemplatePk),
      'dateCreated': serializer.toJson<DateTime>(dateCreated),
      'dateTimeModified': serializer.toJson<DateTime?>(dateTimeModified),
      'templateName': serializer.toJson<String>(templateName),
      'contains': serializer.toJson<String>(contains),
      'titleTransactionBefore':
          serializer.toJson<String>(titleTransactionBefore),
      'titleTransactionAfter': serializer.toJson<String>(titleTransactionAfter),
      'amountTransactionBefore':
          serializer.toJson<String>(amountTransactionBefore),
      'amountTransactionAfter':
          serializer.toJson<String>(amountTransactionAfter),
      'defaultCategoryFk': serializer.toJson<String>(defaultCategoryFk),
      'walletFk': serializer.toJson<String>(walletFk),
      'ignore': serializer.toJson<bool>(ignore),
    };
  }

  ScannerTemplate copyWith(
          {String? scannerTemplatePk,
          DateTime? dateCreated,
          Value<DateTime?> dateTimeModified = const Value.absent(),
          String? templateName,
          String? contains,
          String? titleTransactionBefore,
          String? titleTransactionAfter,
          String? amountTransactionBefore,
          String? amountTransactionAfter,
          String? defaultCategoryFk,
          String? walletFk,
          bool? ignore}) =>
      ScannerTemplate(
        scannerTemplatePk: scannerTemplatePk ?? this.scannerTemplatePk,
        dateCreated: dateCreated ?? this.dateCreated,
        dateTimeModified: dateTimeModified.present
            ? dateTimeModified.value
            : this.dateTimeModified,
        templateName: templateName ?? this.templateName,
        contains: contains ?? this.contains,
        titleTransactionBefore:
            titleTransactionBefore ?? this.titleTransactionBefore,
        titleTransactionAfter:
            titleTransactionAfter ?? this.titleTransactionAfter,
        amountTransactionBefore:
            amountTransactionBefore ?? this.amountTransactionBefore,
        amountTransactionAfter:
            amountTransactionAfter ?? this.amountTransactionAfter,
        defaultCategoryFk: defaultCategoryFk ?? this.defaultCategoryFk,
        walletFk: walletFk ?? this.walletFk,
        ignore: ignore ?? this.ignore,
      );
  @override
  String toString() {
    return (StringBuffer('ScannerTemplate(')
          ..write('scannerTemplatePk: $scannerTemplatePk, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('templateName: $templateName, ')
          ..write('contains: $contains, ')
          ..write('titleTransactionBefore: $titleTransactionBefore, ')
          ..write('titleTransactionAfter: $titleTransactionAfter, ')
          ..write('amountTransactionBefore: $amountTransactionBefore, ')
          ..write('amountTransactionAfter: $amountTransactionAfter, ')
          ..write('defaultCategoryFk: $defaultCategoryFk, ')
          ..write('walletFk: $walletFk, ')
          ..write('ignore: $ignore')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      scannerTemplatePk,
      dateCreated,
      dateTimeModified,
      templateName,
      contains,
      titleTransactionBefore,
      titleTransactionAfter,
      amountTransactionBefore,
      amountTransactionAfter,
      defaultCategoryFk,
      walletFk,
      ignore);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScannerTemplate &&
          other.scannerTemplatePk == this.scannerTemplatePk &&
          other.dateCreated == this.dateCreated &&
          other.dateTimeModified == this.dateTimeModified &&
          other.templateName == this.templateName &&
          other.contains == this.contains &&
          other.titleTransactionBefore == this.titleTransactionBefore &&
          other.titleTransactionAfter == this.titleTransactionAfter &&
          other.amountTransactionBefore == this.amountTransactionBefore &&
          other.amountTransactionAfter == this.amountTransactionAfter &&
          other.defaultCategoryFk == this.defaultCategoryFk &&
          other.walletFk == this.walletFk &&
          other.ignore == this.ignore);
}

class ScannerTemplatesCompanion extends UpdateCompanion<ScannerTemplate> {
  final Value<String> scannerTemplatePk;
  final Value<DateTime> dateCreated;
  final Value<DateTime?> dateTimeModified;
  final Value<String> templateName;
  final Value<String> contains;
  final Value<String> titleTransactionBefore;
  final Value<String> titleTransactionAfter;
  final Value<String> amountTransactionBefore;
  final Value<String> amountTransactionAfter;
  final Value<String> defaultCategoryFk;
  final Value<String> walletFk;
  final Value<bool> ignore;
  final Value<int> rowid;
  const ScannerTemplatesCompanion({
    this.scannerTemplatePk = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.templateName = const Value.absent(),
    this.contains = const Value.absent(),
    this.titleTransactionBefore = const Value.absent(),
    this.titleTransactionAfter = const Value.absent(),
    this.amountTransactionBefore = const Value.absent(),
    this.amountTransactionAfter = const Value.absent(),
    this.defaultCategoryFk = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.ignore = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScannerTemplatesCompanion.insert({
    this.scannerTemplatePk = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    required String templateName,
    required String contains,
    required String titleTransactionBefore,
    required String titleTransactionAfter,
    required String amountTransactionBefore,
    required String amountTransactionAfter,
    required String defaultCategoryFk,
    this.walletFk = const Value.absent(),
    this.ignore = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : templateName = Value(templateName),
        contains = Value(contains),
        titleTransactionBefore = Value(titleTransactionBefore),
        titleTransactionAfter = Value(titleTransactionAfter),
        amountTransactionBefore = Value(amountTransactionBefore),
        amountTransactionAfter = Value(amountTransactionAfter),
        defaultCategoryFk = Value(defaultCategoryFk);
  static Insertable<ScannerTemplate> custom({
    Expression<String>? scannerTemplatePk,
    Expression<DateTime>? dateCreated,
    Expression<DateTime>? dateTimeModified,
    Expression<String>? templateName,
    Expression<String>? contains,
    Expression<String>? titleTransactionBefore,
    Expression<String>? titleTransactionAfter,
    Expression<String>? amountTransactionBefore,
    Expression<String>? amountTransactionAfter,
    Expression<String>? defaultCategoryFk,
    Expression<String>? walletFk,
    Expression<bool>? ignore,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scannerTemplatePk != null) 'scanner_template_pk': scannerTemplatePk,
      if (dateCreated != null) 'date_created': dateCreated,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (templateName != null) 'template_name': templateName,
      if (contains != null) 'contains': contains,
      if (titleTransactionBefore != null)
        'title_transaction_before': titleTransactionBefore,
      if (titleTransactionAfter != null)
        'title_transaction_after': titleTransactionAfter,
      if (amountTransactionBefore != null)
        'amount_transaction_before': amountTransactionBefore,
      if (amountTransactionAfter != null)
        'amount_transaction_after': amountTransactionAfter,
      if (defaultCategoryFk != null) 'default_category_fk': defaultCategoryFk,
      if (walletFk != null) 'wallet_fk': walletFk,
      if (ignore != null) 'ignore': ignore,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScannerTemplatesCompanion copyWith(
      {Value<String>? scannerTemplatePk,
      Value<DateTime>? dateCreated,
      Value<DateTime?>? dateTimeModified,
      Value<String>? templateName,
      Value<String>? contains,
      Value<String>? titleTransactionBefore,
      Value<String>? titleTransactionAfter,
      Value<String>? amountTransactionBefore,
      Value<String>? amountTransactionAfter,
      Value<String>? defaultCategoryFk,
      Value<String>? walletFk,
      Value<bool>? ignore,
      Value<int>? rowid}) {
    return ScannerTemplatesCompanion(
      scannerTemplatePk: scannerTemplatePk ?? this.scannerTemplatePk,
      dateCreated: dateCreated ?? this.dateCreated,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      templateName: templateName ?? this.templateName,
      contains: contains ?? this.contains,
      titleTransactionBefore:
          titleTransactionBefore ?? this.titleTransactionBefore,
      titleTransactionAfter:
          titleTransactionAfter ?? this.titleTransactionAfter,
      amountTransactionBefore:
          amountTransactionBefore ?? this.amountTransactionBefore,
      amountTransactionAfter:
          amountTransactionAfter ?? this.amountTransactionAfter,
      defaultCategoryFk: defaultCategoryFk ?? this.defaultCategoryFk,
      walletFk: walletFk ?? this.walletFk,
      ignore: ignore ?? this.ignore,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scannerTemplatePk.present) {
      map['scanner_template_pk'] = Variable<String>(scannerTemplatePk.value);
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (templateName.present) {
      map['template_name'] = Variable<String>(templateName.value);
    }
    if (contains.present) {
      map['contains'] = Variable<String>(contains.value);
    }
    if (titleTransactionBefore.present) {
      map['title_transaction_before'] =
          Variable<String>(titleTransactionBefore.value);
    }
    if (titleTransactionAfter.present) {
      map['title_transaction_after'] =
          Variable<String>(titleTransactionAfter.value);
    }
    if (amountTransactionBefore.present) {
      map['amount_transaction_before'] =
          Variable<String>(amountTransactionBefore.value);
    }
    if (amountTransactionAfter.present) {
      map['amount_transaction_after'] =
          Variable<String>(amountTransactionAfter.value);
    }
    if (defaultCategoryFk.present) {
      map['default_category_fk'] = Variable<String>(defaultCategoryFk.value);
    }
    if (walletFk.present) {
      map['wallet_fk'] = Variable<String>(walletFk.value);
    }
    if (ignore.present) {
      map['ignore'] = Variable<bool>(ignore.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScannerTemplatesCompanion(')
          ..write('scannerTemplatePk: $scannerTemplatePk, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('templateName: $templateName, ')
          ..write('contains: $contains, ')
          ..write('titleTransactionBefore: $titleTransactionBefore, ')
          ..write('titleTransactionAfter: $titleTransactionAfter, ')
          ..write('amountTransactionBefore: $amountTransactionBefore, ')
          ..write('amountTransactionAfter: $amountTransactionAfter, ')
          ..write('defaultCategoryFk: $defaultCategoryFk, ')
          ..write('walletFk: $walletFk, ')
          ..write('ignore: $ignore, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DeleteLogsTable extends DeleteLogs
    with TableInfo<$DeleteLogsTable, DeleteLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DeleteLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deleteLogPkMeta =
      const VerificationMeta('deleteLogPk');
  @override
  late final GeneratedColumn<String> deleteLogPk = GeneratedColumn<String>(
      'delete_log_pk', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      clientDefault: () => uuid.v4());
  static const VerificationMeta _entryPkMeta =
      const VerificationMeta('entryPk');
  @override
  late final GeneratedColumn<String> entryPk = GeneratedColumn<String>(
      'entry_pk', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumnWithTypeConverter<DeleteLogType, int> type =
      GeneratedColumn<int>('type', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DeleteLogType>($DeleteLogsTable.$convertertype);
  static const VerificationMeta _dateTimeModifiedMeta =
      const VerificationMeta('dateTimeModified');
  @override
  late final GeneratedColumn<DateTime> dateTimeModified =
      GeneratedColumn<DateTime>('date_time_modified', aliasedName, false,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: Constant(DateTime.now()));
  @override
  List<GeneratedColumn> get $columns =>
      [deleteLogPk, entryPk, type, dateTimeModified];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'delete_logs';
  @override
  VerificationContext validateIntegrity(Insertable<DeleteLog> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('delete_log_pk')) {
      context.handle(
          _deleteLogPkMeta,
          deleteLogPk.isAcceptableOrUnknown(
              data['delete_log_pk']!, _deleteLogPkMeta));
    }
    if (data.containsKey('entry_pk')) {
      context.handle(_entryPkMeta,
          entryPk.isAcceptableOrUnknown(data['entry_pk']!, _entryPkMeta));
    } else if (isInserting) {
      context.missing(_entryPkMeta);
    }
    context.handle(_typeMeta, const VerificationResult.success());
    if (data.containsKey('date_time_modified')) {
      context.handle(
          _dateTimeModifiedMeta,
          dateTimeModified.isAcceptableOrUnknown(
              data['date_time_modified']!, _dateTimeModifiedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {deleteLogPk};
  @override
  DeleteLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeleteLog(
      deleteLogPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}delete_log_pk'])!,
      entryPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entry_pk'])!,
      type: $DeleteLogsTable.$convertertype.fromSql(attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}type'])!),
      dateTimeModified: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}date_time_modified'])!,
    );
  }

  @override
  $DeleteLogsTable createAlias(String alias) {
    return $DeleteLogsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<DeleteLogType, int, int> $convertertype =
      const EnumIndexConverter<DeleteLogType>(DeleteLogType.values);
}

class DeleteLog extends DataClass implements Insertable<DeleteLog> {
  final String deleteLogPk;
  final String entryPk;
  final DeleteLogType type;
  final DateTime dateTimeModified;
  const DeleteLog(
      {required this.deleteLogPk,
      required this.entryPk,
      required this.type,
      required this.dateTimeModified});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['delete_log_pk'] = Variable<String>(deleteLogPk);
    map['entry_pk'] = Variable<String>(entryPk);
    {
      map['type'] = Variable<int>($DeleteLogsTable.$convertertype.toSql(type));
    }
    map['date_time_modified'] = Variable<DateTime>(dateTimeModified);
    return map;
  }

  DeleteLogsCompanion toCompanion(bool nullToAbsent) {
    return DeleteLogsCompanion(
      deleteLogPk: Value(deleteLogPk),
      entryPk: Value(entryPk),
      type: Value(type),
      dateTimeModified: Value(dateTimeModified),
    );
  }

  factory DeleteLog.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeleteLog(
      deleteLogPk: serializer.fromJson<String>(json['deleteLogPk']),
      entryPk: serializer.fromJson<String>(json['entryPk']),
      type: $DeleteLogsTable.$convertertype
          .fromJson(serializer.fromJson<int>(json['type'])),
      dateTimeModified: serializer.fromJson<DateTime>(json['dateTimeModified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'deleteLogPk': serializer.toJson<String>(deleteLogPk),
      'entryPk': serializer.toJson<String>(entryPk),
      'type':
          serializer.toJson<int>($DeleteLogsTable.$convertertype.toJson(type)),
      'dateTimeModified': serializer.toJson<DateTime>(dateTimeModified),
    };
  }

  DeleteLog copyWith(
          {String? deleteLogPk,
          String? entryPk,
          DeleteLogType? type,
          DateTime? dateTimeModified}) =>
      DeleteLog(
        deleteLogPk: deleteLogPk ?? this.deleteLogPk,
        entryPk: entryPk ?? this.entryPk,
        type: type ?? this.type,
        dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      );
  @override
  String toString() {
    return (StringBuffer('DeleteLog(')
          ..write('deleteLogPk: $deleteLogPk, ')
          ..write('entryPk: $entryPk, ')
          ..write('type: $type, ')
          ..write('dateTimeModified: $dateTimeModified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(deleteLogPk, entryPk, type, dateTimeModified);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeleteLog &&
          other.deleteLogPk == this.deleteLogPk &&
          other.entryPk == this.entryPk &&
          other.type == this.type &&
          other.dateTimeModified == this.dateTimeModified);
}

class DeleteLogsCompanion extends UpdateCompanion<DeleteLog> {
  final Value<String> deleteLogPk;
  final Value<String> entryPk;
  final Value<DeleteLogType> type;
  final Value<DateTime> dateTimeModified;
  final Value<int> rowid;
  const DeleteLogsCompanion({
    this.deleteLogPk = const Value.absent(),
    this.entryPk = const Value.absent(),
    this.type = const Value.absent(),
    this.dateTimeModified = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DeleteLogsCompanion.insert({
    this.deleteLogPk = const Value.absent(),
    required String entryPk,
    required DeleteLogType type,
    this.dateTimeModified = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : entryPk = Value(entryPk),
        type = Value(type);
  static Insertable<DeleteLog> custom({
    Expression<String>? deleteLogPk,
    Expression<String>? entryPk,
    Expression<int>? type,
    Expression<DateTime>? dateTimeModified,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (deleteLogPk != null) 'delete_log_pk': deleteLogPk,
      if (entryPk != null) 'entry_pk': entryPk,
      if (type != null) 'type': type,
      if (dateTimeModified != null) 'date_time_modified': dateTimeModified,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DeleteLogsCompanion copyWith(
      {Value<String>? deleteLogPk,
      Value<String>? entryPk,
      Value<DeleteLogType>? type,
      Value<DateTime>? dateTimeModified,
      Value<int>? rowid}) {
    return DeleteLogsCompanion(
      deleteLogPk: deleteLogPk ?? this.deleteLogPk,
      entryPk: entryPk ?? this.entryPk,
      type: type ?? this.type,
      dateTimeModified: dateTimeModified ?? this.dateTimeModified,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (deleteLogPk.present) {
      map['delete_log_pk'] = Variable<String>(deleteLogPk.value);
    }
    if (entryPk.present) {
      map['entry_pk'] = Variable<String>(entryPk.value);
    }
    if (type.present) {
      map['type'] =
          Variable<int>($DeleteLogsTable.$convertertype.toSql(type.value));
    }
    if (dateTimeModified.present) {
      map['date_time_modified'] = Variable<DateTime>(dateTimeModified.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DeleteLogsCompanion(')
          ..write('deleteLogPk: $deleteLogPk, ')
          ..write('entryPk: $entryPk, ')
          ..write('type: $type, ')
          ..write('dateTimeModified: $dateTimeModified, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingTransactionsTable extends PendingTransactions
    with TableInfo<$PendingTransactionsTable, PendingTransactionEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingTransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _rawAppPkgMeta =
      const VerificationMeta('rawAppPkg');
  @override
  late final GeneratedColumn<String> rawAppPkg = GeneratedColumn<String>(
      'raw_app_pkg', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _merchantOrTitleMeta =
      const VerificationMeta('merchantOrTitle');
  @override
  late final GeneratedColumn<String> merchantOrTitle = GeneratedColumn<String>(
      'merchant_or_title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _amountMinorMeta =
      const VerificationMeta('amountMinor');
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
      'amount_minor', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _directionMeta =
      const VerificationMeta('direction');
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
      'direction', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _pairedPendingIdMeta =
      const VerificationMeta('pairedPendingId');
  @override
  late final GeneratedColumn<String> pairedPendingId = GeneratedColumn<String>(
      'paired_pending_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _suggestedWalletIdMeta =
      const VerificationMeta('suggestedWalletId');
  @override
  late final GeneratedColumn<String> suggestedWalletId =
      GeneratedColumn<String>('suggested_wallet_id', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _suggestedCategoryIdMeta =
      const VerificationMeta('suggestedCategoryId');
  @override
  late final GeneratedColumn<String> suggestedCategoryId =
      GeneratedColumn<String>('suggested_category_id', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _confidenceMeta =
      const VerificationMeta('confidence');
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
      'confidence', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.0));
  static const VerificationMeta _dedupeHashMeta =
      const VerificationMeta('dedupeHash');
  @override
  late final GeneratedColumn<String> dedupeHash = GeneratedColumn<String>(
      'dedupe_hash', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _occurredAtMeta =
      const VerificationMeta('occurredAt');
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
      'occurred_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _sanitizedSnippetMeta =
      const VerificationMeta('sanitizedSnippet');
  @override
  late final GeneratedColumn<String> sanitizedSnippet = GeneratedColumn<String>(
      'sanitized_snippet', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        source,
        rawAppPkg,
        merchantOrTitle,
        amountMinor,
        direction,
        pairedPendingId,
        suggestedWalletId,
        suggestedCategoryId,
        confidence,
        dedupeHash,
        status,
        occurredAt,
        createdAt,
        sanitizedSnippet
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_transactions';
  @override
  VerificationContext validateIntegrity(
      Insertable<PendingTransactionEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('raw_app_pkg')) {
      context.handle(
          _rawAppPkgMeta,
          rawAppPkg.isAcceptableOrUnknown(
              data['raw_app_pkg']!, _rawAppPkgMeta));
    }
    if (data.containsKey('merchant_or_title')) {
      context.handle(
          _merchantOrTitleMeta,
          merchantOrTitle.isAcceptableOrUnknown(
              data['merchant_or_title']!, _merchantOrTitleMeta));
    } else if (isInserting) {
      context.missing(_merchantOrTitleMeta);
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
          _amountMinorMeta,
          amountMinor.isAcceptableOrUnknown(
              data['amount_minor']!, _amountMinorMeta));
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(_directionMeta,
          direction.isAcceptableOrUnknown(data['direction']!, _directionMeta));
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('paired_pending_id')) {
      context.handle(
          _pairedPendingIdMeta,
          pairedPendingId.isAcceptableOrUnknown(
              data['paired_pending_id']!, _pairedPendingIdMeta));
    }
    if (data.containsKey('suggested_wallet_id')) {
      context.handle(
          _suggestedWalletIdMeta,
          suggestedWalletId.isAcceptableOrUnknown(
              data['suggested_wallet_id']!, _suggestedWalletIdMeta));
    }
    if (data.containsKey('suggested_category_id')) {
      context.handle(
          _suggestedCategoryIdMeta,
          suggestedCategoryId.isAcceptableOrUnknown(
              data['suggested_category_id']!, _suggestedCategoryIdMeta));
    }
    if (data.containsKey('confidence')) {
      context.handle(
          _confidenceMeta,
          confidence.isAcceptableOrUnknown(
              data['confidence']!, _confidenceMeta));
    }
    if (data.containsKey('dedupe_hash')) {
      context.handle(
          _dedupeHashMeta,
          dedupeHash.isAcceptableOrUnknown(
              data['dedupe_hash']!, _dedupeHashMeta));
    } else if (isInserting) {
      context.missing(_dedupeHashMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
          _occurredAtMeta,
          occurredAt.isAcceptableOrUnknown(
              data['occurred_at']!, _occurredAtMeta));
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('sanitized_snippet')) {
      context.handle(
          _sanitizedSnippetMeta,
          sanitizedSnippet.isAcceptableOrUnknown(
              data['sanitized_snippet']!, _sanitizedSnippetMeta));
    } else if (isInserting) {
      context.missing(_sanitizedSnippetMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PendingTransactionEntry map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingTransactionEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      rawAppPkg: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}raw_app_pkg']),
      merchantOrTitle: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}merchant_or_title'])!,
      amountMinor: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}amount_minor'])!,
      direction: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}direction'])!,
      pairedPendingId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}paired_pending_id']),
      suggestedWalletId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}suggested_wallet_id']),
      suggestedCategoryId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}suggested_category_id']),
      confidence: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}confidence'])!,
      dedupeHash: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}dedupe_hash'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      occurredAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}occurred_at'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      sanitizedSnippet: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}sanitized_snippet'])!,
    );
  }

  @override
  $PendingTransactionsTable createAlias(String alias) {
    return $PendingTransactionsTable(attachedDatabase, alias);
  }
}

class PendingTransactionEntry extends DataClass
    implements Insertable<PendingTransactionEntry> {
  final String id;
  final String source;
  final String? rawAppPkg;
  final String merchantOrTitle;
  final int amountMinor;
  final String direction;
  final String? pairedPendingId;
  final String? suggestedWalletId;
  final String? suggestedCategoryId;
  final double confidence;
  final String dedupeHash;
  final String status;
  final DateTime occurredAt;
  final DateTime createdAt;
  final String sanitizedSnippet;
  const PendingTransactionEntry(
      {required this.id,
      required this.source,
      this.rawAppPkg,
      required this.merchantOrTitle,
      required this.amountMinor,
      required this.direction,
      this.pairedPendingId,
      this.suggestedWalletId,
      this.suggestedCategoryId,
      required this.confidence,
      required this.dedupeHash,
      required this.status,
      required this.occurredAt,
      required this.createdAt,
      required this.sanitizedSnippet});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || rawAppPkg != null) {
      map['raw_app_pkg'] = Variable<String>(rawAppPkg);
    }
    map['merchant_or_title'] = Variable<String>(merchantOrTitle);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['direction'] = Variable<String>(direction);
    if (!nullToAbsent || pairedPendingId != null) {
      map['paired_pending_id'] = Variable<String>(pairedPendingId);
    }
    if (!nullToAbsent || suggestedWalletId != null) {
      map['suggested_wallet_id'] = Variable<String>(suggestedWalletId);
    }
    if (!nullToAbsent || suggestedCategoryId != null) {
      map['suggested_category_id'] = Variable<String>(suggestedCategoryId);
    }
    map['confidence'] = Variable<double>(confidence);
    map['dedupe_hash'] = Variable<String>(dedupeHash);
    map['status'] = Variable<String>(status);
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['sanitized_snippet'] = Variable<String>(sanitizedSnippet);
    return map;
  }

  PendingTransactionsCompanion toCompanion(bool nullToAbsent) {
    return PendingTransactionsCompanion(
      id: Value(id),
      source: Value(source),
      rawAppPkg: rawAppPkg == null && nullToAbsent
          ? const Value.absent()
          : Value(rawAppPkg),
      merchantOrTitle: Value(merchantOrTitle),
      amountMinor: Value(amountMinor),
      direction: Value(direction),
      pairedPendingId: pairedPendingId == null && nullToAbsent
          ? const Value.absent()
          : Value(pairedPendingId),
      suggestedWalletId: suggestedWalletId == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedWalletId),
      suggestedCategoryId: suggestedCategoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedCategoryId),
      confidence: Value(confidence),
      dedupeHash: Value(dedupeHash),
      status: Value(status),
      occurredAt: Value(occurredAt),
      createdAt: Value(createdAt),
      sanitizedSnippet: Value(sanitizedSnippet),
    );
  }

  factory PendingTransactionEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingTransactionEntry(
      id: serializer.fromJson<String>(json['id']),
      source: serializer.fromJson<String>(json['source']),
      rawAppPkg: serializer.fromJson<String?>(json['rawAppPkg']),
      merchantOrTitle: serializer.fromJson<String>(json['merchantOrTitle']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      direction: serializer.fromJson<String>(json['direction']),
      pairedPendingId: serializer.fromJson<String?>(json['pairedPendingId']),
      suggestedWalletId:
          serializer.fromJson<String?>(json['suggestedWalletId']),
      suggestedCategoryId:
          serializer.fromJson<String?>(json['suggestedCategoryId']),
      confidence: serializer.fromJson<double>(json['confidence']),
      dedupeHash: serializer.fromJson<String>(json['dedupeHash']),
      status: serializer.fromJson<String>(json['status']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      sanitizedSnippet: serializer.fromJson<String>(json['sanitizedSnippet']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'source': serializer.toJson<String>(source),
      'rawAppPkg': serializer.toJson<String?>(rawAppPkg),
      'merchantOrTitle': serializer.toJson<String>(merchantOrTitle),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'direction': serializer.toJson<String>(direction),
      'pairedPendingId': serializer.toJson<String?>(pairedPendingId),
      'suggestedWalletId': serializer.toJson<String?>(suggestedWalletId),
      'suggestedCategoryId': serializer.toJson<String?>(suggestedCategoryId),
      'confidence': serializer.toJson<double>(confidence),
      'dedupeHash': serializer.toJson<String>(dedupeHash),
      'status': serializer.toJson<String>(status),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'sanitizedSnippet': serializer.toJson<String>(sanitizedSnippet),
    };
  }

  PendingTransactionEntry copyWith(
          {String? id,
          String? source,
          Value<String?> rawAppPkg = const Value.absent(),
          String? merchantOrTitle,
          int? amountMinor,
          String? direction,
          Value<String?> pairedPendingId = const Value.absent(),
          Value<String?> suggestedWalletId = const Value.absent(),
          Value<String?> suggestedCategoryId = const Value.absent(),
          double? confidence,
          String? dedupeHash,
          String? status,
          DateTime? occurredAt,
          DateTime? createdAt,
          String? sanitizedSnippet}) =>
      PendingTransactionEntry(
        id: id ?? this.id,
        source: source ?? this.source,
        rawAppPkg: rawAppPkg.present ? rawAppPkg.value : this.rawAppPkg,
        merchantOrTitle: merchantOrTitle ?? this.merchantOrTitle,
        amountMinor: amountMinor ?? this.amountMinor,
        direction: direction ?? this.direction,
        pairedPendingId: pairedPendingId.present
            ? pairedPendingId.value
            : this.pairedPendingId,
        suggestedWalletId: suggestedWalletId.present
            ? suggestedWalletId.value
            : this.suggestedWalletId,
        suggestedCategoryId: suggestedCategoryId.present
            ? suggestedCategoryId.value
            : this.suggestedCategoryId,
        confidence: confidence ?? this.confidence,
        dedupeHash: dedupeHash ?? this.dedupeHash,
        status: status ?? this.status,
        occurredAt: occurredAt ?? this.occurredAt,
        createdAt: createdAt ?? this.createdAt,
        sanitizedSnippet: sanitizedSnippet ?? this.sanitizedSnippet,
      );
  @override
  String toString() {
    return (StringBuffer('PendingTransactionEntry(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('rawAppPkg: $rawAppPkg, ')
          ..write('merchantOrTitle: $merchantOrTitle, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('direction: $direction, ')
          ..write('pairedPendingId: $pairedPendingId, ')
          ..write('suggestedWalletId: $suggestedWalletId, ')
          ..write('suggestedCategoryId: $suggestedCategoryId, ')
          ..write('confidence: $confidence, ')
          ..write('dedupeHash: $dedupeHash, ')
          ..write('status: $status, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('sanitizedSnippet: $sanitizedSnippet')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      source,
      rawAppPkg,
      merchantOrTitle,
      amountMinor,
      direction,
      pairedPendingId,
      suggestedWalletId,
      suggestedCategoryId,
      confidence,
      dedupeHash,
      status,
      occurredAt,
      createdAt,
      sanitizedSnippet);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingTransactionEntry &&
          other.id == this.id &&
          other.source == this.source &&
          other.rawAppPkg == this.rawAppPkg &&
          other.merchantOrTitle == this.merchantOrTitle &&
          other.amountMinor == this.amountMinor &&
          other.direction == this.direction &&
          other.pairedPendingId == this.pairedPendingId &&
          other.suggestedWalletId == this.suggestedWalletId &&
          other.suggestedCategoryId == this.suggestedCategoryId &&
          other.confidence == this.confidence &&
          other.dedupeHash == this.dedupeHash &&
          other.status == this.status &&
          other.occurredAt == this.occurredAt &&
          other.createdAt == this.createdAt &&
          other.sanitizedSnippet == this.sanitizedSnippet);
}

class PendingTransactionsCompanion
    extends UpdateCompanion<PendingTransactionEntry> {
  final Value<String> id;
  final Value<String> source;
  final Value<String?> rawAppPkg;
  final Value<String> merchantOrTitle;
  final Value<int> amountMinor;
  final Value<String> direction;
  final Value<String?> pairedPendingId;
  final Value<String?> suggestedWalletId;
  final Value<String?> suggestedCategoryId;
  final Value<double> confidence;
  final Value<String> dedupeHash;
  final Value<String> status;
  final Value<DateTime> occurredAt;
  final Value<DateTime> createdAt;
  final Value<String> sanitizedSnippet;
  final Value<int> rowid;
  const PendingTransactionsCompanion({
    this.id = const Value.absent(),
    this.source = const Value.absent(),
    this.rawAppPkg = const Value.absent(),
    this.merchantOrTitle = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.direction = const Value.absent(),
    this.pairedPendingId = const Value.absent(),
    this.suggestedWalletId = const Value.absent(),
    this.suggestedCategoryId = const Value.absent(),
    this.confidence = const Value.absent(),
    this.dedupeHash = const Value.absent(),
    this.status = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.sanitizedSnippet = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingTransactionsCompanion.insert({
    required String id,
    required String source,
    this.rawAppPkg = const Value.absent(),
    required String merchantOrTitle,
    required int amountMinor,
    required String direction,
    this.pairedPendingId = const Value.absent(),
    this.suggestedWalletId = const Value.absent(),
    this.suggestedCategoryId = const Value.absent(),
    this.confidence = const Value.absent(),
    required String dedupeHash,
    this.status = const Value.absent(),
    required DateTime occurredAt,
    required DateTime createdAt,
    required String sanitizedSnippet,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        source = Value(source),
        merchantOrTitle = Value(merchantOrTitle),
        amountMinor = Value(amountMinor),
        direction = Value(direction),
        dedupeHash = Value(dedupeHash),
        occurredAt = Value(occurredAt),
        createdAt = Value(createdAt),
        sanitizedSnippet = Value(sanitizedSnippet);
  static Insertable<PendingTransactionEntry> custom({
    Expression<String>? id,
    Expression<String>? source,
    Expression<String>? rawAppPkg,
    Expression<String>? merchantOrTitle,
    Expression<int>? amountMinor,
    Expression<String>? direction,
    Expression<String>? pairedPendingId,
    Expression<String>? suggestedWalletId,
    Expression<String>? suggestedCategoryId,
    Expression<double>? confidence,
    Expression<String>? dedupeHash,
    Expression<String>? status,
    Expression<DateTime>? occurredAt,
    Expression<DateTime>? createdAt,
    Expression<String>? sanitizedSnippet,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (source != null) 'source': source,
      if (rawAppPkg != null) 'raw_app_pkg': rawAppPkg,
      if (merchantOrTitle != null) 'merchant_or_title': merchantOrTitle,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (direction != null) 'direction': direction,
      if (pairedPendingId != null) 'paired_pending_id': pairedPendingId,
      if (suggestedWalletId != null) 'suggested_wallet_id': suggestedWalletId,
      if (suggestedCategoryId != null)
        'suggested_category_id': suggestedCategoryId,
      if (confidence != null) 'confidence': confidence,
      if (dedupeHash != null) 'dedupe_hash': dedupeHash,
      if (status != null) 'status': status,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (createdAt != null) 'created_at': createdAt,
      if (sanitizedSnippet != null) 'sanitized_snippet': sanitizedSnippet,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingTransactionsCompanion copyWith(
      {Value<String>? id,
      Value<String>? source,
      Value<String?>? rawAppPkg,
      Value<String>? merchantOrTitle,
      Value<int>? amountMinor,
      Value<String>? direction,
      Value<String?>? pairedPendingId,
      Value<String?>? suggestedWalletId,
      Value<String?>? suggestedCategoryId,
      Value<double>? confidence,
      Value<String>? dedupeHash,
      Value<String>? status,
      Value<DateTime>? occurredAt,
      Value<DateTime>? createdAt,
      Value<String>? sanitizedSnippet,
      Value<int>? rowid}) {
    return PendingTransactionsCompanion(
      id: id ?? this.id,
      source: source ?? this.source,
      rawAppPkg: rawAppPkg ?? this.rawAppPkg,
      merchantOrTitle: merchantOrTitle ?? this.merchantOrTitle,
      amountMinor: amountMinor ?? this.amountMinor,
      direction: direction ?? this.direction,
      pairedPendingId: pairedPendingId ?? this.pairedPendingId,
      suggestedWalletId: suggestedWalletId ?? this.suggestedWalletId,
      suggestedCategoryId: suggestedCategoryId ?? this.suggestedCategoryId,
      confidence: confidence ?? this.confidence,
      dedupeHash: dedupeHash ?? this.dedupeHash,
      status: status ?? this.status,
      occurredAt: occurredAt ?? this.occurredAt,
      createdAt: createdAt ?? this.createdAt,
      sanitizedSnippet: sanitizedSnippet ?? this.sanitizedSnippet,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (rawAppPkg.present) {
      map['raw_app_pkg'] = Variable<String>(rawAppPkg.value);
    }
    if (merchantOrTitle.present) {
      map['merchant_or_title'] = Variable<String>(merchantOrTitle.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (pairedPendingId.present) {
      map['paired_pending_id'] = Variable<String>(pairedPendingId.value);
    }
    if (suggestedWalletId.present) {
      map['suggested_wallet_id'] = Variable<String>(suggestedWalletId.value);
    }
    if (suggestedCategoryId.present) {
      map['suggested_category_id'] =
          Variable<String>(suggestedCategoryId.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (dedupeHash.present) {
      map['dedupe_hash'] = Variable<String>(dedupeHash.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (sanitizedSnippet.present) {
      map['sanitized_snippet'] = Variable<String>(sanitizedSnippet.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingTransactionsCompanion(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('rawAppPkg: $rawAppPkg, ')
          ..write('merchantOrTitle: $merchantOrTitle, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('direction: $direction, ')
          ..write('pairedPendingId: $pairedPendingId, ')
          ..write('suggestedWalletId: $suggestedWalletId, ')
          ..write('suggestedCategoryId: $suggestedCategoryId, ')
          ..write('confidence: $confidence, ')
          ..write('dedupeHash: $dedupeHash, ')
          ..write('status: $status, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('sanitizedSnippet: $sanitizedSnippet, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MerchantCategoryRulesTable extends MerchantCategoryRules
    with TableInfo<$MerchantCategoryRulesTable, MerchantCategoryRuleEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MerchantCategoryRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _normalizedMerchantMeta =
      const VerificationMeta('normalizedMerchant');
  @override
  late final GeneratedColumn<String> normalizedMerchant =
      GeneratedColumn<String>('normalized_merchant', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: true,
          defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _categoryIdMeta =
      const VerificationMeta('categoryId');
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
      'category_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _walletIdMeta =
      const VerificationMeta('walletId');
  @override
  late final GeneratedColumn<String> walletId = GeneratedColumn<String>(
      'wallet_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _hitCountMeta =
      const VerificationMeta('hitCount');
  @override
  late final GeneratedColumn<int> hitCount = GeneratedColumn<int>(
      'hit_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, normalizedMerchant, categoryId, walletId, hitCount, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'merchant_category_rules';
  @override
  VerificationContext validateIntegrity(
      Insertable<MerchantCategoryRuleEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('normalized_merchant')) {
      context.handle(
          _normalizedMerchantMeta,
          normalizedMerchant.isAcceptableOrUnknown(
              data['normalized_merchant']!, _normalizedMerchantMeta));
    } else if (isInserting) {
      context.missing(_normalizedMerchantMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
          _categoryIdMeta,
          categoryId.isAcceptableOrUnknown(
              data['category_id']!, _categoryIdMeta));
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('wallet_id')) {
      context.handle(_walletIdMeta,
          walletId.isAcceptableOrUnknown(data['wallet_id']!, _walletIdMeta));
    }
    if (data.containsKey('hit_count')) {
      context.handle(_hitCountMeta,
          hitCount.isAcceptableOrUnknown(data['hit_count']!, _hitCountMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MerchantCategoryRuleEntry map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MerchantCategoryRuleEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      normalizedMerchant: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}normalized_merchant'])!,
      categoryId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_id'])!,
      walletId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_id']),
      hitCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hit_count'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $MerchantCategoryRulesTable createAlias(String alias) {
    return $MerchantCategoryRulesTable(attachedDatabase, alias);
  }
}

class MerchantCategoryRuleEntry extends DataClass
    implements Insertable<MerchantCategoryRuleEntry> {
  final String id;
  final String normalizedMerchant;
  final String categoryId;
  final String? walletId;
  final int hitCount;
  final DateTime updatedAt;
  const MerchantCategoryRuleEntry(
      {required this.id,
      required this.normalizedMerchant,
      required this.categoryId,
      this.walletId,
      required this.hitCount,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['normalized_merchant'] = Variable<String>(normalizedMerchant);
    map['category_id'] = Variable<String>(categoryId);
    if (!nullToAbsent || walletId != null) {
      map['wallet_id'] = Variable<String>(walletId);
    }
    map['hit_count'] = Variable<int>(hitCount);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MerchantCategoryRulesCompanion toCompanion(bool nullToAbsent) {
    return MerchantCategoryRulesCompanion(
      id: Value(id),
      normalizedMerchant: Value(normalizedMerchant),
      categoryId: Value(categoryId),
      walletId: walletId == null && nullToAbsent
          ? const Value.absent()
          : Value(walletId),
      hitCount: Value(hitCount),
      updatedAt: Value(updatedAt),
    );
  }

  factory MerchantCategoryRuleEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MerchantCategoryRuleEntry(
      id: serializer.fromJson<String>(json['id']),
      normalizedMerchant:
          serializer.fromJson<String>(json['normalizedMerchant']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      walletId: serializer.fromJson<String?>(json['walletId']),
      hitCount: serializer.fromJson<int>(json['hitCount']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'normalizedMerchant': serializer.toJson<String>(normalizedMerchant),
      'categoryId': serializer.toJson<String>(categoryId),
      'walletId': serializer.toJson<String?>(walletId),
      'hitCount': serializer.toJson<int>(hitCount),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  MerchantCategoryRuleEntry copyWith(
          {String? id,
          String? normalizedMerchant,
          String? categoryId,
          Value<String?> walletId = const Value.absent(),
          int? hitCount,
          DateTime? updatedAt}) =>
      MerchantCategoryRuleEntry(
        id: id ?? this.id,
        normalizedMerchant: normalizedMerchant ?? this.normalizedMerchant,
        categoryId: categoryId ?? this.categoryId,
        walletId: walletId.present ? walletId.value : this.walletId,
        hitCount: hitCount ?? this.hitCount,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  @override
  String toString() {
    return (StringBuffer('MerchantCategoryRuleEntry(')
          ..write('id: $id, ')
          ..write('normalizedMerchant: $normalizedMerchant, ')
          ..write('categoryId: $categoryId, ')
          ..write('walletId: $walletId, ')
          ..write('hitCount: $hitCount, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, normalizedMerchant, categoryId, walletId, hitCount, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MerchantCategoryRuleEntry &&
          other.id == this.id &&
          other.normalizedMerchant == this.normalizedMerchant &&
          other.categoryId == this.categoryId &&
          other.walletId == this.walletId &&
          other.hitCount == this.hitCount &&
          other.updatedAt == this.updatedAt);
}

class MerchantCategoryRulesCompanion
    extends UpdateCompanion<MerchantCategoryRuleEntry> {
  final Value<String> id;
  final Value<String> normalizedMerchant;
  final Value<String> categoryId;
  final Value<String?> walletId;
  final Value<int> hitCount;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MerchantCategoryRulesCompanion({
    this.id = const Value.absent(),
    this.normalizedMerchant = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.walletId = const Value.absent(),
    this.hitCount = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MerchantCategoryRulesCompanion.insert({
    required String id,
    required String normalizedMerchant,
    required String categoryId,
    this.walletId = const Value.absent(),
    this.hitCount = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        normalizedMerchant = Value(normalizedMerchant),
        categoryId = Value(categoryId),
        updatedAt = Value(updatedAt);
  static Insertable<MerchantCategoryRuleEntry> custom({
    Expression<String>? id,
    Expression<String>? normalizedMerchant,
    Expression<String>? categoryId,
    Expression<String>? walletId,
    Expression<int>? hitCount,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (normalizedMerchant != null) 'normalized_merchant': normalizedMerchant,
      if (categoryId != null) 'category_id': categoryId,
      if (walletId != null) 'wallet_id': walletId,
      if (hitCount != null) 'hit_count': hitCount,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MerchantCategoryRulesCompanion copyWith(
      {Value<String>? id,
      Value<String>? normalizedMerchant,
      Value<String>? categoryId,
      Value<String?>? walletId,
      Value<int>? hitCount,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return MerchantCategoryRulesCompanion(
      id: id ?? this.id,
      normalizedMerchant: normalizedMerchant ?? this.normalizedMerchant,
      categoryId: categoryId ?? this.categoryId,
      walletId: walletId ?? this.walletId,
      hitCount: hitCount ?? this.hitCount,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (normalizedMerchant.present) {
      map['normalized_merchant'] = Variable<String>(normalizedMerchant.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (walletId.present) {
      map['wallet_id'] = Variable<String>(walletId.value);
    }
    if (hitCount.present) {
      map['hit_count'] = Variable<int>(hitCount.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MerchantCategoryRulesCompanion(')
          ..write('id: $id, ')
          ..write('normalizedMerchant: $normalizedMerchant, ')
          ..write('categoryId: $categoryId, ')
          ..write('walletId: $walletId, ')
          ..write('hitCount: $hitCount, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $IgnoreRulesTable extends IgnoreRules
    with TableInfo<$IgnoreRulesTable, IgnoreRuleEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IgnoreRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _packageNameMeta =
      const VerificationMeta('packageName');
  @override
  late final GeneratedColumn<String> packageName = GeneratedColumn<String>(
      'package_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _keywordRegexMeta =
      const VerificationMeta('keywordRegex');
  @override
  late final GeneratedColumn<String> keywordRegex = GeneratedColumn<String>(
      'keyword_regex', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _hitCountMeta =
      const VerificationMeta('hitCount');
  @override
  late final GeneratedColumn<int> hitCount = GeneratedColumn<int>(
      'hit_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  @override
  List<GeneratedColumn> get $columns =>
      [id, packageName, keywordRegex, hitCount, enabled];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ignore_rules';
  @override
  VerificationContext validateIntegrity(Insertable<IgnoreRuleEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('package_name')) {
      context.handle(
          _packageNameMeta,
          packageName.isAcceptableOrUnknown(
              data['package_name']!, _packageNameMeta));
    }
    if (data.containsKey('keyword_regex')) {
      context.handle(
          _keywordRegexMeta,
          keywordRegex.isAcceptableOrUnknown(
              data['keyword_regex']!, _keywordRegexMeta));
    } else if (isInserting) {
      context.missing(_keywordRegexMeta);
    }
    if (data.containsKey('hit_count')) {
      context.handle(_hitCountMeta,
          hitCount.isAcceptableOrUnknown(data['hit_count']!, _hitCountMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  IgnoreRuleEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return IgnoreRuleEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      packageName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}package_name']),
      keywordRegex: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}keyword_regex'])!,
      hitCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hit_count'])!,
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
    );
  }

  @override
  $IgnoreRulesTable createAlias(String alias) {
    return $IgnoreRulesTable(attachedDatabase, alias);
  }
}

class IgnoreRuleEntry extends DataClass implements Insertable<IgnoreRuleEntry> {
  final String id;
  final String? packageName;
  final String keywordRegex;
  final int hitCount;
  final bool enabled;
  const IgnoreRuleEntry(
      {required this.id,
      this.packageName,
      required this.keywordRegex,
      required this.hitCount,
      required this.enabled});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || packageName != null) {
      map['package_name'] = Variable<String>(packageName);
    }
    map['keyword_regex'] = Variable<String>(keywordRegex);
    map['hit_count'] = Variable<int>(hitCount);
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  IgnoreRulesCompanion toCompanion(bool nullToAbsent) {
    return IgnoreRulesCompanion(
      id: Value(id),
      packageName: packageName == null && nullToAbsent
          ? const Value.absent()
          : Value(packageName),
      keywordRegex: Value(keywordRegex),
      hitCount: Value(hitCount),
      enabled: Value(enabled),
    );
  }

  factory IgnoreRuleEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return IgnoreRuleEntry(
      id: serializer.fromJson<String>(json['id']),
      packageName: serializer.fromJson<String?>(json['packageName']),
      keywordRegex: serializer.fromJson<String>(json['keywordRegex']),
      hitCount: serializer.fromJson<int>(json['hitCount']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'packageName': serializer.toJson<String?>(packageName),
      'keywordRegex': serializer.toJson<String>(keywordRegex),
      'hitCount': serializer.toJson<int>(hitCount),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  IgnoreRuleEntry copyWith(
          {String? id,
          Value<String?> packageName = const Value.absent(),
          String? keywordRegex,
          int? hitCount,
          bool? enabled}) =>
      IgnoreRuleEntry(
        id: id ?? this.id,
        packageName: packageName.present ? packageName.value : this.packageName,
        keywordRegex: keywordRegex ?? this.keywordRegex,
        hitCount: hitCount ?? this.hitCount,
        enabled: enabled ?? this.enabled,
      );
  @override
  String toString() {
    return (StringBuffer('IgnoreRuleEntry(')
          ..write('id: $id, ')
          ..write('packageName: $packageName, ')
          ..write('keywordRegex: $keywordRegex, ')
          ..write('hitCount: $hitCount, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, packageName, keywordRegex, hitCount, enabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IgnoreRuleEntry &&
          other.id == this.id &&
          other.packageName == this.packageName &&
          other.keywordRegex == this.keywordRegex &&
          other.hitCount == this.hitCount &&
          other.enabled == this.enabled);
}

class IgnoreRulesCompanion extends UpdateCompanion<IgnoreRuleEntry> {
  final Value<String> id;
  final Value<String?> packageName;
  final Value<String> keywordRegex;
  final Value<int> hitCount;
  final Value<bool> enabled;
  final Value<int> rowid;
  const IgnoreRulesCompanion({
    this.id = const Value.absent(),
    this.packageName = const Value.absent(),
    this.keywordRegex = const Value.absent(),
    this.hitCount = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IgnoreRulesCompanion.insert({
    required String id,
    this.packageName = const Value.absent(),
    required String keywordRegex,
    this.hitCount = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        keywordRegex = Value(keywordRegex);
  static Insertable<IgnoreRuleEntry> custom({
    Expression<String>? id,
    Expression<String>? packageName,
    Expression<String>? keywordRegex,
    Expression<int>? hitCount,
    Expression<bool>? enabled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (packageName != null) 'package_name': packageName,
      if (keywordRegex != null) 'keyword_regex': keywordRegex,
      if (hitCount != null) 'hit_count': hitCount,
      if (enabled != null) 'enabled': enabled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IgnoreRulesCompanion copyWith(
      {Value<String>? id,
      Value<String?>? packageName,
      Value<String>? keywordRegex,
      Value<int>? hitCount,
      Value<bool>? enabled,
      Value<int>? rowid}) {
    return IgnoreRulesCompanion(
      id: id ?? this.id,
      packageName: packageName ?? this.packageName,
      keywordRegex: keywordRegex ?? this.keywordRegex,
      hitCount: hitCount ?? this.hitCount,
      enabled: enabled ?? this.enabled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (packageName.present) {
      map['package_name'] = Variable<String>(packageName.value);
    }
    if (keywordRegex.present) {
      map['keyword_regex'] = Variable<String>(keywordRegex.value);
    }
    if (hitCount.present) {
      map['hit_count'] = Variable<int>(hitCount.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IgnoreRulesCompanion(')
          ..write('id: $id, ')
          ..write('packageName: $packageName, ')
          ..write('keywordRegex: $keywordRegex, ')
          ..write('hitCount: $hitCount, ')
          ..write('enabled: $enabled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncChangelogTable extends SyncChangelog
    with TableInfo<$SyncChangelogTable, SyncChangelogEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncChangelogTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
      'op_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _deviceIdMeta =
      const VerificationMeta('deviceId');
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
      'device_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _entityTypeMeta =
      const VerificationMeta('entityType');
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
      'entity_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _entityIdMeta =
      const VerificationMeta('entityId');
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
      'entity_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _opTypeMeta = const VerificationMeta('opType');
  @override
  late final GeneratedColumn<String> opType = GeneratedColumn<String>(
      'op_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _hlcTimestampMeta =
      const VerificationMeta('hlcTimestamp');
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
      'hlc_timestamp', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _syncedAtMeta =
      const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
      'synced_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        opId,
        deviceId,
        entityType,
        entityId,
        opType,
        payloadJson,
        hlcTimestamp,
        syncedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_changelog';
  @override
  VerificationContext validateIntegrity(Insertable<SyncChangelogEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('op_id')) {
      context.handle(
          _opIdMeta, opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta));
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(_deviceIdMeta,
          deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta));
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
          _entityTypeMeta,
          entityType.isAcceptableOrUnknown(
              data['entity_type']!, _entityTypeMeta));
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(_entityIdMeta,
          entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta));
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('op_type')) {
      context.handle(_opTypeMeta,
          opType.isAcceptableOrUnknown(data['op_type']!, _opTypeMeta));
    } else if (isInserting) {
      context.missing(_opTypeMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
          _hlcTimestampMeta,
          hlcTimestamp.isAcceptableOrUnknown(
              data['hlc_timestamp']!, _hlcTimestampMeta));
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('synced_at')) {
      context.handle(_syncedAtMeta,
          syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {opId};
  @override
  SyncChangelogEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncChangelogEntry(
      opId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}op_id'])!,
      deviceId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_id'])!,
      entityType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_type'])!,
      entityId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_id'])!,
      opType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}op_type'])!,
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      hlcTimestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hlc_timestamp'])!,
      syncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}synced_at']),
    );
  }

  @override
  $SyncChangelogTable createAlias(String alias) {
    return $SyncChangelogTable(attachedDatabase, alias);
  }
}

class SyncChangelogEntry extends DataClass
    implements Insertable<SyncChangelogEntry> {
  final String opId;
  final String deviceId;
  final String entityType;
  final String entityId;
  final String opType;
  final String payloadJson;
  final String hlcTimestamp;
  final DateTime? syncedAt;
  const SyncChangelogEntry(
      {required this.opId,
      required this.deviceId,
      required this.entityType,
      required this.entityId,
      required this.opType,
      required this.payloadJson,
      required this.hlcTimestamp,
      this.syncedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['op_id'] = Variable<String>(opId);
    map['device_id'] = Variable<String>(deviceId);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['op_type'] = Variable<String>(opType);
    map['payload_json'] = Variable<String>(payloadJson);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    return map;
  }

  SyncChangelogCompanion toCompanion(bool nullToAbsent) {
    return SyncChangelogCompanion(
      opId: Value(opId),
      deviceId: Value(deviceId),
      entityType: Value(entityType),
      entityId: Value(entityId),
      opType: Value(opType),
      payloadJson: Value(payloadJson),
      hlcTimestamp: Value(hlcTimestamp),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
    );
  }

  factory SyncChangelogEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncChangelogEntry(
      opId: serializer.fromJson<String>(json['opId']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      opType: serializer.fromJson<String>(json['opType']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'opId': serializer.toJson<String>(opId),
      'deviceId': serializer.toJson<String>(deviceId),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'opType': serializer.toJson<String>(opType),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
    };
  }

  SyncChangelogEntry copyWith(
          {String? opId,
          String? deviceId,
          String? entityType,
          String? entityId,
          String? opType,
          String? payloadJson,
          String? hlcTimestamp,
          Value<DateTime?> syncedAt = const Value.absent()}) =>
      SyncChangelogEntry(
        opId: opId ?? this.opId,
        deviceId: deviceId ?? this.deviceId,
        entityType: entityType ?? this.entityType,
        entityId: entityId ?? this.entityId,
        opType: opType ?? this.opType,
        payloadJson: payloadJson ?? this.payloadJson,
        hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
        syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
      );
  @override
  String toString() {
    return (StringBuffer('SyncChangelogEntry(')
          ..write('opId: $opId, ')
          ..write('deviceId: $deviceId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('opType: $opType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(opId, deviceId, entityType, entityId, opType,
      payloadJson, hlcTimestamp, syncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncChangelogEntry &&
          other.opId == this.opId &&
          other.deviceId == this.deviceId &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.opType == this.opType &&
          other.payloadJson == this.payloadJson &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.syncedAt == this.syncedAt);
}

class SyncChangelogCompanion extends UpdateCompanion<SyncChangelogEntry> {
  final Value<String> opId;
  final Value<String> deviceId;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> opType;
  final Value<String> payloadJson;
  final Value<String> hlcTimestamp;
  final Value<DateTime?> syncedAt;
  final Value<int> rowid;
  const SyncChangelogCompanion({
    this.opId = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.opType = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncChangelogCompanion.insert({
    required String opId,
    required String deviceId,
    required String entityType,
    required String entityId,
    required String opType,
    required String payloadJson,
    required String hlcTimestamp,
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : opId = Value(opId),
        deviceId = Value(deviceId),
        entityType = Value(entityType),
        entityId = Value(entityId),
        opType = Value(opType),
        payloadJson = Value(payloadJson),
        hlcTimestamp = Value(hlcTimestamp);
  static Insertable<SyncChangelogEntry> custom({
    Expression<String>? opId,
    Expression<String>? deviceId,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? opType,
    Expression<String>? payloadJson,
    Expression<String>? hlcTimestamp,
    Expression<DateTime>? syncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (opId != null) 'op_id': opId,
      if (deviceId != null) 'device_id': deviceId,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (opType != null) 'op_type': opType,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncChangelogCompanion copyWith(
      {Value<String>? opId,
      Value<String>? deviceId,
      Value<String>? entityType,
      Value<String>? entityId,
      Value<String>? opType,
      Value<String>? payloadJson,
      Value<String>? hlcTimestamp,
      Value<DateTime?>? syncedAt,
      Value<int>? rowid}) {
    return SyncChangelogCompanion(
      opId: opId ?? this.opId,
      deviceId: deviceId ?? this.deviceId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      opType: opType ?? this.opType,
      payloadJson: payloadJson ?? this.payloadJson,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      syncedAt: syncedAt ?? this.syncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (opType.present) {
      map['op_type'] = Variable<String>(opType.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncChangelogCompanion(')
          ..write('opId: $opId, ')
          ..write('deviceId: $deviceId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('opType: $opType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WalletStockConfigsTable extends WalletStockConfigs
    with TableInfo<$WalletStockConfigsTable, WalletStockConfigEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WalletStockConfigsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _walletPkMeta =
      const VerificationMeta('walletPk');
  @override
  late final GeneratedColumn<String> walletPk = GeneratedColumn<String>(
      'wallet_pk', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _accountTypeMeta =
      const VerificationMeta('accountType');
  @override
  late final GeneratedColumn<String> accountType = GeneratedColumn<String>(
      'account_type', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('securities'));
  static const VerificationMeta _brokerBrandIdMeta =
      const VerificationMeta('brokerBrandId');
  @override
  late final GeneratedColumn<String> brokerBrandId = GeneratedColumn<String>(
      'broker_brand_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _buyFeeRatePctMeta =
      const VerificationMeta('buyFeeRatePct');
  @override
  late final GeneratedColumn<double> buyFeeRatePct = GeneratedColumn<double>(
      'buy_fee_rate_pct', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.15));
  static const VerificationMeta _sellFeeRatePctMeta =
      const VerificationMeta('sellFeeRatePct');
  @override
  late final GeneratedColumn<double> sellFeeRatePct = GeneratedColumn<double>(
      'sell_fee_rate_pct', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.15));
  static const VerificationMeta _sellTaxRatePctMeta =
      const VerificationMeta('sellTaxRatePct');
  @override
  late final GeneratedColumn<double> sellTaxRatePct = GeneratedColumn<double>(
      'sell_tax_rate_pct', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.10));
  static const VerificationMeta _dividendTaxRatePctMeta =
      const VerificationMeta('dividendTaxRatePct');
  @override
  late final GeneratedColumn<double> dividendTaxRatePct =
      GeneratedColumn<double>('dividend_tax_rate_pct', aliasedName, false,
          type: DriftSqlType.double,
          requiredDuringInsert: false,
          defaultValue: const Constant(5.0));
  static const VerificationMeta _marginInterestRatePctMeta =
      const VerificationMeta('marginInterestRatePct');
  @override
  late final GeneratedColumn<double> marginInterestRatePct =
      GeneratedColumn<double>('margin_interest_rate_pct', aliasedName, false,
          type: DriftSqlType.double,
          requiredDuringInsert: false,
          defaultValue: const Constant(12.0));
  static const VerificationMeta _excludeTradesFromSpendingMeta =
      const VerificationMeta('excludeTradesFromSpending');
  @override
  late final GeneratedColumn<bool> excludeTradesFromSpending =
      GeneratedColumn<bool>('exclude_trades_from_spending', aliasedName, false,
          type: DriftSqlType.bool,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'CHECK ("exclude_trades_from_spending" IN (0, 1))'),
          defaultValue: const Constant(true));
  static const VerificationMeta _countDividendAsIncomeMeta =
      const VerificationMeta('countDividendAsIncome');
  @override
  late final GeneratedColumn<bool> countDividendAsIncome =
      GeneratedColumn<bool>('count_dividend_as_income', aliasedName, false,
          type: DriftSqlType.bool,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'CHECK ("count_dividend_as_income" IN (0, 1))'),
          defaultValue: const Constant(true));
  static const VerificationMeta _deletedMeta =
      const VerificationMeta('deleted');
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
      'deleted', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("deleted" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        walletPk,
        accountType,
        brokerBrandId,
        buyFeeRatePct,
        sellFeeRatePct,
        sellTaxRatePct,
        dividendTaxRatePct,
        marginInterestRatePct,
        excludeTradesFromSpending,
        countDividendAsIncome,
        deleted,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'wallet_stock_configs';
  @override
  VerificationContext validateIntegrity(
      Insertable<WalletStockConfigEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('wallet_pk')) {
      context.handle(_walletPkMeta,
          walletPk.isAcceptableOrUnknown(data['wallet_pk']!, _walletPkMeta));
    } else if (isInserting) {
      context.missing(_walletPkMeta);
    }
    if (data.containsKey('account_type')) {
      context.handle(
          _accountTypeMeta,
          accountType.isAcceptableOrUnknown(
              data['account_type']!, _accountTypeMeta));
    }
    if (data.containsKey('broker_brand_id')) {
      context.handle(
          _brokerBrandIdMeta,
          brokerBrandId.isAcceptableOrUnknown(
              data['broker_brand_id']!, _brokerBrandIdMeta));
    }
    if (data.containsKey('buy_fee_rate_pct')) {
      context.handle(
          _buyFeeRatePctMeta,
          buyFeeRatePct.isAcceptableOrUnknown(
              data['buy_fee_rate_pct']!, _buyFeeRatePctMeta));
    }
    if (data.containsKey('sell_fee_rate_pct')) {
      context.handle(
          _sellFeeRatePctMeta,
          sellFeeRatePct.isAcceptableOrUnknown(
              data['sell_fee_rate_pct']!, _sellFeeRatePctMeta));
    }
    if (data.containsKey('sell_tax_rate_pct')) {
      context.handle(
          _sellTaxRatePctMeta,
          sellTaxRatePct.isAcceptableOrUnknown(
              data['sell_tax_rate_pct']!, _sellTaxRatePctMeta));
    }
    if (data.containsKey('dividend_tax_rate_pct')) {
      context.handle(
          _dividendTaxRatePctMeta,
          dividendTaxRatePct.isAcceptableOrUnknown(
              data['dividend_tax_rate_pct']!, _dividendTaxRatePctMeta));
    }
    if (data.containsKey('margin_interest_rate_pct')) {
      context.handle(
          _marginInterestRatePctMeta,
          marginInterestRatePct.isAcceptableOrUnknown(
              data['margin_interest_rate_pct']!, _marginInterestRatePctMeta));
    }
    if (data.containsKey('exclude_trades_from_spending')) {
      context.handle(
          _excludeTradesFromSpendingMeta,
          excludeTradesFromSpending.isAcceptableOrUnknown(
              data['exclude_trades_from_spending']!,
              _excludeTradesFromSpendingMeta));
    }
    if (data.containsKey('count_dividend_as_income')) {
      context.handle(
          _countDividendAsIncomeMeta,
          countDividendAsIncome.isAcceptableOrUnknown(
              data['count_dividend_as_income']!, _countDividendAsIncomeMeta));
    }
    if (data.containsKey('deleted')) {
      context.handle(_deletedMeta,
          deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {walletPk};
  @override
  WalletStockConfigEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WalletStockConfigEntry(
      walletPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_pk'])!,
      accountType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}account_type'])!,
      brokerBrandId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}broker_brand_id']),
      buyFeeRatePct: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}buy_fee_rate_pct'])!,
      sellFeeRatePct: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}sell_fee_rate_pct'])!,
      sellTaxRatePct: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}sell_tax_rate_pct'])!,
      dividendTaxRatePct: attachedDatabase.typeMapping.read(DriftSqlType.double,
          data['${effectivePrefix}dividend_tax_rate_pct'])!,
      marginInterestRatePct: attachedDatabase.typeMapping.read(
          DriftSqlType.double,
          data['${effectivePrefix}margin_interest_rate_pct'])!,
      excludeTradesFromSpending: attachedDatabase.typeMapping.read(
          DriftSqlType.bool,
          data['${effectivePrefix}exclude_trades_from_spending'])!,
      countDividendAsIncome: attachedDatabase.typeMapping.read(
          DriftSqlType.bool,
          data['${effectivePrefix}count_dividend_as_income'])!,
      deleted: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}deleted'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $WalletStockConfigsTable createAlias(String alias) {
    return $WalletStockConfigsTable(attachedDatabase, alias);
  }
}

class WalletStockConfigEntry extends DataClass
    implements Insertable<WalletStockConfigEntry> {
  final String walletPk;
  final String accountType;
  final String? brokerBrandId;
  final double buyFeeRatePct;
  final double sellFeeRatePct;
  final double sellTaxRatePct;
  final double dividendTaxRatePct;
  final double marginInterestRatePct;
  final bool excludeTradesFromSpending;
  final bool countDividendAsIncome;
  final bool deleted;
  final DateTime updatedAt;
  const WalletStockConfigEntry(
      {required this.walletPk,
      required this.accountType,
      this.brokerBrandId,
      required this.buyFeeRatePct,
      required this.sellFeeRatePct,
      required this.sellTaxRatePct,
      required this.dividendTaxRatePct,
      required this.marginInterestRatePct,
      required this.excludeTradesFromSpending,
      required this.countDividendAsIncome,
      required this.deleted,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['wallet_pk'] = Variable<String>(walletPk);
    map['account_type'] = Variable<String>(accountType);
    if (!nullToAbsent || brokerBrandId != null) {
      map['broker_brand_id'] = Variable<String>(brokerBrandId);
    }
    map['buy_fee_rate_pct'] = Variable<double>(buyFeeRatePct);
    map['sell_fee_rate_pct'] = Variable<double>(sellFeeRatePct);
    map['sell_tax_rate_pct'] = Variable<double>(sellTaxRatePct);
    map['dividend_tax_rate_pct'] = Variable<double>(dividendTaxRatePct);
    map['margin_interest_rate_pct'] = Variable<double>(marginInterestRatePct);
    map['exclude_trades_from_spending'] =
        Variable<bool>(excludeTradesFromSpending);
    map['count_dividend_as_income'] = Variable<bool>(countDividendAsIncome);
    map['deleted'] = Variable<bool>(deleted);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  WalletStockConfigsCompanion toCompanion(bool nullToAbsent) {
    return WalletStockConfigsCompanion(
      walletPk: Value(walletPk),
      accountType: Value(accountType),
      brokerBrandId: brokerBrandId == null && nullToAbsent
          ? const Value.absent()
          : Value(brokerBrandId),
      buyFeeRatePct: Value(buyFeeRatePct),
      sellFeeRatePct: Value(sellFeeRatePct),
      sellTaxRatePct: Value(sellTaxRatePct),
      dividendTaxRatePct: Value(dividendTaxRatePct),
      marginInterestRatePct: Value(marginInterestRatePct),
      excludeTradesFromSpending: Value(excludeTradesFromSpending),
      countDividendAsIncome: Value(countDividendAsIncome),
      deleted: Value(deleted),
      updatedAt: Value(updatedAt),
    );
  }

  factory WalletStockConfigEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WalletStockConfigEntry(
      walletPk: serializer.fromJson<String>(json['walletPk']),
      accountType: serializer.fromJson<String>(json['accountType']),
      brokerBrandId: serializer.fromJson<String?>(json['brokerBrandId']),
      buyFeeRatePct: serializer.fromJson<double>(json['buyFeeRatePct']),
      sellFeeRatePct: serializer.fromJson<double>(json['sellFeeRatePct']),
      sellTaxRatePct: serializer.fromJson<double>(json['sellTaxRatePct']),
      dividendTaxRatePct:
          serializer.fromJson<double>(json['dividendTaxRatePct']),
      marginInterestRatePct:
          serializer.fromJson<double>(json['marginInterestRatePct']),
      excludeTradesFromSpending:
          serializer.fromJson<bool>(json['excludeTradesFromSpending']),
      countDividendAsIncome:
          serializer.fromJson<bool>(json['countDividendAsIncome']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'walletPk': serializer.toJson<String>(walletPk),
      'accountType': serializer.toJson<String>(accountType),
      'brokerBrandId': serializer.toJson<String?>(brokerBrandId),
      'buyFeeRatePct': serializer.toJson<double>(buyFeeRatePct),
      'sellFeeRatePct': serializer.toJson<double>(sellFeeRatePct),
      'sellTaxRatePct': serializer.toJson<double>(sellTaxRatePct),
      'dividendTaxRatePct': serializer.toJson<double>(dividendTaxRatePct),
      'marginInterestRatePct': serializer.toJson<double>(marginInterestRatePct),
      'excludeTradesFromSpending':
          serializer.toJson<bool>(excludeTradesFromSpending),
      'countDividendAsIncome': serializer.toJson<bool>(countDividendAsIncome),
      'deleted': serializer.toJson<bool>(deleted),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  WalletStockConfigEntry copyWith(
          {String? walletPk,
          String? accountType,
          Value<String?> brokerBrandId = const Value.absent(),
          double? buyFeeRatePct,
          double? sellFeeRatePct,
          double? sellTaxRatePct,
          double? dividendTaxRatePct,
          double? marginInterestRatePct,
          bool? excludeTradesFromSpending,
          bool? countDividendAsIncome,
          bool? deleted,
          DateTime? updatedAt}) =>
      WalletStockConfigEntry(
        walletPk: walletPk ?? this.walletPk,
        accountType: accountType ?? this.accountType,
        brokerBrandId:
            brokerBrandId.present ? brokerBrandId.value : this.brokerBrandId,
        buyFeeRatePct: buyFeeRatePct ?? this.buyFeeRatePct,
        sellFeeRatePct: sellFeeRatePct ?? this.sellFeeRatePct,
        sellTaxRatePct: sellTaxRatePct ?? this.sellTaxRatePct,
        dividendTaxRatePct: dividendTaxRatePct ?? this.dividendTaxRatePct,
        marginInterestRatePct:
            marginInterestRatePct ?? this.marginInterestRatePct,
        excludeTradesFromSpending:
            excludeTradesFromSpending ?? this.excludeTradesFromSpending,
        countDividendAsIncome:
            countDividendAsIncome ?? this.countDividendAsIncome,
        deleted: deleted ?? this.deleted,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  @override
  String toString() {
    return (StringBuffer('WalletStockConfigEntry(')
          ..write('walletPk: $walletPk, ')
          ..write('accountType: $accountType, ')
          ..write('brokerBrandId: $brokerBrandId, ')
          ..write('buyFeeRatePct: $buyFeeRatePct, ')
          ..write('sellFeeRatePct: $sellFeeRatePct, ')
          ..write('sellTaxRatePct: $sellTaxRatePct, ')
          ..write('dividendTaxRatePct: $dividendTaxRatePct, ')
          ..write('marginInterestRatePct: $marginInterestRatePct, ')
          ..write('excludeTradesFromSpending: $excludeTradesFromSpending, ')
          ..write('countDividendAsIncome: $countDividendAsIncome, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      walletPk,
      accountType,
      brokerBrandId,
      buyFeeRatePct,
      sellFeeRatePct,
      sellTaxRatePct,
      dividendTaxRatePct,
      marginInterestRatePct,
      excludeTradesFromSpending,
      countDividendAsIncome,
      deleted,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WalletStockConfigEntry &&
          other.walletPk == this.walletPk &&
          other.accountType == this.accountType &&
          other.brokerBrandId == this.brokerBrandId &&
          other.buyFeeRatePct == this.buyFeeRatePct &&
          other.sellFeeRatePct == this.sellFeeRatePct &&
          other.sellTaxRatePct == this.sellTaxRatePct &&
          other.dividendTaxRatePct == this.dividendTaxRatePct &&
          other.marginInterestRatePct == this.marginInterestRatePct &&
          other.excludeTradesFromSpending == this.excludeTradesFromSpending &&
          other.countDividendAsIncome == this.countDividendAsIncome &&
          other.deleted == this.deleted &&
          other.updatedAt == this.updatedAt);
}

class WalletStockConfigsCompanion
    extends UpdateCompanion<WalletStockConfigEntry> {
  final Value<String> walletPk;
  final Value<String> accountType;
  final Value<String?> brokerBrandId;
  final Value<double> buyFeeRatePct;
  final Value<double> sellFeeRatePct;
  final Value<double> sellTaxRatePct;
  final Value<double> dividendTaxRatePct;
  final Value<double> marginInterestRatePct;
  final Value<bool> excludeTradesFromSpending;
  final Value<bool> countDividendAsIncome;
  final Value<bool> deleted;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const WalletStockConfigsCompanion({
    this.walletPk = const Value.absent(),
    this.accountType = const Value.absent(),
    this.brokerBrandId = const Value.absent(),
    this.buyFeeRatePct = const Value.absent(),
    this.sellFeeRatePct = const Value.absent(),
    this.sellTaxRatePct = const Value.absent(),
    this.dividendTaxRatePct = const Value.absent(),
    this.marginInterestRatePct = const Value.absent(),
    this.excludeTradesFromSpending = const Value.absent(),
    this.countDividendAsIncome = const Value.absent(),
    this.deleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WalletStockConfigsCompanion.insert({
    required String walletPk,
    this.accountType = const Value.absent(),
    this.brokerBrandId = const Value.absent(),
    this.buyFeeRatePct = const Value.absent(),
    this.sellFeeRatePct = const Value.absent(),
    this.sellTaxRatePct = const Value.absent(),
    this.dividendTaxRatePct = const Value.absent(),
    this.marginInterestRatePct = const Value.absent(),
    this.excludeTradesFromSpending = const Value.absent(),
    this.countDividendAsIncome = const Value.absent(),
    this.deleted = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : walletPk = Value(walletPk),
        updatedAt = Value(updatedAt);
  static Insertable<WalletStockConfigEntry> custom({
    Expression<String>? walletPk,
    Expression<String>? accountType,
    Expression<String>? brokerBrandId,
    Expression<double>? buyFeeRatePct,
    Expression<double>? sellFeeRatePct,
    Expression<double>? sellTaxRatePct,
    Expression<double>? dividendTaxRatePct,
    Expression<double>? marginInterestRatePct,
    Expression<bool>? excludeTradesFromSpending,
    Expression<bool>? countDividendAsIncome,
    Expression<bool>? deleted,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (walletPk != null) 'wallet_pk': walletPk,
      if (accountType != null) 'account_type': accountType,
      if (brokerBrandId != null) 'broker_brand_id': brokerBrandId,
      if (buyFeeRatePct != null) 'buy_fee_rate_pct': buyFeeRatePct,
      if (sellFeeRatePct != null) 'sell_fee_rate_pct': sellFeeRatePct,
      if (sellTaxRatePct != null) 'sell_tax_rate_pct': sellTaxRatePct,
      if (dividendTaxRatePct != null)
        'dividend_tax_rate_pct': dividendTaxRatePct,
      if (marginInterestRatePct != null)
        'margin_interest_rate_pct': marginInterestRatePct,
      if (excludeTradesFromSpending != null)
        'exclude_trades_from_spending': excludeTradesFromSpending,
      if (countDividendAsIncome != null)
        'count_dividend_as_income': countDividendAsIncome,
      if (deleted != null) 'deleted': deleted,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WalletStockConfigsCompanion copyWith(
      {Value<String>? walletPk,
      Value<String>? accountType,
      Value<String?>? brokerBrandId,
      Value<double>? buyFeeRatePct,
      Value<double>? sellFeeRatePct,
      Value<double>? sellTaxRatePct,
      Value<double>? dividendTaxRatePct,
      Value<double>? marginInterestRatePct,
      Value<bool>? excludeTradesFromSpending,
      Value<bool>? countDividendAsIncome,
      Value<bool>? deleted,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return WalletStockConfigsCompanion(
      walletPk: walletPk ?? this.walletPk,
      accountType: accountType ?? this.accountType,
      brokerBrandId: brokerBrandId ?? this.brokerBrandId,
      buyFeeRatePct: buyFeeRatePct ?? this.buyFeeRatePct,
      sellFeeRatePct: sellFeeRatePct ?? this.sellFeeRatePct,
      sellTaxRatePct: sellTaxRatePct ?? this.sellTaxRatePct,
      dividendTaxRatePct: dividendTaxRatePct ?? this.dividendTaxRatePct,
      marginInterestRatePct:
          marginInterestRatePct ?? this.marginInterestRatePct,
      excludeTradesFromSpending:
          excludeTradesFromSpending ?? this.excludeTradesFromSpending,
      countDividendAsIncome:
          countDividendAsIncome ?? this.countDividendAsIncome,
      deleted: deleted ?? this.deleted,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (walletPk.present) {
      map['wallet_pk'] = Variable<String>(walletPk.value);
    }
    if (accountType.present) {
      map['account_type'] = Variable<String>(accountType.value);
    }
    if (brokerBrandId.present) {
      map['broker_brand_id'] = Variable<String>(brokerBrandId.value);
    }
    if (buyFeeRatePct.present) {
      map['buy_fee_rate_pct'] = Variable<double>(buyFeeRatePct.value);
    }
    if (sellFeeRatePct.present) {
      map['sell_fee_rate_pct'] = Variable<double>(sellFeeRatePct.value);
    }
    if (sellTaxRatePct.present) {
      map['sell_tax_rate_pct'] = Variable<double>(sellTaxRatePct.value);
    }
    if (dividendTaxRatePct.present) {
      map['dividend_tax_rate_pct'] = Variable<double>(dividendTaxRatePct.value);
    }
    if (marginInterestRatePct.present) {
      map['margin_interest_rate_pct'] =
          Variable<double>(marginInterestRatePct.value);
    }
    if (excludeTradesFromSpending.present) {
      map['exclude_trades_from_spending'] =
          Variable<bool>(excludeTradesFromSpending.value);
    }
    if (countDividendAsIncome.present) {
      map['count_dividend_as_income'] =
          Variable<bool>(countDividendAsIncome.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WalletStockConfigsCompanion(')
          ..write('walletPk: $walletPk, ')
          ..write('accountType: $accountType, ')
          ..write('brokerBrandId: $brokerBrandId, ')
          ..write('buyFeeRatePct: $buyFeeRatePct, ')
          ..write('sellFeeRatePct: $sellFeeRatePct, ')
          ..write('sellTaxRatePct: $sellTaxRatePct, ')
          ..write('dividendTaxRatePct: $dividendTaxRatePct, ')
          ..write('marginInterestRatePct: $marginInterestRatePct, ')
          ..write('excludeTradesFromSpending: $excludeTradesFromSpending, ')
          ..write('countDividendAsIncome: $countDividendAsIncome, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StockTradesTable extends StockTrades
    with TableInfo<$StockTradesTable, StockTradeEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StockTradesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _walletFkMeta =
      const VerificationMeta('walletFk');
  @override
  late final GeneratedColumn<String> walletFk = GeneratedColumn<String>(
      'wallet_fk', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _symbolMeta = const VerificationMeta('symbol');
  @override
  late final GeneratedColumn<String> symbol = GeneratedColumn<String>(
      'symbol', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sideMeta = const VerificationMeta('side');
  @override
  late final GeneratedColumn<String> side = GeneratedColumn<String>(
      'side', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _quantityMeta =
      const VerificationMeta('quantity');
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
      'quantity', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _priceVndMeta =
      const VerificationMeta('priceVnd');
  @override
  late final GeneratedColumn<int> priceVnd = GeneratedColumn<int>(
      'price_vnd', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _grossAmountVndMeta =
      const VerificationMeta('grossAmountVnd');
  @override
  late final GeneratedColumn<int> grossAmountVnd = GeneratedColumn<int>(
      'gross_amount_vnd', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _feeVndMeta = const VerificationMeta('feeVnd');
  @override
  late final GeneratedColumn<int> feeVnd = GeneratedColumn<int>(
      'fee_vnd', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _taxVndMeta = const VerificationMeta('taxVnd');
  @override
  late final GeneratedColumn<int> taxVnd = GeneratedColumn<int>(
      'tax_vnd', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _syncCashMeta =
      const VerificationMeta('syncCash');
  @override
  late final GeneratedColumn<bool> syncCash = GeneratedColumn<bool>(
      'sync_cash', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("sync_cash" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _linkedTransactionFkMeta =
      const VerificationMeta('linkedTransactionFk');
  @override
  late final GeneratedColumn<String> linkedTransactionFk =
      GeneratedColumn<String>('linked_transaction_fk', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _executedAtMeta =
      const VerificationMeta('executedAt');
  @override
  late final GeneratedColumn<DateTime> executedAt = GeneratedColumn<DateTime>(
      'executed_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _settleAtMeta =
      const VerificationMeta('settleAt');
  @override
  late final GeneratedColumn<DateTime> settleAt = GeneratedColumn<DateTime>(
      'settle_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _deletedMeta =
      const VerificationMeta('deleted');
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
      'deleted', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("deleted" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        walletFk,
        symbol,
        side,
        quantity,
        priceVnd,
        grossAmountVnd,
        feeVnd,
        taxVnd,
        syncCash,
        linkedTransactionFk,
        executedAt,
        settleAt,
        note,
        deleted,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stock_trades';
  @override
  VerificationContext validateIntegrity(Insertable<StockTradeEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('wallet_fk')) {
      context.handle(_walletFkMeta,
          walletFk.isAcceptableOrUnknown(data['wallet_fk']!, _walletFkMeta));
    } else if (isInserting) {
      context.missing(_walletFkMeta);
    }
    if (data.containsKey('symbol')) {
      context.handle(_symbolMeta,
          symbol.isAcceptableOrUnknown(data['symbol']!, _symbolMeta));
    } else if (isInserting) {
      context.missing(_symbolMeta);
    }
    if (data.containsKey('side')) {
      context.handle(
          _sideMeta, side.isAcceptableOrUnknown(data['side']!, _sideMeta));
    } else if (isInserting) {
      context.missing(_sideMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(_quantityMeta,
          quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta));
    }
    if (data.containsKey('price_vnd')) {
      context.handle(_priceVndMeta,
          priceVnd.isAcceptableOrUnknown(data['price_vnd']!, _priceVndMeta));
    }
    if (data.containsKey('gross_amount_vnd')) {
      context.handle(
          _grossAmountVndMeta,
          grossAmountVnd.isAcceptableOrUnknown(
              data['gross_amount_vnd']!, _grossAmountVndMeta));
    }
    if (data.containsKey('fee_vnd')) {
      context.handle(_feeVndMeta,
          feeVnd.isAcceptableOrUnknown(data['fee_vnd']!, _feeVndMeta));
    }
    if (data.containsKey('tax_vnd')) {
      context.handle(_taxVndMeta,
          taxVnd.isAcceptableOrUnknown(data['tax_vnd']!, _taxVndMeta));
    }
    if (data.containsKey('sync_cash')) {
      context.handle(_syncCashMeta,
          syncCash.isAcceptableOrUnknown(data['sync_cash']!, _syncCashMeta));
    }
    if (data.containsKey('linked_transaction_fk')) {
      context.handle(
          _linkedTransactionFkMeta,
          linkedTransactionFk.isAcceptableOrUnknown(
              data['linked_transaction_fk']!, _linkedTransactionFkMeta));
    }
    if (data.containsKey('executed_at')) {
      context.handle(
          _executedAtMeta,
          executedAt.isAcceptableOrUnknown(
              data['executed_at']!, _executedAtMeta));
    } else if (isInserting) {
      context.missing(_executedAtMeta);
    }
    if (data.containsKey('settle_at')) {
      context.handle(_settleAtMeta,
          settleAt.isAcceptableOrUnknown(data['settle_at']!, _settleAtMeta));
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('deleted')) {
      context.handle(_deletedMeta,
          deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StockTradeEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StockTradeEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      walletFk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_fk'])!,
      symbol: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}symbol'])!,
      side: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}side'])!,
      quantity: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}quantity'])!,
      priceVnd: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}price_vnd'])!,
      grossAmountVnd: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}gross_amount_vnd'])!,
      feeVnd: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}fee_vnd'])!,
      taxVnd: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tax_vnd'])!,
      syncCash: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}sync_cash'])!,
      linkedTransactionFk: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}linked_transaction_fk']),
      executedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}executed_at'])!,
      settleAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}settle_at']),
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note'])!,
      deleted: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}deleted'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $StockTradesTable createAlias(String alias) {
    return $StockTradesTable(attachedDatabase, alias);
  }
}

class StockTradeEntry extends DataClass implements Insertable<StockTradeEntry> {
  final String id;
  final String walletFk;
  final String symbol;
  final String side;
  final int quantity;
  final int priceVnd;
  final int grossAmountVnd;
  final int feeVnd;
  final int taxVnd;
  final bool syncCash;
  final String? linkedTransactionFk;
  final DateTime executedAt;
  final DateTime? settleAt;
  final String note;
  final bool deleted;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StockTradeEntry(
      {required this.id,
      required this.walletFk,
      required this.symbol,
      required this.side,
      required this.quantity,
      required this.priceVnd,
      required this.grossAmountVnd,
      required this.feeVnd,
      required this.taxVnd,
      required this.syncCash,
      this.linkedTransactionFk,
      required this.executedAt,
      this.settleAt,
      required this.note,
      required this.deleted,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['wallet_fk'] = Variable<String>(walletFk);
    map['symbol'] = Variable<String>(symbol);
    map['side'] = Variable<String>(side);
    map['quantity'] = Variable<int>(quantity);
    map['price_vnd'] = Variable<int>(priceVnd);
    map['gross_amount_vnd'] = Variable<int>(grossAmountVnd);
    map['fee_vnd'] = Variable<int>(feeVnd);
    map['tax_vnd'] = Variable<int>(taxVnd);
    map['sync_cash'] = Variable<bool>(syncCash);
    if (!nullToAbsent || linkedTransactionFk != null) {
      map['linked_transaction_fk'] = Variable<String>(linkedTransactionFk);
    }
    map['executed_at'] = Variable<DateTime>(executedAt);
    if (!nullToAbsent || settleAt != null) {
      map['settle_at'] = Variable<DateTime>(settleAt);
    }
    map['note'] = Variable<String>(note);
    map['deleted'] = Variable<bool>(deleted);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StockTradesCompanion toCompanion(bool nullToAbsent) {
    return StockTradesCompanion(
      id: Value(id),
      walletFk: Value(walletFk),
      symbol: Value(symbol),
      side: Value(side),
      quantity: Value(quantity),
      priceVnd: Value(priceVnd),
      grossAmountVnd: Value(grossAmountVnd),
      feeVnd: Value(feeVnd),
      taxVnd: Value(taxVnd),
      syncCash: Value(syncCash),
      linkedTransactionFk: linkedTransactionFk == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedTransactionFk),
      executedAt: Value(executedAt),
      settleAt: settleAt == null && nullToAbsent
          ? const Value.absent()
          : Value(settleAt),
      note: Value(note),
      deleted: Value(deleted),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StockTradeEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StockTradeEntry(
      id: serializer.fromJson<String>(json['id']),
      walletFk: serializer.fromJson<String>(json['walletFk']),
      symbol: serializer.fromJson<String>(json['symbol']),
      side: serializer.fromJson<String>(json['side']),
      quantity: serializer.fromJson<int>(json['quantity']),
      priceVnd: serializer.fromJson<int>(json['priceVnd']),
      grossAmountVnd: serializer.fromJson<int>(json['grossAmountVnd']),
      feeVnd: serializer.fromJson<int>(json['feeVnd']),
      taxVnd: serializer.fromJson<int>(json['taxVnd']),
      syncCash: serializer.fromJson<bool>(json['syncCash']),
      linkedTransactionFk:
          serializer.fromJson<String?>(json['linkedTransactionFk']),
      executedAt: serializer.fromJson<DateTime>(json['executedAt']),
      settleAt: serializer.fromJson<DateTime?>(json['settleAt']),
      note: serializer.fromJson<String>(json['note']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'walletFk': serializer.toJson<String>(walletFk),
      'symbol': serializer.toJson<String>(symbol),
      'side': serializer.toJson<String>(side),
      'quantity': serializer.toJson<int>(quantity),
      'priceVnd': serializer.toJson<int>(priceVnd),
      'grossAmountVnd': serializer.toJson<int>(grossAmountVnd),
      'feeVnd': serializer.toJson<int>(feeVnd),
      'taxVnd': serializer.toJson<int>(taxVnd),
      'syncCash': serializer.toJson<bool>(syncCash),
      'linkedTransactionFk': serializer.toJson<String?>(linkedTransactionFk),
      'executedAt': serializer.toJson<DateTime>(executedAt),
      'settleAt': serializer.toJson<DateTime?>(settleAt),
      'note': serializer.toJson<String>(note),
      'deleted': serializer.toJson<bool>(deleted),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StockTradeEntry copyWith(
          {String? id,
          String? walletFk,
          String? symbol,
          String? side,
          int? quantity,
          int? priceVnd,
          int? grossAmountVnd,
          int? feeVnd,
          int? taxVnd,
          bool? syncCash,
          Value<String?> linkedTransactionFk = const Value.absent(),
          DateTime? executedAt,
          Value<DateTime?> settleAt = const Value.absent(),
          String? note,
          bool? deleted,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      StockTradeEntry(
        id: id ?? this.id,
        walletFk: walletFk ?? this.walletFk,
        symbol: symbol ?? this.symbol,
        side: side ?? this.side,
        quantity: quantity ?? this.quantity,
        priceVnd: priceVnd ?? this.priceVnd,
        grossAmountVnd: grossAmountVnd ?? this.grossAmountVnd,
        feeVnd: feeVnd ?? this.feeVnd,
        taxVnd: taxVnd ?? this.taxVnd,
        syncCash: syncCash ?? this.syncCash,
        linkedTransactionFk: linkedTransactionFk.present
            ? linkedTransactionFk.value
            : this.linkedTransactionFk,
        executedAt: executedAt ?? this.executedAt,
        settleAt: settleAt.present ? settleAt.value : this.settleAt,
        note: note ?? this.note,
        deleted: deleted ?? this.deleted,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  @override
  String toString() {
    return (StringBuffer('StockTradeEntry(')
          ..write('id: $id, ')
          ..write('walletFk: $walletFk, ')
          ..write('symbol: $symbol, ')
          ..write('side: $side, ')
          ..write('quantity: $quantity, ')
          ..write('priceVnd: $priceVnd, ')
          ..write('grossAmountVnd: $grossAmountVnd, ')
          ..write('feeVnd: $feeVnd, ')
          ..write('taxVnd: $taxVnd, ')
          ..write('syncCash: $syncCash, ')
          ..write('linkedTransactionFk: $linkedTransactionFk, ')
          ..write('executedAt: $executedAt, ')
          ..write('settleAt: $settleAt, ')
          ..write('note: $note, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      walletFk,
      symbol,
      side,
      quantity,
      priceVnd,
      grossAmountVnd,
      feeVnd,
      taxVnd,
      syncCash,
      linkedTransactionFk,
      executedAt,
      settleAt,
      note,
      deleted,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StockTradeEntry &&
          other.id == this.id &&
          other.walletFk == this.walletFk &&
          other.symbol == this.symbol &&
          other.side == this.side &&
          other.quantity == this.quantity &&
          other.priceVnd == this.priceVnd &&
          other.grossAmountVnd == this.grossAmountVnd &&
          other.feeVnd == this.feeVnd &&
          other.taxVnd == this.taxVnd &&
          other.syncCash == this.syncCash &&
          other.linkedTransactionFk == this.linkedTransactionFk &&
          other.executedAt == this.executedAt &&
          other.settleAt == this.settleAt &&
          other.note == this.note &&
          other.deleted == this.deleted &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StockTradesCompanion extends UpdateCompanion<StockTradeEntry> {
  final Value<String> id;
  final Value<String> walletFk;
  final Value<String> symbol;
  final Value<String> side;
  final Value<int> quantity;
  final Value<int> priceVnd;
  final Value<int> grossAmountVnd;
  final Value<int> feeVnd;
  final Value<int> taxVnd;
  final Value<bool> syncCash;
  final Value<String?> linkedTransactionFk;
  final Value<DateTime> executedAt;
  final Value<DateTime?> settleAt;
  final Value<String> note;
  final Value<bool> deleted;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StockTradesCompanion({
    this.id = const Value.absent(),
    this.walletFk = const Value.absent(),
    this.symbol = const Value.absent(),
    this.side = const Value.absent(),
    this.quantity = const Value.absent(),
    this.priceVnd = const Value.absent(),
    this.grossAmountVnd = const Value.absent(),
    this.feeVnd = const Value.absent(),
    this.taxVnd = const Value.absent(),
    this.syncCash = const Value.absent(),
    this.linkedTransactionFk = const Value.absent(),
    this.executedAt = const Value.absent(),
    this.settleAt = const Value.absent(),
    this.note = const Value.absent(),
    this.deleted = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StockTradesCompanion.insert({
    required String id,
    required String walletFk,
    required String symbol,
    required String side,
    this.quantity = const Value.absent(),
    this.priceVnd = const Value.absent(),
    this.grossAmountVnd = const Value.absent(),
    this.feeVnd = const Value.absent(),
    this.taxVnd = const Value.absent(),
    this.syncCash = const Value.absent(),
    this.linkedTransactionFk = const Value.absent(),
    required DateTime executedAt,
    this.settleAt = const Value.absent(),
    this.note = const Value.absent(),
    this.deleted = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        walletFk = Value(walletFk),
        symbol = Value(symbol),
        side = Value(side),
        executedAt = Value(executedAt),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<StockTradeEntry> custom({
    Expression<String>? id,
    Expression<String>? walletFk,
    Expression<String>? symbol,
    Expression<String>? side,
    Expression<int>? quantity,
    Expression<int>? priceVnd,
    Expression<int>? grossAmountVnd,
    Expression<int>? feeVnd,
    Expression<int>? taxVnd,
    Expression<bool>? syncCash,
    Expression<String>? linkedTransactionFk,
    Expression<DateTime>? executedAt,
    Expression<DateTime>? settleAt,
    Expression<String>? note,
    Expression<bool>? deleted,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (walletFk != null) 'wallet_fk': walletFk,
      if (symbol != null) 'symbol': symbol,
      if (side != null) 'side': side,
      if (quantity != null) 'quantity': quantity,
      if (priceVnd != null) 'price_vnd': priceVnd,
      if (grossAmountVnd != null) 'gross_amount_vnd': grossAmountVnd,
      if (feeVnd != null) 'fee_vnd': feeVnd,
      if (taxVnd != null) 'tax_vnd': taxVnd,
      if (syncCash != null) 'sync_cash': syncCash,
      if (linkedTransactionFk != null)
        'linked_transaction_fk': linkedTransactionFk,
      if (executedAt != null) 'executed_at': executedAt,
      if (settleAt != null) 'settle_at': settleAt,
      if (note != null) 'note': note,
      if (deleted != null) 'deleted': deleted,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StockTradesCompanion copyWith(
      {Value<String>? id,
      Value<String>? walletFk,
      Value<String>? symbol,
      Value<String>? side,
      Value<int>? quantity,
      Value<int>? priceVnd,
      Value<int>? grossAmountVnd,
      Value<int>? feeVnd,
      Value<int>? taxVnd,
      Value<bool>? syncCash,
      Value<String?>? linkedTransactionFk,
      Value<DateTime>? executedAt,
      Value<DateTime?>? settleAt,
      Value<String>? note,
      Value<bool>? deleted,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return StockTradesCompanion(
      id: id ?? this.id,
      walletFk: walletFk ?? this.walletFk,
      symbol: symbol ?? this.symbol,
      side: side ?? this.side,
      quantity: quantity ?? this.quantity,
      priceVnd: priceVnd ?? this.priceVnd,
      grossAmountVnd: grossAmountVnd ?? this.grossAmountVnd,
      feeVnd: feeVnd ?? this.feeVnd,
      taxVnd: taxVnd ?? this.taxVnd,
      syncCash: syncCash ?? this.syncCash,
      linkedTransactionFk: linkedTransactionFk ?? this.linkedTransactionFk,
      executedAt: executedAt ?? this.executedAt,
      settleAt: settleAt ?? this.settleAt,
      note: note ?? this.note,
      deleted: deleted ?? this.deleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (walletFk.present) {
      map['wallet_fk'] = Variable<String>(walletFk.value);
    }
    if (symbol.present) {
      map['symbol'] = Variable<String>(symbol.value);
    }
    if (side.present) {
      map['side'] = Variable<String>(side.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (priceVnd.present) {
      map['price_vnd'] = Variable<int>(priceVnd.value);
    }
    if (grossAmountVnd.present) {
      map['gross_amount_vnd'] = Variable<int>(grossAmountVnd.value);
    }
    if (feeVnd.present) {
      map['fee_vnd'] = Variable<int>(feeVnd.value);
    }
    if (taxVnd.present) {
      map['tax_vnd'] = Variable<int>(taxVnd.value);
    }
    if (syncCash.present) {
      map['sync_cash'] = Variable<bool>(syncCash.value);
    }
    if (linkedTransactionFk.present) {
      map['linked_transaction_fk'] =
          Variable<String>(linkedTransactionFk.value);
    }
    if (executedAt.present) {
      map['executed_at'] = Variable<DateTime>(executedAt.value);
    }
    if (settleAt.present) {
      map['settle_at'] = Variable<DateTime>(settleAt.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StockTradesCompanion(')
          ..write('id: $id, ')
          ..write('walletFk: $walletFk, ')
          ..write('symbol: $symbol, ')
          ..write('side: $side, ')
          ..write('quantity: $quantity, ')
          ..write('priceVnd: $priceVnd, ')
          ..write('grossAmountVnd: $grossAmountVnd, ')
          ..write('feeVnd: $feeVnd, ')
          ..write('taxVnd: $taxVnd, ')
          ..write('syncCash: $syncCash, ')
          ..write('linkedTransactionFk: $linkedTransactionFk, ')
          ..write('executedAt: $executedAt, ')
          ..write('settleAt: $settleAt, ')
          ..write('note: $note, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StockSymbolsCacheTable extends StockSymbolsCache
    with TableInfo<$StockSymbolsCacheTable, StockSymbolCacheEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StockSymbolsCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _symbolMeta = const VerificationMeta('symbol');
  @override
  late final GeneratedColumn<String> symbol = GeneratedColumn<String>(
      'symbol', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _organNameMeta =
      const VerificationMeta('organName');
  @override
  late final GeneratedColumn<String> organName = GeneratedColumn<String>(
      'organ_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _organShortNameMeta =
      const VerificationMeta('organShortName');
  @override
  late final GeneratedColumn<String> organShortName = GeneratedColumn<String>(
      'organ_short_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _enOrganNameMeta =
      const VerificationMeta('enOrganName');
  @override
  late final GeneratedColumn<String> enOrganName = GeneratedColumn<String>(
      'en_organ_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _boardMeta = const VerificationMeta('board');
  @override
  late final GeneratedColumn<String> board = GeneratedColumn<String>(
      'board', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _stockTypeMeta =
      const VerificationMeta('stockType');
  @override
  late final GeneratedColumn<String> stockType = GeneratedColumn<String>(
      'stock_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _icbCode2Meta =
      const VerificationMeta('icbCode2');
  @override
  late final GeneratedColumn<String> icbCode2 = GeneratedColumn<String>(
      'icb_code2', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        symbol,
        organName,
        organShortName,
        enOrganName,
        board,
        stockType,
        icbCode2,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stock_symbols_cache';
  @override
  VerificationContext validateIntegrity(
      Insertable<StockSymbolCacheEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('symbol')) {
      context.handle(_symbolMeta,
          symbol.isAcceptableOrUnknown(data['symbol']!, _symbolMeta));
    } else if (isInserting) {
      context.missing(_symbolMeta);
    }
    if (data.containsKey('organ_name')) {
      context.handle(_organNameMeta,
          organName.isAcceptableOrUnknown(data['organ_name']!, _organNameMeta));
    } else if (isInserting) {
      context.missing(_organNameMeta);
    }
    if (data.containsKey('organ_short_name')) {
      context.handle(
          _organShortNameMeta,
          organShortName.isAcceptableOrUnknown(
              data['organ_short_name']!, _organShortNameMeta));
    }
    if (data.containsKey('en_organ_name')) {
      context.handle(
          _enOrganNameMeta,
          enOrganName.isAcceptableOrUnknown(
              data['en_organ_name']!, _enOrganNameMeta));
    }
    if (data.containsKey('board')) {
      context.handle(
          _boardMeta, board.isAcceptableOrUnknown(data['board']!, _boardMeta));
    } else if (isInserting) {
      context.missing(_boardMeta);
    }
    if (data.containsKey('stock_type')) {
      context.handle(_stockTypeMeta,
          stockType.isAcceptableOrUnknown(data['stock_type']!, _stockTypeMeta));
    } else if (isInserting) {
      context.missing(_stockTypeMeta);
    }
    if (data.containsKey('icb_code2')) {
      context.handle(_icbCode2Meta,
          icbCode2.isAcceptableOrUnknown(data['icb_code2']!, _icbCode2Meta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {symbol};
  @override
  StockSymbolCacheEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StockSymbolCacheEntry(
      symbol: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}symbol'])!,
      organName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}organ_name'])!,
      organShortName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}organ_short_name'])!,
      enOrganName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}en_organ_name'])!,
      board: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}board'])!,
      stockType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stock_type'])!,
      icbCode2: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}icb_code2']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $StockSymbolsCacheTable createAlias(String alias) {
    return $StockSymbolsCacheTable(attachedDatabase, alias);
  }
}

class StockSymbolCacheEntry extends DataClass
    implements Insertable<StockSymbolCacheEntry> {
  final String symbol;
  final String organName;
  final String organShortName;
  final String enOrganName;
  final String board;
  final String stockType;
  final String? icbCode2;
  final DateTime updatedAt;
  const StockSymbolCacheEntry(
      {required this.symbol,
      required this.organName,
      required this.organShortName,
      required this.enOrganName,
      required this.board,
      required this.stockType,
      this.icbCode2,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['symbol'] = Variable<String>(symbol);
    map['organ_name'] = Variable<String>(organName);
    map['organ_short_name'] = Variable<String>(organShortName);
    map['en_organ_name'] = Variable<String>(enOrganName);
    map['board'] = Variable<String>(board);
    map['stock_type'] = Variable<String>(stockType);
    if (!nullToAbsent || icbCode2 != null) {
      map['icb_code2'] = Variable<String>(icbCode2);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StockSymbolsCacheCompanion toCompanion(bool nullToAbsent) {
    return StockSymbolsCacheCompanion(
      symbol: Value(symbol),
      organName: Value(organName),
      organShortName: Value(organShortName),
      enOrganName: Value(enOrganName),
      board: Value(board),
      stockType: Value(stockType),
      icbCode2: icbCode2 == null && nullToAbsent
          ? const Value.absent()
          : Value(icbCode2),
      updatedAt: Value(updatedAt),
    );
  }

  factory StockSymbolCacheEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StockSymbolCacheEntry(
      symbol: serializer.fromJson<String>(json['symbol']),
      organName: serializer.fromJson<String>(json['organName']),
      organShortName: serializer.fromJson<String>(json['organShortName']),
      enOrganName: serializer.fromJson<String>(json['enOrganName']),
      board: serializer.fromJson<String>(json['board']),
      stockType: serializer.fromJson<String>(json['stockType']),
      icbCode2: serializer.fromJson<String?>(json['icbCode2']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'symbol': serializer.toJson<String>(symbol),
      'organName': serializer.toJson<String>(organName),
      'organShortName': serializer.toJson<String>(organShortName),
      'enOrganName': serializer.toJson<String>(enOrganName),
      'board': serializer.toJson<String>(board),
      'stockType': serializer.toJson<String>(stockType),
      'icbCode2': serializer.toJson<String?>(icbCode2),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StockSymbolCacheEntry copyWith(
          {String? symbol,
          String? organName,
          String? organShortName,
          String? enOrganName,
          String? board,
          String? stockType,
          Value<String?> icbCode2 = const Value.absent(),
          DateTime? updatedAt}) =>
      StockSymbolCacheEntry(
        symbol: symbol ?? this.symbol,
        organName: organName ?? this.organName,
        organShortName: organShortName ?? this.organShortName,
        enOrganName: enOrganName ?? this.enOrganName,
        board: board ?? this.board,
        stockType: stockType ?? this.stockType,
        icbCode2: icbCode2.present ? icbCode2.value : this.icbCode2,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  @override
  String toString() {
    return (StringBuffer('StockSymbolCacheEntry(')
          ..write('symbol: $symbol, ')
          ..write('organName: $organName, ')
          ..write('organShortName: $organShortName, ')
          ..write('enOrganName: $enOrganName, ')
          ..write('board: $board, ')
          ..write('stockType: $stockType, ')
          ..write('icbCode2: $icbCode2, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(symbol, organName, organShortName,
      enOrganName, board, stockType, icbCode2, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StockSymbolCacheEntry &&
          other.symbol == this.symbol &&
          other.organName == this.organName &&
          other.organShortName == this.organShortName &&
          other.enOrganName == this.enOrganName &&
          other.board == this.board &&
          other.stockType == this.stockType &&
          other.icbCode2 == this.icbCode2 &&
          other.updatedAt == this.updatedAt);
}

class StockSymbolsCacheCompanion
    extends UpdateCompanion<StockSymbolCacheEntry> {
  final Value<String> symbol;
  final Value<String> organName;
  final Value<String> organShortName;
  final Value<String> enOrganName;
  final Value<String> board;
  final Value<String> stockType;
  final Value<String?> icbCode2;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StockSymbolsCacheCompanion({
    this.symbol = const Value.absent(),
    this.organName = const Value.absent(),
    this.organShortName = const Value.absent(),
    this.enOrganName = const Value.absent(),
    this.board = const Value.absent(),
    this.stockType = const Value.absent(),
    this.icbCode2 = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StockSymbolsCacheCompanion.insert({
    required String symbol,
    required String organName,
    this.organShortName = const Value.absent(),
    this.enOrganName = const Value.absent(),
    required String board,
    required String stockType,
    this.icbCode2 = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : symbol = Value(symbol),
        organName = Value(organName),
        board = Value(board),
        stockType = Value(stockType),
        updatedAt = Value(updatedAt);
  static Insertable<StockSymbolCacheEntry> custom({
    Expression<String>? symbol,
    Expression<String>? organName,
    Expression<String>? organShortName,
    Expression<String>? enOrganName,
    Expression<String>? board,
    Expression<String>? stockType,
    Expression<String>? icbCode2,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (symbol != null) 'symbol': symbol,
      if (organName != null) 'organ_name': organName,
      if (organShortName != null) 'organ_short_name': organShortName,
      if (enOrganName != null) 'en_organ_name': enOrganName,
      if (board != null) 'board': board,
      if (stockType != null) 'stock_type': stockType,
      if (icbCode2 != null) 'icb_code2': icbCode2,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StockSymbolsCacheCompanion copyWith(
      {Value<String>? symbol,
      Value<String>? organName,
      Value<String>? organShortName,
      Value<String>? enOrganName,
      Value<String>? board,
      Value<String>? stockType,
      Value<String?>? icbCode2,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return StockSymbolsCacheCompanion(
      symbol: symbol ?? this.symbol,
      organName: organName ?? this.organName,
      organShortName: organShortName ?? this.organShortName,
      enOrganName: enOrganName ?? this.enOrganName,
      board: board ?? this.board,
      stockType: stockType ?? this.stockType,
      icbCode2: icbCode2 ?? this.icbCode2,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (symbol.present) {
      map['symbol'] = Variable<String>(symbol.value);
    }
    if (organName.present) {
      map['organ_name'] = Variable<String>(organName.value);
    }
    if (organShortName.present) {
      map['organ_short_name'] = Variable<String>(organShortName.value);
    }
    if (enOrganName.present) {
      map['en_organ_name'] = Variable<String>(enOrganName.value);
    }
    if (board.present) {
      map['board'] = Variable<String>(board.value);
    }
    if (stockType.present) {
      map['stock_type'] = Variable<String>(stockType.value);
    }
    if (icbCode2.present) {
      map['icb_code2'] = Variable<String>(icbCode2.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StockSymbolsCacheCompanion(')
          ..write('symbol: $symbol, ')
          ..write('organName: $organName, ')
          ..write('organShortName: $organShortName, ')
          ..write('enOrganName: $enOrganName, ')
          ..write('board: $board, ')
          ..write('stockType: $stockType, ')
          ..write('icbCode2: $icbCode2, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StockQuotesCacheTable extends StockQuotesCache
    with TableInfo<$StockQuotesCacheTable, StockQuoteCacheEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StockQuotesCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _symbolMeta = const VerificationMeta('symbol');
  @override
  late final GeneratedColumn<String> symbol = GeneratedColumn<String>(
      'symbol', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _isIndexMeta =
      const VerificationMeta('isIndex');
  @override
  late final GeneratedColumn<bool> isIndex = GeneratedColumn<bool>(
      'is_index', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_index" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _priceMeta = const VerificationMeta('price');
  @override
  late final GeneratedColumn<double> price = GeneratedColumn<double>(
      'price', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _refPriceMeta =
      const VerificationMeta('refPrice');
  @override
  late final GeneratedColumn<double> refPrice = GeneratedColumn<double>(
      'ref_price', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _ceilingPriceMeta =
      const VerificationMeta('ceilingPrice');
  @override
  late final GeneratedColumn<double> ceilingPrice = GeneratedColumn<double>(
      'ceiling_price', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _floorPriceMeta =
      const VerificationMeta('floorPrice');
  @override
  late final GeneratedColumn<double> floorPrice = GeneratedColumn<double>(
      'floor_price', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _openPriceMeta =
      const VerificationMeta('openPrice');
  @override
  late final GeneratedColumn<double> openPrice = GeneratedColumn<double>(
      'open_price', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _highPriceMeta =
      const VerificationMeta('highPrice');
  @override
  late final GeneratedColumn<double> highPrice = GeneratedColumn<double>(
      'high_price', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _lowPriceMeta =
      const VerificationMeta('lowPrice');
  @override
  late final GeneratedColumn<double> lowPrice = GeneratedColumn<double>(
      'low_price', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _changeMeta = const VerificationMeta('change');
  @override
  late final GeneratedColumn<double> change = GeneratedColumn<double>(
      'change', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _changePctMeta =
      const VerificationMeta('changePct');
  @override
  late final GeneratedColumn<double> changePct = GeneratedColumn<double>(
      'change_pct', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _volumeMeta = const VerificationMeta('volume');
  @override
  late final GeneratedColumn<int> volume = GeneratedColumn<int>(
      'volume', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _valueMillionVndMeta =
      const VerificationMeta('valueMillionVnd');
  @override
  late final GeneratedColumn<double> valueMillionVnd = GeneratedColumn<double>(
      'value_million_vnd', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _foreignBuyVolumeMeta =
      const VerificationMeta('foreignBuyVolume');
  @override
  late final GeneratedColumn<double> foreignBuyVolume = GeneratedColumn<double>(
      'foreign_buy_volume', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _foreignSellVolumeMeta =
      const VerificationMeta('foreignSellVolume');
  @override
  late final GeneratedColumn<double> foreignSellVolume =
      GeneratedColumn<double>('foreign_sell_volume', aliasedName, false,
          type: DriftSqlType.double,
          requiredDuringInsert: false,
          defaultValue: const Constant(0));
  static const VerificationMeta _sessionMeta =
      const VerificationMeta('session');
  @override
  late final GeneratedColumn<String> session = GeneratedColumn<String>(
      'session', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _marketTimeMeta =
      const VerificationMeta('marketTime');
  @override
  late final GeneratedColumn<DateTime> marketTime = GeneratedColumn<DateTime>(
      'market_time', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _fetchedAtMeta =
      const VerificationMeta('fetchedAt');
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
      'fetched_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        symbol,
        isIndex,
        price,
        refPrice,
        ceilingPrice,
        floorPrice,
        openPrice,
        highPrice,
        lowPrice,
        change,
        changePct,
        volume,
        valueMillionVnd,
        foreignBuyVolume,
        foreignSellVolume,
        session,
        source,
        marketTime,
        fetchedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stock_quotes_cache';
  @override
  VerificationContext validateIntegrity(
      Insertable<StockQuoteCacheEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('symbol')) {
      context.handle(_symbolMeta,
          symbol.isAcceptableOrUnknown(data['symbol']!, _symbolMeta));
    } else if (isInserting) {
      context.missing(_symbolMeta);
    }
    if (data.containsKey('is_index')) {
      context.handle(_isIndexMeta,
          isIndex.isAcceptableOrUnknown(data['is_index']!, _isIndexMeta));
    }
    if (data.containsKey('price')) {
      context.handle(
          _priceMeta, price.isAcceptableOrUnknown(data['price']!, _priceMeta));
    } else if (isInserting) {
      context.missing(_priceMeta);
    }
    if (data.containsKey('ref_price')) {
      context.handle(_refPriceMeta,
          refPrice.isAcceptableOrUnknown(data['ref_price']!, _refPriceMeta));
    }
    if (data.containsKey('ceiling_price')) {
      context.handle(
          _ceilingPriceMeta,
          ceilingPrice.isAcceptableOrUnknown(
              data['ceiling_price']!, _ceilingPriceMeta));
    }
    if (data.containsKey('floor_price')) {
      context.handle(
          _floorPriceMeta,
          floorPrice.isAcceptableOrUnknown(
              data['floor_price']!, _floorPriceMeta));
    }
    if (data.containsKey('open_price')) {
      context.handle(_openPriceMeta,
          openPrice.isAcceptableOrUnknown(data['open_price']!, _openPriceMeta));
    }
    if (data.containsKey('high_price')) {
      context.handle(_highPriceMeta,
          highPrice.isAcceptableOrUnknown(data['high_price']!, _highPriceMeta));
    }
    if (data.containsKey('low_price')) {
      context.handle(_lowPriceMeta,
          lowPrice.isAcceptableOrUnknown(data['low_price']!, _lowPriceMeta));
    }
    if (data.containsKey('change')) {
      context.handle(_changeMeta,
          change.isAcceptableOrUnknown(data['change']!, _changeMeta));
    }
    if (data.containsKey('change_pct')) {
      context.handle(_changePctMeta,
          changePct.isAcceptableOrUnknown(data['change_pct']!, _changePctMeta));
    }
    if (data.containsKey('volume')) {
      context.handle(_volumeMeta,
          volume.isAcceptableOrUnknown(data['volume']!, _volumeMeta));
    }
    if (data.containsKey('value_million_vnd')) {
      context.handle(
          _valueMillionVndMeta,
          valueMillionVnd.isAcceptableOrUnknown(
              data['value_million_vnd']!, _valueMillionVndMeta));
    }
    if (data.containsKey('foreign_buy_volume')) {
      context.handle(
          _foreignBuyVolumeMeta,
          foreignBuyVolume.isAcceptableOrUnknown(
              data['foreign_buy_volume']!, _foreignBuyVolumeMeta));
    }
    if (data.containsKey('foreign_sell_volume')) {
      context.handle(
          _foreignSellVolumeMeta,
          foreignSellVolume.isAcceptableOrUnknown(
              data['foreign_sell_volume']!, _foreignSellVolumeMeta));
    }
    if (data.containsKey('session')) {
      context.handle(_sessionMeta,
          session.isAcceptableOrUnknown(data['session']!, _sessionMeta));
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('market_time')) {
      context.handle(
          _marketTimeMeta,
          marketTime.isAcceptableOrUnknown(
              data['market_time']!, _marketTimeMeta));
    }
    if (data.containsKey('fetched_at')) {
      context.handle(_fetchedAtMeta,
          fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta));
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {symbol};
  @override
  StockQuoteCacheEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StockQuoteCacheEntry(
      symbol: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}symbol'])!,
      isIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_index'])!,
      price: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}price'])!,
      refPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}ref_price'])!,
      ceilingPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}ceiling_price'])!,
      floorPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}floor_price'])!,
      openPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}open_price'])!,
      highPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}high_price'])!,
      lowPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}low_price'])!,
      change: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}change'])!,
      changePct: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}change_pct'])!,
      volume: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}volume'])!,
      valueMillionVnd: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}value_million_vnd'])!,
      foreignBuyVolume: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}foreign_buy_volume'])!,
      foreignSellVolume: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}foreign_sell_volume'])!,
      session: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}session'])!,
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      marketTime: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}market_time']),
      fetchedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}fetched_at'])!,
    );
  }

  @override
  $StockQuotesCacheTable createAlias(String alias) {
    return $StockQuotesCacheTable(attachedDatabase, alias);
  }
}

class StockQuoteCacheEntry extends DataClass
    implements Insertable<StockQuoteCacheEntry> {
  final String symbol;
  final bool isIndex;
  final double price;
  final double refPrice;
  final double ceilingPrice;
  final double floorPrice;
  final double openPrice;
  final double highPrice;
  final double lowPrice;
  final double change;
  final double changePct;
  final int volume;
  final double valueMillionVnd;
  final double foreignBuyVolume;
  final double foreignSellVolume;
  final String session;
  final String source;
  final DateTime? marketTime;
  final DateTime fetchedAt;
  const StockQuoteCacheEntry(
      {required this.symbol,
      required this.isIndex,
      required this.price,
      required this.refPrice,
      required this.ceilingPrice,
      required this.floorPrice,
      required this.openPrice,
      required this.highPrice,
      required this.lowPrice,
      required this.change,
      required this.changePct,
      required this.volume,
      required this.valueMillionVnd,
      required this.foreignBuyVolume,
      required this.foreignSellVolume,
      required this.session,
      required this.source,
      this.marketTime,
      required this.fetchedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['symbol'] = Variable<String>(symbol);
    map['is_index'] = Variable<bool>(isIndex);
    map['price'] = Variable<double>(price);
    map['ref_price'] = Variable<double>(refPrice);
    map['ceiling_price'] = Variable<double>(ceilingPrice);
    map['floor_price'] = Variable<double>(floorPrice);
    map['open_price'] = Variable<double>(openPrice);
    map['high_price'] = Variable<double>(highPrice);
    map['low_price'] = Variable<double>(lowPrice);
    map['change'] = Variable<double>(change);
    map['change_pct'] = Variable<double>(changePct);
    map['volume'] = Variable<int>(volume);
    map['value_million_vnd'] = Variable<double>(valueMillionVnd);
    map['foreign_buy_volume'] = Variable<double>(foreignBuyVolume);
    map['foreign_sell_volume'] = Variable<double>(foreignSellVolume);
    map['session'] = Variable<String>(session);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || marketTime != null) {
      map['market_time'] = Variable<DateTime>(marketTime);
    }
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  StockQuotesCacheCompanion toCompanion(bool nullToAbsent) {
    return StockQuotesCacheCompanion(
      symbol: Value(symbol),
      isIndex: Value(isIndex),
      price: Value(price),
      refPrice: Value(refPrice),
      ceilingPrice: Value(ceilingPrice),
      floorPrice: Value(floorPrice),
      openPrice: Value(openPrice),
      highPrice: Value(highPrice),
      lowPrice: Value(lowPrice),
      change: Value(change),
      changePct: Value(changePct),
      volume: Value(volume),
      valueMillionVnd: Value(valueMillionVnd),
      foreignBuyVolume: Value(foreignBuyVolume),
      foreignSellVolume: Value(foreignSellVolume),
      session: Value(session),
      source: Value(source),
      marketTime: marketTime == null && nullToAbsent
          ? const Value.absent()
          : Value(marketTime),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory StockQuoteCacheEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StockQuoteCacheEntry(
      symbol: serializer.fromJson<String>(json['symbol']),
      isIndex: serializer.fromJson<bool>(json['isIndex']),
      price: serializer.fromJson<double>(json['price']),
      refPrice: serializer.fromJson<double>(json['refPrice']),
      ceilingPrice: serializer.fromJson<double>(json['ceilingPrice']),
      floorPrice: serializer.fromJson<double>(json['floorPrice']),
      openPrice: serializer.fromJson<double>(json['openPrice']),
      highPrice: serializer.fromJson<double>(json['highPrice']),
      lowPrice: serializer.fromJson<double>(json['lowPrice']),
      change: serializer.fromJson<double>(json['change']),
      changePct: serializer.fromJson<double>(json['changePct']),
      volume: serializer.fromJson<int>(json['volume']),
      valueMillionVnd: serializer.fromJson<double>(json['valueMillionVnd']),
      foreignBuyVolume: serializer.fromJson<double>(json['foreignBuyVolume']),
      foreignSellVolume: serializer.fromJson<double>(json['foreignSellVolume']),
      session: serializer.fromJson<String>(json['session']),
      source: serializer.fromJson<String>(json['source']),
      marketTime: serializer.fromJson<DateTime?>(json['marketTime']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'symbol': serializer.toJson<String>(symbol),
      'isIndex': serializer.toJson<bool>(isIndex),
      'price': serializer.toJson<double>(price),
      'refPrice': serializer.toJson<double>(refPrice),
      'ceilingPrice': serializer.toJson<double>(ceilingPrice),
      'floorPrice': serializer.toJson<double>(floorPrice),
      'openPrice': serializer.toJson<double>(openPrice),
      'highPrice': serializer.toJson<double>(highPrice),
      'lowPrice': serializer.toJson<double>(lowPrice),
      'change': serializer.toJson<double>(change),
      'changePct': serializer.toJson<double>(changePct),
      'volume': serializer.toJson<int>(volume),
      'valueMillionVnd': serializer.toJson<double>(valueMillionVnd),
      'foreignBuyVolume': serializer.toJson<double>(foreignBuyVolume),
      'foreignSellVolume': serializer.toJson<double>(foreignSellVolume),
      'session': serializer.toJson<String>(session),
      'source': serializer.toJson<String>(source),
      'marketTime': serializer.toJson<DateTime?>(marketTime),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  StockQuoteCacheEntry copyWith(
          {String? symbol,
          bool? isIndex,
          double? price,
          double? refPrice,
          double? ceilingPrice,
          double? floorPrice,
          double? openPrice,
          double? highPrice,
          double? lowPrice,
          double? change,
          double? changePct,
          int? volume,
          double? valueMillionVnd,
          double? foreignBuyVolume,
          double? foreignSellVolume,
          String? session,
          String? source,
          Value<DateTime?> marketTime = const Value.absent(),
          DateTime? fetchedAt}) =>
      StockQuoteCacheEntry(
        symbol: symbol ?? this.symbol,
        isIndex: isIndex ?? this.isIndex,
        price: price ?? this.price,
        refPrice: refPrice ?? this.refPrice,
        ceilingPrice: ceilingPrice ?? this.ceilingPrice,
        floorPrice: floorPrice ?? this.floorPrice,
        openPrice: openPrice ?? this.openPrice,
        highPrice: highPrice ?? this.highPrice,
        lowPrice: lowPrice ?? this.lowPrice,
        change: change ?? this.change,
        changePct: changePct ?? this.changePct,
        volume: volume ?? this.volume,
        valueMillionVnd: valueMillionVnd ?? this.valueMillionVnd,
        foreignBuyVolume: foreignBuyVolume ?? this.foreignBuyVolume,
        foreignSellVolume: foreignSellVolume ?? this.foreignSellVolume,
        session: session ?? this.session,
        source: source ?? this.source,
        marketTime: marketTime.present ? marketTime.value : this.marketTime,
        fetchedAt: fetchedAt ?? this.fetchedAt,
      );
  @override
  String toString() {
    return (StringBuffer('StockQuoteCacheEntry(')
          ..write('symbol: $symbol, ')
          ..write('isIndex: $isIndex, ')
          ..write('price: $price, ')
          ..write('refPrice: $refPrice, ')
          ..write('ceilingPrice: $ceilingPrice, ')
          ..write('floorPrice: $floorPrice, ')
          ..write('openPrice: $openPrice, ')
          ..write('highPrice: $highPrice, ')
          ..write('lowPrice: $lowPrice, ')
          ..write('change: $change, ')
          ..write('changePct: $changePct, ')
          ..write('volume: $volume, ')
          ..write('valueMillionVnd: $valueMillionVnd, ')
          ..write('foreignBuyVolume: $foreignBuyVolume, ')
          ..write('foreignSellVolume: $foreignSellVolume, ')
          ..write('session: $session, ')
          ..write('source: $source, ')
          ..write('marketTime: $marketTime, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      symbol,
      isIndex,
      price,
      refPrice,
      ceilingPrice,
      floorPrice,
      openPrice,
      highPrice,
      lowPrice,
      change,
      changePct,
      volume,
      valueMillionVnd,
      foreignBuyVolume,
      foreignSellVolume,
      session,
      source,
      marketTime,
      fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StockQuoteCacheEntry &&
          other.symbol == this.symbol &&
          other.isIndex == this.isIndex &&
          other.price == this.price &&
          other.refPrice == this.refPrice &&
          other.ceilingPrice == this.ceilingPrice &&
          other.floorPrice == this.floorPrice &&
          other.openPrice == this.openPrice &&
          other.highPrice == this.highPrice &&
          other.lowPrice == this.lowPrice &&
          other.change == this.change &&
          other.changePct == this.changePct &&
          other.volume == this.volume &&
          other.valueMillionVnd == this.valueMillionVnd &&
          other.foreignBuyVolume == this.foreignBuyVolume &&
          other.foreignSellVolume == this.foreignSellVolume &&
          other.session == this.session &&
          other.source == this.source &&
          other.marketTime == this.marketTime &&
          other.fetchedAt == this.fetchedAt);
}

class StockQuotesCacheCompanion extends UpdateCompanion<StockQuoteCacheEntry> {
  final Value<String> symbol;
  final Value<bool> isIndex;
  final Value<double> price;
  final Value<double> refPrice;
  final Value<double> ceilingPrice;
  final Value<double> floorPrice;
  final Value<double> openPrice;
  final Value<double> highPrice;
  final Value<double> lowPrice;
  final Value<double> change;
  final Value<double> changePct;
  final Value<int> volume;
  final Value<double> valueMillionVnd;
  final Value<double> foreignBuyVolume;
  final Value<double> foreignSellVolume;
  final Value<String> session;
  final Value<String> source;
  final Value<DateTime?> marketTime;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const StockQuotesCacheCompanion({
    this.symbol = const Value.absent(),
    this.isIndex = const Value.absent(),
    this.price = const Value.absent(),
    this.refPrice = const Value.absent(),
    this.ceilingPrice = const Value.absent(),
    this.floorPrice = const Value.absent(),
    this.openPrice = const Value.absent(),
    this.highPrice = const Value.absent(),
    this.lowPrice = const Value.absent(),
    this.change = const Value.absent(),
    this.changePct = const Value.absent(),
    this.volume = const Value.absent(),
    this.valueMillionVnd = const Value.absent(),
    this.foreignBuyVolume = const Value.absent(),
    this.foreignSellVolume = const Value.absent(),
    this.session = const Value.absent(),
    this.source = const Value.absent(),
    this.marketTime = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StockQuotesCacheCompanion.insert({
    required String symbol,
    this.isIndex = const Value.absent(),
    required double price,
    this.refPrice = const Value.absent(),
    this.ceilingPrice = const Value.absent(),
    this.floorPrice = const Value.absent(),
    this.openPrice = const Value.absent(),
    this.highPrice = const Value.absent(),
    this.lowPrice = const Value.absent(),
    this.change = const Value.absent(),
    this.changePct = const Value.absent(),
    this.volume = const Value.absent(),
    this.valueMillionVnd = const Value.absent(),
    this.foreignBuyVolume = const Value.absent(),
    this.foreignSellVolume = const Value.absent(),
    this.session = const Value.absent(),
    required String source,
    this.marketTime = const Value.absent(),
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  })  : symbol = Value(symbol),
        price = Value(price),
        source = Value(source),
        fetchedAt = Value(fetchedAt);
  static Insertable<StockQuoteCacheEntry> custom({
    Expression<String>? symbol,
    Expression<bool>? isIndex,
    Expression<double>? price,
    Expression<double>? refPrice,
    Expression<double>? ceilingPrice,
    Expression<double>? floorPrice,
    Expression<double>? openPrice,
    Expression<double>? highPrice,
    Expression<double>? lowPrice,
    Expression<double>? change,
    Expression<double>? changePct,
    Expression<int>? volume,
    Expression<double>? valueMillionVnd,
    Expression<double>? foreignBuyVolume,
    Expression<double>? foreignSellVolume,
    Expression<String>? session,
    Expression<String>? source,
    Expression<DateTime>? marketTime,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (symbol != null) 'symbol': symbol,
      if (isIndex != null) 'is_index': isIndex,
      if (price != null) 'price': price,
      if (refPrice != null) 'ref_price': refPrice,
      if (ceilingPrice != null) 'ceiling_price': ceilingPrice,
      if (floorPrice != null) 'floor_price': floorPrice,
      if (openPrice != null) 'open_price': openPrice,
      if (highPrice != null) 'high_price': highPrice,
      if (lowPrice != null) 'low_price': lowPrice,
      if (change != null) 'change': change,
      if (changePct != null) 'change_pct': changePct,
      if (volume != null) 'volume': volume,
      if (valueMillionVnd != null) 'value_million_vnd': valueMillionVnd,
      if (foreignBuyVolume != null) 'foreign_buy_volume': foreignBuyVolume,
      if (foreignSellVolume != null) 'foreign_sell_volume': foreignSellVolume,
      if (session != null) 'session': session,
      if (source != null) 'source': source,
      if (marketTime != null) 'market_time': marketTime,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StockQuotesCacheCompanion copyWith(
      {Value<String>? symbol,
      Value<bool>? isIndex,
      Value<double>? price,
      Value<double>? refPrice,
      Value<double>? ceilingPrice,
      Value<double>? floorPrice,
      Value<double>? openPrice,
      Value<double>? highPrice,
      Value<double>? lowPrice,
      Value<double>? change,
      Value<double>? changePct,
      Value<int>? volume,
      Value<double>? valueMillionVnd,
      Value<double>? foreignBuyVolume,
      Value<double>? foreignSellVolume,
      Value<String>? session,
      Value<String>? source,
      Value<DateTime?>? marketTime,
      Value<DateTime>? fetchedAt,
      Value<int>? rowid}) {
    return StockQuotesCacheCompanion(
      symbol: symbol ?? this.symbol,
      isIndex: isIndex ?? this.isIndex,
      price: price ?? this.price,
      refPrice: refPrice ?? this.refPrice,
      ceilingPrice: ceilingPrice ?? this.ceilingPrice,
      floorPrice: floorPrice ?? this.floorPrice,
      openPrice: openPrice ?? this.openPrice,
      highPrice: highPrice ?? this.highPrice,
      lowPrice: lowPrice ?? this.lowPrice,
      change: change ?? this.change,
      changePct: changePct ?? this.changePct,
      volume: volume ?? this.volume,
      valueMillionVnd: valueMillionVnd ?? this.valueMillionVnd,
      foreignBuyVolume: foreignBuyVolume ?? this.foreignBuyVolume,
      foreignSellVolume: foreignSellVolume ?? this.foreignSellVolume,
      session: session ?? this.session,
      source: source ?? this.source,
      marketTime: marketTime ?? this.marketTime,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (symbol.present) {
      map['symbol'] = Variable<String>(symbol.value);
    }
    if (isIndex.present) {
      map['is_index'] = Variable<bool>(isIndex.value);
    }
    if (price.present) {
      map['price'] = Variable<double>(price.value);
    }
    if (refPrice.present) {
      map['ref_price'] = Variable<double>(refPrice.value);
    }
    if (ceilingPrice.present) {
      map['ceiling_price'] = Variable<double>(ceilingPrice.value);
    }
    if (floorPrice.present) {
      map['floor_price'] = Variable<double>(floorPrice.value);
    }
    if (openPrice.present) {
      map['open_price'] = Variable<double>(openPrice.value);
    }
    if (highPrice.present) {
      map['high_price'] = Variable<double>(highPrice.value);
    }
    if (lowPrice.present) {
      map['low_price'] = Variable<double>(lowPrice.value);
    }
    if (change.present) {
      map['change'] = Variable<double>(change.value);
    }
    if (changePct.present) {
      map['change_pct'] = Variable<double>(changePct.value);
    }
    if (volume.present) {
      map['volume'] = Variable<int>(volume.value);
    }
    if (valueMillionVnd.present) {
      map['value_million_vnd'] = Variable<double>(valueMillionVnd.value);
    }
    if (foreignBuyVolume.present) {
      map['foreign_buy_volume'] = Variable<double>(foreignBuyVolume.value);
    }
    if (foreignSellVolume.present) {
      map['foreign_sell_volume'] = Variable<double>(foreignSellVolume.value);
    }
    if (session.present) {
      map['session'] = Variable<String>(session.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (marketTime.present) {
      map['market_time'] = Variable<DateTime>(marketTime.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StockQuotesCacheCompanion(')
          ..write('symbol: $symbol, ')
          ..write('isIndex: $isIndex, ')
          ..write('price: $price, ')
          ..write('refPrice: $refPrice, ')
          ..write('ceilingPrice: $ceilingPrice, ')
          ..write('floorPrice: $floorPrice, ')
          ..write('openPrice: $openPrice, ')
          ..write('highPrice: $highPrice, ')
          ..write('lowPrice: $lowPrice, ')
          ..write('change: $change, ')
          ..write('changePct: $changePct, ')
          ..write('volume: $volume, ')
          ..write('valueMillionVnd: $valueMillionVnd, ')
          ..write('foreignBuyVolume: $foreignBuyVolume, ')
          ..write('foreignSellVolume: $foreignSellVolume, ')
          ..write('session: $session, ')
          ..write('source: $source, ')
          ..write('marketTime: $marketTime, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StockOhlcvCacheTable extends StockOhlcvCache
    with TableInfo<$StockOhlcvCacheTable, StockOhlcvCacheEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StockOhlcvCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta =
      const VerificationMeta('cacheKey');
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
      'cache_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _symbolMeta = const VerificationMeta('symbol');
  @override
  late final GeneratedColumn<String> symbol = GeneratedColumn<String>(
      'symbol', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _resolutionMeta =
      const VerificationMeta('resolution');
  @override
  late final GeneratedColumn<String> resolution = GeneratedColumn<String>(
      'resolution', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _candlesJsonMeta =
      const VerificationMeta('candlesJson');
  @override
  late final GeneratedColumn<String> candlesJson = GeneratedColumn<String>(
      'candles_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _fetchedAtMeta =
      const VerificationMeta('fetchedAt');
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
      'fetched_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [cacheKey, symbol, resolution, candlesJson, source, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stock_ohlcv_cache';
  @override
  VerificationContext validateIntegrity(
      Insertable<StockOhlcvCacheEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(_cacheKeyMeta,
          cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta));
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('symbol')) {
      context.handle(_symbolMeta,
          symbol.isAcceptableOrUnknown(data['symbol']!, _symbolMeta));
    } else if (isInserting) {
      context.missing(_symbolMeta);
    }
    if (data.containsKey('resolution')) {
      context.handle(
          _resolutionMeta,
          resolution.isAcceptableOrUnknown(
              data['resolution']!, _resolutionMeta));
    } else if (isInserting) {
      context.missing(_resolutionMeta);
    }
    if (data.containsKey('candles_json')) {
      context.handle(
          _candlesJsonMeta,
          candlesJson.isAcceptableOrUnknown(
              data['candles_json']!, _candlesJsonMeta));
    } else if (isInserting) {
      context.missing(_candlesJsonMeta);
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(_fetchedAtMeta,
          fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta));
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  StockOhlcvCacheEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StockOhlcvCacheEntry(
      cacheKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cache_key'])!,
      symbol: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}symbol'])!,
      resolution: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}resolution'])!,
      candlesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}candles_json'])!,
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      fetchedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}fetched_at'])!,
    );
  }

  @override
  $StockOhlcvCacheTable createAlias(String alias) {
    return $StockOhlcvCacheTable(attachedDatabase, alias);
  }
}

class StockOhlcvCacheEntry extends DataClass
    implements Insertable<StockOhlcvCacheEntry> {
  final String cacheKey;
  final String symbol;
  final String resolution;
  final String candlesJson;
  final String source;
  final DateTime fetchedAt;
  const StockOhlcvCacheEntry(
      {required this.cacheKey,
      required this.symbol,
      required this.resolution,
      required this.candlesJson,
      required this.source,
      required this.fetchedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['symbol'] = Variable<String>(symbol);
    map['resolution'] = Variable<String>(resolution);
    map['candles_json'] = Variable<String>(candlesJson);
    map['source'] = Variable<String>(source);
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  StockOhlcvCacheCompanion toCompanion(bool nullToAbsent) {
    return StockOhlcvCacheCompanion(
      cacheKey: Value(cacheKey),
      symbol: Value(symbol),
      resolution: Value(resolution),
      candlesJson: Value(candlesJson),
      source: Value(source),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory StockOhlcvCacheEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StockOhlcvCacheEntry(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      symbol: serializer.fromJson<String>(json['symbol']),
      resolution: serializer.fromJson<String>(json['resolution']),
      candlesJson: serializer.fromJson<String>(json['candlesJson']),
      source: serializer.fromJson<String>(json['source']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'symbol': serializer.toJson<String>(symbol),
      'resolution': serializer.toJson<String>(resolution),
      'candlesJson': serializer.toJson<String>(candlesJson),
      'source': serializer.toJson<String>(source),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  StockOhlcvCacheEntry copyWith(
          {String? cacheKey,
          String? symbol,
          String? resolution,
          String? candlesJson,
          String? source,
          DateTime? fetchedAt}) =>
      StockOhlcvCacheEntry(
        cacheKey: cacheKey ?? this.cacheKey,
        symbol: symbol ?? this.symbol,
        resolution: resolution ?? this.resolution,
        candlesJson: candlesJson ?? this.candlesJson,
        source: source ?? this.source,
        fetchedAt: fetchedAt ?? this.fetchedAt,
      );
  @override
  String toString() {
    return (StringBuffer('StockOhlcvCacheEntry(')
          ..write('cacheKey: $cacheKey, ')
          ..write('symbol: $symbol, ')
          ..write('resolution: $resolution, ')
          ..write('candlesJson: $candlesJson, ')
          ..write('source: $source, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(cacheKey, symbol, resolution, candlesJson, source, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StockOhlcvCacheEntry &&
          other.cacheKey == this.cacheKey &&
          other.symbol == this.symbol &&
          other.resolution == this.resolution &&
          other.candlesJson == this.candlesJson &&
          other.source == this.source &&
          other.fetchedAt == this.fetchedAt);
}

class StockOhlcvCacheCompanion extends UpdateCompanion<StockOhlcvCacheEntry> {
  final Value<String> cacheKey;
  final Value<String> symbol;
  final Value<String> resolution;
  final Value<String> candlesJson;
  final Value<String> source;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const StockOhlcvCacheCompanion({
    this.cacheKey = const Value.absent(),
    this.symbol = const Value.absent(),
    this.resolution = const Value.absent(),
    this.candlesJson = const Value.absent(),
    this.source = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StockOhlcvCacheCompanion.insert({
    required String cacheKey,
    required String symbol,
    required String resolution,
    required String candlesJson,
    required String source,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  })  : cacheKey = Value(cacheKey),
        symbol = Value(symbol),
        resolution = Value(resolution),
        candlesJson = Value(candlesJson),
        source = Value(source),
        fetchedAt = Value(fetchedAt);
  static Insertable<StockOhlcvCacheEntry> custom({
    Expression<String>? cacheKey,
    Expression<String>? symbol,
    Expression<String>? resolution,
    Expression<String>? candlesJson,
    Expression<String>? source,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (symbol != null) 'symbol': symbol,
      if (resolution != null) 'resolution': resolution,
      if (candlesJson != null) 'candles_json': candlesJson,
      if (source != null) 'source': source,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StockOhlcvCacheCompanion copyWith(
      {Value<String>? cacheKey,
      Value<String>? symbol,
      Value<String>? resolution,
      Value<String>? candlesJson,
      Value<String>? source,
      Value<DateTime>? fetchedAt,
      Value<int>? rowid}) {
    return StockOhlcvCacheCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      symbol: symbol ?? this.symbol,
      resolution: resolution ?? this.resolution,
      candlesJson: candlesJson ?? this.candlesJson,
      source: source ?? this.source,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (symbol.present) {
      map['symbol'] = Variable<String>(symbol.value);
    }
    if (resolution.present) {
      map['resolution'] = Variable<String>(resolution.value);
    }
    if (candlesJson.present) {
      map['candles_json'] = Variable<String>(candlesJson.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StockOhlcvCacheCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('symbol: $symbol, ')
          ..write('resolution: $resolution, ')
          ..write('candlesJson: $candlesJson, ')
          ..write('source: $source, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PortfolioDailySnapshotsTable extends PortfolioDailySnapshots
    with TableInfo<$PortfolioDailySnapshotsTable, PortfolioDailySnapshotEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PortfolioDailySnapshotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _snapshotKeyMeta =
      const VerificationMeta('snapshotKey');
  @override
  late final GeneratedColumn<String> snapshotKey = GeneratedColumn<String>(
      'snapshot_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _walletPkMeta =
      const VerificationMeta('walletPk');
  @override
  late final GeneratedColumn<String> walletPk = GeneratedColumn<String>(
      'wallet_pk', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _dateIsoMeta =
      const VerificationMeta('dateIso');
  @override
  late final GeneratedColumn<String> dateIso = GeneratedColumn<String>(
      'date_iso', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cashVndMeta =
      const VerificationMeta('cashVnd');
  @override
  late final GeneratedColumn<int> cashVnd = GeneratedColumn<int>(
      'cash_vnd', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _stockMarketValueVndMeta =
      const VerificationMeta('stockMarketValueVnd');
  @override
  late final GeneratedColumn<int> stockMarketValueVnd = GeneratedColumn<int>(
      'stock_market_value_vnd', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _costBasisVndMeta =
      const VerificationMeta('costBasisVnd');
  @override
  late final GeneratedColumn<int> costBasisVnd = GeneratedColumn<int>(
      'cost_basis_vnd', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _marginDebtVndMeta =
      const VerificationMeta('marginDebtVnd');
  @override
  late final GeneratedColumn<int> marginDebtVnd = GeneratedColumn<int>(
      'margin_debt_vnd', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        snapshotKey,
        walletPk,
        dateIso,
        cashVnd,
        stockMarketValueVnd,
        costBasisVnd,
        marginDebtVnd,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'portfolio_daily_snapshots';
  @override
  VerificationContext validateIntegrity(
      Insertable<PortfolioDailySnapshotEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('snapshot_key')) {
      context.handle(
          _snapshotKeyMeta,
          snapshotKey.isAcceptableOrUnknown(
              data['snapshot_key']!, _snapshotKeyMeta));
    } else if (isInserting) {
      context.missing(_snapshotKeyMeta);
    }
    if (data.containsKey('wallet_pk')) {
      context.handle(_walletPkMeta,
          walletPk.isAcceptableOrUnknown(data['wallet_pk']!, _walletPkMeta));
    } else if (isInserting) {
      context.missing(_walletPkMeta);
    }
    if (data.containsKey('date_iso')) {
      context.handle(_dateIsoMeta,
          dateIso.isAcceptableOrUnknown(data['date_iso']!, _dateIsoMeta));
    } else if (isInserting) {
      context.missing(_dateIsoMeta);
    }
    if (data.containsKey('cash_vnd')) {
      context.handle(_cashVndMeta,
          cashVnd.isAcceptableOrUnknown(data['cash_vnd']!, _cashVndMeta));
    } else if (isInserting) {
      context.missing(_cashVndMeta);
    }
    if (data.containsKey('stock_market_value_vnd')) {
      context.handle(
          _stockMarketValueVndMeta,
          stockMarketValueVnd.isAcceptableOrUnknown(
              data['stock_market_value_vnd']!, _stockMarketValueVndMeta));
    } else if (isInserting) {
      context.missing(_stockMarketValueVndMeta);
    }
    if (data.containsKey('cost_basis_vnd')) {
      context.handle(
          _costBasisVndMeta,
          costBasisVnd.isAcceptableOrUnknown(
              data['cost_basis_vnd']!, _costBasisVndMeta));
    } else if (isInserting) {
      context.missing(_costBasisVndMeta);
    }
    if (data.containsKey('margin_debt_vnd')) {
      context.handle(
          _marginDebtVndMeta,
          marginDebtVnd.isAcceptableOrUnknown(
              data['margin_debt_vnd']!, _marginDebtVndMeta));
    } else if (isInserting) {
      context.missing(_marginDebtVndMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {snapshotKey};
  @override
  PortfolioDailySnapshotEntry map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PortfolioDailySnapshotEntry(
      snapshotKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snapshot_key'])!,
      walletPk: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wallet_pk'])!,
      dateIso: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}date_iso'])!,
      cashVnd: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cash_vnd'])!,
      stockMarketValueVnd: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}stock_market_value_vnd'])!,
      costBasisVnd: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cost_basis_vnd'])!,
      marginDebtVnd: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}margin_debt_vnd'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $PortfolioDailySnapshotsTable createAlias(String alias) {
    return $PortfolioDailySnapshotsTable(attachedDatabase, alias);
  }
}

class PortfolioDailySnapshotEntry extends DataClass
    implements Insertable<PortfolioDailySnapshotEntry> {
  final String snapshotKey;
  final String walletPk;
  final String dateIso;
  final int cashVnd;
  final int stockMarketValueVnd;
  final int costBasisVnd;
  final int marginDebtVnd;
  final DateTime updatedAt;
  const PortfolioDailySnapshotEntry(
      {required this.snapshotKey,
      required this.walletPk,
      required this.dateIso,
      required this.cashVnd,
      required this.stockMarketValueVnd,
      required this.costBasisVnd,
      required this.marginDebtVnd,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['snapshot_key'] = Variable<String>(snapshotKey);
    map['wallet_pk'] = Variable<String>(walletPk);
    map['date_iso'] = Variable<String>(dateIso);
    map['cash_vnd'] = Variable<int>(cashVnd);
    map['stock_market_value_vnd'] = Variable<int>(stockMarketValueVnd);
    map['cost_basis_vnd'] = Variable<int>(costBasisVnd);
    map['margin_debt_vnd'] = Variable<int>(marginDebtVnd);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PortfolioDailySnapshotsCompanion toCompanion(bool nullToAbsent) {
    return PortfolioDailySnapshotsCompanion(
      snapshotKey: Value(snapshotKey),
      walletPk: Value(walletPk),
      dateIso: Value(dateIso),
      cashVnd: Value(cashVnd),
      stockMarketValueVnd: Value(stockMarketValueVnd),
      costBasisVnd: Value(costBasisVnd),
      marginDebtVnd: Value(marginDebtVnd),
      updatedAt: Value(updatedAt),
    );
  }

  factory PortfolioDailySnapshotEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PortfolioDailySnapshotEntry(
      snapshotKey: serializer.fromJson<String>(json['snapshotKey']),
      walletPk: serializer.fromJson<String>(json['walletPk']),
      dateIso: serializer.fromJson<String>(json['dateIso']),
      cashVnd: serializer.fromJson<int>(json['cashVnd']),
      stockMarketValueVnd:
          serializer.fromJson<int>(json['stockMarketValueVnd']),
      costBasisVnd: serializer.fromJson<int>(json['costBasisVnd']),
      marginDebtVnd: serializer.fromJson<int>(json['marginDebtVnd']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'snapshotKey': serializer.toJson<String>(snapshotKey),
      'walletPk': serializer.toJson<String>(walletPk),
      'dateIso': serializer.toJson<String>(dateIso),
      'cashVnd': serializer.toJson<int>(cashVnd),
      'stockMarketValueVnd': serializer.toJson<int>(stockMarketValueVnd),
      'costBasisVnd': serializer.toJson<int>(costBasisVnd),
      'marginDebtVnd': serializer.toJson<int>(marginDebtVnd),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PortfolioDailySnapshotEntry copyWith(
          {String? snapshotKey,
          String? walletPk,
          String? dateIso,
          int? cashVnd,
          int? stockMarketValueVnd,
          int? costBasisVnd,
          int? marginDebtVnd,
          DateTime? updatedAt}) =>
      PortfolioDailySnapshotEntry(
        snapshotKey: snapshotKey ?? this.snapshotKey,
        walletPk: walletPk ?? this.walletPk,
        dateIso: dateIso ?? this.dateIso,
        cashVnd: cashVnd ?? this.cashVnd,
        stockMarketValueVnd: stockMarketValueVnd ?? this.stockMarketValueVnd,
        costBasisVnd: costBasisVnd ?? this.costBasisVnd,
        marginDebtVnd: marginDebtVnd ?? this.marginDebtVnd,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  @override
  String toString() {
    return (StringBuffer('PortfolioDailySnapshotEntry(')
          ..write('snapshotKey: $snapshotKey, ')
          ..write('walletPk: $walletPk, ')
          ..write('dateIso: $dateIso, ')
          ..write('cashVnd: $cashVnd, ')
          ..write('stockMarketValueVnd: $stockMarketValueVnd, ')
          ..write('costBasisVnd: $costBasisVnd, ')
          ..write('marginDebtVnd: $marginDebtVnd, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(snapshotKey, walletPk, dateIso, cashVnd,
      stockMarketValueVnd, costBasisVnd, marginDebtVnd, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PortfolioDailySnapshotEntry &&
          other.snapshotKey == this.snapshotKey &&
          other.walletPk == this.walletPk &&
          other.dateIso == this.dateIso &&
          other.cashVnd == this.cashVnd &&
          other.stockMarketValueVnd == this.stockMarketValueVnd &&
          other.costBasisVnd == this.costBasisVnd &&
          other.marginDebtVnd == this.marginDebtVnd &&
          other.updatedAt == this.updatedAt);
}

class PortfolioDailySnapshotsCompanion
    extends UpdateCompanion<PortfolioDailySnapshotEntry> {
  final Value<String> snapshotKey;
  final Value<String> walletPk;
  final Value<String> dateIso;
  final Value<int> cashVnd;
  final Value<int> stockMarketValueVnd;
  final Value<int> costBasisVnd;
  final Value<int> marginDebtVnd;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PortfolioDailySnapshotsCompanion({
    this.snapshotKey = const Value.absent(),
    this.walletPk = const Value.absent(),
    this.dateIso = const Value.absent(),
    this.cashVnd = const Value.absent(),
    this.stockMarketValueVnd = const Value.absent(),
    this.costBasisVnd = const Value.absent(),
    this.marginDebtVnd = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PortfolioDailySnapshotsCompanion.insert({
    required String snapshotKey,
    required String walletPk,
    required String dateIso,
    required int cashVnd,
    required int stockMarketValueVnd,
    required int costBasisVnd,
    required int marginDebtVnd,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : snapshotKey = Value(snapshotKey),
        walletPk = Value(walletPk),
        dateIso = Value(dateIso),
        cashVnd = Value(cashVnd),
        stockMarketValueVnd = Value(stockMarketValueVnd),
        costBasisVnd = Value(costBasisVnd),
        marginDebtVnd = Value(marginDebtVnd),
        updatedAt = Value(updatedAt);
  static Insertable<PortfolioDailySnapshotEntry> custom({
    Expression<String>? snapshotKey,
    Expression<String>? walletPk,
    Expression<String>? dateIso,
    Expression<int>? cashVnd,
    Expression<int>? stockMarketValueVnd,
    Expression<int>? costBasisVnd,
    Expression<int>? marginDebtVnd,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (snapshotKey != null) 'snapshot_key': snapshotKey,
      if (walletPk != null) 'wallet_pk': walletPk,
      if (dateIso != null) 'date_iso': dateIso,
      if (cashVnd != null) 'cash_vnd': cashVnd,
      if (stockMarketValueVnd != null)
        'stock_market_value_vnd': stockMarketValueVnd,
      if (costBasisVnd != null) 'cost_basis_vnd': costBasisVnd,
      if (marginDebtVnd != null) 'margin_debt_vnd': marginDebtVnd,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PortfolioDailySnapshotsCompanion copyWith(
      {Value<String>? snapshotKey,
      Value<String>? walletPk,
      Value<String>? dateIso,
      Value<int>? cashVnd,
      Value<int>? stockMarketValueVnd,
      Value<int>? costBasisVnd,
      Value<int>? marginDebtVnd,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return PortfolioDailySnapshotsCompanion(
      snapshotKey: snapshotKey ?? this.snapshotKey,
      walletPk: walletPk ?? this.walletPk,
      dateIso: dateIso ?? this.dateIso,
      cashVnd: cashVnd ?? this.cashVnd,
      stockMarketValueVnd: stockMarketValueVnd ?? this.stockMarketValueVnd,
      costBasisVnd: costBasisVnd ?? this.costBasisVnd,
      marginDebtVnd: marginDebtVnd ?? this.marginDebtVnd,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (snapshotKey.present) {
      map['snapshot_key'] = Variable<String>(snapshotKey.value);
    }
    if (walletPk.present) {
      map['wallet_pk'] = Variable<String>(walletPk.value);
    }
    if (dateIso.present) {
      map['date_iso'] = Variable<String>(dateIso.value);
    }
    if (cashVnd.present) {
      map['cash_vnd'] = Variable<int>(cashVnd.value);
    }
    if (stockMarketValueVnd.present) {
      map['stock_market_value_vnd'] = Variable<int>(stockMarketValueVnd.value);
    }
    if (costBasisVnd.present) {
      map['cost_basis_vnd'] = Variable<int>(costBasisVnd.value);
    }
    if (marginDebtVnd.present) {
      map['margin_debt_vnd'] = Variable<int>(marginDebtVnd.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PortfolioDailySnapshotsCompanion(')
          ..write('snapshotKey: $snapshotKey, ')
          ..write('walletPk: $walletPk, ')
          ..write('dateIso: $dateIso, ')
          ..write('cashVnd: $cashVnd, ')
          ..write('stockMarketValueVnd: $stockMarketValueVnd, ')
          ..write('costBasisVnd: $costBasisVnd, ')
          ..write('marginDebtVnd: $marginDebtVnd, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InstalledPluginsTable extends InstalledPlugins
    with TableInfo<$InstalledPluginsTable, InstalledPlugin> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InstalledPluginsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pluginIdMeta =
      const VerificationMeta('pluginId');
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
      'plugin_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _activeVersionMeta =
      const VerificationMeta('activeVersion');
  @override
  late final GeneratedColumn<String> activeVersion = GeneratedColumn<String>(
      'active_version', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _previousVersionMeta =
      const VerificationMeta('previousVersion');
  @override
  late final GeneratedColumn<String> previousVersion = GeneratedColumn<String>(
      'previous_version', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _pendingVersionMeta =
      const VerificationMeta('pendingVersion');
  @override
  late final GeneratedColumn<String> pendingVersion = GeneratedColumn<String>(
      'pending_version', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _installStateMeta =
      const VerificationMeta('installState');
  @override
  late final GeneratedColumn<String> installState = GeneratedColumn<String>(
      'install_state', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('active'));
  static const VerificationMeta _activeVerifiedMeta =
      const VerificationMeta('activeVerified');
  @override
  late final GeneratedColumn<bool> activeVerified = GeneratedColumn<bool>(
      'active_verified', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("active_verified" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _isOfficialSignedMeta =
      const VerificationMeta('isOfficialSigned');
  @override
  late final GeneratedColumn<bool> isOfficialSigned = GeneratedColumn<bool>(
      'is_official_signed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_official_signed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _manifestJsonMeta =
      const VerificationMeta('manifestJson');
  @override
  late final GeneratedColumn<String> manifestJson = GeneratedColumn<String>(
      'manifest_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _packageSha256Meta =
      const VerificationMeta('packageSha256');
  @override
  late final GeneratedColumn<String> packageSha256 = GeneratedColumn<String>(
      'package_sha256', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _installedAtMeta =
      const VerificationMeta('installedAt');
  @override
  late final GeneratedColumn<DateTime> installedAt = GeneratedColumn<DateTime>(
      'installed_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        pluginId,
        name,
        activeVersion,
        previousVersion,
        pendingVersion,
        installState,
        activeVerified,
        isOfficialSigned,
        enabled,
        manifestJson,
        packageSha256,
        installedAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'installed_plugins';
  @override
  VerificationContext validateIntegrity(Insertable<InstalledPlugin> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('plugin_id')) {
      context.handle(_pluginIdMeta,
          pluginId.isAcceptableOrUnknown(data['plugin_id']!, _pluginIdMeta));
    } else if (isInserting) {
      context.missing(_pluginIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('active_version')) {
      context.handle(
          _activeVersionMeta,
          activeVersion.isAcceptableOrUnknown(
              data['active_version']!, _activeVersionMeta));
    } else if (isInserting) {
      context.missing(_activeVersionMeta);
    }
    if (data.containsKey('previous_version')) {
      context.handle(
          _previousVersionMeta,
          previousVersion.isAcceptableOrUnknown(
              data['previous_version']!, _previousVersionMeta));
    }
    if (data.containsKey('pending_version')) {
      context.handle(
          _pendingVersionMeta,
          pendingVersion.isAcceptableOrUnknown(
              data['pending_version']!, _pendingVersionMeta));
    }
    if (data.containsKey('install_state')) {
      context.handle(
          _installStateMeta,
          installState.isAcceptableOrUnknown(
              data['install_state']!, _installStateMeta));
    }
    if (data.containsKey('active_verified')) {
      context.handle(
          _activeVerifiedMeta,
          activeVerified.isAcceptableOrUnknown(
              data['active_verified']!, _activeVerifiedMeta));
    }
    if (data.containsKey('is_official_signed')) {
      context.handle(
          _isOfficialSignedMeta,
          isOfficialSigned.isAcceptableOrUnknown(
              data['is_official_signed']!, _isOfficialSignedMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    if (data.containsKey('manifest_json')) {
      context.handle(
          _manifestJsonMeta,
          manifestJson.isAcceptableOrUnknown(
              data['manifest_json']!, _manifestJsonMeta));
    } else if (isInserting) {
      context.missing(_manifestJsonMeta);
    }
    if (data.containsKey('package_sha256')) {
      context.handle(
          _packageSha256Meta,
          packageSha256.isAcceptableOrUnknown(
              data['package_sha256']!, _packageSha256Meta));
    } else if (isInserting) {
      context.missing(_packageSha256Meta);
    }
    if (data.containsKey('installed_at')) {
      context.handle(
          _installedAtMeta,
          installedAt.isAcceptableOrUnknown(
              data['installed_at']!, _installedAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId};
  @override
  InstalledPlugin map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InstalledPlugin(
      pluginId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}plugin_id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      activeVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}active_version'])!,
      previousVersion: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}previous_version']),
      pendingVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pending_version']),
      installState: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}install_state'])!,
      activeVerified: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}active_verified'])!,
      isOfficialSigned: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}is_official_signed'])!,
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
      manifestJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}manifest_json'])!,
      packageSha256: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}package_sha256'])!,
      installedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}installed_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $InstalledPluginsTable createAlias(String alias) {
    return $InstalledPluginsTable(attachedDatabase, alias);
  }
}

class InstalledPlugin extends DataClass implements Insertable<InstalledPlugin> {
  final String pluginId;
  final String name;
  final String activeVersion;
  final String? previousVersion;
  final String? pendingVersion;

  /// One of: installing, updating, active, missing_files, disabled.
  final String installState;

  /// True only after `activeVersion` has launched and signaled `bridge.ready`.
  final bool activeVerified;

  /// True only for packages verified against EZWallet's official ECDSA P-256 key.
  final bool isOfficialSigned;
  final bool enabled;
  final String manifestJson;
  final String packageSha256;
  final DateTime installedAt;
  final DateTime updatedAt;
  const InstalledPlugin(
      {required this.pluginId,
      required this.name,
      required this.activeVersion,
      this.previousVersion,
      this.pendingVersion,
      required this.installState,
      required this.activeVerified,
      required this.isOfficialSigned,
      required this.enabled,
      required this.manifestJson,
      required this.packageSha256,
      required this.installedAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['name'] = Variable<String>(name);
    map['active_version'] = Variable<String>(activeVersion);
    if (!nullToAbsent || previousVersion != null) {
      map['previous_version'] = Variable<String>(previousVersion);
    }
    if (!nullToAbsent || pendingVersion != null) {
      map['pending_version'] = Variable<String>(pendingVersion);
    }
    map['install_state'] = Variable<String>(installState);
    map['active_verified'] = Variable<bool>(activeVerified);
    map['is_official_signed'] = Variable<bool>(isOfficialSigned);
    map['enabled'] = Variable<bool>(enabled);
    map['manifest_json'] = Variable<String>(manifestJson);
    map['package_sha256'] = Variable<String>(packageSha256);
    map['installed_at'] = Variable<DateTime>(installedAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  InstalledPluginsCompanion toCompanion(bool nullToAbsent) {
    return InstalledPluginsCompanion(
      pluginId: Value(pluginId),
      name: Value(name),
      activeVersion: Value(activeVersion),
      previousVersion: previousVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(previousVersion),
      pendingVersion: pendingVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(pendingVersion),
      installState: Value(installState),
      activeVerified: Value(activeVerified),
      isOfficialSigned: Value(isOfficialSigned),
      enabled: Value(enabled),
      manifestJson: Value(manifestJson),
      packageSha256: Value(packageSha256),
      installedAt: Value(installedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory InstalledPlugin.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InstalledPlugin(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      name: serializer.fromJson<String>(json['name']),
      activeVersion: serializer.fromJson<String>(json['activeVersion']),
      previousVersion: serializer.fromJson<String?>(json['previousVersion']),
      pendingVersion: serializer.fromJson<String?>(json['pendingVersion']),
      installState: serializer.fromJson<String>(json['installState']),
      activeVerified: serializer.fromJson<bool>(json['activeVerified']),
      isOfficialSigned: serializer.fromJson<bool>(json['isOfficialSigned']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      manifestJson: serializer.fromJson<String>(json['manifestJson']),
      packageSha256: serializer.fromJson<String>(json['packageSha256']),
      installedAt: serializer.fromJson<DateTime>(json['installedAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'name': serializer.toJson<String>(name),
      'activeVersion': serializer.toJson<String>(activeVersion),
      'previousVersion': serializer.toJson<String?>(previousVersion),
      'pendingVersion': serializer.toJson<String?>(pendingVersion),
      'installState': serializer.toJson<String>(installState),
      'activeVerified': serializer.toJson<bool>(activeVerified),
      'isOfficialSigned': serializer.toJson<bool>(isOfficialSigned),
      'enabled': serializer.toJson<bool>(enabled),
      'manifestJson': serializer.toJson<String>(manifestJson),
      'packageSha256': serializer.toJson<String>(packageSha256),
      'installedAt': serializer.toJson<DateTime>(installedAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  InstalledPlugin copyWith(
          {String? pluginId,
          String? name,
          String? activeVersion,
          Value<String?> previousVersion = const Value.absent(),
          Value<String?> pendingVersion = const Value.absent(),
          String? installState,
          bool? activeVerified,
          bool? isOfficialSigned,
          bool? enabled,
          String? manifestJson,
          String? packageSha256,
          DateTime? installedAt,
          DateTime? updatedAt}) =>
      InstalledPlugin(
        pluginId: pluginId ?? this.pluginId,
        name: name ?? this.name,
        activeVersion: activeVersion ?? this.activeVersion,
        previousVersion: previousVersion.present
            ? previousVersion.value
            : this.previousVersion,
        pendingVersion:
            pendingVersion.present ? pendingVersion.value : this.pendingVersion,
        installState: installState ?? this.installState,
        activeVerified: activeVerified ?? this.activeVerified,
        isOfficialSigned: isOfficialSigned ?? this.isOfficialSigned,
        enabled: enabled ?? this.enabled,
        manifestJson: manifestJson ?? this.manifestJson,
        packageSha256: packageSha256 ?? this.packageSha256,
        installedAt: installedAt ?? this.installedAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  @override
  String toString() {
    return (StringBuffer('InstalledPlugin(')
          ..write('pluginId: $pluginId, ')
          ..write('name: $name, ')
          ..write('activeVersion: $activeVersion, ')
          ..write('previousVersion: $previousVersion, ')
          ..write('pendingVersion: $pendingVersion, ')
          ..write('installState: $installState, ')
          ..write('activeVerified: $activeVerified, ')
          ..write('isOfficialSigned: $isOfficialSigned, ')
          ..write('enabled: $enabled, ')
          ..write('manifestJson: $manifestJson, ')
          ..write('packageSha256: $packageSha256, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      pluginId,
      name,
      activeVersion,
      previousVersion,
      pendingVersion,
      installState,
      activeVerified,
      isOfficialSigned,
      enabled,
      manifestJson,
      packageSha256,
      installedAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InstalledPlugin &&
          other.pluginId == this.pluginId &&
          other.name == this.name &&
          other.activeVersion == this.activeVersion &&
          other.previousVersion == this.previousVersion &&
          other.pendingVersion == this.pendingVersion &&
          other.installState == this.installState &&
          other.activeVerified == this.activeVerified &&
          other.isOfficialSigned == this.isOfficialSigned &&
          other.enabled == this.enabled &&
          other.manifestJson == this.manifestJson &&
          other.packageSha256 == this.packageSha256 &&
          other.installedAt == this.installedAt &&
          other.updatedAt == this.updatedAt);
}

class InstalledPluginsCompanion extends UpdateCompanion<InstalledPlugin> {
  final Value<String> pluginId;
  final Value<String> name;
  final Value<String> activeVersion;
  final Value<String?> previousVersion;
  final Value<String?> pendingVersion;
  final Value<String> installState;
  final Value<bool> activeVerified;
  final Value<bool> isOfficialSigned;
  final Value<bool> enabled;
  final Value<String> manifestJson;
  final Value<String> packageSha256;
  final Value<DateTime> installedAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const InstalledPluginsCompanion({
    this.pluginId = const Value.absent(),
    this.name = const Value.absent(),
    this.activeVersion = const Value.absent(),
    this.previousVersion = const Value.absent(),
    this.pendingVersion = const Value.absent(),
    this.installState = const Value.absent(),
    this.activeVerified = const Value.absent(),
    this.isOfficialSigned = const Value.absent(),
    this.enabled = const Value.absent(),
    this.manifestJson = const Value.absent(),
    this.packageSha256 = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InstalledPluginsCompanion.insert({
    required String pluginId,
    required String name,
    required String activeVersion,
    this.previousVersion = const Value.absent(),
    this.pendingVersion = const Value.absent(),
    this.installState = const Value.absent(),
    this.activeVerified = const Value.absent(),
    this.isOfficialSigned = const Value.absent(),
    this.enabled = const Value.absent(),
    required String manifestJson,
    required String packageSha256,
    this.installedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : pluginId = Value(pluginId),
        name = Value(name),
        activeVersion = Value(activeVersion),
        manifestJson = Value(manifestJson),
        packageSha256 = Value(packageSha256);
  static Insertable<InstalledPlugin> custom({
    Expression<String>? pluginId,
    Expression<String>? name,
    Expression<String>? activeVersion,
    Expression<String>? previousVersion,
    Expression<String>? pendingVersion,
    Expression<String>? installState,
    Expression<bool>? activeVerified,
    Expression<bool>? isOfficialSigned,
    Expression<bool>? enabled,
    Expression<String>? manifestJson,
    Expression<String>? packageSha256,
    Expression<DateTime>? installedAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (name != null) 'name': name,
      if (activeVersion != null) 'active_version': activeVersion,
      if (previousVersion != null) 'previous_version': previousVersion,
      if (pendingVersion != null) 'pending_version': pendingVersion,
      if (installState != null) 'install_state': installState,
      if (activeVerified != null) 'active_verified': activeVerified,
      if (isOfficialSigned != null) 'is_official_signed': isOfficialSigned,
      if (enabled != null) 'enabled': enabled,
      if (manifestJson != null) 'manifest_json': manifestJson,
      if (packageSha256 != null) 'package_sha256': packageSha256,
      if (installedAt != null) 'installed_at': installedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InstalledPluginsCompanion copyWith(
      {Value<String>? pluginId,
      Value<String>? name,
      Value<String>? activeVersion,
      Value<String?>? previousVersion,
      Value<String?>? pendingVersion,
      Value<String>? installState,
      Value<bool>? activeVerified,
      Value<bool>? isOfficialSigned,
      Value<bool>? enabled,
      Value<String>? manifestJson,
      Value<String>? packageSha256,
      Value<DateTime>? installedAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return InstalledPluginsCompanion(
      pluginId: pluginId ?? this.pluginId,
      name: name ?? this.name,
      activeVersion: activeVersion ?? this.activeVersion,
      previousVersion: previousVersion ?? this.previousVersion,
      pendingVersion: pendingVersion ?? this.pendingVersion,
      installState: installState ?? this.installState,
      activeVerified: activeVerified ?? this.activeVerified,
      isOfficialSigned: isOfficialSigned ?? this.isOfficialSigned,
      enabled: enabled ?? this.enabled,
      manifestJson: manifestJson ?? this.manifestJson,
      packageSha256: packageSha256 ?? this.packageSha256,
      installedAt: installedAt ?? this.installedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (activeVersion.present) {
      map['active_version'] = Variable<String>(activeVersion.value);
    }
    if (previousVersion.present) {
      map['previous_version'] = Variable<String>(previousVersion.value);
    }
    if (pendingVersion.present) {
      map['pending_version'] = Variable<String>(pendingVersion.value);
    }
    if (installState.present) {
      map['install_state'] = Variable<String>(installState.value);
    }
    if (activeVerified.present) {
      map['active_verified'] = Variable<bool>(activeVerified.value);
    }
    if (isOfficialSigned.present) {
      map['is_official_signed'] = Variable<bool>(isOfficialSigned.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (manifestJson.present) {
      map['manifest_json'] = Variable<String>(manifestJson.value);
    }
    if (packageSha256.present) {
      map['package_sha256'] = Variable<String>(packageSha256.value);
    }
    if (installedAt.present) {
      map['installed_at'] = Variable<DateTime>(installedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InstalledPluginsCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('name: $name, ')
          ..write('activeVersion: $activeVersion, ')
          ..write('previousVersion: $previousVersion, ')
          ..write('pendingVersion: $pendingVersion, ')
          ..write('installState: $installState, ')
          ..write('activeVerified: $activeVerified, ')
          ..write('isOfficialSigned: $isOfficialSigned, ')
          ..write('enabled: $enabled, ')
          ..write('manifestJson: $manifestJson, ')
          ..write('packageSha256: $packageSha256, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginStorageEntriesTable extends PluginStorageEntries
    with TableInfo<$PluginStorageEntriesTable, PluginStorageEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginStorageEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pluginIdMeta =
      const VerificationMeta('pluginId');
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
      'plugin_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _storageKeyMeta =
      const VerificationMeta('storageKey');
  @override
  late final GeneratedColumn<String> storageKey = GeneratedColumn<String>(
      'storage_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueJsonMeta =
      const VerificationMeta('valueJson');
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
      'value_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _byteSizeMeta =
      const VerificationMeta('byteSize');
  @override
  late final GeneratedColumn<int> byteSize = GeneratedColumn<int>(
      'byte_size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns =>
      [pluginId, storageKey, valueJson, byteSize, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_storage_entries';
  @override
  VerificationContext validateIntegrity(Insertable<PluginStorageEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('plugin_id')) {
      context.handle(_pluginIdMeta,
          pluginId.isAcceptableOrUnknown(data['plugin_id']!, _pluginIdMeta));
    } else if (isInserting) {
      context.missing(_pluginIdMeta);
    }
    if (data.containsKey('storage_key')) {
      context.handle(
          _storageKeyMeta,
          storageKey.isAcceptableOrUnknown(
              data['storage_key']!, _storageKeyMeta));
    } else if (isInserting) {
      context.missing(_storageKeyMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(_valueJsonMeta,
          valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta));
    } else if (isInserting) {
      context.missing(_valueJsonMeta);
    }
    if (data.containsKey('byte_size')) {
      context.handle(_byteSizeMeta,
          byteSize.isAcceptableOrUnknown(data['byte_size']!, _byteSizeMeta));
    } else if (isInserting) {
      context.missing(_byteSizeMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId, storageKey};
  @override
  PluginStorageEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginStorageEntry(
      pluginId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}plugin_id'])!,
      storageKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}storage_key'])!,
      valueJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value_json'])!,
      byteSize: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}byte_size'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $PluginStorageEntriesTable createAlias(String alias) {
    return $PluginStorageEntriesTable(attachedDatabase, alias);
  }
}

class PluginStorageEntry extends DataClass
    implements Insertable<PluginStorageEntry> {
  final String pluginId;
  final String storageKey;
  final String valueJson;
  final int byteSize;
  final DateTime updatedAt;
  const PluginStorageEntry(
      {required this.pluginId,
      required this.storageKey,
      required this.valueJson,
      required this.byteSize,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['storage_key'] = Variable<String>(storageKey);
    map['value_json'] = Variable<String>(valueJson);
    map['byte_size'] = Variable<int>(byteSize);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PluginStorageEntriesCompanion toCompanion(bool nullToAbsent) {
    return PluginStorageEntriesCompanion(
      pluginId: Value(pluginId),
      storageKey: Value(storageKey),
      valueJson: Value(valueJson),
      byteSize: Value(byteSize),
      updatedAt: Value(updatedAt),
    );
  }

  factory PluginStorageEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginStorageEntry(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      storageKey: serializer.fromJson<String>(json['storageKey']),
      valueJson: serializer.fromJson<String>(json['valueJson']),
      byteSize: serializer.fromJson<int>(json['byteSize']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'storageKey': serializer.toJson<String>(storageKey),
      'valueJson': serializer.toJson<String>(valueJson),
      'byteSize': serializer.toJson<int>(byteSize),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PluginStorageEntry copyWith(
          {String? pluginId,
          String? storageKey,
          String? valueJson,
          int? byteSize,
          DateTime? updatedAt}) =>
      PluginStorageEntry(
        pluginId: pluginId ?? this.pluginId,
        storageKey: storageKey ?? this.storageKey,
        valueJson: valueJson ?? this.valueJson,
        byteSize: byteSize ?? this.byteSize,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  @override
  String toString() {
    return (StringBuffer('PluginStorageEntry(')
          ..write('pluginId: $pluginId, ')
          ..write('storageKey: $storageKey, ')
          ..write('valueJson: $valueJson, ')
          ..write('byteSize: $byteSize, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(pluginId, storageKey, valueJson, byteSize, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginStorageEntry &&
          other.pluginId == this.pluginId &&
          other.storageKey == this.storageKey &&
          other.valueJson == this.valueJson &&
          other.byteSize == this.byteSize &&
          other.updatedAt == this.updatedAt);
}

class PluginStorageEntriesCompanion
    extends UpdateCompanion<PluginStorageEntry> {
  final Value<String> pluginId;
  final Value<String> storageKey;
  final Value<String> valueJson;
  final Value<int> byteSize;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PluginStorageEntriesCompanion({
    this.pluginId = const Value.absent(),
    this.storageKey = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginStorageEntriesCompanion.insert({
    required String pluginId,
    required String storageKey,
    required String valueJson,
    required int byteSize,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : pluginId = Value(pluginId),
        storageKey = Value(storageKey),
        valueJson = Value(valueJson),
        byteSize = Value(byteSize);
  static Insertable<PluginStorageEntry> custom({
    Expression<String>? pluginId,
    Expression<String>? storageKey,
    Expression<String>? valueJson,
    Expression<int>? byteSize,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (storageKey != null) 'storage_key': storageKey,
      if (valueJson != null) 'value_json': valueJson,
      if (byteSize != null) 'byte_size': byteSize,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginStorageEntriesCompanion copyWith(
      {Value<String>? pluginId,
      Value<String>? storageKey,
      Value<String>? valueJson,
      Value<int>? byteSize,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return PluginStorageEntriesCompanion(
      pluginId: pluginId ?? this.pluginId,
      storageKey: storageKey ?? this.storageKey,
      valueJson: valueJson ?? this.valueJson,
      byteSize: byteSize ?? this.byteSize,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (storageKey.present) {
      map['storage_key'] = Variable<String>(storageKey.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (byteSize.present) {
      map['byte_size'] = Variable<int>(byteSize.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginStorageEntriesCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('storageKey: $storageKey, ')
          ..write('valueJson: $valueJson, ')
          ..write('byteSize: $byteSize, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginProposalReceiptsTable extends PluginProposalReceipts
    with TableInfo<$PluginProposalReceiptsTable, PluginProposalReceipt> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginProposalReceiptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pluginIdMeta =
      const VerificationMeta('pluginId');
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
      'plugin_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _idempotencyKeyMeta =
      const VerificationMeta('idempotencyKey');
  @override
  late final GeneratedColumn<String> idempotencyKey = GeneratedColumn<String>(
      'idempotency_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _targetTypeMeta =
      const VerificationMeta('targetType');
  @override
  late final GeneratedColumn<String> targetType = GeneratedColumn<String>(
      'target_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _targetIdMeta =
      const VerificationMeta('targetId');
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
      'target_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns =>
      [pluginId, idempotencyKey, targetType, targetId, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_proposal_receipts';
  @override
  VerificationContext validateIntegrity(
      Insertable<PluginProposalReceipt> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('plugin_id')) {
      context.handle(_pluginIdMeta,
          pluginId.isAcceptableOrUnknown(data['plugin_id']!, _pluginIdMeta));
    } else if (isInserting) {
      context.missing(_pluginIdMeta);
    }
    if (data.containsKey('idempotency_key')) {
      context.handle(
          _idempotencyKeyMeta,
          idempotencyKey.isAcceptableOrUnknown(
              data['idempotency_key']!, _idempotencyKeyMeta));
    } else if (isInserting) {
      context.missing(_idempotencyKeyMeta);
    }
    if (data.containsKey('target_type')) {
      context.handle(
          _targetTypeMeta,
          targetType.isAcceptableOrUnknown(
              data['target_type']!, _targetTypeMeta));
    } else if (isInserting) {
      context.missing(_targetTypeMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(_targetIdMeta,
          targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta));
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId, idempotencyKey};
  @override
  PluginProposalReceipt map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginProposalReceipt(
      pluginId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}plugin_id'])!,
      idempotencyKey: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}idempotency_key'])!,
      targetType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}target_type'])!,
      targetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}target_id'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $PluginProposalReceiptsTable createAlias(String alias) {
    return $PluginProposalReceiptsTable(attachedDatabase, alias);
  }
}

class PluginProposalReceipt extends DataClass
    implements Insertable<PluginProposalReceipt> {
  final String pluginId;
  final String idempotencyKey;

  /// One of: 'transaction', 'pending_inbox'.
  final String targetType;
  final String targetId;
  final DateTime createdAt;
  const PluginProposalReceipt(
      {required this.pluginId,
      required this.idempotencyKey,
      required this.targetType,
      required this.targetId,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['idempotency_key'] = Variable<String>(idempotencyKey);
    map['target_type'] = Variable<String>(targetType);
    map['target_id'] = Variable<String>(targetId);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PluginProposalReceiptsCompanion toCompanion(bool nullToAbsent) {
    return PluginProposalReceiptsCompanion(
      pluginId: Value(pluginId),
      idempotencyKey: Value(idempotencyKey),
      targetType: Value(targetType),
      targetId: Value(targetId),
      createdAt: Value(createdAt),
    );
  }

  factory PluginProposalReceipt.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginProposalReceipt(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      idempotencyKey: serializer.fromJson<String>(json['idempotencyKey']),
      targetType: serializer.fromJson<String>(json['targetType']),
      targetId: serializer.fromJson<String>(json['targetId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'idempotencyKey': serializer.toJson<String>(idempotencyKey),
      'targetType': serializer.toJson<String>(targetType),
      'targetId': serializer.toJson<String>(targetId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PluginProposalReceipt copyWith(
          {String? pluginId,
          String? idempotencyKey,
          String? targetType,
          String? targetId,
          DateTime? createdAt}) =>
      PluginProposalReceipt(
        pluginId: pluginId ?? this.pluginId,
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        targetType: targetType ?? this.targetType,
        targetId: targetId ?? this.targetId,
        createdAt: createdAt ?? this.createdAt,
      );
  @override
  String toString() {
    return (StringBuffer('PluginProposalReceipt(')
          ..write('pluginId: $pluginId, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(pluginId, idempotencyKey, targetType, targetId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginProposalReceipt &&
          other.pluginId == this.pluginId &&
          other.idempotencyKey == this.idempotencyKey &&
          other.targetType == this.targetType &&
          other.targetId == this.targetId &&
          other.createdAt == this.createdAt);
}

class PluginProposalReceiptsCompanion
    extends UpdateCompanion<PluginProposalReceipt> {
  final Value<String> pluginId;
  final Value<String> idempotencyKey;
  final Value<String> targetType;
  final Value<String> targetId;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PluginProposalReceiptsCompanion({
    this.pluginId = const Value.absent(),
    this.idempotencyKey = const Value.absent(),
    this.targetType = const Value.absent(),
    this.targetId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginProposalReceiptsCompanion.insert({
    required String pluginId,
    required String idempotencyKey,
    required String targetType,
    required String targetId,
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : pluginId = Value(pluginId),
        idempotencyKey = Value(idempotencyKey),
        targetType = Value(targetType),
        targetId = Value(targetId);
  static Insertable<PluginProposalReceipt> custom({
    Expression<String>? pluginId,
    Expression<String>? idempotencyKey,
    Expression<String>? targetType,
    Expression<String>? targetId,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
      if (targetType != null) 'target_type': targetType,
      if (targetId != null) 'target_id': targetId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginProposalReceiptsCompanion copyWith(
      {Value<String>? pluginId,
      Value<String>? idempotencyKey,
      Value<String>? targetType,
      Value<String>? targetId,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return PluginProposalReceiptsCompanion(
      pluginId: pluginId ?? this.pluginId,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (idempotencyKey.present) {
      map['idempotency_key'] = Variable<String>(idempotencyKey.value);
    }
    if (targetType.present) {
      map['target_type'] = Variable<String>(targetType.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginProposalReceiptsCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$FinanceDatabase extends GeneratedDatabase {
  _$FinanceDatabase(QueryExecutor e) : super(e);
  _$FinanceDatabaseManager get managers => _$FinanceDatabaseManager(this);
  late final $WalletsTable wallets = $WalletsTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $ObjectivesTable objectives = $ObjectivesTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final $BudgetsTable budgets = $BudgetsTable(this);
  late final $CategoryBudgetLimitsTable categoryBudgetLimits =
      $CategoryBudgetLimitsTable(this);
  late final $AssociatedTitlesTable associatedTitles =
      $AssociatedTitlesTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $ScannerTemplatesTable scannerTemplates =
      $ScannerTemplatesTable(this);
  late final $DeleteLogsTable deleteLogs = $DeleteLogsTable(this);
  late final $PendingTransactionsTable pendingTransactions =
      $PendingTransactionsTable(this);
  late final $MerchantCategoryRulesTable merchantCategoryRules =
      $MerchantCategoryRulesTable(this);
  late final $IgnoreRulesTable ignoreRules = $IgnoreRulesTable(this);
  late final $SyncChangelogTable syncChangelog = $SyncChangelogTable(this);
  late final $WalletStockConfigsTable walletStockConfigs =
      $WalletStockConfigsTable(this);
  late final $StockTradesTable stockTrades = $StockTradesTable(this);
  late final $StockSymbolsCacheTable stockSymbolsCache =
      $StockSymbolsCacheTable(this);
  late final $StockQuotesCacheTable stockQuotesCache =
      $StockQuotesCacheTable(this);
  late final $StockOhlcvCacheTable stockOhlcvCache =
      $StockOhlcvCacheTable(this);
  late final $PortfolioDailySnapshotsTable portfolioDailySnapshots =
      $PortfolioDailySnapshotsTable(this);
  late final $InstalledPluginsTable installedPlugins =
      $InstalledPluginsTable(this);
  late final $PluginStorageEntriesTable pluginStorageEntries =
      $PluginStorageEntriesTable(this);
  late final $PluginProposalReceiptsTable pluginProposalReceipts =
      $PluginProposalReceiptsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        wallets,
        categories,
        objectives,
        transactions,
        budgets,
        categoryBudgetLimits,
        associatedTitles,
        appSettings,
        scannerTemplates,
        deleteLogs,
        pendingTransactions,
        merchantCategoryRules,
        ignoreRules,
        syncChangelog,
        walletStockConfigs,
        stockTrades,
        stockSymbolsCache,
        stockQuotesCache,
        stockOhlcvCache,
        portfolioDailySnapshots,
        installedPlugins,
        pluginStorageEntries,
        pluginProposalReceipts
      ];
}

typedef $$WalletsTableInsertCompanionBuilder = WalletsCompanion Function({
  Value<String> walletPk,
  required String name,
  Value<String?> colour,
  Value<String?> iconName,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  required int order,
  Value<String?> currency,
  Value<String?> currencyFormat,
  Value<int> decimals,
  Value<List<HomePageWidgetDisplay>?> homePageWidgetDisplay,
  Value<int> rowid,
});
typedef $$WalletsTableUpdateCompanionBuilder = WalletsCompanion Function({
  Value<String> walletPk,
  Value<String> name,
  Value<String?> colour,
  Value<String?> iconName,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<int> order,
  Value<String?> currency,
  Value<String?> currencyFormat,
  Value<int> decimals,
  Value<List<HomePageWidgetDisplay>?> homePageWidgetDisplay,
  Value<int> rowid,
});

class $$WalletsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $WalletsTable,
    TransactionWallet,
    $$WalletsTableFilterComposer,
    $$WalletsTableOrderingComposer,
    $$WalletsTableProcessedTableManager,
    $$WalletsTableInsertCompanionBuilder,
    $$WalletsTableUpdateCompanionBuilder> {
  $$WalletsTableTableManager(_$FinanceDatabase db, $WalletsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$WalletsTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$WalletsTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) => $$WalletsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> walletPk = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> colour = const Value.absent(),
            Value<String?> iconName = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<String?> currency = const Value.absent(),
            Value<String?> currencyFormat = const Value.absent(),
            Value<int> decimals = const Value.absent(),
            Value<List<HomePageWidgetDisplay>?> homePageWidgetDisplay =
                const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WalletsCompanion(
            walletPk: walletPk,
            name: name,
            colour: colour,
            iconName: iconName,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            order: order,
            currency: currency,
            currencyFormat: currencyFormat,
            decimals: decimals,
            homePageWidgetDisplay: homePageWidgetDisplay,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> walletPk = const Value.absent(),
            required String name,
            Value<String?> colour = const Value.absent(),
            Value<String?> iconName = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            required int order,
            Value<String?> currency = const Value.absent(),
            Value<String?> currencyFormat = const Value.absent(),
            Value<int> decimals = const Value.absent(),
            Value<List<HomePageWidgetDisplay>?> homePageWidgetDisplay =
                const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WalletsCompanion.insert(
            walletPk: walletPk,
            name: name,
            colour: colour,
            iconName: iconName,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            order: order,
            currency: currency,
            currencyFormat: currencyFormat,
            decimals: decimals,
            homePageWidgetDisplay: homePageWidgetDisplay,
            rowid: rowid,
          ),
        ));
}

class $$WalletsTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $WalletsTable,
    TransactionWallet,
    $$WalletsTableFilterComposer,
    $$WalletsTableOrderingComposer,
    $$WalletsTableProcessedTableManager,
    $$WalletsTableInsertCompanionBuilder,
    $$WalletsTableUpdateCompanionBuilder> {
  $$WalletsTableProcessedTableManager(super.$state);
}

class $$WalletsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $WalletsTable> {
  $$WalletsTableFilterComposer(super.$state);
  ColumnFilters<String> get walletPk => $state.composableBuilder(
      column: $state.table.walletPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get iconName => $state.composableBuilder(
      column: $state.table.iconName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get currency => $state.composableBuilder(
      column: $state.table.currency,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get currencyFormat => $state.composableBuilder(
      column: $state.table.currencyFormat,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get decimals => $state.composableBuilder(
      column: $state.table.decimals,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<HomePageWidgetDisplay>?,
          List<HomePageWidgetDisplay>, String>
      get homePageWidgetDisplay => $state.composableBuilder(
          column: $state.table.homePageWidgetDisplay,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ComposableFilter objectivesRefs(
      ComposableFilter Function($$ObjectivesTableFilterComposer f) f) {
    final $$ObjectivesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletPk,
        referencedTable: $state.db.objectives,
        getReferencedColumn: (t) => t.walletFk,
        builder: (joinBuilder, parentComposers) =>
            $$ObjectivesTableFilterComposer(ComposerState($state.db,
                $state.db.objectives, joinBuilder, parentComposers)));
    return f(composer);
  }

  ComposableFilter transactionsRefs(
      ComposableFilter Function($$TransactionsTableFilterComposer f) f) {
    final $$TransactionsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletPk,
        referencedTable: $state.db.transactions,
        getReferencedColumn: (t) => t.walletFk,
        builder: (joinBuilder, parentComposers) =>
            $$TransactionsTableFilterComposer(ComposerState($state.db,
                $state.db.transactions, joinBuilder, parentComposers)));
    return f(composer);
  }

  ComposableFilter budgetsRefs(
      ComposableFilter Function($$BudgetsTableFilterComposer f) f) {
    final $$BudgetsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletPk,
        referencedTable: $state.db.budgets,
        getReferencedColumn: (t) => t.walletFk,
        builder: (joinBuilder, parentComposers) => $$BudgetsTableFilterComposer(
            ComposerState(
                $state.db, $state.db.budgets, joinBuilder, parentComposers)));
    return f(composer);
  }

  ComposableFilter categoryBudgetLimitsRefs(
      ComposableFilter Function($$CategoryBudgetLimitsTableFilterComposer f)
          f) {
    final $$CategoryBudgetLimitsTableFilterComposer composer =
        $state.composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.walletPk,
            referencedTable: $state.db.categoryBudgetLimits,
            getReferencedColumn: (t) => t.walletFk,
            builder: (joinBuilder, parentComposers) =>
                $$CategoryBudgetLimitsTableFilterComposer(ComposerState(
                    $state.db,
                    $state.db.categoryBudgetLimits,
                    joinBuilder,
                    parentComposers)));
    return f(composer);
  }

  ComposableFilter scannerTemplatesRefs(
      ComposableFilter Function($$ScannerTemplatesTableFilterComposer f) f) {
    final $$ScannerTemplatesTableFilterComposer composer =
        $state.composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.walletPk,
            referencedTable: $state.db.scannerTemplates,
            getReferencedColumn: (t) => t.walletFk,
            builder: (joinBuilder, parentComposers) =>
                $$ScannerTemplatesTableFilterComposer(ComposerState($state.db,
                    $state.db.scannerTemplates, joinBuilder, parentComposers)));
    return f(composer);
  }
}

class $$WalletsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $WalletsTable> {
  $$WalletsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get walletPk => $state.composableBuilder(
      column: $state.table.walletPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get iconName => $state.composableBuilder(
      column: $state.table.iconName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get currency => $state.composableBuilder(
      column: $state.table.currency,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get currencyFormat => $state.composableBuilder(
      column: $state.table.currencyFormat,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get decimals => $state.composableBuilder(
      column: $state.table.decimals,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get homePageWidgetDisplay => $state.composableBuilder(
      column: $state.table.homePageWidgetDisplay,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$CategoriesTableInsertCompanionBuilder = CategoriesCompanion Function({
  Value<String> categoryPk,
  required String name,
  Value<String?> colour,
  Value<String?> iconName,
  Value<String?> emojiIconName,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  required int order,
  Value<bool> income,
  Value<MethodAdded?> methodAdded,
  Value<String?> mainCategoryPk,
  Value<int> rowid,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<String> categoryPk,
  Value<String> name,
  Value<String?> colour,
  Value<String?> iconName,
  Value<String?> emojiIconName,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<int> order,
  Value<bool> income,
  Value<MethodAdded?> methodAdded,
  Value<String?> mainCategoryPk,
  Value<int> rowid,
});

class $$CategoriesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $CategoriesTable,
    TransactionCategory,
    $$CategoriesTableFilterComposer,
    $$CategoriesTableOrderingComposer,
    $$CategoriesTableProcessedTableManager,
    $$CategoriesTableInsertCompanionBuilder,
    $$CategoriesTableUpdateCompanionBuilder> {
  $$CategoriesTableTableManager(_$FinanceDatabase db, $CategoriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$CategoriesTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$CategoriesTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$CategoriesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> categoryPk = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> colour = const Value.absent(),
            Value<String?> iconName = const Value.absent(),
            Value<String?> emojiIconName = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<bool> income = const Value.absent(),
            Value<MethodAdded?> methodAdded = const Value.absent(),
            Value<String?> mainCategoryPk = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CategoriesCompanion(
            categoryPk: categoryPk,
            name: name,
            colour: colour,
            iconName: iconName,
            emojiIconName: emojiIconName,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            order: order,
            income: income,
            methodAdded: methodAdded,
            mainCategoryPk: mainCategoryPk,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> categoryPk = const Value.absent(),
            required String name,
            Value<String?> colour = const Value.absent(),
            Value<String?> iconName = const Value.absent(),
            Value<String?> emojiIconName = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            required int order,
            Value<bool> income = const Value.absent(),
            Value<MethodAdded?> methodAdded = const Value.absent(),
            Value<String?> mainCategoryPk = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CategoriesCompanion.insert(
            categoryPk: categoryPk,
            name: name,
            colour: colour,
            iconName: iconName,
            emojiIconName: emojiIconName,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            order: order,
            income: income,
            methodAdded: methodAdded,
            mainCategoryPk: mainCategoryPk,
            rowid: rowid,
          ),
        ));
}

class $$CategoriesTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $CategoriesTable,
    TransactionCategory,
    $$CategoriesTableFilterComposer,
    $$CategoriesTableOrderingComposer,
    $$CategoriesTableProcessedTableManager,
    $$CategoriesTableInsertCompanionBuilder,
    $$CategoriesTableUpdateCompanionBuilder> {
  $$CategoriesTableProcessedTableManager(super.$state);
}

class $$CategoriesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer(super.$state);
  ColumnFilters<String> get categoryPk => $state.composableBuilder(
      column: $state.table.categoryPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get iconName => $state.composableBuilder(
      column: $state.table.iconName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get emojiIconName => $state.composableBuilder(
      column: $state.table.emojiIconName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<MethodAdded?, MethodAdded, int>
      get methodAdded => $state.composableBuilder(
          column: $state.table.methodAdded,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  $$CategoriesTableFilterComposer get mainCategoryPk {
    final $$CategoriesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.mainCategoryPk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableFilterComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  ComposableFilter categoryBudgetLimitsRefs(
      ComposableFilter Function($$CategoryBudgetLimitsTableFilterComposer f)
          f) {
    final $$CategoryBudgetLimitsTableFilterComposer composer =
        $state.composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.categoryPk,
            referencedTable: $state.db.categoryBudgetLimits,
            getReferencedColumn: (t) => t.categoryFk,
            builder: (joinBuilder, parentComposers) =>
                $$CategoryBudgetLimitsTableFilterComposer(ComposerState(
                    $state.db,
                    $state.db.categoryBudgetLimits,
                    joinBuilder,
                    parentComposers)));
    return f(composer);
  }

  ComposableFilter associatedTitlesRefs(
      ComposableFilter Function($$AssociatedTitlesTableFilterComposer f) f) {
    final $$AssociatedTitlesTableFilterComposer composer =
        $state.composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.categoryPk,
            referencedTable: $state.db.associatedTitles,
            getReferencedColumn: (t) => t.categoryFk,
            builder: (joinBuilder, parentComposers) =>
                $$AssociatedTitlesTableFilterComposer(ComposerState($state.db,
                    $state.db.associatedTitles, joinBuilder, parentComposers)));
    return f(composer);
  }

  ComposableFilter scannerTemplatesRefs(
      ComposableFilter Function($$ScannerTemplatesTableFilterComposer f) f) {
    final $$ScannerTemplatesTableFilterComposer composer =
        $state.composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.categoryPk,
            referencedTable: $state.db.scannerTemplates,
            getReferencedColumn: (t) => t.defaultCategoryFk,
            builder: (joinBuilder, parentComposers) =>
                $$ScannerTemplatesTableFilterComposer(ComposerState($state.db,
                    $state.db.scannerTemplates, joinBuilder, parentComposers)));
    return f(composer);
  }
}

class $$CategoriesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get categoryPk => $state.composableBuilder(
      column: $state.table.categoryPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get iconName => $state.composableBuilder(
      column: $state.table.iconName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get emojiIconName => $state.composableBuilder(
      column: $state.table.emojiIconName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get methodAdded => $state.composableBuilder(
      column: $state.table.methodAdded,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  $$CategoriesTableOrderingComposer get mainCategoryPk {
    final $$CategoriesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.mainCategoryPk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableOrderingComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }
}

typedef $$ObjectivesTableInsertCompanionBuilder = ObjectivesCompanion Function({
  Value<String> objectivePk,
  Value<ObjectiveType> type,
  required String name,
  required double amount,
  required int order,
  Value<String?> colour,
  Value<DateTime> dateCreated,
  Value<DateTime?> endDate,
  Value<DateTime?> dateTimeModified,
  Value<String?> iconName,
  Value<String?> emojiIconName,
  Value<bool> income,
  Value<bool> pinned,
  Value<bool> archived,
  Value<String> walletFk,
  Value<int> rowid,
});
typedef $$ObjectivesTableUpdateCompanionBuilder = ObjectivesCompanion Function({
  Value<String> objectivePk,
  Value<ObjectiveType> type,
  Value<String> name,
  Value<double> amount,
  Value<int> order,
  Value<String?> colour,
  Value<DateTime> dateCreated,
  Value<DateTime?> endDate,
  Value<DateTime?> dateTimeModified,
  Value<String?> iconName,
  Value<String?> emojiIconName,
  Value<bool> income,
  Value<bool> pinned,
  Value<bool> archived,
  Value<String> walletFk,
  Value<int> rowid,
});

class $$ObjectivesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $ObjectivesTable,
    Objective,
    $$ObjectivesTableFilterComposer,
    $$ObjectivesTableOrderingComposer,
    $$ObjectivesTableProcessedTableManager,
    $$ObjectivesTableInsertCompanionBuilder,
    $$ObjectivesTableUpdateCompanionBuilder> {
  $$ObjectivesTableTableManager(_$FinanceDatabase db, $ObjectivesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$ObjectivesTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$ObjectivesTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$ObjectivesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> objectivePk = const Value.absent(),
            Value<ObjectiveType> type = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<double> amount = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<String?> colour = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<String?> iconName = const Value.absent(),
            Value<String?> emojiIconName = const Value.absent(),
            Value<bool> income = const Value.absent(),
            Value<bool> pinned = const Value.absent(),
            Value<bool> archived = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ObjectivesCompanion(
            objectivePk: objectivePk,
            type: type,
            name: name,
            amount: amount,
            order: order,
            colour: colour,
            dateCreated: dateCreated,
            endDate: endDate,
            dateTimeModified: dateTimeModified,
            iconName: iconName,
            emojiIconName: emojiIconName,
            income: income,
            pinned: pinned,
            archived: archived,
            walletFk: walletFk,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> objectivePk = const Value.absent(),
            Value<ObjectiveType> type = const Value.absent(),
            required String name,
            required double amount,
            required int order,
            Value<String?> colour = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<String?> iconName = const Value.absent(),
            Value<String?> emojiIconName = const Value.absent(),
            Value<bool> income = const Value.absent(),
            Value<bool> pinned = const Value.absent(),
            Value<bool> archived = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ObjectivesCompanion.insert(
            objectivePk: objectivePk,
            type: type,
            name: name,
            amount: amount,
            order: order,
            colour: colour,
            dateCreated: dateCreated,
            endDate: endDate,
            dateTimeModified: dateTimeModified,
            iconName: iconName,
            emojiIconName: emojiIconName,
            income: income,
            pinned: pinned,
            archived: archived,
            walletFk: walletFk,
            rowid: rowid,
          ),
        ));
}

class $$ObjectivesTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $ObjectivesTable,
    Objective,
    $$ObjectivesTableFilterComposer,
    $$ObjectivesTableOrderingComposer,
    $$ObjectivesTableProcessedTableManager,
    $$ObjectivesTableInsertCompanionBuilder,
    $$ObjectivesTableUpdateCompanionBuilder> {
  $$ObjectivesTableProcessedTableManager(super.$state);
}

class $$ObjectivesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $ObjectivesTable> {
  $$ObjectivesTableFilterComposer(super.$state);
  ColumnFilters<String> get objectivePk => $state.composableBuilder(
      column: $state.table.objectivePk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<ObjectiveType, ObjectiveType, int> get type =>
      $state.composableBuilder(
          column: $state.table.type,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get endDate => $state.composableBuilder(
      column: $state.table.endDate,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get iconName => $state.composableBuilder(
      column: $state.table.iconName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get emojiIconName => $state.composableBuilder(
      column: $state.table.emojiIconName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get pinned => $state.composableBuilder(
      column: $state.table.pinned,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get archived => $state.composableBuilder(
      column: $state.table.archived,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  $$WalletsTableFilterComposer get walletFk {
    final $$WalletsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) => $$WalletsTableFilterComposer(
            ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }
}

class $$ObjectivesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $ObjectivesTable> {
  $$ObjectivesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get objectivePk => $state.composableBuilder(
      column: $state.table.objectivePk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get type => $state.composableBuilder(
      column: $state.table.type,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get endDate => $state.composableBuilder(
      column: $state.table.endDate,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get iconName => $state.composableBuilder(
      column: $state.table.iconName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get emojiIconName => $state.composableBuilder(
      column: $state.table.emojiIconName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get pinned => $state.composableBuilder(
      column: $state.table.pinned,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get archived => $state.composableBuilder(
      column: $state.table.archived,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  $$WalletsTableOrderingComposer get walletFk {
    final $$WalletsTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) =>
            $$WalletsTableOrderingComposer(ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }
}

typedef $$TransactionsTableInsertCompanionBuilder = TransactionsCompanion
    Function({
  Value<String> transactionPk,
  Value<String?> pairedTransactionFk,
  required String name,
  required double amount,
  required String note,
  required String categoryFk,
  Value<String?> subCategoryFk,
  Value<String> walletFk,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<DateTime?> originalDateDue,
  Value<bool> income,
  Value<int?> periodLength,
  Value<BudgetReoccurence?> reoccurrence,
  Value<DateTime?> endDate,
  Value<bool?> upcomingTransactionNotification,
  Value<TransactionSpecialType?> type,
  Value<bool> paid,
  Value<bool?> createdAnotherFutureTransaction,
  Value<bool> skipPaid,
  Value<MethodAdded?> methodAdded,
  Value<String?> transactionOwnerEmail,
  Value<String?> transactionOriginalOwnerEmail,
  Value<String?> sharedKey,
  Value<String?> sharedOldKey,
  Value<SharedStatus?> sharedStatus,
  Value<DateTime?> sharedDateUpdated,
  Value<String?> sharedReferenceBudgetPk,
  Value<String?> objectiveFk,
  Value<String?> objectiveLoanFk,
  Value<List<String>?> budgetFksExclude,
  Value<int> rowid,
});
typedef $$TransactionsTableUpdateCompanionBuilder = TransactionsCompanion
    Function({
  Value<String> transactionPk,
  Value<String?> pairedTransactionFk,
  Value<String> name,
  Value<double> amount,
  Value<String> note,
  Value<String> categoryFk,
  Value<String?> subCategoryFk,
  Value<String> walletFk,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<DateTime?> originalDateDue,
  Value<bool> income,
  Value<int?> periodLength,
  Value<BudgetReoccurence?> reoccurrence,
  Value<DateTime?> endDate,
  Value<bool?> upcomingTransactionNotification,
  Value<TransactionSpecialType?> type,
  Value<bool> paid,
  Value<bool?> createdAnotherFutureTransaction,
  Value<bool> skipPaid,
  Value<MethodAdded?> methodAdded,
  Value<String?> transactionOwnerEmail,
  Value<String?> transactionOriginalOwnerEmail,
  Value<String?> sharedKey,
  Value<String?> sharedOldKey,
  Value<SharedStatus?> sharedStatus,
  Value<DateTime?> sharedDateUpdated,
  Value<String?> sharedReferenceBudgetPk,
  Value<String?> objectiveFk,
  Value<String?> objectiveLoanFk,
  Value<List<String>?> budgetFksExclude,
  Value<int> rowid,
});

class $$TransactionsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $TransactionsTable,
    Transaction,
    $$TransactionsTableFilterComposer,
    $$TransactionsTableOrderingComposer,
    $$TransactionsTableProcessedTableManager,
    $$TransactionsTableInsertCompanionBuilder,
    $$TransactionsTableUpdateCompanionBuilder> {
  $$TransactionsTableTableManager(
      _$FinanceDatabase db, $TransactionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$TransactionsTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$TransactionsTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$TransactionsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> transactionPk = const Value.absent(),
            Value<String?> pairedTransactionFk = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<double> amount = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<String> categoryFk = const Value.absent(),
            Value<String?> subCategoryFk = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<DateTime?> originalDateDue = const Value.absent(),
            Value<bool> income = const Value.absent(),
            Value<int?> periodLength = const Value.absent(),
            Value<BudgetReoccurence?> reoccurrence = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
            Value<bool?> upcomingTransactionNotification = const Value.absent(),
            Value<TransactionSpecialType?> type = const Value.absent(),
            Value<bool> paid = const Value.absent(),
            Value<bool?> createdAnotherFutureTransaction = const Value.absent(),
            Value<bool> skipPaid = const Value.absent(),
            Value<MethodAdded?> methodAdded = const Value.absent(),
            Value<String?> transactionOwnerEmail = const Value.absent(),
            Value<String?> transactionOriginalOwnerEmail = const Value.absent(),
            Value<String?> sharedKey = const Value.absent(),
            Value<String?> sharedOldKey = const Value.absent(),
            Value<SharedStatus?> sharedStatus = const Value.absent(),
            Value<DateTime?> sharedDateUpdated = const Value.absent(),
            Value<String?> sharedReferenceBudgetPk = const Value.absent(),
            Value<String?> objectiveFk = const Value.absent(),
            Value<String?> objectiveLoanFk = const Value.absent(),
            Value<List<String>?> budgetFksExclude = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TransactionsCompanion(
            transactionPk: transactionPk,
            pairedTransactionFk: pairedTransactionFk,
            name: name,
            amount: amount,
            note: note,
            categoryFk: categoryFk,
            subCategoryFk: subCategoryFk,
            walletFk: walletFk,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            originalDateDue: originalDateDue,
            income: income,
            periodLength: periodLength,
            reoccurrence: reoccurrence,
            endDate: endDate,
            upcomingTransactionNotification: upcomingTransactionNotification,
            type: type,
            paid: paid,
            createdAnotherFutureTransaction: createdAnotherFutureTransaction,
            skipPaid: skipPaid,
            methodAdded: methodAdded,
            transactionOwnerEmail: transactionOwnerEmail,
            transactionOriginalOwnerEmail: transactionOriginalOwnerEmail,
            sharedKey: sharedKey,
            sharedOldKey: sharedOldKey,
            sharedStatus: sharedStatus,
            sharedDateUpdated: sharedDateUpdated,
            sharedReferenceBudgetPk: sharedReferenceBudgetPk,
            objectiveFk: objectiveFk,
            objectiveLoanFk: objectiveLoanFk,
            budgetFksExclude: budgetFksExclude,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> transactionPk = const Value.absent(),
            Value<String?> pairedTransactionFk = const Value.absent(),
            required String name,
            required double amount,
            required String note,
            required String categoryFk,
            Value<String?> subCategoryFk = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<DateTime?> originalDateDue = const Value.absent(),
            Value<bool> income = const Value.absent(),
            Value<int?> periodLength = const Value.absent(),
            Value<BudgetReoccurence?> reoccurrence = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
            Value<bool?> upcomingTransactionNotification = const Value.absent(),
            Value<TransactionSpecialType?> type = const Value.absent(),
            Value<bool> paid = const Value.absent(),
            Value<bool?> createdAnotherFutureTransaction = const Value.absent(),
            Value<bool> skipPaid = const Value.absent(),
            Value<MethodAdded?> methodAdded = const Value.absent(),
            Value<String?> transactionOwnerEmail = const Value.absent(),
            Value<String?> transactionOriginalOwnerEmail = const Value.absent(),
            Value<String?> sharedKey = const Value.absent(),
            Value<String?> sharedOldKey = const Value.absent(),
            Value<SharedStatus?> sharedStatus = const Value.absent(),
            Value<DateTime?> sharedDateUpdated = const Value.absent(),
            Value<String?> sharedReferenceBudgetPk = const Value.absent(),
            Value<String?> objectiveFk = const Value.absent(),
            Value<String?> objectiveLoanFk = const Value.absent(),
            Value<List<String>?> budgetFksExclude = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TransactionsCompanion.insert(
            transactionPk: transactionPk,
            pairedTransactionFk: pairedTransactionFk,
            name: name,
            amount: amount,
            note: note,
            categoryFk: categoryFk,
            subCategoryFk: subCategoryFk,
            walletFk: walletFk,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            originalDateDue: originalDateDue,
            income: income,
            periodLength: periodLength,
            reoccurrence: reoccurrence,
            endDate: endDate,
            upcomingTransactionNotification: upcomingTransactionNotification,
            type: type,
            paid: paid,
            createdAnotherFutureTransaction: createdAnotherFutureTransaction,
            skipPaid: skipPaid,
            methodAdded: methodAdded,
            transactionOwnerEmail: transactionOwnerEmail,
            transactionOriginalOwnerEmail: transactionOriginalOwnerEmail,
            sharedKey: sharedKey,
            sharedOldKey: sharedOldKey,
            sharedStatus: sharedStatus,
            sharedDateUpdated: sharedDateUpdated,
            sharedReferenceBudgetPk: sharedReferenceBudgetPk,
            objectiveFk: objectiveFk,
            objectiveLoanFk: objectiveLoanFk,
            budgetFksExclude: budgetFksExclude,
            rowid: rowid,
          ),
        ));
}

class $$TransactionsTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $TransactionsTable,
    Transaction,
    $$TransactionsTableFilterComposer,
    $$TransactionsTableOrderingComposer,
    $$TransactionsTableProcessedTableManager,
    $$TransactionsTableInsertCompanionBuilder,
    $$TransactionsTableUpdateCompanionBuilder> {
  $$TransactionsTableProcessedTableManager(super.$state);
}

class $$TransactionsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer(super.$state);
  ColumnFilters<String> get transactionPk => $state.composableBuilder(
      column: $state.table.transactionPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get note => $state.composableBuilder(
      column: $state.table.note,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get originalDateDue => $state.composableBuilder(
      column: $state.table.originalDateDue,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get periodLength => $state.composableBuilder(
      column: $state.table.periodLength,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<BudgetReoccurence?, BudgetReoccurence, int>
      get reoccurrence => $state.composableBuilder(
          column: $state.table.reoccurrence,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get endDate => $state.composableBuilder(
      column: $state.table.endDate,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get upcomingTransactionNotification =>
      $state.composableBuilder(
          column: $state.table.upcomingTransactionNotification,
          builder: (column, joinBuilders) =>
              ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<TransactionSpecialType?,
          TransactionSpecialType, int>
      get type => $state.composableBuilder(
          column: $state.table.type,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<bool> get paid => $state.composableBuilder(
      column: $state.table.paid,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get createdAnotherFutureTransaction =>
      $state.composableBuilder(
          column: $state.table.createdAnotherFutureTransaction,
          builder: (column, joinBuilders) =>
              ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get skipPaid => $state.composableBuilder(
      column: $state.table.skipPaid,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<MethodAdded?, MethodAdded, int>
      get methodAdded => $state.composableBuilder(
          column: $state.table.methodAdded,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<String> get transactionOwnerEmail => $state.composableBuilder(
      column: $state.table.transactionOwnerEmail,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get transactionOriginalOwnerEmail =>
      $state.composableBuilder(
          column: $state.table.transactionOriginalOwnerEmail,
          builder: (column, joinBuilders) =>
              ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get sharedKey => $state.composableBuilder(
      column: $state.table.sharedKey,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get sharedOldKey => $state.composableBuilder(
      column: $state.table.sharedOldKey,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<SharedStatus?, SharedStatus, int>
      get sharedStatus => $state.composableBuilder(
          column: $state.table.sharedStatus,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get sharedDateUpdated => $state.composableBuilder(
      column: $state.table.sharedDateUpdated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get sharedReferenceBudgetPk => $state.composableBuilder(
      column: $state.table.sharedReferenceBudgetPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<String>?, List<String>, String>
      get budgetFksExclude => $state.composableBuilder(
          column: $state.table.budgetFksExclude,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  $$TransactionsTableFilterComposer get pairedTransactionFk {
    final $$TransactionsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.pairedTransactionFk,
        referencedTable: $state.db.transactions,
        getReferencedColumn: (t) => t.transactionPk,
        builder: (joinBuilder, parentComposers) =>
            $$TransactionsTableFilterComposer(ComposerState($state.db,
                $state.db.transactions, joinBuilder, parentComposers)));
    return composer;
  }

  $$CategoriesTableFilterComposer get categoryFk {
    final $$CategoriesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableFilterComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$CategoriesTableFilterComposer get subCategoryFk {
    final $$CategoriesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subCategoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableFilterComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$WalletsTableFilterComposer get walletFk {
    final $$WalletsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) => $$WalletsTableFilterComposer(
            ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }

  $$ObjectivesTableFilterComposer get objectiveFk {
    final $$ObjectivesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.objectiveFk,
        referencedTable: $state.db.objectives,
        getReferencedColumn: (t) => t.objectivePk,
        builder: (joinBuilder, parentComposers) =>
            $$ObjectivesTableFilterComposer(ComposerState($state.db,
                $state.db.objectives, joinBuilder, parentComposers)));
    return composer;
  }

  $$ObjectivesTableFilterComposer get objectiveLoanFk {
    final $$ObjectivesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.objectiveLoanFk,
        referencedTable: $state.db.objectives,
        getReferencedColumn: (t) => t.objectivePk,
        builder: (joinBuilder, parentComposers) =>
            $$ObjectivesTableFilterComposer(ComposerState($state.db,
                $state.db.objectives, joinBuilder, parentComposers)));
    return composer;
  }
}

class $$TransactionsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get transactionPk => $state.composableBuilder(
      column: $state.table.transactionPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get note => $state.composableBuilder(
      column: $state.table.note,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get originalDateDue => $state.composableBuilder(
      column: $state.table.originalDateDue,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get periodLength => $state.composableBuilder(
      column: $state.table.periodLength,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get reoccurrence => $state.composableBuilder(
      column: $state.table.reoccurrence,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get endDate => $state.composableBuilder(
      column: $state.table.endDate,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get upcomingTransactionNotification =>
      $state.composableBuilder(
          column: $state.table.upcomingTransactionNotification,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get type => $state.composableBuilder(
      column: $state.table.type,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get paid => $state.composableBuilder(
      column: $state.table.paid,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get createdAnotherFutureTransaction =>
      $state.composableBuilder(
          column: $state.table.createdAnotherFutureTransaction,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get skipPaid => $state.composableBuilder(
      column: $state.table.skipPaid,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get methodAdded => $state.composableBuilder(
      column: $state.table.methodAdded,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get transactionOwnerEmail => $state.composableBuilder(
      column: $state.table.transactionOwnerEmail,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get transactionOriginalOwnerEmail =>
      $state.composableBuilder(
          column: $state.table.transactionOriginalOwnerEmail,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get sharedKey => $state.composableBuilder(
      column: $state.table.sharedKey,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get sharedOldKey => $state.composableBuilder(
      column: $state.table.sharedOldKey,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get sharedStatus => $state.composableBuilder(
      column: $state.table.sharedStatus,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get sharedDateUpdated => $state.composableBuilder(
      column: $state.table.sharedDateUpdated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get sharedReferenceBudgetPk =>
      $state.composableBuilder(
          column: $state.table.sharedReferenceBudgetPk,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get budgetFksExclude => $state.composableBuilder(
      column: $state.table.budgetFksExclude,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  $$TransactionsTableOrderingComposer get pairedTransactionFk {
    final $$TransactionsTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.pairedTransactionFk,
        referencedTable: $state.db.transactions,
        getReferencedColumn: (t) => t.transactionPk,
        builder: (joinBuilder, parentComposers) =>
            $$TransactionsTableOrderingComposer(ComposerState($state.db,
                $state.db.transactions, joinBuilder, parentComposers)));
    return composer;
  }

  $$CategoriesTableOrderingComposer get categoryFk {
    final $$CategoriesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableOrderingComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$CategoriesTableOrderingComposer get subCategoryFk {
    final $$CategoriesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subCategoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableOrderingComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$WalletsTableOrderingComposer get walletFk {
    final $$WalletsTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) =>
            $$WalletsTableOrderingComposer(ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }

  $$ObjectivesTableOrderingComposer get objectiveFk {
    final $$ObjectivesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.objectiveFk,
        referencedTable: $state.db.objectives,
        getReferencedColumn: (t) => t.objectivePk,
        builder: (joinBuilder, parentComposers) =>
            $$ObjectivesTableOrderingComposer(ComposerState($state.db,
                $state.db.objectives, joinBuilder, parentComposers)));
    return composer;
  }

  $$ObjectivesTableOrderingComposer get objectiveLoanFk {
    final $$ObjectivesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.objectiveLoanFk,
        referencedTable: $state.db.objectives,
        getReferencedColumn: (t) => t.objectivePk,
        builder: (joinBuilder, parentComposers) =>
            $$ObjectivesTableOrderingComposer(ComposerState($state.db,
                $state.db.objectives, joinBuilder, parentComposers)));
    return composer;
  }
}

typedef $$BudgetsTableInsertCompanionBuilder = BudgetsCompanion Function({
  Value<String> budgetPk,
  required String name,
  required double amount,
  Value<String?> colour,
  required DateTime startDate,
  required DateTime endDate,
  Value<List<String>?> walletFks,
  Value<List<String>?> categoryFks,
  Value<List<String>?> categoryFksExclude,
  Value<bool> income,
  Value<bool> archived,
  Value<bool> addedTransactionsOnly,
  required int periodLength,
  Value<BudgetReoccurence?> reoccurrence,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<bool> pinned,
  required int order,
  Value<String> walletFk,
  Value<List<BudgetTransactionFilters>?> budgetTransactionFilters,
  Value<List<String>?> memberTransactionFilters,
  Value<String?> sharedKey,
  Value<SharedOwnerMember?> sharedOwnerMember,
  Value<DateTime?> sharedDateUpdated,
  Value<List<String>?> sharedMembers,
  Value<List<String>?> sharedAllMembersEver,
  Value<bool> isAbsoluteSpendingLimit,
  Value<int> rowid,
});
typedef $$BudgetsTableUpdateCompanionBuilder = BudgetsCompanion Function({
  Value<String> budgetPk,
  Value<String> name,
  Value<double> amount,
  Value<String?> colour,
  Value<DateTime> startDate,
  Value<DateTime> endDate,
  Value<List<String>?> walletFks,
  Value<List<String>?> categoryFks,
  Value<List<String>?> categoryFksExclude,
  Value<bool> income,
  Value<bool> archived,
  Value<bool> addedTransactionsOnly,
  Value<int> periodLength,
  Value<BudgetReoccurence?> reoccurrence,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<bool> pinned,
  Value<int> order,
  Value<String> walletFk,
  Value<List<BudgetTransactionFilters>?> budgetTransactionFilters,
  Value<List<String>?> memberTransactionFilters,
  Value<String?> sharedKey,
  Value<SharedOwnerMember?> sharedOwnerMember,
  Value<DateTime?> sharedDateUpdated,
  Value<List<String>?> sharedMembers,
  Value<List<String>?> sharedAllMembersEver,
  Value<bool> isAbsoluteSpendingLimit,
  Value<int> rowid,
});

class $$BudgetsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $BudgetsTable,
    Budget,
    $$BudgetsTableFilterComposer,
    $$BudgetsTableOrderingComposer,
    $$BudgetsTableProcessedTableManager,
    $$BudgetsTableInsertCompanionBuilder,
    $$BudgetsTableUpdateCompanionBuilder> {
  $$BudgetsTableTableManager(_$FinanceDatabase db, $BudgetsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$BudgetsTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$BudgetsTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) => $$BudgetsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> budgetPk = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<double> amount = const Value.absent(),
            Value<String?> colour = const Value.absent(),
            Value<DateTime> startDate = const Value.absent(),
            Value<DateTime> endDate = const Value.absent(),
            Value<List<String>?> walletFks = const Value.absent(),
            Value<List<String>?> categoryFks = const Value.absent(),
            Value<List<String>?> categoryFksExclude = const Value.absent(),
            Value<bool> income = const Value.absent(),
            Value<bool> archived = const Value.absent(),
            Value<bool> addedTransactionsOnly = const Value.absent(),
            Value<int> periodLength = const Value.absent(),
            Value<BudgetReoccurence?> reoccurrence = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<bool> pinned = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<List<BudgetTransactionFilters>?> budgetTransactionFilters =
                const Value.absent(),
            Value<List<String>?> memberTransactionFilters =
                const Value.absent(),
            Value<String?> sharedKey = const Value.absent(),
            Value<SharedOwnerMember?> sharedOwnerMember = const Value.absent(),
            Value<DateTime?> sharedDateUpdated = const Value.absent(),
            Value<List<String>?> sharedMembers = const Value.absent(),
            Value<List<String>?> sharedAllMembersEver = const Value.absent(),
            Value<bool> isAbsoluteSpendingLimit = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              BudgetsCompanion(
            budgetPk: budgetPk,
            name: name,
            amount: amount,
            colour: colour,
            startDate: startDate,
            endDate: endDate,
            walletFks: walletFks,
            categoryFks: categoryFks,
            categoryFksExclude: categoryFksExclude,
            income: income,
            archived: archived,
            addedTransactionsOnly: addedTransactionsOnly,
            periodLength: periodLength,
            reoccurrence: reoccurrence,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            pinned: pinned,
            order: order,
            walletFk: walletFk,
            budgetTransactionFilters: budgetTransactionFilters,
            memberTransactionFilters: memberTransactionFilters,
            sharedKey: sharedKey,
            sharedOwnerMember: sharedOwnerMember,
            sharedDateUpdated: sharedDateUpdated,
            sharedMembers: sharedMembers,
            sharedAllMembersEver: sharedAllMembersEver,
            isAbsoluteSpendingLimit: isAbsoluteSpendingLimit,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> budgetPk = const Value.absent(),
            required String name,
            required double amount,
            Value<String?> colour = const Value.absent(),
            required DateTime startDate,
            required DateTime endDate,
            Value<List<String>?> walletFks = const Value.absent(),
            Value<List<String>?> categoryFks = const Value.absent(),
            Value<List<String>?> categoryFksExclude = const Value.absent(),
            Value<bool> income = const Value.absent(),
            Value<bool> archived = const Value.absent(),
            Value<bool> addedTransactionsOnly = const Value.absent(),
            required int periodLength,
            Value<BudgetReoccurence?> reoccurrence = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<bool> pinned = const Value.absent(),
            required int order,
            Value<String> walletFk = const Value.absent(),
            Value<List<BudgetTransactionFilters>?> budgetTransactionFilters =
                const Value.absent(),
            Value<List<String>?> memberTransactionFilters =
                const Value.absent(),
            Value<String?> sharedKey = const Value.absent(),
            Value<SharedOwnerMember?> sharedOwnerMember = const Value.absent(),
            Value<DateTime?> sharedDateUpdated = const Value.absent(),
            Value<List<String>?> sharedMembers = const Value.absent(),
            Value<List<String>?> sharedAllMembersEver = const Value.absent(),
            Value<bool> isAbsoluteSpendingLimit = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              BudgetsCompanion.insert(
            budgetPk: budgetPk,
            name: name,
            amount: amount,
            colour: colour,
            startDate: startDate,
            endDate: endDate,
            walletFks: walletFks,
            categoryFks: categoryFks,
            categoryFksExclude: categoryFksExclude,
            income: income,
            archived: archived,
            addedTransactionsOnly: addedTransactionsOnly,
            periodLength: periodLength,
            reoccurrence: reoccurrence,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            pinned: pinned,
            order: order,
            walletFk: walletFk,
            budgetTransactionFilters: budgetTransactionFilters,
            memberTransactionFilters: memberTransactionFilters,
            sharedKey: sharedKey,
            sharedOwnerMember: sharedOwnerMember,
            sharedDateUpdated: sharedDateUpdated,
            sharedMembers: sharedMembers,
            sharedAllMembersEver: sharedAllMembersEver,
            isAbsoluteSpendingLimit: isAbsoluteSpendingLimit,
            rowid: rowid,
          ),
        ));
}

class $$BudgetsTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $BudgetsTable,
    Budget,
    $$BudgetsTableFilterComposer,
    $$BudgetsTableOrderingComposer,
    $$BudgetsTableProcessedTableManager,
    $$BudgetsTableInsertCompanionBuilder,
    $$BudgetsTableUpdateCompanionBuilder> {
  $$BudgetsTableProcessedTableManager(super.$state);
}

class $$BudgetsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $BudgetsTable> {
  $$BudgetsTableFilterComposer(super.$state);
  ColumnFilters<String> get budgetPk => $state.composableBuilder(
      column: $state.table.budgetPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get startDate => $state.composableBuilder(
      column: $state.table.startDate,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get endDate => $state.composableBuilder(
      column: $state.table.endDate,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<String>?, List<String>, String>
      get walletFks => $state.composableBuilder(
          column: $state.table.walletFks,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<String>?, List<String>, String>
      get categoryFks => $state.composableBuilder(
          column: $state.table.categoryFks,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<String>?, List<String>, String>
      get categoryFksExclude => $state.composableBuilder(
          column: $state.table.categoryFksExclude,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get archived => $state.composableBuilder(
      column: $state.table.archived,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get addedTransactionsOnly => $state.composableBuilder(
      column: $state.table.addedTransactionsOnly,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get periodLength => $state.composableBuilder(
      column: $state.table.periodLength,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<BudgetReoccurence?, BudgetReoccurence, int>
      get reoccurrence => $state.composableBuilder(
          column: $state.table.reoccurrence,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get pinned => $state.composableBuilder(
      column: $state.table.pinned,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<BudgetTransactionFilters>?,
          List<BudgetTransactionFilters>, String>
      get budgetTransactionFilters => $state.composableBuilder(
          column: $state.table.budgetTransactionFilters,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<String>?, List<String>, String>
      get memberTransactionFilters => $state.composableBuilder(
          column: $state.table.memberTransactionFilters,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<String> get sharedKey => $state.composableBuilder(
      column: $state.table.sharedKey,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<SharedOwnerMember?, SharedOwnerMember, int>
      get sharedOwnerMember => $state.composableBuilder(
          column: $state.table.sharedOwnerMember,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get sharedDateUpdated => $state.composableBuilder(
      column: $state.table.sharedDateUpdated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<String>?, List<String>, String>
      get sharedMembers => $state.composableBuilder(
          column: $state.table.sharedMembers,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<List<String>?, List<String>, String>
      get sharedAllMembersEver => $state.composableBuilder(
          column: $state.table.sharedAllMembersEver,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<bool> get isAbsoluteSpendingLimit => $state.composableBuilder(
      column: $state.table.isAbsoluteSpendingLimit,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  $$WalletsTableFilterComposer get walletFk {
    final $$WalletsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) => $$WalletsTableFilterComposer(
            ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }

  ComposableFilter categoryBudgetLimitsRefs(
      ComposableFilter Function($$CategoryBudgetLimitsTableFilterComposer f)
          f) {
    final $$CategoryBudgetLimitsTableFilterComposer composer =
        $state.composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.budgetPk,
            referencedTable: $state.db.categoryBudgetLimits,
            getReferencedColumn: (t) => t.budgetFk,
            builder: (joinBuilder, parentComposers) =>
                $$CategoryBudgetLimitsTableFilterComposer(ComposerState(
                    $state.db,
                    $state.db.categoryBudgetLimits,
                    joinBuilder,
                    parentComposers)));
    return f(composer);
  }
}

class $$BudgetsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $BudgetsTable> {
  $$BudgetsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get budgetPk => $state.composableBuilder(
      column: $state.table.budgetPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get colour => $state.composableBuilder(
      column: $state.table.colour,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get startDate => $state.composableBuilder(
      column: $state.table.startDate,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get endDate => $state.composableBuilder(
      column: $state.table.endDate,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get walletFks => $state.composableBuilder(
      column: $state.table.walletFks,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get categoryFks => $state.composableBuilder(
      column: $state.table.categoryFks,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get categoryFksExclude => $state.composableBuilder(
      column: $state.table.categoryFksExclude,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get income => $state.composableBuilder(
      column: $state.table.income,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get archived => $state.composableBuilder(
      column: $state.table.archived,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get addedTransactionsOnly => $state.composableBuilder(
      column: $state.table.addedTransactionsOnly,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get periodLength => $state.composableBuilder(
      column: $state.table.periodLength,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get reoccurrence => $state.composableBuilder(
      column: $state.table.reoccurrence,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get pinned => $state.composableBuilder(
      column: $state.table.pinned,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get budgetTransactionFilters =>
      $state.composableBuilder(
          column: $state.table.budgetTransactionFilters,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get memberTransactionFilters =>
      $state.composableBuilder(
          column: $state.table.memberTransactionFilters,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get sharedKey => $state.composableBuilder(
      column: $state.table.sharedKey,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get sharedOwnerMember => $state.composableBuilder(
      column: $state.table.sharedOwnerMember,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get sharedDateUpdated => $state.composableBuilder(
      column: $state.table.sharedDateUpdated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get sharedMembers => $state.composableBuilder(
      column: $state.table.sharedMembers,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get sharedAllMembersEver => $state.composableBuilder(
      column: $state.table.sharedAllMembersEver,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get isAbsoluteSpendingLimit => $state.composableBuilder(
      column: $state.table.isAbsoluteSpendingLimit,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  $$WalletsTableOrderingComposer get walletFk {
    final $$WalletsTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) =>
            $$WalletsTableOrderingComposer(ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }
}

typedef $$CategoryBudgetLimitsTableInsertCompanionBuilder
    = CategoryBudgetLimitsCompanion Function({
  Value<String> categoryLimitPk,
  required String categoryFk,
  required String budgetFk,
  required double amount,
  Value<DateTime?> dateTimeModified,
  Value<String> walletFk,
  Value<int> rowid,
});
typedef $$CategoryBudgetLimitsTableUpdateCompanionBuilder
    = CategoryBudgetLimitsCompanion Function({
  Value<String> categoryLimitPk,
  Value<String> categoryFk,
  Value<String> budgetFk,
  Value<double> amount,
  Value<DateTime?> dateTimeModified,
  Value<String> walletFk,
  Value<int> rowid,
});

class $$CategoryBudgetLimitsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $CategoryBudgetLimitsTable,
    CategoryBudgetLimit,
    $$CategoryBudgetLimitsTableFilterComposer,
    $$CategoryBudgetLimitsTableOrderingComposer,
    $$CategoryBudgetLimitsTableProcessedTableManager,
    $$CategoryBudgetLimitsTableInsertCompanionBuilder,
    $$CategoryBudgetLimitsTableUpdateCompanionBuilder> {
  $$CategoryBudgetLimitsTableTableManager(
      _$FinanceDatabase db, $CategoryBudgetLimitsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer: $$CategoryBudgetLimitsTableFilterComposer(
              ComposerState(db, table)),
          orderingComposer: $$CategoryBudgetLimitsTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$CategoryBudgetLimitsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> categoryLimitPk = const Value.absent(),
            Value<String> categoryFk = const Value.absent(),
            Value<String> budgetFk = const Value.absent(),
            Value<double> amount = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CategoryBudgetLimitsCompanion(
            categoryLimitPk: categoryLimitPk,
            categoryFk: categoryFk,
            budgetFk: budgetFk,
            amount: amount,
            dateTimeModified: dateTimeModified,
            walletFk: walletFk,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> categoryLimitPk = const Value.absent(),
            required String categoryFk,
            required String budgetFk,
            required double amount,
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CategoryBudgetLimitsCompanion.insert(
            categoryLimitPk: categoryLimitPk,
            categoryFk: categoryFk,
            budgetFk: budgetFk,
            amount: amount,
            dateTimeModified: dateTimeModified,
            walletFk: walletFk,
            rowid: rowid,
          ),
        ));
}

class $$CategoryBudgetLimitsTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $CategoryBudgetLimitsTable,
        CategoryBudgetLimit,
        $$CategoryBudgetLimitsTableFilterComposer,
        $$CategoryBudgetLimitsTableOrderingComposer,
        $$CategoryBudgetLimitsTableProcessedTableManager,
        $$CategoryBudgetLimitsTableInsertCompanionBuilder,
        $$CategoryBudgetLimitsTableUpdateCompanionBuilder> {
  $$CategoryBudgetLimitsTableProcessedTableManager(super.$state);
}

class $$CategoryBudgetLimitsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $CategoryBudgetLimitsTable> {
  $$CategoryBudgetLimitsTableFilterComposer(super.$state);
  ColumnFilters<String> get categoryLimitPk => $state.composableBuilder(
      column: $state.table.categoryLimitPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  $$CategoriesTableFilterComposer get categoryFk {
    final $$CategoriesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableFilterComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$BudgetsTableFilterComposer get budgetFk {
    final $$BudgetsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.budgetFk,
        referencedTable: $state.db.budgets,
        getReferencedColumn: (t) => t.budgetPk,
        builder: (joinBuilder, parentComposers) => $$BudgetsTableFilterComposer(
            ComposerState(
                $state.db, $state.db.budgets, joinBuilder, parentComposers)));
    return composer;
  }

  $$WalletsTableFilterComposer get walletFk {
    final $$WalletsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) => $$WalletsTableFilterComposer(
            ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }
}

class $$CategoryBudgetLimitsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $CategoryBudgetLimitsTable> {
  $$CategoryBudgetLimitsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get categoryLimitPk => $state.composableBuilder(
      column: $state.table.categoryLimitPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get amount => $state.composableBuilder(
      column: $state.table.amount,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  $$CategoriesTableOrderingComposer get categoryFk {
    final $$CategoriesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableOrderingComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$BudgetsTableOrderingComposer get budgetFk {
    final $$BudgetsTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.budgetFk,
        referencedTable: $state.db.budgets,
        getReferencedColumn: (t) => t.budgetPk,
        builder: (joinBuilder, parentComposers) =>
            $$BudgetsTableOrderingComposer(ComposerState(
                $state.db, $state.db.budgets, joinBuilder, parentComposers)));
    return composer;
  }

  $$WalletsTableOrderingComposer get walletFk {
    final $$WalletsTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) =>
            $$WalletsTableOrderingComposer(ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }
}

typedef $$AssociatedTitlesTableInsertCompanionBuilder
    = AssociatedTitlesCompanion Function({
  Value<String> associatedTitlePk,
  required String categoryFk,
  required String title,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  required int order,
  Value<bool> isExactMatch,
  Value<int> rowid,
});
typedef $$AssociatedTitlesTableUpdateCompanionBuilder
    = AssociatedTitlesCompanion Function({
  Value<String> associatedTitlePk,
  Value<String> categoryFk,
  Value<String> title,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<int> order,
  Value<bool> isExactMatch,
  Value<int> rowid,
});

class $$AssociatedTitlesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $AssociatedTitlesTable,
    TransactionAssociatedTitle,
    $$AssociatedTitlesTableFilterComposer,
    $$AssociatedTitlesTableOrderingComposer,
    $$AssociatedTitlesTableProcessedTableManager,
    $$AssociatedTitlesTableInsertCompanionBuilder,
    $$AssociatedTitlesTableUpdateCompanionBuilder> {
  $$AssociatedTitlesTableTableManager(
      _$FinanceDatabase db, $AssociatedTitlesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$AssociatedTitlesTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$AssociatedTitlesTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$AssociatedTitlesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> associatedTitlePk = const Value.absent(),
            Value<String> categoryFk = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<bool> isExactMatch = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              AssociatedTitlesCompanion(
            associatedTitlePk: associatedTitlePk,
            categoryFk: categoryFk,
            title: title,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            order: order,
            isExactMatch: isExactMatch,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> associatedTitlePk = const Value.absent(),
            required String categoryFk,
            required String title,
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            required int order,
            Value<bool> isExactMatch = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              AssociatedTitlesCompanion.insert(
            associatedTitlePk: associatedTitlePk,
            categoryFk: categoryFk,
            title: title,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            order: order,
            isExactMatch: isExactMatch,
            rowid: rowid,
          ),
        ));
}

class $$AssociatedTitlesTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $AssociatedTitlesTable,
        TransactionAssociatedTitle,
        $$AssociatedTitlesTableFilterComposer,
        $$AssociatedTitlesTableOrderingComposer,
        $$AssociatedTitlesTableProcessedTableManager,
        $$AssociatedTitlesTableInsertCompanionBuilder,
        $$AssociatedTitlesTableUpdateCompanionBuilder> {
  $$AssociatedTitlesTableProcessedTableManager(super.$state);
}

class $$AssociatedTitlesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $AssociatedTitlesTable> {
  $$AssociatedTitlesTableFilterComposer(super.$state);
  ColumnFilters<String> get associatedTitlePk => $state.composableBuilder(
      column: $state.table.associatedTitlePk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get title => $state.composableBuilder(
      column: $state.table.title,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get isExactMatch => $state.composableBuilder(
      column: $state.table.isExactMatch,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  $$CategoriesTableFilterComposer get categoryFk {
    final $$CategoriesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableFilterComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }
}

class $$AssociatedTitlesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $AssociatedTitlesTable> {
  $$AssociatedTitlesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get associatedTitlePk => $state.composableBuilder(
      column: $state.table.associatedTitlePk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get title => $state.composableBuilder(
      column: $state.table.title,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get order => $state.composableBuilder(
      column: $state.table.order,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get isExactMatch => $state.composableBuilder(
      column: $state.table.isExactMatch,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  $$CategoriesTableOrderingComposer get categoryFk {
    final $$CategoriesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableOrderingComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }
}

typedef $$AppSettingsTableInsertCompanionBuilder = AppSettingsCompanion
    Function({
  Value<int> settingsPk,
  required String settingsJSON,
  Value<DateTime> dateUpdated,
});
typedef $$AppSettingsTableUpdateCompanionBuilder = AppSettingsCompanion
    Function({
  Value<int> settingsPk,
  Value<String> settingsJSON,
  Value<DateTime> dateUpdated,
});

class $$AppSettingsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $AppSettingsTable,
    AppSetting,
    $$AppSettingsTableFilterComposer,
    $$AppSettingsTableOrderingComposer,
    $$AppSettingsTableProcessedTableManager,
    $$AppSettingsTableInsertCompanionBuilder,
    $$AppSettingsTableUpdateCompanionBuilder> {
  $$AppSettingsTableTableManager(_$FinanceDatabase db, $AppSettingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$AppSettingsTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$AppSettingsTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$AppSettingsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<int> settingsPk = const Value.absent(),
            Value<String> settingsJSON = const Value.absent(),
            Value<DateTime> dateUpdated = const Value.absent(),
          }) =>
              AppSettingsCompanion(
            settingsPk: settingsPk,
            settingsJSON: settingsJSON,
            dateUpdated: dateUpdated,
          ),
          getInsertCompanionBuilder: ({
            Value<int> settingsPk = const Value.absent(),
            required String settingsJSON,
            Value<DateTime> dateUpdated = const Value.absent(),
          }) =>
              AppSettingsCompanion.insert(
            settingsPk: settingsPk,
            settingsJSON: settingsJSON,
            dateUpdated: dateUpdated,
          ),
        ));
}

class $$AppSettingsTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $AppSettingsTable,
    AppSetting,
    $$AppSettingsTableFilterComposer,
    $$AppSettingsTableOrderingComposer,
    $$AppSettingsTableProcessedTableManager,
    $$AppSettingsTableInsertCompanionBuilder,
    $$AppSettingsTableUpdateCompanionBuilder> {
  $$AppSettingsTableProcessedTableManager(super.$state);
}

class $$AppSettingsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer(super.$state);
  ColumnFilters<int> get settingsPk => $state.composableBuilder(
      column: $state.table.settingsPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get settingsJSON => $state.composableBuilder(
      column: $state.table.settingsJSON,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateUpdated => $state.composableBuilder(
      column: $state.table.dateUpdated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$AppSettingsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer(super.$state);
  ColumnOrderings<int> get settingsPk => $state.composableBuilder(
      column: $state.table.settingsPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get settingsJSON => $state.composableBuilder(
      column: $state.table.settingsJSON,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateUpdated => $state.composableBuilder(
      column: $state.table.dateUpdated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$ScannerTemplatesTableInsertCompanionBuilder
    = ScannerTemplatesCompanion Function({
  Value<String> scannerTemplatePk,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  required String templateName,
  required String contains,
  required String titleTransactionBefore,
  required String titleTransactionAfter,
  required String amountTransactionBefore,
  required String amountTransactionAfter,
  required String defaultCategoryFk,
  Value<String> walletFk,
  Value<bool> ignore,
  Value<int> rowid,
});
typedef $$ScannerTemplatesTableUpdateCompanionBuilder
    = ScannerTemplatesCompanion Function({
  Value<String> scannerTemplatePk,
  Value<DateTime> dateCreated,
  Value<DateTime?> dateTimeModified,
  Value<String> templateName,
  Value<String> contains,
  Value<String> titleTransactionBefore,
  Value<String> titleTransactionAfter,
  Value<String> amountTransactionBefore,
  Value<String> amountTransactionAfter,
  Value<String> defaultCategoryFk,
  Value<String> walletFk,
  Value<bool> ignore,
  Value<int> rowid,
});

class $$ScannerTemplatesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $ScannerTemplatesTable,
    ScannerTemplate,
    $$ScannerTemplatesTableFilterComposer,
    $$ScannerTemplatesTableOrderingComposer,
    $$ScannerTemplatesTableProcessedTableManager,
    $$ScannerTemplatesTableInsertCompanionBuilder,
    $$ScannerTemplatesTableUpdateCompanionBuilder> {
  $$ScannerTemplatesTableTableManager(
      _$FinanceDatabase db, $ScannerTemplatesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$ScannerTemplatesTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$ScannerTemplatesTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$ScannerTemplatesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> scannerTemplatePk = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            Value<String> templateName = const Value.absent(),
            Value<String> contains = const Value.absent(),
            Value<String> titleTransactionBefore = const Value.absent(),
            Value<String> titleTransactionAfter = const Value.absent(),
            Value<String> amountTransactionBefore = const Value.absent(),
            Value<String> amountTransactionAfter = const Value.absent(),
            Value<String> defaultCategoryFk = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<bool> ignore = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ScannerTemplatesCompanion(
            scannerTemplatePk: scannerTemplatePk,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            templateName: templateName,
            contains: contains,
            titleTransactionBefore: titleTransactionBefore,
            titleTransactionAfter: titleTransactionAfter,
            amountTransactionBefore: amountTransactionBefore,
            amountTransactionAfter: amountTransactionAfter,
            defaultCategoryFk: defaultCategoryFk,
            walletFk: walletFk,
            ignore: ignore,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> scannerTemplatePk = const Value.absent(),
            Value<DateTime> dateCreated = const Value.absent(),
            Value<DateTime?> dateTimeModified = const Value.absent(),
            required String templateName,
            required String contains,
            required String titleTransactionBefore,
            required String titleTransactionAfter,
            required String amountTransactionBefore,
            required String amountTransactionAfter,
            required String defaultCategoryFk,
            Value<String> walletFk = const Value.absent(),
            Value<bool> ignore = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ScannerTemplatesCompanion.insert(
            scannerTemplatePk: scannerTemplatePk,
            dateCreated: dateCreated,
            dateTimeModified: dateTimeModified,
            templateName: templateName,
            contains: contains,
            titleTransactionBefore: titleTransactionBefore,
            titleTransactionAfter: titleTransactionAfter,
            amountTransactionBefore: amountTransactionBefore,
            amountTransactionAfter: amountTransactionAfter,
            defaultCategoryFk: defaultCategoryFk,
            walletFk: walletFk,
            ignore: ignore,
            rowid: rowid,
          ),
        ));
}

class $$ScannerTemplatesTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $ScannerTemplatesTable,
        ScannerTemplate,
        $$ScannerTemplatesTableFilterComposer,
        $$ScannerTemplatesTableOrderingComposer,
        $$ScannerTemplatesTableProcessedTableManager,
        $$ScannerTemplatesTableInsertCompanionBuilder,
        $$ScannerTemplatesTableUpdateCompanionBuilder> {
  $$ScannerTemplatesTableProcessedTableManager(super.$state);
}

class $$ScannerTemplatesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $ScannerTemplatesTable> {
  $$ScannerTemplatesTableFilterComposer(super.$state);
  ColumnFilters<String> get scannerTemplatePk => $state.composableBuilder(
      column: $state.table.scannerTemplatePk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get templateName => $state.composableBuilder(
      column: $state.table.templateName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get contains => $state.composableBuilder(
      column: $state.table.contains,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get titleTransactionBefore => $state.composableBuilder(
      column: $state.table.titleTransactionBefore,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get titleTransactionAfter => $state.composableBuilder(
      column: $state.table.titleTransactionAfter,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get amountTransactionBefore => $state.composableBuilder(
      column: $state.table.amountTransactionBefore,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get amountTransactionAfter => $state.composableBuilder(
      column: $state.table.amountTransactionAfter,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get ignore => $state.composableBuilder(
      column: $state.table.ignore,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  $$CategoriesTableFilterComposer get defaultCategoryFk {
    final $$CategoriesTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.defaultCategoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableFilterComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$WalletsTableFilterComposer get walletFk {
    final $$WalletsTableFilterComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) => $$WalletsTableFilterComposer(
            ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }
}

class $$ScannerTemplatesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $ScannerTemplatesTable> {
  $$ScannerTemplatesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get scannerTemplatePk => $state.composableBuilder(
      column: $state.table.scannerTemplatePk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateCreated => $state.composableBuilder(
      column: $state.table.dateCreated,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get templateName => $state.composableBuilder(
      column: $state.table.templateName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get contains => $state.composableBuilder(
      column: $state.table.contains,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get titleTransactionBefore =>
      $state.composableBuilder(
          column: $state.table.titleTransactionBefore,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get titleTransactionAfter => $state.composableBuilder(
      column: $state.table.titleTransactionAfter,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get amountTransactionBefore =>
      $state.composableBuilder(
          column: $state.table.amountTransactionBefore,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get amountTransactionAfter =>
      $state.composableBuilder(
          column: $state.table.amountTransactionAfter,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get ignore => $state.composableBuilder(
      column: $state.table.ignore,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  $$CategoriesTableOrderingComposer get defaultCategoryFk {
    final $$CategoriesTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.defaultCategoryFk,
        referencedTable: $state.db.categories,
        getReferencedColumn: (t) => t.categoryPk,
        builder: (joinBuilder, parentComposers) =>
            $$CategoriesTableOrderingComposer(ComposerState($state.db,
                $state.db.categories, joinBuilder, parentComposers)));
    return composer;
  }

  $$WalletsTableOrderingComposer get walletFk {
    final $$WalletsTableOrderingComposer composer = $state.composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.walletFk,
        referencedTable: $state.db.wallets,
        getReferencedColumn: (t) => t.walletPk,
        builder: (joinBuilder, parentComposers) =>
            $$WalletsTableOrderingComposer(ComposerState(
                $state.db, $state.db.wallets, joinBuilder, parentComposers)));
    return composer;
  }
}

typedef $$DeleteLogsTableInsertCompanionBuilder = DeleteLogsCompanion Function({
  Value<String> deleteLogPk,
  required String entryPk,
  required DeleteLogType type,
  Value<DateTime> dateTimeModified,
  Value<int> rowid,
});
typedef $$DeleteLogsTableUpdateCompanionBuilder = DeleteLogsCompanion Function({
  Value<String> deleteLogPk,
  Value<String> entryPk,
  Value<DeleteLogType> type,
  Value<DateTime> dateTimeModified,
  Value<int> rowid,
});

class $$DeleteLogsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $DeleteLogsTable,
    DeleteLog,
    $$DeleteLogsTableFilterComposer,
    $$DeleteLogsTableOrderingComposer,
    $$DeleteLogsTableProcessedTableManager,
    $$DeleteLogsTableInsertCompanionBuilder,
    $$DeleteLogsTableUpdateCompanionBuilder> {
  $$DeleteLogsTableTableManager(_$FinanceDatabase db, $DeleteLogsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$DeleteLogsTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$DeleteLogsTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$DeleteLogsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> deleteLogPk = const Value.absent(),
            Value<String> entryPk = const Value.absent(),
            Value<DeleteLogType> type = const Value.absent(),
            Value<DateTime> dateTimeModified = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DeleteLogsCompanion(
            deleteLogPk: deleteLogPk,
            entryPk: entryPk,
            type: type,
            dateTimeModified: dateTimeModified,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            Value<String> deleteLogPk = const Value.absent(),
            required String entryPk,
            required DeleteLogType type,
            Value<DateTime> dateTimeModified = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DeleteLogsCompanion.insert(
            deleteLogPk: deleteLogPk,
            entryPk: entryPk,
            type: type,
            dateTimeModified: dateTimeModified,
            rowid: rowid,
          ),
        ));
}

class $$DeleteLogsTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $DeleteLogsTable,
    DeleteLog,
    $$DeleteLogsTableFilterComposer,
    $$DeleteLogsTableOrderingComposer,
    $$DeleteLogsTableProcessedTableManager,
    $$DeleteLogsTableInsertCompanionBuilder,
    $$DeleteLogsTableUpdateCompanionBuilder> {
  $$DeleteLogsTableProcessedTableManager(super.$state);
}

class $$DeleteLogsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $DeleteLogsTable> {
  $$DeleteLogsTableFilterComposer(super.$state);
  ColumnFilters<String> get deleteLogPk => $state.composableBuilder(
      column: $state.table.deleteLogPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get entryPk => $state.composableBuilder(
      column: $state.table.entryPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnWithTypeConverterFilters<DeleteLogType, DeleteLogType, int> get type =>
      $state.composableBuilder(
          column: $state.table.type,
          builder: (column, joinBuilders) => ColumnWithTypeConverterFilters(
              column,
              joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$DeleteLogsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $DeleteLogsTable> {
  $$DeleteLogsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get deleteLogPk => $state.composableBuilder(
      column: $state.table.deleteLogPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get entryPk => $state.composableBuilder(
      column: $state.table.entryPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get type => $state.composableBuilder(
      column: $state.table.type,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get dateTimeModified => $state.composableBuilder(
      column: $state.table.dateTimeModified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$PendingTransactionsTableInsertCompanionBuilder
    = PendingTransactionsCompanion Function({
  required String id,
  required String source,
  Value<String?> rawAppPkg,
  required String merchantOrTitle,
  required int amountMinor,
  required String direction,
  Value<String?> pairedPendingId,
  Value<String?> suggestedWalletId,
  Value<String?> suggestedCategoryId,
  Value<double> confidence,
  required String dedupeHash,
  Value<String> status,
  required DateTime occurredAt,
  required DateTime createdAt,
  required String sanitizedSnippet,
  Value<int> rowid,
});
typedef $$PendingTransactionsTableUpdateCompanionBuilder
    = PendingTransactionsCompanion Function({
  Value<String> id,
  Value<String> source,
  Value<String?> rawAppPkg,
  Value<String> merchantOrTitle,
  Value<int> amountMinor,
  Value<String> direction,
  Value<String?> pairedPendingId,
  Value<String?> suggestedWalletId,
  Value<String?> suggestedCategoryId,
  Value<double> confidence,
  Value<String> dedupeHash,
  Value<String> status,
  Value<DateTime> occurredAt,
  Value<DateTime> createdAt,
  Value<String> sanitizedSnippet,
  Value<int> rowid,
});

class $$PendingTransactionsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $PendingTransactionsTable,
    PendingTransactionEntry,
    $$PendingTransactionsTableFilterComposer,
    $$PendingTransactionsTableOrderingComposer,
    $$PendingTransactionsTableProcessedTableManager,
    $$PendingTransactionsTableInsertCompanionBuilder,
    $$PendingTransactionsTableUpdateCompanionBuilder> {
  $$PendingTransactionsTableTableManager(
      _$FinanceDatabase db, $PendingTransactionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer: $$PendingTransactionsTableFilterComposer(
              ComposerState(db, table)),
          orderingComposer: $$PendingTransactionsTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$PendingTransactionsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> id = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<String?> rawAppPkg = const Value.absent(),
            Value<String> merchantOrTitle = const Value.absent(),
            Value<int> amountMinor = const Value.absent(),
            Value<String> direction = const Value.absent(),
            Value<String?> pairedPendingId = const Value.absent(),
            Value<String?> suggestedWalletId = const Value.absent(),
            Value<String?> suggestedCategoryId = const Value.absent(),
            Value<double> confidence = const Value.absent(),
            Value<String> dedupeHash = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<DateTime> occurredAt = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<String> sanitizedSnippet = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PendingTransactionsCompanion(
            id: id,
            source: source,
            rawAppPkg: rawAppPkg,
            merchantOrTitle: merchantOrTitle,
            amountMinor: amountMinor,
            direction: direction,
            pairedPendingId: pairedPendingId,
            suggestedWalletId: suggestedWalletId,
            suggestedCategoryId: suggestedCategoryId,
            confidence: confidence,
            dedupeHash: dedupeHash,
            status: status,
            occurredAt: occurredAt,
            createdAt: createdAt,
            sanitizedSnippet: sanitizedSnippet,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String id,
            required String source,
            Value<String?> rawAppPkg = const Value.absent(),
            required String merchantOrTitle,
            required int amountMinor,
            required String direction,
            Value<String?> pairedPendingId = const Value.absent(),
            Value<String?> suggestedWalletId = const Value.absent(),
            Value<String?> suggestedCategoryId = const Value.absent(),
            Value<double> confidence = const Value.absent(),
            required String dedupeHash,
            Value<String> status = const Value.absent(),
            required DateTime occurredAt,
            required DateTime createdAt,
            required String sanitizedSnippet,
            Value<int> rowid = const Value.absent(),
          }) =>
              PendingTransactionsCompanion.insert(
            id: id,
            source: source,
            rawAppPkg: rawAppPkg,
            merchantOrTitle: merchantOrTitle,
            amountMinor: amountMinor,
            direction: direction,
            pairedPendingId: pairedPendingId,
            suggestedWalletId: suggestedWalletId,
            suggestedCategoryId: suggestedCategoryId,
            confidence: confidence,
            dedupeHash: dedupeHash,
            status: status,
            occurredAt: occurredAt,
            createdAt: createdAt,
            sanitizedSnippet: sanitizedSnippet,
            rowid: rowid,
          ),
        ));
}

class $$PendingTransactionsTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $PendingTransactionsTable,
        PendingTransactionEntry,
        $$PendingTransactionsTableFilterComposer,
        $$PendingTransactionsTableOrderingComposer,
        $$PendingTransactionsTableProcessedTableManager,
        $$PendingTransactionsTableInsertCompanionBuilder,
        $$PendingTransactionsTableUpdateCompanionBuilder> {
  $$PendingTransactionsTableProcessedTableManager(super.$state);
}

class $$PendingTransactionsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $PendingTransactionsTable> {
  $$PendingTransactionsTableFilterComposer(super.$state);
  ColumnFilters<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get source => $state.composableBuilder(
      column: $state.table.source,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get rawAppPkg => $state.composableBuilder(
      column: $state.table.rawAppPkg,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get merchantOrTitle => $state.composableBuilder(
      column: $state.table.merchantOrTitle,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get amountMinor => $state.composableBuilder(
      column: $state.table.amountMinor,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get direction => $state.composableBuilder(
      column: $state.table.direction,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get pairedPendingId => $state.composableBuilder(
      column: $state.table.pairedPendingId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get suggestedWalletId => $state.composableBuilder(
      column: $state.table.suggestedWalletId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get suggestedCategoryId => $state.composableBuilder(
      column: $state.table.suggestedCategoryId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get confidence => $state.composableBuilder(
      column: $state.table.confidence,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get dedupeHash => $state.composableBuilder(
      column: $state.table.dedupeHash,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get status => $state.composableBuilder(
      column: $state.table.status,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get occurredAt => $state.composableBuilder(
      column: $state.table.occurredAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get createdAt => $state.composableBuilder(
      column: $state.table.createdAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get sanitizedSnippet => $state.composableBuilder(
      column: $state.table.sanitizedSnippet,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$PendingTransactionsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $PendingTransactionsTable> {
  $$PendingTransactionsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get source => $state.composableBuilder(
      column: $state.table.source,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get rawAppPkg => $state.composableBuilder(
      column: $state.table.rawAppPkg,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get merchantOrTitle => $state.composableBuilder(
      column: $state.table.merchantOrTitle,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get amountMinor => $state.composableBuilder(
      column: $state.table.amountMinor,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get direction => $state.composableBuilder(
      column: $state.table.direction,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get pairedPendingId => $state.composableBuilder(
      column: $state.table.pairedPendingId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get suggestedWalletId => $state.composableBuilder(
      column: $state.table.suggestedWalletId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get suggestedCategoryId => $state.composableBuilder(
      column: $state.table.suggestedCategoryId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get confidence => $state.composableBuilder(
      column: $state.table.confidence,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get dedupeHash => $state.composableBuilder(
      column: $state.table.dedupeHash,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get status => $state.composableBuilder(
      column: $state.table.status,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get occurredAt => $state.composableBuilder(
      column: $state.table.occurredAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get createdAt => $state.composableBuilder(
      column: $state.table.createdAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get sanitizedSnippet => $state.composableBuilder(
      column: $state.table.sanitizedSnippet,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$MerchantCategoryRulesTableInsertCompanionBuilder
    = MerchantCategoryRulesCompanion Function({
  required String id,
  required String normalizedMerchant,
  required String categoryId,
  Value<String?> walletId,
  Value<int> hitCount,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$MerchantCategoryRulesTableUpdateCompanionBuilder
    = MerchantCategoryRulesCompanion Function({
  Value<String> id,
  Value<String> normalizedMerchant,
  Value<String> categoryId,
  Value<String?> walletId,
  Value<int> hitCount,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$MerchantCategoryRulesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $MerchantCategoryRulesTable,
    MerchantCategoryRuleEntry,
    $$MerchantCategoryRulesTableFilterComposer,
    $$MerchantCategoryRulesTableOrderingComposer,
    $$MerchantCategoryRulesTableProcessedTableManager,
    $$MerchantCategoryRulesTableInsertCompanionBuilder,
    $$MerchantCategoryRulesTableUpdateCompanionBuilder> {
  $$MerchantCategoryRulesTableTableManager(
      _$FinanceDatabase db, $MerchantCategoryRulesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer: $$MerchantCategoryRulesTableFilterComposer(
              ComposerState(db, table)),
          orderingComposer: $$MerchantCategoryRulesTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$MerchantCategoryRulesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> id = const Value.absent(),
            Value<String> normalizedMerchant = const Value.absent(),
            Value<String> categoryId = const Value.absent(),
            Value<String?> walletId = const Value.absent(),
            Value<int> hitCount = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MerchantCategoryRulesCompanion(
            id: id,
            normalizedMerchant: normalizedMerchant,
            categoryId: categoryId,
            walletId: walletId,
            hitCount: hitCount,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String id,
            required String normalizedMerchant,
            required String categoryId,
            Value<String?> walletId = const Value.absent(),
            Value<int> hitCount = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              MerchantCategoryRulesCompanion.insert(
            id: id,
            normalizedMerchant: normalizedMerchant,
            categoryId: categoryId,
            walletId: walletId,
            hitCount: hitCount,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
        ));
}

class $$MerchantCategoryRulesTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $MerchantCategoryRulesTable,
        MerchantCategoryRuleEntry,
        $$MerchantCategoryRulesTableFilterComposer,
        $$MerchantCategoryRulesTableOrderingComposer,
        $$MerchantCategoryRulesTableProcessedTableManager,
        $$MerchantCategoryRulesTableInsertCompanionBuilder,
        $$MerchantCategoryRulesTableUpdateCompanionBuilder> {
  $$MerchantCategoryRulesTableProcessedTableManager(super.$state);
}

class $$MerchantCategoryRulesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $MerchantCategoryRulesTable> {
  $$MerchantCategoryRulesTableFilterComposer(super.$state);
  ColumnFilters<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get normalizedMerchant => $state.composableBuilder(
      column: $state.table.normalizedMerchant,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get categoryId => $state.composableBuilder(
      column: $state.table.categoryId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get walletId => $state.composableBuilder(
      column: $state.table.walletId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get hitCount => $state.composableBuilder(
      column: $state.table.hitCount,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$MerchantCategoryRulesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $MerchantCategoryRulesTable> {
  $$MerchantCategoryRulesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get normalizedMerchant => $state.composableBuilder(
      column: $state.table.normalizedMerchant,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get categoryId => $state.composableBuilder(
      column: $state.table.categoryId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get walletId => $state.composableBuilder(
      column: $state.table.walletId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get hitCount => $state.composableBuilder(
      column: $state.table.hitCount,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$IgnoreRulesTableInsertCompanionBuilder = IgnoreRulesCompanion
    Function({
  required String id,
  Value<String?> packageName,
  required String keywordRegex,
  Value<int> hitCount,
  Value<bool> enabled,
  Value<int> rowid,
});
typedef $$IgnoreRulesTableUpdateCompanionBuilder = IgnoreRulesCompanion
    Function({
  Value<String> id,
  Value<String?> packageName,
  Value<String> keywordRegex,
  Value<int> hitCount,
  Value<bool> enabled,
  Value<int> rowid,
});

class $$IgnoreRulesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $IgnoreRulesTable,
    IgnoreRuleEntry,
    $$IgnoreRulesTableFilterComposer,
    $$IgnoreRulesTableOrderingComposer,
    $$IgnoreRulesTableProcessedTableManager,
    $$IgnoreRulesTableInsertCompanionBuilder,
    $$IgnoreRulesTableUpdateCompanionBuilder> {
  $$IgnoreRulesTableTableManager(_$FinanceDatabase db, $IgnoreRulesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$IgnoreRulesTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$IgnoreRulesTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$IgnoreRulesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> id = const Value.absent(),
            Value<String?> packageName = const Value.absent(),
            Value<String> keywordRegex = const Value.absent(),
            Value<int> hitCount = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              IgnoreRulesCompanion(
            id: id,
            packageName: packageName,
            keywordRegex: keywordRegex,
            hitCount: hitCount,
            enabled: enabled,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String id,
            Value<String?> packageName = const Value.absent(),
            required String keywordRegex,
            Value<int> hitCount = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              IgnoreRulesCompanion.insert(
            id: id,
            packageName: packageName,
            keywordRegex: keywordRegex,
            hitCount: hitCount,
            enabled: enabled,
            rowid: rowid,
          ),
        ));
}

class $$IgnoreRulesTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $IgnoreRulesTable,
    IgnoreRuleEntry,
    $$IgnoreRulesTableFilterComposer,
    $$IgnoreRulesTableOrderingComposer,
    $$IgnoreRulesTableProcessedTableManager,
    $$IgnoreRulesTableInsertCompanionBuilder,
    $$IgnoreRulesTableUpdateCompanionBuilder> {
  $$IgnoreRulesTableProcessedTableManager(super.$state);
}

class $$IgnoreRulesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $IgnoreRulesTable> {
  $$IgnoreRulesTableFilterComposer(super.$state);
  ColumnFilters<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get packageName => $state.composableBuilder(
      column: $state.table.packageName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get keywordRegex => $state.composableBuilder(
      column: $state.table.keywordRegex,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get hitCount => $state.composableBuilder(
      column: $state.table.hitCount,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get enabled => $state.composableBuilder(
      column: $state.table.enabled,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$IgnoreRulesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $IgnoreRulesTable> {
  $$IgnoreRulesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get packageName => $state.composableBuilder(
      column: $state.table.packageName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get keywordRegex => $state.composableBuilder(
      column: $state.table.keywordRegex,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get hitCount => $state.composableBuilder(
      column: $state.table.hitCount,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get enabled => $state.composableBuilder(
      column: $state.table.enabled,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$SyncChangelogTableInsertCompanionBuilder = SyncChangelogCompanion
    Function({
  required String opId,
  required String deviceId,
  required String entityType,
  required String entityId,
  required String opType,
  required String payloadJson,
  required String hlcTimestamp,
  Value<DateTime?> syncedAt,
  Value<int> rowid,
});
typedef $$SyncChangelogTableUpdateCompanionBuilder = SyncChangelogCompanion
    Function({
  Value<String> opId,
  Value<String> deviceId,
  Value<String> entityType,
  Value<String> entityId,
  Value<String> opType,
  Value<String> payloadJson,
  Value<String> hlcTimestamp,
  Value<DateTime?> syncedAt,
  Value<int> rowid,
});

class $$SyncChangelogTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $SyncChangelogTable,
    SyncChangelogEntry,
    $$SyncChangelogTableFilterComposer,
    $$SyncChangelogTableOrderingComposer,
    $$SyncChangelogTableProcessedTableManager,
    $$SyncChangelogTableInsertCompanionBuilder,
    $$SyncChangelogTableUpdateCompanionBuilder> {
  $$SyncChangelogTableTableManager(
      _$FinanceDatabase db, $SyncChangelogTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$SyncChangelogTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$SyncChangelogTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$SyncChangelogTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> opId = const Value.absent(),
            Value<String> deviceId = const Value.absent(),
            Value<String> entityType = const Value.absent(),
            Value<String> entityId = const Value.absent(),
            Value<String> opType = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<String> hlcTimestamp = const Value.absent(),
            Value<DateTime?> syncedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SyncChangelogCompanion(
            opId: opId,
            deviceId: deviceId,
            entityType: entityType,
            entityId: entityId,
            opType: opType,
            payloadJson: payloadJson,
            hlcTimestamp: hlcTimestamp,
            syncedAt: syncedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String opId,
            required String deviceId,
            required String entityType,
            required String entityId,
            required String opType,
            required String payloadJson,
            required String hlcTimestamp,
            Value<DateTime?> syncedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SyncChangelogCompanion.insert(
            opId: opId,
            deviceId: deviceId,
            entityType: entityType,
            entityId: entityId,
            opType: opType,
            payloadJson: payloadJson,
            hlcTimestamp: hlcTimestamp,
            syncedAt: syncedAt,
            rowid: rowid,
          ),
        ));
}

class $$SyncChangelogTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $SyncChangelogTable,
    SyncChangelogEntry,
    $$SyncChangelogTableFilterComposer,
    $$SyncChangelogTableOrderingComposer,
    $$SyncChangelogTableProcessedTableManager,
    $$SyncChangelogTableInsertCompanionBuilder,
    $$SyncChangelogTableUpdateCompanionBuilder> {
  $$SyncChangelogTableProcessedTableManager(super.$state);
}

class $$SyncChangelogTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $SyncChangelogTable> {
  $$SyncChangelogTableFilterComposer(super.$state);
  ColumnFilters<String> get opId => $state.composableBuilder(
      column: $state.table.opId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get deviceId => $state.composableBuilder(
      column: $state.table.deviceId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get entityType => $state.composableBuilder(
      column: $state.table.entityType,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get entityId => $state.composableBuilder(
      column: $state.table.entityId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get opType => $state.composableBuilder(
      column: $state.table.opType,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get payloadJson => $state.composableBuilder(
      column: $state.table.payloadJson,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get hlcTimestamp => $state.composableBuilder(
      column: $state.table.hlcTimestamp,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get syncedAt => $state.composableBuilder(
      column: $state.table.syncedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$SyncChangelogTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $SyncChangelogTable> {
  $$SyncChangelogTableOrderingComposer(super.$state);
  ColumnOrderings<String> get opId => $state.composableBuilder(
      column: $state.table.opId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get deviceId => $state.composableBuilder(
      column: $state.table.deviceId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get entityType => $state.composableBuilder(
      column: $state.table.entityType,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get entityId => $state.composableBuilder(
      column: $state.table.entityId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get opType => $state.composableBuilder(
      column: $state.table.opType,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get payloadJson => $state.composableBuilder(
      column: $state.table.payloadJson,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get hlcTimestamp => $state.composableBuilder(
      column: $state.table.hlcTimestamp,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get syncedAt => $state.composableBuilder(
      column: $state.table.syncedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$WalletStockConfigsTableInsertCompanionBuilder
    = WalletStockConfigsCompanion Function({
  required String walletPk,
  Value<String> accountType,
  Value<String?> brokerBrandId,
  Value<double> buyFeeRatePct,
  Value<double> sellFeeRatePct,
  Value<double> sellTaxRatePct,
  Value<double> dividendTaxRatePct,
  Value<double> marginInterestRatePct,
  Value<bool> excludeTradesFromSpending,
  Value<bool> countDividendAsIncome,
  Value<bool> deleted,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$WalletStockConfigsTableUpdateCompanionBuilder
    = WalletStockConfigsCompanion Function({
  Value<String> walletPk,
  Value<String> accountType,
  Value<String?> brokerBrandId,
  Value<double> buyFeeRatePct,
  Value<double> sellFeeRatePct,
  Value<double> sellTaxRatePct,
  Value<double> dividendTaxRatePct,
  Value<double> marginInterestRatePct,
  Value<bool> excludeTradesFromSpending,
  Value<bool> countDividendAsIncome,
  Value<bool> deleted,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$WalletStockConfigsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $WalletStockConfigsTable,
    WalletStockConfigEntry,
    $$WalletStockConfigsTableFilterComposer,
    $$WalletStockConfigsTableOrderingComposer,
    $$WalletStockConfigsTableProcessedTableManager,
    $$WalletStockConfigsTableInsertCompanionBuilder,
    $$WalletStockConfigsTableUpdateCompanionBuilder> {
  $$WalletStockConfigsTableTableManager(
      _$FinanceDatabase db, $WalletStockConfigsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$WalletStockConfigsTableFilterComposer(ComposerState(db, table)),
          orderingComposer: $$WalletStockConfigsTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$WalletStockConfigsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> walletPk = const Value.absent(),
            Value<String> accountType = const Value.absent(),
            Value<String?> brokerBrandId = const Value.absent(),
            Value<double> buyFeeRatePct = const Value.absent(),
            Value<double> sellFeeRatePct = const Value.absent(),
            Value<double> sellTaxRatePct = const Value.absent(),
            Value<double> dividendTaxRatePct = const Value.absent(),
            Value<double> marginInterestRatePct = const Value.absent(),
            Value<bool> excludeTradesFromSpending = const Value.absent(),
            Value<bool> countDividendAsIncome = const Value.absent(),
            Value<bool> deleted = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WalletStockConfigsCompanion(
            walletPk: walletPk,
            accountType: accountType,
            brokerBrandId: brokerBrandId,
            buyFeeRatePct: buyFeeRatePct,
            sellFeeRatePct: sellFeeRatePct,
            sellTaxRatePct: sellTaxRatePct,
            dividendTaxRatePct: dividendTaxRatePct,
            marginInterestRatePct: marginInterestRatePct,
            excludeTradesFromSpending: excludeTradesFromSpending,
            countDividendAsIncome: countDividendAsIncome,
            deleted: deleted,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String walletPk,
            Value<String> accountType = const Value.absent(),
            Value<String?> brokerBrandId = const Value.absent(),
            Value<double> buyFeeRatePct = const Value.absent(),
            Value<double> sellFeeRatePct = const Value.absent(),
            Value<double> sellTaxRatePct = const Value.absent(),
            Value<double> dividendTaxRatePct = const Value.absent(),
            Value<double> marginInterestRatePct = const Value.absent(),
            Value<bool> excludeTradesFromSpending = const Value.absent(),
            Value<bool> countDividendAsIncome = const Value.absent(),
            Value<bool> deleted = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              WalletStockConfigsCompanion.insert(
            walletPk: walletPk,
            accountType: accountType,
            brokerBrandId: brokerBrandId,
            buyFeeRatePct: buyFeeRatePct,
            sellFeeRatePct: sellFeeRatePct,
            sellTaxRatePct: sellTaxRatePct,
            dividendTaxRatePct: dividendTaxRatePct,
            marginInterestRatePct: marginInterestRatePct,
            excludeTradesFromSpending: excludeTradesFromSpending,
            countDividendAsIncome: countDividendAsIncome,
            deleted: deleted,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
        ));
}

class $$WalletStockConfigsTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $WalletStockConfigsTable,
        WalletStockConfigEntry,
        $$WalletStockConfigsTableFilterComposer,
        $$WalletStockConfigsTableOrderingComposer,
        $$WalletStockConfigsTableProcessedTableManager,
        $$WalletStockConfigsTableInsertCompanionBuilder,
        $$WalletStockConfigsTableUpdateCompanionBuilder> {
  $$WalletStockConfigsTableProcessedTableManager(super.$state);
}

class $$WalletStockConfigsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $WalletStockConfigsTable> {
  $$WalletStockConfigsTableFilterComposer(super.$state);
  ColumnFilters<String> get walletPk => $state.composableBuilder(
      column: $state.table.walletPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get accountType => $state.composableBuilder(
      column: $state.table.accountType,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get brokerBrandId => $state.composableBuilder(
      column: $state.table.brokerBrandId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get buyFeeRatePct => $state.composableBuilder(
      column: $state.table.buyFeeRatePct,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get sellFeeRatePct => $state.composableBuilder(
      column: $state.table.sellFeeRatePct,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get sellTaxRatePct => $state.composableBuilder(
      column: $state.table.sellTaxRatePct,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get dividendTaxRatePct => $state.composableBuilder(
      column: $state.table.dividendTaxRatePct,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get marginInterestRatePct => $state.composableBuilder(
      column: $state.table.marginInterestRatePct,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get excludeTradesFromSpending => $state.composableBuilder(
      column: $state.table.excludeTradesFromSpending,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get countDividendAsIncome => $state.composableBuilder(
      column: $state.table.countDividendAsIncome,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get deleted => $state.composableBuilder(
      column: $state.table.deleted,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$WalletStockConfigsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $WalletStockConfigsTable> {
  $$WalletStockConfigsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get walletPk => $state.composableBuilder(
      column: $state.table.walletPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get accountType => $state.composableBuilder(
      column: $state.table.accountType,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get brokerBrandId => $state.composableBuilder(
      column: $state.table.brokerBrandId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get buyFeeRatePct => $state.composableBuilder(
      column: $state.table.buyFeeRatePct,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get sellFeeRatePct => $state.composableBuilder(
      column: $state.table.sellFeeRatePct,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get sellTaxRatePct => $state.composableBuilder(
      column: $state.table.sellTaxRatePct,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get dividendTaxRatePct => $state.composableBuilder(
      column: $state.table.dividendTaxRatePct,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get marginInterestRatePct => $state.composableBuilder(
      column: $state.table.marginInterestRatePct,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get excludeTradesFromSpending =>
      $state.composableBuilder(
          column: $state.table.excludeTradesFromSpending,
          builder: (column, joinBuilders) =>
              ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get countDividendAsIncome => $state.composableBuilder(
      column: $state.table.countDividendAsIncome,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get deleted => $state.composableBuilder(
      column: $state.table.deleted,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$StockTradesTableInsertCompanionBuilder = StockTradesCompanion
    Function({
  required String id,
  required String walletFk,
  required String symbol,
  required String side,
  Value<int> quantity,
  Value<int> priceVnd,
  Value<int> grossAmountVnd,
  Value<int> feeVnd,
  Value<int> taxVnd,
  Value<bool> syncCash,
  Value<String?> linkedTransactionFk,
  required DateTime executedAt,
  Value<DateTime?> settleAt,
  Value<String> note,
  Value<bool> deleted,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$StockTradesTableUpdateCompanionBuilder = StockTradesCompanion
    Function({
  Value<String> id,
  Value<String> walletFk,
  Value<String> symbol,
  Value<String> side,
  Value<int> quantity,
  Value<int> priceVnd,
  Value<int> grossAmountVnd,
  Value<int> feeVnd,
  Value<int> taxVnd,
  Value<bool> syncCash,
  Value<String?> linkedTransactionFk,
  Value<DateTime> executedAt,
  Value<DateTime?> settleAt,
  Value<String> note,
  Value<bool> deleted,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$StockTradesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $StockTradesTable,
    StockTradeEntry,
    $$StockTradesTableFilterComposer,
    $$StockTradesTableOrderingComposer,
    $$StockTradesTableProcessedTableManager,
    $$StockTradesTableInsertCompanionBuilder,
    $$StockTradesTableUpdateCompanionBuilder> {
  $$StockTradesTableTableManager(_$FinanceDatabase db, $StockTradesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$StockTradesTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$StockTradesTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$StockTradesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> id = const Value.absent(),
            Value<String> walletFk = const Value.absent(),
            Value<String> symbol = const Value.absent(),
            Value<String> side = const Value.absent(),
            Value<int> quantity = const Value.absent(),
            Value<int> priceVnd = const Value.absent(),
            Value<int> grossAmountVnd = const Value.absent(),
            Value<int> feeVnd = const Value.absent(),
            Value<int> taxVnd = const Value.absent(),
            Value<bool> syncCash = const Value.absent(),
            Value<String?> linkedTransactionFk = const Value.absent(),
            Value<DateTime> executedAt = const Value.absent(),
            Value<DateTime?> settleAt = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<bool> deleted = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StockTradesCompanion(
            id: id,
            walletFk: walletFk,
            symbol: symbol,
            side: side,
            quantity: quantity,
            priceVnd: priceVnd,
            grossAmountVnd: grossAmountVnd,
            feeVnd: feeVnd,
            taxVnd: taxVnd,
            syncCash: syncCash,
            linkedTransactionFk: linkedTransactionFk,
            executedAt: executedAt,
            settleAt: settleAt,
            note: note,
            deleted: deleted,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String id,
            required String walletFk,
            required String symbol,
            required String side,
            Value<int> quantity = const Value.absent(),
            Value<int> priceVnd = const Value.absent(),
            Value<int> grossAmountVnd = const Value.absent(),
            Value<int> feeVnd = const Value.absent(),
            Value<int> taxVnd = const Value.absent(),
            Value<bool> syncCash = const Value.absent(),
            Value<String?> linkedTransactionFk = const Value.absent(),
            required DateTime executedAt,
            Value<DateTime?> settleAt = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<bool> deleted = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              StockTradesCompanion.insert(
            id: id,
            walletFk: walletFk,
            symbol: symbol,
            side: side,
            quantity: quantity,
            priceVnd: priceVnd,
            grossAmountVnd: grossAmountVnd,
            feeVnd: feeVnd,
            taxVnd: taxVnd,
            syncCash: syncCash,
            linkedTransactionFk: linkedTransactionFk,
            executedAt: executedAt,
            settleAt: settleAt,
            note: note,
            deleted: deleted,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
        ));
}

class $$StockTradesTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $StockTradesTable,
    StockTradeEntry,
    $$StockTradesTableFilterComposer,
    $$StockTradesTableOrderingComposer,
    $$StockTradesTableProcessedTableManager,
    $$StockTradesTableInsertCompanionBuilder,
    $$StockTradesTableUpdateCompanionBuilder> {
  $$StockTradesTableProcessedTableManager(super.$state);
}

class $$StockTradesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $StockTradesTable> {
  $$StockTradesTableFilterComposer(super.$state);
  ColumnFilters<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get walletFk => $state.composableBuilder(
      column: $state.table.walletFk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get side => $state.composableBuilder(
      column: $state.table.side,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get quantity => $state.composableBuilder(
      column: $state.table.quantity,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get priceVnd => $state.composableBuilder(
      column: $state.table.priceVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get grossAmountVnd => $state.composableBuilder(
      column: $state.table.grossAmountVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get feeVnd => $state.composableBuilder(
      column: $state.table.feeVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get taxVnd => $state.composableBuilder(
      column: $state.table.taxVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get syncCash => $state.composableBuilder(
      column: $state.table.syncCash,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get linkedTransactionFk => $state.composableBuilder(
      column: $state.table.linkedTransactionFk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get executedAt => $state.composableBuilder(
      column: $state.table.executedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get settleAt => $state.composableBuilder(
      column: $state.table.settleAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get note => $state.composableBuilder(
      column: $state.table.note,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get deleted => $state.composableBuilder(
      column: $state.table.deleted,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get createdAt => $state.composableBuilder(
      column: $state.table.createdAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$StockTradesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $StockTradesTable> {
  $$StockTradesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get id => $state.composableBuilder(
      column: $state.table.id,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get walletFk => $state.composableBuilder(
      column: $state.table.walletFk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get side => $state.composableBuilder(
      column: $state.table.side,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get quantity => $state.composableBuilder(
      column: $state.table.quantity,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get priceVnd => $state.composableBuilder(
      column: $state.table.priceVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get grossAmountVnd => $state.composableBuilder(
      column: $state.table.grossAmountVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get feeVnd => $state.composableBuilder(
      column: $state.table.feeVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get taxVnd => $state.composableBuilder(
      column: $state.table.taxVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get syncCash => $state.composableBuilder(
      column: $state.table.syncCash,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get linkedTransactionFk => $state.composableBuilder(
      column: $state.table.linkedTransactionFk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get executedAt => $state.composableBuilder(
      column: $state.table.executedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get settleAt => $state.composableBuilder(
      column: $state.table.settleAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get note => $state.composableBuilder(
      column: $state.table.note,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get deleted => $state.composableBuilder(
      column: $state.table.deleted,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get createdAt => $state.composableBuilder(
      column: $state.table.createdAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$StockSymbolsCacheTableInsertCompanionBuilder
    = StockSymbolsCacheCompanion Function({
  required String symbol,
  required String organName,
  Value<String> organShortName,
  Value<String> enOrganName,
  required String board,
  required String stockType,
  Value<String?> icbCode2,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$StockSymbolsCacheTableUpdateCompanionBuilder
    = StockSymbolsCacheCompanion Function({
  Value<String> symbol,
  Value<String> organName,
  Value<String> organShortName,
  Value<String> enOrganName,
  Value<String> board,
  Value<String> stockType,
  Value<String?> icbCode2,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$StockSymbolsCacheTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $StockSymbolsCacheTable,
    StockSymbolCacheEntry,
    $$StockSymbolsCacheTableFilterComposer,
    $$StockSymbolsCacheTableOrderingComposer,
    $$StockSymbolsCacheTableProcessedTableManager,
    $$StockSymbolsCacheTableInsertCompanionBuilder,
    $$StockSymbolsCacheTableUpdateCompanionBuilder> {
  $$StockSymbolsCacheTableTableManager(
      _$FinanceDatabase db, $StockSymbolsCacheTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$StockSymbolsCacheTableFilterComposer(ComposerState(db, table)),
          orderingComposer: $$StockSymbolsCacheTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$StockSymbolsCacheTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> symbol = const Value.absent(),
            Value<String> organName = const Value.absent(),
            Value<String> organShortName = const Value.absent(),
            Value<String> enOrganName = const Value.absent(),
            Value<String> board = const Value.absent(),
            Value<String> stockType = const Value.absent(),
            Value<String?> icbCode2 = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StockSymbolsCacheCompanion(
            symbol: symbol,
            organName: organName,
            organShortName: organShortName,
            enOrganName: enOrganName,
            board: board,
            stockType: stockType,
            icbCode2: icbCode2,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String symbol,
            required String organName,
            Value<String> organShortName = const Value.absent(),
            Value<String> enOrganName = const Value.absent(),
            required String board,
            required String stockType,
            Value<String?> icbCode2 = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              StockSymbolsCacheCompanion.insert(
            symbol: symbol,
            organName: organName,
            organShortName: organShortName,
            enOrganName: enOrganName,
            board: board,
            stockType: stockType,
            icbCode2: icbCode2,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
        ));
}

class $$StockSymbolsCacheTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $StockSymbolsCacheTable,
        StockSymbolCacheEntry,
        $$StockSymbolsCacheTableFilterComposer,
        $$StockSymbolsCacheTableOrderingComposer,
        $$StockSymbolsCacheTableProcessedTableManager,
        $$StockSymbolsCacheTableInsertCompanionBuilder,
        $$StockSymbolsCacheTableUpdateCompanionBuilder> {
  $$StockSymbolsCacheTableProcessedTableManager(super.$state);
}

class $$StockSymbolsCacheTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $StockSymbolsCacheTable> {
  $$StockSymbolsCacheTableFilterComposer(super.$state);
  ColumnFilters<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get organName => $state.composableBuilder(
      column: $state.table.organName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get organShortName => $state.composableBuilder(
      column: $state.table.organShortName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get enOrganName => $state.composableBuilder(
      column: $state.table.enOrganName,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get board => $state.composableBuilder(
      column: $state.table.board,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get stockType => $state.composableBuilder(
      column: $state.table.stockType,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get icbCode2 => $state.composableBuilder(
      column: $state.table.icbCode2,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$StockSymbolsCacheTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $StockSymbolsCacheTable> {
  $$StockSymbolsCacheTableOrderingComposer(super.$state);
  ColumnOrderings<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get organName => $state.composableBuilder(
      column: $state.table.organName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get organShortName => $state.composableBuilder(
      column: $state.table.organShortName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get enOrganName => $state.composableBuilder(
      column: $state.table.enOrganName,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get board => $state.composableBuilder(
      column: $state.table.board,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get stockType => $state.composableBuilder(
      column: $state.table.stockType,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get icbCode2 => $state.composableBuilder(
      column: $state.table.icbCode2,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$StockQuotesCacheTableInsertCompanionBuilder
    = StockQuotesCacheCompanion Function({
  required String symbol,
  Value<bool> isIndex,
  required double price,
  Value<double> refPrice,
  Value<double> ceilingPrice,
  Value<double> floorPrice,
  Value<double> openPrice,
  Value<double> highPrice,
  Value<double> lowPrice,
  Value<double> change,
  Value<double> changePct,
  Value<int> volume,
  Value<double> valueMillionVnd,
  Value<double> foreignBuyVolume,
  Value<double> foreignSellVolume,
  Value<String> session,
  required String source,
  Value<DateTime?> marketTime,
  required DateTime fetchedAt,
  Value<int> rowid,
});
typedef $$StockQuotesCacheTableUpdateCompanionBuilder
    = StockQuotesCacheCompanion Function({
  Value<String> symbol,
  Value<bool> isIndex,
  Value<double> price,
  Value<double> refPrice,
  Value<double> ceilingPrice,
  Value<double> floorPrice,
  Value<double> openPrice,
  Value<double> highPrice,
  Value<double> lowPrice,
  Value<double> change,
  Value<double> changePct,
  Value<int> volume,
  Value<double> valueMillionVnd,
  Value<double> foreignBuyVolume,
  Value<double> foreignSellVolume,
  Value<String> session,
  Value<String> source,
  Value<DateTime?> marketTime,
  Value<DateTime> fetchedAt,
  Value<int> rowid,
});

class $$StockQuotesCacheTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $StockQuotesCacheTable,
    StockQuoteCacheEntry,
    $$StockQuotesCacheTableFilterComposer,
    $$StockQuotesCacheTableOrderingComposer,
    $$StockQuotesCacheTableProcessedTableManager,
    $$StockQuotesCacheTableInsertCompanionBuilder,
    $$StockQuotesCacheTableUpdateCompanionBuilder> {
  $$StockQuotesCacheTableTableManager(
      _$FinanceDatabase db, $StockQuotesCacheTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$StockQuotesCacheTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$StockQuotesCacheTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$StockQuotesCacheTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> symbol = const Value.absent(),
            Value<bool> isIndex = const Value.absent(),
            Value<double> price = const Value.absent(),
            Value<double> refPrice = const Value.absent(),
            Value<double> ceilingPrice = const Value.absent(),
            Value<double> floorPrice = const Value.absent(),
            Value<double> openPrice = const Value.absent(),
            Value<double> highPrice = const Value.absent(),
            Value<double> lowPrice = const Value.absent(),
            Value<double> change = const Value.absent(),
            Value<double> changePct = const Value.absent(),
            Value<int> volume = const Value.absent(),
            Value<double> valueMillionVnd = const Value.absent(),
            Value<double> foreignBuyVolume = const Value.absent(),
            Value<double> foreignSellVolume = const Value.absent(),
            Value<String> session = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<DateTime?> marketTime = const Value.absent(),
            Value<DateTime> fetchedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StockQuotesCacheCompanion(
            symbol: symbol,
            isIndex: isIndex,
            price: price,
            refPrice: refPrice,
            ceilingPrice: ceilingPrice,
            floorPrice: floorPrice,
            openPrice: openPrice,
            highPrice: highPrice,
            lowPrice: lowPrice,
            change: change,
            changePct: changePct,
            volume: volume,
            valueMillionVnd: valueMillionVnd,
            foreignBuyVolume: foreignBuyVolume,
            foreignSellVolume: foreignSellVolume,
            session: session,
            source: source,
            marketTime: marketTime,
            fetchedAt: fetchedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String symbol,
            Value<bool> isIndex = const Value.absent(),
            required double price,
            Value<double> refPrice = const Value.absent(),
            Value<double> ceilingPrice = const Value.absent(),
            Value<double> floorPrice = const Value.absent(),
            Value<double> openPrice = const Value.absent(),
            Value<double> highPrice = const Value.absent(),
            Value<double> lowPrice = const Value.absent(),
            Value<double> change = const Value.absent(),
            Value<double> changePct = const Value.absent(),
            Value<int> volume = const Value.absent(),
            Value<double> valueMillionVnd = const Value.absent(),
            Value<double> foreignBuyVolume = const Value.absent(),
            Value<double> foreignSellVolume = const Value.absent(),
            Value<String> session = const Value.absent(),
            required String source,
            Value<DateTime?> marketTime = const Value.absent(),
            required DateTime fetchedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              StockQuotesCacheCompanion.insert(
            symbol: symbol,
            isIndex: isIndex,
            price: price,
            refPrice: refPrice,
            ceilingPrice: ceilingPrice,
            floorPrice: floorPrice,
            openPrice: openPrice,
            highPrice: highPrice,
            lowPrice: lowPrice,
            change: change,
            changePct: changePct,
            volume: volume,
            valueMillionVnd: valueMillionVnd,
            foreignBuyVolume: foreignBuyVolume,
            foreignSellVolume: foreignSellVolume,
            session: session,
            source: source,
            marketTime: marketTime,
            fetchedAt: fetchedAt,
            rowid: rowid,
          ),
        ));
}

class $$StockQuotesCacheTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $StockQuotesCacheTable,
        StockQuoteCacheEntry,
        $$StockQuotesCacheTableFilterComposer,
        $$StockQuotesCacheTableOrderingComposer,
        $$StockQuotesCacheTableProcessedTableManager,
        $$StockQuotesCacheTableInsertCompanionBuilder,
        $$StockQuotesCacheTableUpdateCompanionBuilder> {
  $$StockQuotesCacheTableProcessedTableManager(super.$state);
}

class $$StockQuotesCacheTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $StockQuotesCacheTable> {
  $$StockQuotesCacheTableFilterComposer(super.$state);
  ColumnFilters<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get isIndex => $state.composableBuilder(
      column: $state.table.isIndex,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get price => $state.composableBuilder(
      column: $state.table.price,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get refPrice => $state.composableBuilder(
      column: $state.table.refPrice,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get ceilingPrice => $state.composableBuilder(
      column: $state.table.ceilingPrice,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get floorPrice => $state.composableBuilder(
      column: $state.table.floorPrice,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get openPrice => $state.composableBuilder(
      column: $state.table.openPrice,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get highPrice => $state.composableBuilder(
      column: $state.table.highPrice,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get lowPrice => $state.composableBuilder(
      column: $state.table.lowPrice,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get change => $state.composableBuilder(
      column: $state.table.change,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get changePct => $state.composableBuilder(
      column: $state.table.changePct,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get volume => $state.composableBuilder(
      column: $state.table.volume,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get valueMillionVnd => $state.composableBuilder(
      column: $state.table.valueMillionVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get foreignBuyVolume => $state.composableBuilder(
      column: $state.table.foreignBuyVolume,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<double> get foreignSellVolume => $state.composableBuilder(
      column: $state.table.foreignSellVolume,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get session => $state.composableBuilder(
      column: $state.table.session,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get source => $state.composableBuilder(
      column: $state.table.source,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get marketTime => $state.composableBuilder(
      column: $state.table.marketTime,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get fetchedAt => $state.composableBuilder(
      column: $state.table.fetchedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$StockQuotesCacheTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $StockQuotesCacheTable> {
  $$StockQuotesCacheTableOrderingComposer(super.$state);
  ColumnOrderings<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get isIndex => $state.composableBuilder(
      column: $state.table.isIndex,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get price => $state.composableBuilder(
      column: $state.table.price,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get refPrice => $state.composableBuilder(
      column: $state.table.refPrice,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get ceilingPrice => $state.composableBuilder(
      column: $state.table.ceilingPrice,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get floorPrice => $state.composableBuilder(
      column: $state.table.floorPrice,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get openPrice => $state.composableBuilder(
      column: $state.table.openPrice,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get highPrice => $state.composableBuilder(
      column: $state.table.highPrice,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get lowPrice => $state.composableBuilder(
      column: $state.table.lowPrice,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get change => $state.composableBuilder(
      column: $state.table.change,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get changePct => $state.composableBuilder(
      column: $state.table.changePct,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get volume => $state.composableBuilder(
      column: $state.table.volume,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get valueMillionVnd => $state.composableBuilder(
      column: $state.table.valueMillionVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get foreignBuyVolume => $state.composableBuilder(
      column: $state.table.foreignBuyVolume,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<double> get foreignSellVolume => $state.composableBuilder(
      column: $state.table.foreignSellVolume,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get session => $state.composableBuilder(
      column: $state.table.session,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get source => $state.composableBuilder(
      column: $state.table.source,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get marketTime => $state.composableBuilder(
      column: $state.table.marketTime,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get fetchedAt => $state.composableBuilder(
      column: $state.table.fetchedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$StockOhlcvCacheTableInsertCompanionBuilder = StockOhlcvCacheCompanion
    Function({
  required String cacheKey,
  required String symbol,
  required String resolution,
  required String candlesJson,
  required String source,
  required DateTime fetchedAt,
  Value<int> rowid,
});
typedef $$StockOhlcvCacheTableUpdateCompanionBuilder = StockOhlcvCacheCompanion
    Function({
  Value<String> cacheKey,
  Value<String> symbol,
  Value<String> resolution,
  Value<String> candlesJson,
  Value<String> source,
  Value<DateTime> fetchedAt,
  Value<int> rowid,
});

class $$StockOhlcvCacheTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $StockOhlcvCacheTable,
    StockOhlcvCacheEntry,
    $$StockOhlcvCacheTableFilterComposer,
    $$StockOhlcvCacheTableOrderingComposer,
    $$StockOhlcvCacheTableProcessedTableManager,
    $$StockOhlcvCacheTableInsertCompanionBuilder,
    $$StockOhlcvCacheTableUpdateCompanionBuilder> {
  $$StockOhlcvCacheTableTableManager(
      _$FinanceDatabase db, $StockOhlcvCacheTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$StockOhlcvCacheTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$StockOhlcvCacheTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$StockOhlcvCacheTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> cacheKey = const Value.absent(),
            Value<String> symbol = const Value.absent(),
            Value<String> resolution = const Value.absent(),
            Value<String> candlesJson = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<DateTime> fetchedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StockOhlcvCacheCompanion(
            cacheKey: cacheKey,
            symbol: symbol,
            resolution: resolution,
            candlesJson: candlesJson,
            source: source,
            fetchedAt: fetchedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String cacheKey,
            required String symbol,
            required String resolution,
            required String candlesJson,
            required String source,
            required DateTime fetchedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              StockOhlcvCacheCompanion.insert(
            cacheKey: cacheKey,
            symbol: symbol,
            resolution: resolution,
            candlesJson: candlesJson,
            source: source,
            fetchedAt: fetchedAt,
            rowid: rowid,
          ),
        ));
}

class $$StockOhlcvCacheTableProcessedTableManager extends ProcessedTableManager<
    _$FinanceDatabase,
    $StockOhlcvCacheTable,
    StockOhlcvCacheEntry,
    $$StockOhlcvCacheTableFilterComposer,
    $$StockOhlcvCacheTableOrderingComposer,
    $$StockOhlcvCacheTableProcessedTableManager,
    $$StockOhlcvCacheTableInsertCompanionBuilder,
    $$StockOhlcvCacheTableUpdateCompanionBuilder> {
  $$StockOhlcvCacheTableProcessedTableManager(super.$state);
}

class $$StockOhlcvCacheTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $StockOhlcvCacheTable> {
  $$StockOhlcvCacheTableFilterComposer(super.$state);
  ColumnFilters<String> get cacheKey => $state.composableBuilder(
      column: $state.table.cacheKey,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get resolution => $state.composableBuilder(
      column: $state.table.resolution,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get candlesJson => $state.composableBuilder(
      column: $state.table.candlesJson,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get source => $state.composableBuilder(
      column: $state.table.source,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get fetchedAt => $state.composableBuilder(
      column: $state.table.fetchedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$StockOhlcvCacheTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $StockOhlcvCacheTable> {
  $$StockOhlcvCacheTableOrderingComposer(super.$state);
  ColumnOrderings<String> get cacheKey => $state.composableBuilder(
      column: $state.table.cacheKey,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get symbol => $state.composableBuilder(
      column: $state.table.symbol,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get resolution => $state.composableBuilder(
      column: $state.table.resolution,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get candlesJson => $state.composableBuilder(
      column: $state.table.candlesJson,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get source => $state.composableBuilder(
      column: $state.table.source,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get fetchedAt => $state.composableBuilder(
      column: $state.table.fetchedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$PortfolioDailySnapshotsTableInsertCompanionBuilder
    = PortfolioDailySnapshotsCompanion Function({
  required String snapshotKey,
  required String walletPk,
  required String dateIso,
  required int cashVnd,
  required int stockMarketValueVnd,
  required int costBasisVnd,
  required int marginDebtVnd,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PortfolioDailySnapshotsTableUpdateCompanionBuilder
    = PortfolioDailySnapshotsCompanion Function({
  Value<String> snapshotKey,
  Value<String> walletPk,
  Value<String> dateIso,
  Value<int> cashVnd,
  Value<int> stockMarketValueVnd,
  Value<int> costBasisVnd,
  Value<int> marginDebtVnd,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$PortfolioDailySnapshotsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $PortfolioDailySnapshotsTable,
    PortfolioDailySnapshotEntry,
    $$PortfolioDailySnapshotsTableFilterComposer,
    $$PortfolioDailySnapshotsTableOrderingComposer,
    $$PortfolioDailySnapshotsTableProcessedTableManager,
    $$PortfolioDailySnapshotsTableInsertCompanionBuilder,
    $$PortfolioDailySnapshotsTableUpdateCompanionBuilder> {
  $$PortfolioDailySnapshotsTableTableManager(
      _$FinanceDatabase db, $PortfolioDailySnapshotsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer: $$PortfolioDailySnapshotsTableFilterComposer(
              ComposerState(db, table)),
          orderingComposer: $$PortfolioDailySnapshotsTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$PortfolioDailySnapshotsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> snapshotKey = const Value.absent(),
            Value<String> walletPk = const Value.absent(),
            Value<String> dateIso = const Value.absent(),
            Value<int> cashVnd = const Value.absent(),
            Value<int> stockMarketValueVnd = const Value.absent(),
            Value<int> costBasisVnd = const Value.absent(),
            Value<int> marginDebtVnd = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PortfolioDailySnapshotsCompanion(
            snapshotKey: snapshotKey,
            walletPk: walletPk,
            dateIso: dateIso,
            cashVnd: cashVnd,
            stockMarketValueVnd: stockMarketValueVnd,
            costBasisVnd: costBasisVnd,
            marginDebtVnd: marginDebtVnd,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String snapshotKey,
            required String walletPk,
            required String dateIso,
            required int cashVnd,
            required int stockMarketValueVnd,
            required int costBasisVnd,
            required int marginDebtVnd,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              PortfolioDailySnapshotsCompanion.insert(
            snapshotKey: snapshotKey,
            walletPk: walletPk,
            dateIso: dateIso,
            cashVnd: cashVnd,
            stockMarketValueVnd: stockMarketValueVnd,
            costBasisVnd: costBasisVnd,
            marginDebtVnd: marginDebtVnd,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
        ));
}

class $$PortfolioDailySnapshotsTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $PortfolioDailySnapshotsTable,
        PortfolioDailySnapshotEntry,
        $$PortfolioDailySnapshotsTableFilterComposer,
        $$PortfolioDailySnapshotsTableOrderingComposer,
        $$PortfolioDailySnapshotsTableProcessedTableManager,
        $$PortfolioDailySnapshotsTableInsertCompanionBuilder,
        $$PortfolioDailySnapshotsTableUpdateCompanionBuilder> {
  $$PortfolioDailySnapshotsTableProcessedTableManager(super.$state);
}

class $$PortfolioDailySnapshotsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $PortfolioDailySnapshotsTable> {
  $$PortfolioDailySnapshotsTableFilterComposer(super.$state);
  ColumnFilters<String> get snapshotKey => $state.composableBuilder(
      column: $state.table.snapshotKey,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get walletPk => $state.composableBuilder(
      column: $state.table.walletPk,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get dateIso => $state.composableBuilder(
      column: $state.table.dateIso,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get cashVnd => $state.composableBuilder(
      column: $state.table.cashVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get stockMarketValueVnd => $state.composableBuilder(
      column: $state.table.stockMarketValueVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get costBasisVnd => $state.composableBuilder(
      column: $state.table.costBasisVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get marginDebtVnd => $state.composableBuilder(
      column: $state.table.marginDebtVnd,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$PortfolioDailySnapshotsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $PortfolioDailySnapshotsTable> {
  $$PortfolioDailySnapshotsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get snapshotKey => $state.composableBuilder(
      column: $state.table.snapshotKey,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get walletPk => $state.composableBuilder(
      column: $state.table.walletPk,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get dateIso => $state.composableBuilder(
      column: $state.table.dateIso,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get cashVnd => $state.composableBuilder(
      column: $state.table.cashVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get stockMarketValueVnd => $state.composableBuilder(
      column: $state.table.stockMarketValueVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get costBasisVnd => $state.composableBuilder(
      column: $state.table.costBasisVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get marginDebtVnd => $state.composableBuilder(
      column: $state.table.marginDebtVnd,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$InstalledPluginsTableInsertCompanionBuilder
    = InstalledPluginsCompanion Function({
  required String pluginId,
  required String name,
  required String activeVersion,
  Value<String?> previousVersion,
  Value<String?> pendingVersion,
  Value<String> installState,
  Value<bool> activeVerified,
  Value<bool> isOfficialSigned,
  Value<bool> enabled,
  required String manifestJson,
  required String packageSha256,
  Value<DateTime> installedAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$InstalledPluginsTableUpdateCompanionBuilder
    = InstalledPluginsCompanion Function({
  Value<String> pluginId,
  Value<String> name,
  Value<String> activeVersion,
  Value<String?> previousVersion,
  Value<String?> pendingVersion,
  Value<String> installState,
  Value<bool> activeVerified,
  Value<bool> isOfficialSigned,
  Value<bool> enabled,
  Value<String> manifestJson,
  Value<String> packageSha256,
  Value<DateTime> installedAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$InstalledPluginsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $InstalledPluginsTable,
    InstalledPlugin,
    $$InstalledPluginsTableFilterComposer,
    $$InstalledPluginsTableOrderingComposer,
    $$InstalledPluginsTableProcessedTableManager,
    $$InstalledPluginsTableInsertCompanionBuilder,
    $$InstalledPluginsTableUpdateCompanionBuilder> {
  $$InstalledPluginsTableTableManager(
      _$FinanceDatabase db, $InstalledPluginsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer:
              $$InstalledPluginsTableFilterComposer(ComposerState(db, table)),
          orderingComposer:
              $$InstalledPluginsTableOrderingComposer(ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$InstalledPluginsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> pluginId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> activeVersion = const Value.absent(),
            Value<String?> previousVersion = const Value.absent(),
            Value<String?> pendingVersion = const Value.absent(),
            Value<String> installState = const Value.absent(),
            Value<bool> activeVerified = const Value.absent(),
            Value<bool> isOfficialSigned = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<String> manifestJson = const Value.absent(),
            Value<String> packageSha256 = const Value.absent(),
            Value<DateTime> installedAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InstalledPluginsCompanion(
            pluginId: pluginId,
            name: name,
            activeVersion: activeVersion,
            previousVersion: previousVersion,
            pendingVersion: pendingVersion,
            installState: installState,
            activeVerified: activeVerified,
            isOfficialSigned: isOfficialSigned,
            enabled: enabled,
            manifestJson: manifestJson,
            packageSha256: packageSha256,
            installedAt: installedAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String pluginId,
            required String name,
            required String activeVersion,
            Value<String?> previousVersion = const Value.absent(),
            Value<String?> pendingVersion = const Value.absent(),
            Value<String> installState = const Value.absent(),
            Value<bool> activeVerified = const Value.absent(),
            Value<bool> isOfficialSigned = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            required String manifestJson,
            required String packageSha256,
            Value<DateTime> installedAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InstalledPluginsCompanion.insert(
            pluginId: pluginId,
            name: name,
            activeVersion: activeVersion,
            previousVersion: previousVersion,
            pendingVersion: pendingVersion,
            installState: installState,
            activeVerified: activeVerified,
            isOfficialSigned: isOfficialSigned,
            enabled: enabled,
            manifestJson: manifestJson,
            packageSha256: packageSha256,
            installedAt: installedAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
        ));
}

class $$InstalledPluginsTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $InstalledPluginsTable,
        InstalledPlugin,
        $$InstalledPluginsTableFilterComposer,
        $$InstalledPluginsTableOrderingComposer,
        $$InstalledPluginsTableProcessedTableManager,
        $$InstalledPluginsTableInsertCompanionBuilder,
        $$InstalledPluginsTableUpdateCompanionBuilder> {
  $$InstalledPluginsTableProcessedTableManager(super.$state);
}

class $$InstalledPluginsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $InstalledPluginsTable> {
  $$InstalledPluginsTableFilterComposer(super.$state);
  ColumnFilters<String> get pluginId => $state.composableBuilder(
      column: $state.table.pluginId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get activeVersion => $state.composableBuilder(
      column: $state.table.activeVersion,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get previousVersion => $state.composableBuilder(
      column: $state.table.previousVersion,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get pendingVersion => $state.composableBuilder(
      column: $state.table.pendingVersion,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get installState => $state.composableBuilder(
      column: $state.table.installState,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get activeVerified => $state.composableBuilder(
      column: $state.table.activeVerified,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get isOfficialSigned => $state.composableBuilder(
      column: $state.table.isOfficialSigned,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<bool> get enabled => $state.composableBuilder(
      column: $state.table.enabled,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get manifestJson => $state.composableBuilder(
      column: $state.table.manifestJson,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get packageSha256 => $state.composableBuilder(
      column: $state.table.packageSha256,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get installedAt => $state.composableBuilder(
      column: $state.table.installedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$InstalledPluginsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $InstalledPluginsTable> {
  $$InstalledPluginsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get pluginId => $state.composableBuilder(
      column: $state.table.pluginId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get name => $state.composableBuilder(
      column: $state.table.name,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get activeVersion => $state.composableBuilder(
      column: $state.table.activeVersion,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get previousVersion => $state.composableBuilder(
      column: $state.table.previousVersion,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get pendingVersion => $state.composableBuilder(
      column: $state.table.pendingVersion,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get installState => $state.composableBuilder(
      column: $state.table.installState,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get activeVerified => $state.composableBuilder(
      column: $state.table.activeVerified,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get isOfficialSigned => $state.composableBuilder(
      column: $state.table.isOfficialSigned,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<bool> get enabled => $state.composableBuilder(
      column: $state.table.enabled,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get manifestJson => $state.composableBuilder(
      column: $state.table.manifestJson,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get packageSha256 => $state.composableBuilder(
      column: $state.table.packageSha256,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get installedAt => $state.composableBuilder(
      column: $state.table.installedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$PluginStorageEntriesTableInsertCompanionBuilder
    = PluginStorageEntriesCompanion Function({
  required String pluginId,
  required String storageKey,
  required String valueJson,
  required int byteSize,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$PluginStorageEntriesTableUpdateCompanionBuilder
    = PluginStorageEntriesCompanion Function({
  Value<String> pluginId,
  Value<String> storageKey,
  Value<String> valueJson,
  Value<int> byteSize,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$PluginStorageEntriesTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $PluginStorageEntriesTable,
    PluginStorageEntry,
    $$PluginStorageEntriesTableFilterComposer,
    $$PluginStorageEntriesTableOrderingComposer,
    $$PluginStorageEntriesTableProcessedTableManager,
    $$PluginStorageEntriesTableInsertCompanionBuilder,
    $$PluginStorageEntriesTableUpdateCompanionBuilder> {
  $$PluginStorageEntriesTableTableManager(
      _$FinanceDatabase db, $PluginStorageEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer: $$PluginStorageEntriesTableFilterComposer(
              ComposerState(db, table)),
          orderingComposer: $$PluginStorageEntriesTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$PluginStorageEntriesTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> pluginId = const Value.absent(),
            Value<String> storageKey = const Value.absent(),
            Value<String> valueJson = const Value.absent(),
            Value<int> byteSize = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PluginStorageEntriesCompanion(
            pluginId: pluginId,
            storageKey: storageKey,
            valueJson: valueJson,
            byteSize: byteSize,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String pluginId,
            required String storageKey,
            required String valueJson,
            required int byteSize,
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PluginStorageEntriesCompanion.insert(
            pluginId: pluginId,
            storageKey: storageKey,
            valueJson: valueJson,
            byteSize: byteSize,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
        ));
}

class $$PluginStorageEntriesTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $PluginStorageEntriesTable,
        PluginStorageEntry,
        $$PluginStorageEntriesTableFilterComposer,
        $$PluginStorageEntriesTableOrderingComposer,
        $$PluginStorageEntriesTableProcessedTableManager,
        $$PluginStorageEntriesTableInsertCompanionBuilder,
        $$PluginStorageEntriesTableUpdateCompanionBuilder> {
  $$PluginStorageEntriesTableProcessedTableManager(super.$state);
}

class $$PluginStorageEntriesTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $PluginStorageEntriesTable> {
  $$PluginStorageEntriesTableFilterComposer(super.$state);
  ColumnFilters<String> get pluginId => $state.composableBuilder(
      column: $state.table.pluginId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get storageKey => $state.composableBuilder(
      column: $state.table.storageKey,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get valueJson => $state.composableBuilder(
      column: $state.table.valueJson,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<int> get byteSize => $state.composableBuilder(
      column: $state.table.byteSize,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$PluginStorageEntriesTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $PluginStorageEntriesTable> {
  $$PluginStorageEntriesTableOrderingComposer(super.$state);
  ColumnOrderings<String> get pluginId => $state.composableBuilder(
      column: $state.table.pluginId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get storageKey => $state.composableBuilder(
      column: $state.table.storageKey,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get valueJson => $state.composableBuilder(
      column: $state.table.valueJson,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<int> get byteSize => $state.composableBuilder(
      column: $state.table.byteSize,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get updatedAt => $state.composableBuilder(
      column: $state.table.updatedAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

typedef $$PluginProposalReceiptsTableInsertCompanionBuilder
    = PluginProposalReceiptsCompanion Function({
  required String pluginId,
  required String idempotencyKey,
  required String targetType,
  required String targetId,
  Value<DateTime> createdAt,
  Value<int> rowid,
});
typedef $$PluginProposalReceiptsTableUpdateCompanionBuilder
    = PluginProposalReceiptsCompanion Function({
  Value<String> pluginId,
  Value<String> idempotencyKey,
  Value<String> targetType,
  Value<String> targetId,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$PluginProposalReceiptsTableTableManager extends RootTableManager<
    _$FinanceDatabase,
    $PluginProposalReceiptsTable,
    PluginProposalReceipt,
    $$PluginProposalReceiptsTableFilterComposer,
    $$PluginProposalReceiptsTableOrderingComposer,
    $$PluginProposalReceiptsTableProcessedTableManager,
    $$PluginProposalReceiptsTableInsertCompanionBuilder,
    $$PluginProposalReceiptsTableUpdateCompanionBuilder> {
  $$PluginProposalReceiptsTableTableManager(
      _$FinanceDatabase db, $PluginProposalReceiptsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          filteringComposer: $$PluginProposalReceiptsTableFilterComposer(
              ComposerState(db, table)),
          orderingComposer: $$PluginProposalReceiptsTableOrderingComposer(
              ComposerState(db, table)),
          getChildManagerBuilder: (p) =>
              $$PluginProposalReceiptsTableProcessedTableManager(p),
          getUpdateCompanionBuilder: ({
            Value<String> pluginId = const Value.absent(),
            Value<String> idempotencyKey = const Value.absent(),
            Value<String> targetType = const Value.absent(),
            Value<String> targetId = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PluginProposalReceiptsCompanion(
            pluginId: pluginId,
            idempotencyKey: idempotencyKey,
            targetType: targetType,
            targetId: targetId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          getInsertCompanionBuilder: ({
            required String pluginId,
            required String idempotencyKey,
            required String targetType,
            required String targetId,
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PluginProposalReceiptsCompanion.insert(
            pluginId: pluginId,
            idempotencyKey: idempotencyKey,
            targetType: targetType,
            targetId: targetId,
            createdAt: createdAt,
            rowid: rowid,
          ),
        ));
}

class $$PluginProposalReceiptsTableProcessedTableManager
    extends ProcessedTableManager<
        _$FinanceDatabase,
        $PluginProposalReceiptsTable,
        PluginProposalReceipt,
        $$PluginProposalReceiptsTableFilterComposer,
        $$PluginProposalReceiptsTableOrderingComposer,
        $$PluginProposalReceiptsTableProcessedTableManager,
        $$PluginProposalReceiptsTableInsertCompanionBuilder,
        $$PluginProposalReceiptsTableUpdateCompanionBuilder> {
  $$PluginProposalReceiptsTableProcessedTableManager(super.$state);
}

class $$PluginProposalReceiptsTableFilterComposer
    extends FilterComposer<_$FinanceDatabase, $PluginProposalReceiptsTable> {
  $$PluginProposalReceiptsTableFilterComposer(super.$state);
  ColumnFilters<String> get pluginId => $state.composableBuilder(
      column: $state.table.pluginId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get idempotencyKey => $state.composableBuilder(
      column: $state.table.idempotencyKey,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get targetType => $state.composableBuilder(
      column: $state.table.targetType,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<String> get targetId => $state.composableBuilder(
      column: $state.table.targetId,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));

  ColumnFilters<DateTime> get createdAt => $state.composableBuilder(
      column: $state.table.createdAt,
      builder: (column, joinBuilders) =>
          ColumnFilters(column, joinBuilders: joinBuilders));
}

class $$PluginProposalReceiptsTableOrderingComposer
    extends OrderingComposer<_$FinanceDatabase, $PluginProposalReceiptsTable> {
  $$PluginProposalReceiptsTableOrderingComposer(super.$state);
  ColumnOrderings<String> get pluginId => $state.composableBuilder(
      column: $state.table.pluginId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get idempotencyKey => $state.composableBuilder(
      column: $state.table.idempotencyKey,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get targetType => $state.composableBuilder(
      column: $state.table.targetType,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<String> get targetId => $state.composableBuilder(
      column: $state.table.targetId,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));

  ColumnOrderings<DateTime> get createdAt => $state.composableBuilder(
      column: $state.table.createdAt,
      builder: (column, joinBuilders) =>
          ColumnOrderings(column, joinBuilders: joinBuilders));
}

class _$FinanceDatabaseManager {
  final _$FinanceDatabase _db;
  _$FinanceDatabaseManager(this._db);
  $$WalletsTableTableManager get wallets =>
      $$WalletsTableTableManager(_db, _db.wallets);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$ObjectivesTableTableManager get objectives =>
      $$ObjectivesTableTableManager(_db, _db.objectives);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
  $$BudgetsTableTableManager get budgets =>
      $$BudgetsTableTableManager(_db, _db.budgets);
  $$CategoryBudgetLimitsTableTableManager get categoryBudgetLimits =>
      $$CategoryBudgetLimitsTableTableManager(_db, _db.categoryBudgetLimits);
  $$AssociatedTitlesTableTableManager get associatedTitles =>
      $$AssociatedTitlesTableTableManager(_db, _db.associatedTitles);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$ScannerTemplatesTableTableManager get scannerTemplates =>
      $$ScannerTemplatesTableTableManager(_db, _db.scannerTemplates);
  $$DeleteLogsTableTableManager get deleteLogs =>
      $$DeleteLogsTableTableManager(_db, _db.deleteLogs);
  $$PendingTransactionsTableTableManager get pendingTransactions =>
      $$PendingTransactionsTableTableManager(_db, _db.pendingTransactions);
  $$MerchantCategoryRulesTableTableManager get merchantCategoryRules =>
      $$MerchantCategoryRulesTableTableManager(_db, _db.merchantCategoryRules);
  $$IgnoreRulesTableTableManager get ignoreRules =>
      $$IgnoreRulesTableTableManager(_db, _db.ignoreRules);
  $$SyncChangelogTableTableManager get syncChangelog =>
      $$SyncChangelogTableTableManager(_db, _db.syncChangelog);
  $$WalletStockConfigsTableTableManager get walletStockConfigs =>
      $$WalletStockConfigsTableTableManager(_db, _db.walletStockConfigs);
  $$StockTradesTableTableManager get stockTrades =>
      $$StockTradesTableTableManager(_db, _db.stockTrades);
  $$StockSymbolsCacheTableTableManager get stockSymbolsCache =>
      $$StockSymbolsCacheTableTableManager(_db, _db.stockSymbolsCache);
  $$StockQuotesCacheTableTableManager get stockQuotesCache =>
      $$StockQuotesCacheTableTableManager(_db, _db.stockQuotesCache);
  $$StockOhlcvCacheTableTableManager get stockOhlcvCache =>
      $$StockOhlcvCacheTableTableManager(_db, _db.stockOhlcvCache);
  $$PortfolioDailySnapshotsTableTableManager get portfolioDailySnapshots =>
      $$PortfolioDailySnapshotsTableTableManager(
          _db, _db.portfolioDailySnapshots);
  $$InstalledPluginsTableTableManager get installedPlugins =>
      $$InstalledPluginsTableTableManager(_db, _db.installedPlugins);
  $$PluginStorageEntriesTableTableManager get pluginStorageEntries =>
      $$PluginStorageEntriesTableTableManager(_db, _db.pluginStorageEntries);
  $$PluginProposalReceiptsTableTableManager get pluginProposalReceipts =>
      $$PluginProposalReceiptsTableTableManager(
          _db, _db.pluginProposalReceipts);
}
