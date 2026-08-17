// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $PairedDevicesTable extends PairedDevices
    with TableInfo<$PairedDevicesTable, PairedDeviceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PairedDevicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DevicePlatform, String> platform =
      GeneratedColumn<String>(
        'platform',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DevicePlatform>($PairedDevicesTable.$converterplatform);
  static const VerificationMeta _certificatePemMeta = const VerificationMeta(
    'certificatePem',
  );
  @override
  late final GeneratedColumn<String> certificatePem = GeneratedColumn<String>(
    'certificate_pem',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pairedAtMeta = const VerificationMeta(
    'pairedAt',
  );
  @override
  late final GeneratedColumn<DateTime> pairedAt = GeneratedColumn<DateTime>(
    'paired_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSeenAtMeta = const VerificationMeta(
    'lastSeenAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSeenAt = GeneratedColumn<DateTime>(
    'last_seen_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revokedAtMeta = const VerificationMeta(
    'revokedAt',
  );
  @override
  late final GeneratedColumn<DateTime> revokedAt = GeneratedColumn<DateTime>(
    'revoked_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    deviceId,
    name,
    platform,
    certificatePem,
    pairedAt,
    lastSeenAt,
    revokedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'paired_devices';
  @override
  VerificationContext validateIntegrity(
    Insertable<PairedDeviceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('certificate_pem')) {
      context.handle(
        _certificatePemMeta,
        certificatePem.isAcceptableOrUnknown(
          data['certificate_pem']!,
          _certificatePemMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_certificatePemMeta);
    }
    if (data.containsKey('paired_at')) {
      context.handle(
        _pairedAtMeta,
        pairedAt.isAcceptableOrUnknown(data['paired_at']!, _pairedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_pairedAtMeta);
    }
    if (data.containsKey('last_seen_at')) {
      context.handle(
        _lastSeenAtMeta,
        lastSeenAt.isAcceptableOrUnknown(
          data['last_seen_at']!,
          _lastSeenAtMeta,
        ),
      );
    }
    if (data.containsKey('revoked_at')) {
      context.handle(
        _revokedAtMeta,
        revokedAt.isAcceptableOrUnknown(data['revoked_at']!, _revokedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {deviceId};
  @override
  PairedDeviceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PairedDeviceRow(
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      platform: $PairedDevicesTable.$converterplatform.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}platform'],
        )!,
      ),
      certificatePem: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}certificate_pem'],
      )!,
      pairedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}paired_at'],
      )!,
      lastSeenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_seen_at'],
      ),
      revokedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}revoked_at'],
      ),
    );
  }

  @override
  $PairedDevicesTable createAlias(String alias) {
    return $PairedDevicesTable(attachedDatabase, alias);
  }

  static TypeConverter<DevicePlatform, String> $converterplatform =
      const DevicePlatformConverter();
}

class PairedDeviceRow extends DataClass implements Insertable<PairedDeviceRow> {
  /// base32(SHA-256(certificate DER)). Derived from [certificatePem] and never
  /// stored independently of it.
  final String deviceId;

  /// Learned over the authenticated pairing channel, never from an
  /// unauthenticated LAN announcement.
  final String name;
  final DevicePlatform platform;

  /// The peer's self-signed certificate, and the whole reason this table
  /// exists: the TLS trust bundle is built from these bytes. A row without it
  /// cannot be authenticated at all, so it is NOT NULL and has no default.
  final String certificatePem;
  final DateTime pairedAt;
  final DateTime? lastSeenAt;

  /// Non-null means revoked. Kept as a tombstone rather than deleting the row
  /// so a revoked certificate can never be silently re-trusted by a stale
  /// pairing attempt, and so history retains the device's name.
  final DateTime? revokedAt;
  const PairedDeviceRow({
    required this.deviceId,
    required this.name,
    required this.platform,
    required this.certificatePem,
    required this.pairedAt,
    this.lastSeenAt,
    this.revokedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['device_id'] = Variable<String>(deviceId);
    map['name'] = Variable<String>(name);
    {
      map['platform'] = Variable<String>(
        $PairedDevicesTable.$converterplatform.toSql(platform),
      );
    }
    map['certificate_pem'] = Variable<String>(certificatePem);
    map['paired_at'] = Variable<DateTime>(pairedAt);
    if (!nullToAbsent || lastSeenAt != null) {
      map['last_seen_at'] = Variable<DateTime>(lastSeenAt);
    }
    if (!nullToAbsent || revokedAt != null) {
      map['revoked_at'] = Variable<DateTime>(revokedAt);
    }
    return map;
  }

  PairedDevicesCompanion toCompanion(bool nullToAbsent) {
    return PairedDevicesCompanion(
      deviceId: Value(deviceId),
      name: Value(name),
      platform: Value(platform),
      certificatePem: Value(certificatePem),
      pairedAt: Value(pairedAt),
      lastSeenAt: lastSeenAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSeenAt),
      revokedAt: revokedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(revokedAt),
    );
  }

  factory PairedDeviceRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PairedDeviceRow(
      deviceId: serializer.fromJson<String>(json['deviceId']),
      name: serializer.fromJson<String>(json['name']),
      platform: serializer.fromJson<DevicePlatform>(json['platform']),
      certificatePem: serializer.fromJson<String>(json['certificatePem']),
      pairedAt: serializer.fromJson<DateTime>(json['pairedAt']),
      lastSeenAt: serializer.fromJson<DateTime?>(json['lastSeenAt']),
      revokedAt: serializer.fromJson<DateTime?>(json['revokedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'deviceId': serializer.toJson<String>(deviceId),
      'name': serializer.toJson<String>(name),
      'platform': serializer.toJson<DevicePlatform>(platform),
      'certificatePem': serializer.toJson<String>(certificatePem),
      'pairedAt': serializer.toJson<DateTime>(pairedAt),
      'lastSeenAt': serializer.toJson<DateTime?>(lastSeenAt),
      'revokedAt': serializer.toJson<DateTime?>(revokedAt),
    };
  }

  PairedDeviceRow copyWith({
    String? deviceId,
    String? name,
    DevicePlatform? platform,
    String? certificatePem,
    DateTime? pairedAt,
    Value<DateTime?> lastSeenAt = const Value.absent(),
    Value<DateTime?> revokedAt = const Value.absent(),
  }) => PairedDeviceRow(
    deviceId: deviceId ?? this.deviceId,
    name: name ?? this.name,
    platform: platform ?? this.platform,
    certificatePem: certificatePem ?? this.certificatePem,
    pairedAt: pairedAt ?? this.pairedAt,
    lastSeenAt: lastSeenAt.present ? lastSeenAt.value : this.lastSeenAt,
    revokedAt: revokedAt.present ? revokedAt.value : this.revokedAt,
  );
  PairedDeviceRow copyWithCompanion(PairedDevicesCompanion data) {
    return PairedDeviceRow(
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      name: data.name.present ? data.name.value : this.name,
      platform: data.platform.present ? data.platform.value : this.platform,
      certificatePem: data.certificatePem.present
          ? data.certificatePem.value
          : this.certificatePem,
      pairedAt: data.pairedAt.present ? data.pairedAt.value : this.pairedAt,
      lastSeenAt: data.lastSeenAt.present
          ? data.lastSeenAt.value
          : this.lastSeenAt,
      revokedAt: data.revokedAt.present ? data.revokedAt.value : this.revokedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PairedDeviceRow(')
          ..write('deviceId: $deviceId, ')
          ..write('name: $name, ')
          ..write('platform: $platform, ')
          ..write('certificatePem: $certificatePem, ')
          ..write('pairedAt: $pairedAt, ')
          ..write('lastSeenAt: $lastSeenAt, ')
          ..write('revokedAt: $revokedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    deviceId,
    name,
    platform,
    certificatePem,
    pairedAt,
    lastSeenAt,
    revokedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PairedDeviceRow &&
          other.deviceId == this.deviceId &&
          other.name == this.name &&
          other.platform == this.platform &&
          other.certificatePem == this.certificatePem &&
          other.pairedAt == this.pairedAt &&
          other.lastSeenAt == this.lastSeenAt &&
          other.revokedAt == this.revokedAt);
}

class PairedDevicesCompanion extends UpdateCompanion<PairedDeviceRow> {
  final Value<String> deviceId;
  final Value<String> name;
  final Value<DevicePlatform> platform;
  final Value<String> certificatePem;
  final Value<DateTime> pairedAt;
  final Value<DateTime?> lastSeenAt;
  final Value<DateTime?> revokedAt;
  final Value<int> rowid;
  const PairedDevicesCompanion({
    this.deviceId = const Value.absent(),
    this.name = const Value.absent(),
    this.platform = const Value.absent(),
    this.certificatePem = const Value.absent(),
    this.pairedAt = const Value.absent(),
    this.lastSeenAt = const Value.absent(),
    this.revokedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PairedDevicesCompanion.insert({
    required String deviceId,
    required String name,
    required DevicePlatform platform,
    required String certificatePem,
    required DateTime pairedAt,
    this.lastSeenAt = const Value.absent(),
    this.revokedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : deviceId = Value(deviceId),
       name = Value(name),
       platform = Value(platform),
       certificatePem = Value(certificatePem),
       pairedAt = Value(pairedAt);
  static Insertable<PairedDeviceRow> custom({
    Expression<String>? deviceId,
    Expression<String>? name,
    Expression<String>? platform,
    Expression<String>? certificatePem,
    Expression<DateTime>? pairedAt,
    Expression<DateTime>? lastSeenAt,
    Expression<DateTime>? revokedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (deviceId != null) 'device_id': deviceId,
      if (name != null) 'name': name,
      if (platform != null) 'platform': platform,
      if (certificatePem != null) 'certificate_pem': certificatePem,
      if (pairedAt != null) 'paired_at': pairedAt,
      if (lastSeenAt != null) 'last_seen_at': lastSeenAt,
      if (revokedAt != null) 'revoked_at': revokedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PairedDevicesCompanion copyWith({
    Value<String>? deviceId,
    Value<String>? name,
    Value<DevicePlatform>? platform,
    Value<String>? certificatePem,
    Value<DateTime>? pairedAt,
    Value<DateTime?>? lastSeenAt,
    Value<DateTime?>? revokedAt,
    Value<int>? rowid,
  }) {
    return PairedDevicesCompanion(
      deviceId: deviceId ?? this.deviceId,
      name: name ?? this.name,
      platform: platform ?? this.platform,
      certificatePem: certificatePem ?? this.certificatePem,
      pairedAt: pairedAt ?? this.pairedAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      revokedAt: revokedAt ?? this.revokedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (platform.present) {
      map['platform'] = Variable<String>(
        $PairedDevicesTable.$converterplatform.toSql(platform.value),
      );
    }
    if (certificatePem.present) {
      map['certificate_pem'] = Variable<String>(certificatePem.value);
    }
    if (pairedAt.present) {
      map['paired_at'] = Variable<DateTime>(pairedAt.value);
    }
    if (lastSeenAt.present) {
      map['last_seen_at'] = Variable<DateTime>(lastSeenAt.value);
    }
    if (revokedAt.present) {
      map['revoked_at'] = Variable<DateTime>(revokedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PairedDevicesCompanion(')
          ..write('deviceId: $deviceId, ')
          ..write('name: $name, ')
          ..write('platform: $platform, ')
          ..write('certificatePem: $certificatePem, ')
          ..write('pairedAt: $pairedAt, ')
          ..write('lastSeenAt: $lastSeenAt, ')
          ..write('revokedAt: $revokedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransfersTable extends Transfers
    with TableInfo<$TransfersTable, TransferRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransfersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderDeviceIdMeta = const VerificationMeta(
    'senderDeviceId',
  );
  @override
  late final GeneratedColumn<String> senderDeviceId = GeneratedColumn<String>(
    'sender_device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _receiverDeviceIdMeta = const VerificationMeta(
    'receiverDeviceId',
  );
  @override
  late final GeneratedColumn<String> receiverDeviceId = GeneratedColumn<String>(
    'receiver_device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TransferType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TransferType>($TransfersTable.$convertertype);
  @override
  late final GeneratedColumnWithTypeConverter<TransferStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TransferStatus>($TransfersTable.$converterstatus);
  @override
  late final GeneratedColumnWithTypeConverter<TransportType, String> transport =
      GeneratedColumn<String>(
        'transport',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TransportType>($TransfersTable.$convertertransport);
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesTransferredMeta = const VerificationMeta(
    'bytesTransferred',
  );
  @override
  late final GeneratedColumn<int> bytesTransferred = GeneratedColumn<int>(
    'bytes_transferred',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _checksumAlgorithmMeta = const VerificationMeta(
    'checksumAlgorithm',
  );
  @override
  late final GeneratedColumn<String> checksumAlgorithm =
      GeneratedColumn<String>(
        'checksum_algorithm',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _checksumValueMeta = const VerificationMeta(
    'checksumValue',
  );
  @override
  late final GeneratedColumn<String> checksumValue = GeneratedColumn<String>(
    'checksum_value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TransferMetadata, String>
  metadata = GeneratedColumn<String>(
    'metadata',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<TransferMetadata>($TransfersTable.$convertermetadata);
  static const VerificationMeta _failureCodeMeta = const VerificationMeta(
    'failureCode',
  );
  @override
  late final GeneratedColumn<String> failureCode = GeneratedColumn<String>(
    'failure_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _failureMessageMeta = const VerificationMeta(
    'failureMessage',
  );
  @override
  late final GeneratedColumn<String> failureMessage = GeneratedColumn<String>(
    'failure_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _failureIsRetryableMeta =
      const VerificationMeta('failureIsRetryable');
  @override
  late final GeneratedColumn<bool> failureIsRetryable = GeneratedColumn<bool>(
    'failure_is_retryable',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("failure_is_retryable" IN (0, 1))',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    senderDeviceId,
    receiverDeviceId,
    type,
    status,
    transport,
    sizeBytes,
    bytesTransferred,
    checksumAlgorithm,
    checksumValue,
    metadata,
    failureCode,
    failureMessage,
    failureIsRetryable,
    createdAt,
    startedAt,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transfers';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransferRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sender_device_id')) {
      context.handle(
        _senderDeviceIdMeta,
        senderDeviceId.isAcceptableOrUnknown(
          data['sender_device_id']!,
          _senderDeviceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_senderDeviceIdMeta);
    }
    if (data.containsKey('receiver_device_id')) {
      context.handle(
        _receiverDeviceIdMeta,
        receiverDeviceId.isAcceptableOrUnknown(
          data['receiver_device_id']!,
          _receiverDeviceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_receiverDeviceIdMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('bytes_transferred')) {
      context.handle(
        _bytesTransferredMeta,
        bytesTransferred.isAcceptableOrUnknown(
          data['bytes_transferred']!,
          _bytesTransferredMeta,
        ),
      );
    }
    if (data.containsKey('checksum_algorithm')) {
      context.handle(
        _checksumAlgorithmMeta,
        checksumAlgorithm.isAcceptableOrUnknown(
          data['checksum_algorithm']!,
          _checksumAlgorithmMeta,
        ),
      );
    }
    if (data.containsKey('checksum_value')) {
      context.handle(
        _checksumValueMeta,
        checksumValue.isAcceptableOrUnknown(
          data['checksum_value']!,
          _checksumValueMeta,
        ),
      );
    }
    if (data.containsKey('failure_code')) {
      context.handle(
        _failureCodeMeta,
        failureCode.isAcceptableOrUnknown(
          data['failure_code']!,
          _failureCodeMeta,
        ),
      );
    }
    if (data.containsKey('failure_message')) {
      context.handle(
        _failureMessageMeta,
        failureMessage.isAcceptableOrUnknown(
          data['failure_message']!,
          _failureMessageMeta,
        ),
      );
    }
    if (data.containsKey('failure_is_retryable')) {
      context.handle(
        _failureIsRetryableMeta,
        failureIsRetryable.isAcceptableOrUnknown(
          data['failure_is_retryable']!,
          _failureIsRetryableMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TransferRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransferRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      senderDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender_device_id'],
      )!,
      receiverDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}receiver_device_id'],
      )!,
      type: $TransfersTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      status: $TransfersTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      transport: $TransfersTable.$convertertransport.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}transport'],
        )!,
      ),
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      bytesTransferred: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes_transferred'],
      )!,
      checksumAlgorithm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum_algorithm'],
      ),
      checksumValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum_value'],
      ),
      metadata: $TransfersTable.$convertermetadata.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}metadata'],
        )!,
      ),
      failureCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_code'],
      ),
      failureMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_message'],
      ),
      failureIsRetryable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}failure_is_retryable'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $TransfersTable createAlias(String alias) {
    return $TransfersTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<TransferType, String, String> $convertertype =
      const EnumNameConverter<TransferType>(TransferType.values);
  static JsonTypeConverter2<TransferStatus, String, String> $converterstatus =
      const EnumNameConverter<TransferStatus>(TransferStatus.values);
  static JsonTypeConverter2<TransportType, String, String> $convertertransport =
      const EnumNameConverter<TransportType>(TransportType.values);
  static TypeConverter<TransferMetadata, String> $convertermetadata =
      const TransferMetadataConverter();
}

class TransferRow extends DataClass implements Insertable<TransferRow> {
  /// ULID chosen by the sender. Also the idempotency key for the whole
  /// transfer: re-offering the same id must never create a duplicate.
  final String id;
  final String senderDeviceId;
  final String receiverDeviceId;
  final TransferType type;
  final TransferStatus status;
  final TransportType transport;

  /// -1 when the payload length is unknown (a streaming source).
  final int sizeBytes;

  /// Durable progress, and the value resume depends on. Written by a targeted
  /// single-column UPDATE — see `TransferDao.recordProgress`.
  final int bytesTransferred;
  final String? checksumAlgorithm;
  final String? checksumValue;

  /// Descriptive only, never queried on, and open-ended — so it is one JSON
  /// column rather than a migration per metadata key.
  final TransferMetadata metadata;

  /// The three columns below reconstitute a [NexoFailure]. The code alone is
  /// not enough: the UI maps the code to a sentence, but a bug report needs the
  /// developer-facing message, and the retry decision needs `isRetryable`.
  final String? failureCode;
  final String? failureMessage;
  final bool? failureIsRetryable;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  const TransferRow({
    required this.id,
    required this.senderDeviceId,
    required this.receiverDeviceId,
    required this.type,
    required this.status,
    required this.transport,
    required this.sizeBytes,
    required this.bytesTransferred,
    this.checksumAlgorithm,
    this.checksumValue,
    required this.metadata,
    this.failureCode,
    this.failureMessage,
    this.failureIsRetryable,
    required this.createdAt,
    this.startedAt,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sender_device_id'] = Variable<String>(senderDeviceId);
    map['receiver_device_id'] = Variable<String>(receiverDeviceId);
    {
      map['type'] = Variable<String>(
        $TransfersTable.$convertertype.toSql(type),
      );
    }
    {
      map['status'] = Variable<String>(
        $TransfersTable.$converterstatus.toSql(status),
      );
    }
    {
      map['transport'] = Variable<String>(
        $TransfersTable.$convertertransport.toSql(transport),
      );
    }
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['bytes_transferred'] = Variable<int>(bytesTransferred);
    if (!nullToAbsent || checksumAlgorithm != null) {
      map['checksum_algorithm'] = Variable<String>(checksumAlgorithm);
    }
    if (!nullToAbsent || checksumValue != null) {
      map['checksum_value'] = Variable<String>(checksumValue);
    }
    {
      map['metadata'] = Variable<String>(
        $TransfersTable.$convertermetadata.toSql(metadata),
      );
    }
    if (!nullToAbsent || failureCode != null) {
      map['failure_code'] = Variable<String>(failureCode);
    }
    if (!nullToAbsent || failureMessage != null) {
      map['failure_message'] = Variable<String>(failureMessage);
    }
    if (!nullToAbsent || failureIsRetryable != null) {
      map['failure_is_retryable'] = Variable<bool>(failureIsRetryable);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || startedAt != null) {
      map['started_at'] = Variable<DateTime>(startedAt);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  TransfersCompanion toCompanion(bool nullToAbsent) {
    return TransfersCompanion(
      id: Value(id),
      senderDeviceId: Value(senderDeviceId),
      receiverDeviceId: Value(receiverDeviceId),
      type: Value(type),
      status: Value(status),
      transport: Value(transport),
      sizeBytes: Value(sizeBytes),
      bytesTransferred: Value(bytesTransferred),
      checksumAlgorithm: checksumAlgorithm == null && nullToAbsent
          ? const Value.absent()
          : Value(checksumAlgorithm),
      checksumValue: checksumValue == null && nullToAbsent
          ? const Value.absent()
          : Value(checksumValue),
      metadata: Value(metadata),
      failureCode: failureCode == null && nullToAbsent
          ? const Value.absent()
          : Value(failureCode),
      failureMessage: failureMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(failureMessage),
      failureIsRetryable: failureIsRetryable == null && nullToAbsent
          ? const Value.absent()
          : Value(failureIsRetryable),
      createdAt: Value(createdAt),
      startedAt: startedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startedAt),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory TransferRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransferRow(
      id: serializer.fromJson<String>(json['id']),
      senderDeviceId: serializer.fromJson<String>(json['senderDeviceId']),
      receiverDeviceId: serializer.fromJson<String>(json['receiverDeviceId']),
      type: $TransfersTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      status: $TransfersTable.$converterstatus.fromJson(
        serializer.fromJson<String>(json['status']),
      ),
      transport: $TransfersTable.$convertertransport.fromJson(
        serializer.fromJson<String>(json['transport']),
      ),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      bytesTransferred: serializer.fromJson<int>(json['bytesTransferred']),
      checksumAlgorithm: serializer.fromJson<String?>(
        json['checksumAlgorithm'],
      ),
      checksumValue: serializer.fromJson<String?>(json['checksumValue']),
      metadata: serializer.fromJson<TransferMetadata>(json['metadata']),
      failureCode: serializer.fromJson<String?>(json['failureCode']),
      failureMessage: serializer.fromJson<String?>(json['failureMessage']),
      failureIsRetryable: serializer.fromJson<bool?>(
        json['failureIsRetryable'],
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      startedAt: serializer.fromJson<DateTime?>(json['startedAt']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'senderDeviceId': serializer.toJson<String>(senderDeviceId),
      'receiverDeviceId': serializer.toJson<String>(receiverDeviceId),
      'type': serializer.toJson<String>(
        $TransfersTable.$convertertype.toJson(type),
      ),
      'status': serializer.toJson<String>(
        $TransfersTable.$converterstatus.toJson(status),
      ),
      'transport': serializer.toJson<String>(
        $TransfersTable.$convertertransport.toJson(transport),
      ),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'bytesTransferred': serializer.toJson<int>(bytesTransferred),
      'checksumAlgorithm': serializer.toJson<String?>(checksumAlgorithm),
      'checksumValue': serializer.toJson<String?>(checksumValue),
      'metadata': serializer.toJson<TransferMetadata>(metadata),
      'failureCode': serializer.toJson<String?>(failureCode),
      'failureMessage': serializer.toJson<String?>(failureMessage),
      'failureIsRetryable': serializer.toJson<bool?>(failureIsRetryable),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'startedAt': serializer.toJson<DateTime?>(startedAt),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  TransferRow copyWith({
    String? id,
    String? senderDeviceId,
    String? receiverDeviceId,
    TransferType? type,
    TransferStatus? status,
    TransportType? transport,
    int? sizeBytes,
    int? bytesTransferred,
    Value<String?> checksumAlgorithm = const Value.absent(),
    Value<String?> checksumValue = const Value.absent(),
    TransferMetadata? metadata,
    Value<String?> failureCode = const Value.absent(),
    Value<String?> failureMessage = const Value.absent(),
    Value<bool?> failureIsRetryable = const Value.absent(),
    DateTime? createdAt,
    Value<DateTime?> startedAt = const Value.absent(),
    Value<DateTime?> completedAt = const Value.absent(),
  }) => TransferRow(
    id: id ?? this.id,
    senderDeviceId: senderDeviceId ?? this.senderDeviceId,
    receiverDeviceId: receiverDeviceId ?? this.receiverDeviceId,
    type: type ?? this.type,
    status: status ?? this.status,
    transport: transport ?? this.transport,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    bytesTransferred: bytesTransferred ?? this.bytesTransferred,
    checksumAlgorithm: checksumAlgorithm.present
        ? checksumAlgorithm.value
        : this.checksumAlgorithm,
    checksumValue: checksumValue.present
        ? checksumValue.value
        : this.checksumValue,
    metadata: metadata ?? this.metadata,
    failureCode: failureCode.present ? failureCode.value : this.failureCode,
    failureMessage: failureMessage.present
        ? failureMessage.value
        : this.failureMessage,
    failureIsRetryable: failureIsRetryable.present
        ? failureIsRetryable.value
        : this.failureIsRetryable,
    createdAt: createdAt ?? this.createdAt,
    startedAt: startedAt.present ? startedAt.value : this.startedAt,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  TransferRow copyWithCompanion(TransfersCompanion data) {
    return TransferRow(
      id: data.id.present ? data.id.value : this.id,
      senderDeviceId: data.senderDeviceId.present
          ? data.senderDeviceId.value
          : this.senderDeviceId,
      receiverDeviceId: data.receiverDeviceId.present
          ? data.receiverDeviceId.value
          : this.receiverDeviceId,
      type: data.type.present ? data.type.value : this.type,
      status: data.status.present ? data.status.value : this.status,
      transport: data.transport.present ? data.transport.value : this.transport,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      bytesTransferred: data.bytesTransferred.present
          ? data.bytesTransferred.value
          : this.bytesTransferred,
      checksumAlgorithm: data.checksumAlgorithm.present
          ? data.checksumAlgorithm.value
          : this.checksumAlgorithm,
      checksumValue: data.checksumValue.present
          ? data.checksumValue.value
          : this.checksumValue,
      metadata: data.metadata.present ? data.metadata.value : this.metadata,
      failureCode: data.failureCode.present
          ? data.failureCode.value
          : this.failureCode,
      failureMessage: data.failureMessage.present
          ? data.failureMessage.value
          : this.failureMessage,
      failureIsRetryable: data.failureIsRetryable.present
          ? data.failureIsRetryable.value
          : this.failureIsRetryable,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TransferRow(')
          ..write('id: $id, ')
          ..write('senderDeviceId: $senderDeviceId, ')
          ..write('receiverDeviceId: $receiverDeviceId, ')
          ..write('type: $type, ')
          ..write('status: $status, ')
          ..write('transport: $transport, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('bytesTransferred: $bytesTransferred, ')
          ..write('checksumAlgorithm: $checksumAlgorithm, ')
          ..write('checksumValue: $checksumValue, ')
          ..write('metadata: $metadata, ')
          ..write('failureCode: $failureCode, ')
          ..write('failureMessage: $failureMessage, ')
          ..write('failureIsRetryable: $failureIsRetryable, ')
          ..write('createdAt: $createdAt, ')
          ..write('startedAt: $startedAt, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    senderDeviceId,
    receiverDeviceId,
    type,
    status,
    transport,
    sizeBytes,
    bytesTransferred,
    checksumAlgorithm,
    checksumValue,
    metadata,
    failureCode,
    failureMessage,
    failureIsRetryable,
    createdAt,
    startedAt,
    completedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransferRow &&
          other.id == this.id &&
          other.senderDeviceId == this.senderDeviceId &&
          other.receiverDeviceId == this.receiverDeviceId &&
          other.type == this.type &&
          other.status == this.status &&
          other.transport == this.transport &&
          other.sizeBytes == this.sizeBytes &&
          other.bytesTransferred == this.bytesTransferred &&
          other.checksumAlgorithm == this.checksumAlgorithm &&
          other.checksumValue == this.checksumValue &&
          other.metadata == this.metadata &&
          other.failureCode == this.failureCode &&
          other.failureMessage == this.failureMessage &&
          other.failureIsRetryable == this.failureIsRetryable &&
          other.createdAt == this.createdAt &&
          other.startedAt == this.startedAt &&
          other.completedAt == this.completedAt);
}

class TransfersCompanion extends UpdateCompanion<TransferRow> {
  final Value<String> id;
  final Value<String> senderDeviceId;
  final Value<String> receiverDeviceId;
  final Value<TransferType> type;
  final Value<TransferStatus> status;
  final Value<TransportType> transport;
  final Value<int> sizeBytes;
  final Value<int> bytesTransferred;
  final Value<String?> checksumAlgorithm;
  final Value<String?> checksumValue;
  final Value<TransferMetadata> metadata;
  final Value<String?> failureCode;
  final Value<String?> failureMessage;
  final Value<bool?> failureIsRetryable;
  final Value<DateTime> createdAt;
  final Value<DateTime?> startedAt;
  final Value<DateTime?> completedAt;
  final Value<int> rowid;
  const TransfersCompanion({
    this.id = const Value.absent(),
    this.senderDeviceId = const Value.absent(),
    this.receiverDeviceId = const Value.absent(),
    this.type = const Value.absent(),
    this.status = const Value.absent(),
    this.transport = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.bytesTransferred = const Value.absent(),
    this.checksumAlgorithm = const Value.absent(),
    this.checksumValue = const Value.absent(),
    this.metadata = const Value.absent(),
    this.failureCode = const Value.absent(),
    this.failureMessage = const Value.absent(),
    this.failureIsRetryable = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransfersCompanion.insert({
    required String id,
    required String senderDeviceId,
    required String receiverDeviceId,
    required TransferType type,
    required TransferStatus status,
    required TransportType transport,
    required int sizeBytes,
    this.bytesTransferred = const Value.absent(),
    this.checksumAlgorithm = const Value.absent(),
    this.checksumValue = const Value.absent(),
    required TransferMetadata metadata,
    this.failureCode = const Value.absent(),
    this.failureMessage = const Value.absent(),
    this.failureIsRetryable = const Value.absent(),
    required DateTime createdAt,
    this.startedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       senderDeviceId = Value(senderDeviceId),
       receiverDeviceId = Value(receiverDeviceId),
       type = Value(type),
       status = Value(status),
       transport = Value(transport),
       sizeBytes = Value(sizeBytes),
       metadata = Value(metadata),
       createdAt = Value(createdAt);
  static Insertable<TransferRow> custom({
    Expression<String>? id,
    Expression<String>? senderDeviceId,
    Expression<String>? receiverDeviceId,
    Expression<String>? type,
    Expression<String>? status,
    Expression<String>? transport,
    Expression<int>? sizeBytes,
    Expression<int>? bytesTransferred,
    Expression<String>? checksumAlgorithm,
    Expression<String>? checksumValue,
    Expression<String>? metadata,
    Expression<String>? failureCode,
    Expression<String>? failureMessage,
    Expression<bool>? failureIsRetryable,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (senderDeviceId != null) 'sender_device_id': senderDeviceId,
      if (receiverDeviceId != null) 'receiver_device_id': receiverDeviceId,
      if (type != null) 'type': type,
      if (status != null) 'status': status,
      if (transport != null) 'transport': transport,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (bytesTransferred != null) 'bytes_transferred': bytesTransferred,
      if (checksumAlgorithm != null) 'checksum_algorithm': checksumAlgorithm,
      if (checksumValue != null) 'checksum_value': checksumValue,
      if (metadata != null) 'metadata': metadata,
      if (failureCode != null) 'failure_code': failureCode,
      if (failureMessage != null) 'failure_message': failureMessage,
      if (failureIsRetryable != null)
        'failure_is_retryable': failureIsRetryable,
      if (createdAt != null) 'created_at': createdAt,
      if (startedAt != null) 'started_at': startedAt,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransfersCompanion copyWith({
    Value<String>? id,
    Value<String>? senderDeviceId,
    Value<String>? receiverDeviceId,
    Value<TransferType>? type,
    Value<TransferStatus>? status,
    Value<TransportType>? transport,
    Value<int>? sizeBytes,
    Value<int>? bytesTransferred,
    Value<String?>? checksumAlgorithm,
    Value<String?>? checksumValue,
    Value<TransferMetadata>? metadata,
    Value<String?>? failureCode,
    Value<String?>? failureMessage,
    Value<bool?>? failureIsRetryable,
    Value<DateTime>? createdAt,
    Value<DateTime?>? startedAt,
    Value<DateTime?>? completedAt,
    Value<int>? rowid,
  }) {
    return TransfersCompanion(
      id: id ?? this.id,
      senderDeviceId: senderDeviceId ?? this.senderDeviceId,
      receiverDeviceId: receiverDeviceId ?? this.receiverDeviceId,
      type: type ?? this.type,
      status: status ?? this.status,
      transport: transport ?? this.transport,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      checksumAlgorithm: checksumAlgorithm ?? this.checksumAlgorithm,
      checksumValue: checksumValue ?? this.checksumValue,
      metadata: metadata ?? this.metadata,
      failureCode: failureCode ?? this.failureCode,
      failureMessage: failureMessage ?? this.failureMessage,
      failureIsRetryable: failureIsRetryable ?? this.failureIsRetryable,
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (senderDeviceId.present) {
      map['sender_device_id'] = Variable<String>(senderDeviceId.value);
    }
    if (receiverDeviceId.present) {
      map['receiver_device_id'] = Variable<String>(receiverDeviceId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $TransfersTable.$convertertype.toSql(type.value),
      );
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $TransfersTable.$converterstatus.toSql(status.value),
      );
    }
    if (transport.present) {
      map['transport'] = Variable<String>(
        $TransfersTable.$convertertransport.toSql(transport.value),
      );
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (bytesTransferred.present) {
      map['bytes_transferred'] = Variable<int>(bytesTransferred.value);
    }
    if (checksumAlgorithm.present) {
      map['checksum_algorithm'] = Variable<String>(checksumAlgorithm.value);
    }
    if (checksumValue.present) {
      map['checksum_value'] = Variable<String>(checksumValue.value);
    }
    if (metadata.present) {
      map['metadata'] = Variable<String>(
        $TransfersTable.$convertermetadata.toSql(metadata.value),
      );
    }
    if (failureCode.present) {
      map['failure_code'] = Variable<String>(failureCode.value);
    }
    if (failureMessage.present) {
      map['failure_message'] = Variable<String>(failureMessage.value);
    }
    if (failureIsRetryable.present) {
      map['failure_is_retryable'] = Variable<bool>(failureIsRetryable.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransfersCompanion(')
          ..write('id: $id, ')
          ..write('senderDeviceId: $senderDeviceId, ')
          ..write('receiverDeviceId: $receiverDeviceId, ')
          ..write('type: $type, ')
          ..write('status: $status, ')
          ..write('transport: $transport, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('bytesTransferred: $bytesTransferred, ')
          ..write('checksumAlgorithm: $checksumAlgorithm, ')
          ..write('checksumValue: $checksumValue, ')
          ..write('metadata: $metadata, ')
          ..write('failureCode: $failureCode, ')
          ..write('failureMessage: $failureMessage, ')
          ..write('failureIsRetryable: $failureIsRetryable, ')
          ..write('createdAt: $createdAt, ')
          ..write('startedAt: $startedAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ClipboardItemsTable extends ClipboardItems
    with TableInfo<$ClipboardItemsTable, ClipboardItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ClipboardItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TransferType, String>
  contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<TransferType>($ClipboardItemsTable.$convertercontentType);
  static const VerificationMeta _isSensitiveMeta = const VerificationMeta(
    'isSensitive',
  );
  @override
  late final GeneratedColumn<bool> isSensitive = GeneratedColumn<bool>(
    'is_sensitive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_sensitive" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sourceDeviceIdMeta = const VerificationMeta(
    'sourceDeviceId',
  );
  @override
  late final GeneratedColumn<String> sourceDeviceId = GeneratedColumn<String>(
    'source_device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    content,
    contentType,
    isSensitive,
    sourceDeviceId,
    createdAt,
    expiresAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'clipboard_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ClipboardItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('is_sensitive')) {
      context.handle(
        _isSensitiveMeta,
        isSensitive.isAcceptableOrUnknown(
          data['is_sensitive']!,
          _isSensitiveMeta,
        ),
      );
    }
    if (data.containsKey('source_device_id')) {
      context.handle(
        _sourceDeviceIdMeta,
        sourceDeviceId.isAcceptableOrUnknown(
          data['source_device_id']!,
          _sourceDeviceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceDeviceIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ClipboardItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ClipboardItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      contentType: $ClipboardItemsTable.$convertercontentType.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}content_type'],
        )!,
      ),
      isSensitive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_sensitive'],
      )!,
      sourceDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_device_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      ),
    );
  }

  @override
  $ClipboardItemsTable createAlias(String alias) {
    return $ClipboardItemsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<TransferType, String, String>
  $convertercontentType = const EnumNameConverter<TransferType>(
    TransferType.values,
  );
}

class ClipboardItemRow extends DataClass
    implements Insertable<ClipboardItemRow> {
  final String id;

  /// Clipboard plaintext. Never logged (PRD §43).
  final String content;
  final TransferType contentType;
  final bool isSensitive;

  /// Which device produced this. The loop-breaker for PRD §29.
  final String sourceDeviceId;
  final DateTime createdAt;

  /// Absolute expiry, stamped at write time from the retention setting.
  /// NULL means "forever" (PRD §31).
  final DateTime? expiresAt;
  const ClipboardItemRow({
    required this.id,
    required this.content,
    required this.contentType,
    required this.isSensitive,
    required this.sourceDeviceId,
    required this.createdAt,
    this.expiresAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['content'] = Variable<String>(content);
    {
      map['content_type'] = Variable<String>(
        $ClipboardItemsTable.$convertercontentType.toSql(contentType),
      );
    }
    map['is_sensitive'] = Variable<bool>(isSensitive);
    map['source_device_id'] = Variable<String>(sourceDeviceId);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || expiresAt != null) {
      map['expires_at'] = Variable<DateTime>(expiresAt);
    }
    return map;
  }

  ClipboardItemsCompanion toCompanion(bool nullToAbsent) {
    return ClipboardItemsCompanion(
      id: Value(id),
      content: Value(content),
      contentType: Value(contentType),
      isSensitive: Value(isSensitive),
      sourceDeviceId: Value(sourceDeviceId),
      createdAt: Value(createdAt),
      expiresAt: expiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(expiresAt),
    );
  }

  factory ClipboardItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ClipboardItemRow(
      id: serializer.fromJson<String>(json['id']),
      content: serializer.fromJson<String>(json['content']),
      contentType: $ClipboardItemsTable.$convertercontentType.fromJson(
        serializer.fromJson<String>(json['contentType']),
      ),
      isSensitive: serializer.fromJson<bool>(json['isSensitive']),
      sourceDeviceId: serializer.fromJson<String>(json['sourceDeviceId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      expiresAt: serializer.fromJson<DateTime?>(json['expiresAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'content': serializer.toJson<String>(content),
      'contentType': serializer.toJson<String>(
        $ClipboardItemsTable.$convertercontentType.toJson(contentType),
      ),
      'isSensitive': serializer.toJson<bool>(isSensitive),
      'sourceDeviceId': serializer.toJson<String>(sourceDeviceId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'expiresAt': serializer.toJson<DateTime?>(expiresAt),
    };
  }

  ClipboardItemRow copyWith({
    String? id,
    String? content,
    TransferType? contentType,
    bool? isSensitive,
    String? sourceDeviceId,
    DateTime? createdAt,
    Value<DateTime?> expiresAt = const Value.absent(),
  }) => ClipboardItemRow(
    id: id ?? this.id,
    content: content ?? this.content,
    contentType: contentType ?? this.contentType,
    isSensitive: isSensitive ?? this.isSensitive,
    sourceDeviceId: sourceDeviceId ?? this.sourceDeviceId,
    createdAt: createdAt ?? this.createdAt,
    expiresAt: expiresAt.present ? expiresAt.value : this.expiresAt,
  );
  ClipboardItemRow copyWithCompanion(ClipboardItemsCompanion data) {
    return ClipboardItemRow(
      id: data.id.present ? data.id.value : this.id,
      content: data.content.present ? data.content.value : this.content,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      isSensitive: data.isSensitive.present
          ? data.isSensitive.value
          : this.isSensitive,
      sourceDeviceId: data.sourceDeviceId.present
          ? data.sourceDeviceId.value
          : this.sourceDeviceId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ClipboardItemRow(')
          ..write('id: $id, ')
          ..write('content: $content, ')
          ..write('contentType: $contentType, ')
          ..write('isSensitive: $isSensitive, ')
          ..write('sourceDeviceId: $sourceDeviceId, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    content,
    contentType,
    isSensitive,
    sourceDeviceId,
    createdAt,
    expiresAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ClipboardItemRow &&
          other.id == this.id &&
          other.content == this.content &&
          other.contentType == this.contentType &&
          other.isSensitive == this.isSensitive &&
          other.sourceDeviceId == this.sourceDeviceId &&
          other.createdAt == this.createdAt &&
          other.expiresAt == this.expiresAt);
}

class ClipboardItemsCompanion extends UpdateCompanion<ClipboardItemRow> {
  final Value<String> id;
  final Value<String> content;
  final Value<TransferType> contentType;
  final Value<bool> isSensitive;
  final Value<String> sourceDeviceId;
  final Value<DateTime> createdAt;
  final Value<DateTime?> expiresAt;
  final Value<int> rowid;
  const ClipboardItemsCompanion({
    this.id = const Value.absent(),
    this.content = const Value.absent(),
    this.contentType = const Value.absent(),
    this.isSensitive = const Value.absent(),
    this.sourceDeviceId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ClipboardItemsCompanion.insert({
    required String id,
    required String content,
    required TransferType contentType,
    this.isSensitive = const Value.absent(),
    required String sourceDeviceId,
    required DateTime createdAt,
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       content = Value(content),
       contentType = Value(contentType),
       sourceDeviceId = Value(sourceDeviceId),
       createdAt = Value(createdAt);
  static Insertable<ClipboardItemRow> custom({
    Expression<String>? id,
    Expression<String>? content,
    Expression<String>? contentType,
    Expression<bool>? isSensitive,
    Expression<String>? sourceDeviceId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? expiresAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (content != null) 'content': content,
      if (contentType != null) 'content_type': contentType,
      if (isSensitive != null) 'is_sensitive': isSensitive,
      if (sourceDeviceId != null) 'source_device_id': sourceDeviceId,
      if (createdAt != null) 'created_at': createdAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ClipboardItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? content,
    Value<TransferType>? contentType,
    Value<bool>? isSensitive,
    Value<String>? sourceDeviceId,
    Value<DateTime>? createdAt,
    Value<DateTime?>? expiresAt,
    Value<int>? rowid,
  }) {
    return ClipboardItemsCompanion(
      id: id ?? this.id,
      content: content ?? this.content,
      contentType: contentType ?? this.contentType,
      isSensitive: isSensitive ?? this.isSensitive,
      sourceDeviceId: sourceDeviceId ?? this.sourceDeviceId,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(
        $ClipboardItemsTable.$convertercontentType.toSql(contentType.value),
      );
    }
    if (isSensitive.present) {
      map['is_sensitive'] = Variable<bool>(isSensitive.value);
    }
    if (sourceDeviceId.present) {
      map['source_device_id'] = Variable<String>(sourceDeviceId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ClipboardItemsCompanion(')
          ..write('id: $id, ')
          ..write('content: $content, ')
          ..write('contentType: $contentType, ')
          ..write('isSensitive: $isSensitive, ')
          ..write('sourceDeviceId: $sourceDeviceId, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncQueueEntriesTable extends SyncQueueEntries
    with TableInfo<$SyncQueueEntriesTable, SyncQueueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncQueueEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<SyncOperationType, String>
  operationType =
      GeneratedColumn<String>(
        'operation_type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<SyncOperationType>(
        $SyncQueueEntriesTable.$converteroperationType,
      );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextRetryAtMeta = const VerificationMeta(
    'nextRetryAt',
  );
  @override
  late final GeneratedColumn<DateTime> nextRetryAt = GeneratedColumn<DateTime>(
    'next_retry_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<SyncStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<SyncStatus>($SyncQueueEntriesTable.$converterstatus);
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastFailureCodeMeta = const VerificationMeta(
    'lastFailureCode',
  );
  @override
  late final GeneratedColumn<String> lastFailureCode = GeneratedColumn<String>(
    'last_failure_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationType,
    entityType,
    entityId,
    priority,
    retryCount,
    nextRetryAt,
    status,
    createdAt,
    lastFailureCode,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncQueueRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    if (data.containsKey('next_retry_at')) {
      context.handle(
        _nextRetryAtMeta,
        nextRetryAt.isAcceptableOrUnknown(
          data['next_retry_at']!,
          _nextRetryAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nextRetryAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('last_failure_code')) {
      context.handle(
        _lastFailureCodeMeta,
        lastFailureCode.isAcceptableOrUnknown(
          data['last_failure_code']!,
          _lastFailureCodeMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncQueueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncQueueRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationType: $SyncQueueEntriesTable.$converteroperationType.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}operation_type'],
        )!,
      ),
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
      nextRetryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_retry_at'],
      )!,
      status: $SyncQueueEntriesTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      lastFailureCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_failure_code'],
      ),
    );
  }

  @override
  $SyncQueueEntriesTable createAlias(String alias) {
    return $SyncQueueEntriesTable(attachedDatabase, alias);
  }

  static TypeConverter<SyncOperationType, String> $converteroperationType =
      const SyncOperationTypeConverter();
  static JsonTypeConverter2<SyncStatus, String, String> $converterstatus =
      const EnumNameConverter<SyncStatus>(SyncStatus.values);
}

class SyncQueueRow extends DataClass implements Insertable<SyncQueueRow> {
  final String id;
  final SyncOperationType operationType;
  final String entityType;
  final String entityId;

  /// Higher runs first.
  final int priority;
  final int retryCount;

  /// When this item next becomes eligible. Only ever moves forward, and only
  /// by a capped amount (PRD §27).
  final DateTime nextRetryAt;
  final SyncStatus status;
  final DateTime createdAt;

  /// [FailureCode] of the last attempt, so a terminally failed item can tell
  /// the user why instead of merely vanishing.
  final String? lastFailureCode;
  const SyncQueueRow({
    required this.id,
    required this.operationType,
    required this.entityType,
    required this.entityId,
    required this.priority,
    required this.retryCount,
    required this.nextRetryAt,
    required this.status,
    required this.createdAt,
    this.lastFailureCode,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['operation_type'] = Variable<String>(
        $SyncQueueEntriesTable.$converteroperationType.toSql(operationType),
      );
    }
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['priority'] = Variable<int>(priority);
    map['retry_count'] = Variable<int>(retryCount);
    map['next_retry_at'] = Variable<DateTime>(nextRetryAt);
    {
      map['status'] = Variable<String>(
        $SyncQueueEntriesTable.$converterstatus.toSql(status),
      );
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || lastFailureCode != null) {
      map['last_failure_code'] = Variable<String>(lastFailureCode);
    }
    return map;
  }

  SyncQueueEntriesCompanion toCompanion(bool nullToAbsent) {
    return SyncQueueEntriesCompanion(
      id: Value(id),
      operationType: Value(operationType),
      entityType: Value(entityType),
      entityId: Value(entityId),
      priority: Value(priority),
      retryCount: Value(retryCount),
      nextRetryAt: Value(nextRetryAt),
      status: Value(status),
      createdAt: Value(createdAt),
      lastFailureCode: lastFailureCode == null && nullToAbsent
          ? const Value.absent()
          : Value(lastFailureCode),
    );
  }

  factory SyncQueueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncQueueRow(
      id: serializer.fromJson<String>(json['id']),
      operationType: serializer.fromJson<SyncOperationType>(
        json['operationType'],
      ),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      priority: serializer.fromJson<int>(json['priority']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      nextRetryAt: serializer.fromJson<DateTime>(json['nextRetryAt']),
      status: $SyncQueueEntriesTable.$converterstatus.fromJson(
        serializer.fromJson<String>(json['status']),
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      lastFailureCode: serializer.fromJson<String?>(json['lastFailureCode']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationType': serializer.toJson<SyncOperationType>(operationType),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'priority': serializer.toJson<int>(priority),
      'retryCount': serializer.toJson<int>(retryCount),
      'nextRetryAt': serializer.toJson<DateTime>(nextRetryAt),
      'status': serializer.toJson<String>(
        $SyncQueueEntriesTable.$converterstatus.toJson(status),
      ),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'lastFailureCode': serializer.toJson<String?>(lastFailureCode),
    };
  }

  SyncQueueRow copyWith({
    String? id,
    SyncOperationType? operationType,
    String? entityType,
    String? entityId,
    int? priority,
    int? retryCount,
    DateTime? nextRetryAt,
    SyncStatus? status,
    DateTime? createdAt,
    Value<String?> lastFailureCode = const Value.absent(),
  }) => SyncQueueRow(
    id: id ?? this.id,
    operationType: operationType ?? this.operationType,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    priority: priority ?? this.priority,
    retryCount: retryCount ?? this.retryCount,
    nextRetryAt: nextRetryAt ?? this.nextRetryAt,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
    lastFailureCode: lastFailureCode.present
        ? lastFailureCode.value
        : this.lastFailureCode,
  );
  SyncQueueRow copyWithCompanion(SyncQueueEntriesCompanion data) {
    return SyncQueueRow(
      id: data.id.present ? data.id.value : this.id,
      operationType: data.operationType.present
          ? data.operationType.value
          : this.operationType,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      priority: data.priority.present ? data.priority.value : this.priority,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
      nextRetryAt: data.nextRetryAt.present
          ? data.nextRetryAt.value
          : this.nextRetryAt,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastFailureCode: data.lastFailureCode.present
          ? data.lastFailureCode.value
          : this.lastFailureCode,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueRow(')
          ..write('id: $id, ')
          ..write('operationType: $operationType, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('priority: $priority, ')
          ..write('retryCount: $retryCount, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastFailureCode: $lastFailureCode')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationType,
    entityType,
    entityId,
    priority,
    retryCount,
    nextRetryAt,
    status,
    createdAt,
    lastFailureCode,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncQueueRow &&
          other.id == this.id &&
          other.operationType == this.operationType &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.priority == this.priority &&
          other.retryCount == this.retryCount &&
          other.nextRetryAt == this.nextRetryAt &&
          other.status == this.status &&
          other.createdAt == this.createdAt &&
          other.lastFailureCode == this.lastFailureCode);
}

class SyncQueueEntriesCompanion extends UpdateCompanion<SyncQueueRow> {
  final Value<String> id;
  final Value<SyncOperationType> operationType;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<int> priority;
  final Value<int> retryCount;
  final Value<DateTime> nextRetryAt;
  final Value<SyncStatus> status;
  final Value<DateTime> createdAt;
  final Value<String?> lastFailureCode;
  final Value<int> rowid;
  const SyncQueueEntriesCompanion({
    this.id = const Value.absent(),
    this.operationType = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.priority = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastFailureCode = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncQueueEntriesCompanion.insert({
    required String id,
    required SyncOperationType operationType,
    required String entityType,
    required String entityId,
    this.priority = const Value.absent(),
    this.retryCount = const Value.absent(),
    required DateTime nextRetryAt,
    required SyncStatus status,
    required DateTime createdAt,
    this.lastFailureCode = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationType = Value(operationType),
       entityType = Value(entityType),
       entityId = Value(entityId),
       nextRetryAt = Value(nextRetryAt),
       status = Value(status),
       createdAt = Value(createdAt);
  static Insertable<SyncQueueRow> custom({
    Expression<String>? id,
    Expression<String>? operationType,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<int>? priority,
    Expression<int>? retryCount,
    Expression<DateTime>? nextRetryAt,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<String>? lastFailureCode,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationType != null) 'operation_type': operationType,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (priority != null) 'priority': priority,
      if (retryCount != null) 'retry_count': retryCount,
      if (nextRetryAt != null) 'next_retry_at': nextRetryAt,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (lastFailureCode != null) 'last_failure_code': lastFailureCode,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncQueueEntriesCompanion copyWith({
    Value<String>? id,
    Value<SyncOperationType>? operationType,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<int>? priority,
    Value<int>? retryCount,
    Value<DateTime>? nextRetryAt,
    Value<SyncStatus>? status,
    Value<DateTime>? createdAt,
    Value<String?>? lastFailureCode,
    Value<int>? rowid,
  }) {
    return SyncQueueEntriesCompanion(
      id: id ?? this.id,
      operationType: operationType ?? this.operationType,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      priority: priority ?? this.priority,
      retryCount: retryCount ?? this.retryCount,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      lastFailureCode: lastFailureCode ?? this.lastFailureCode,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationType.present) {
      map['operation_type'] = Variable<String>(
        $SyncQueueEntriesTable.$converteroperationType.toSql(
          operationType.value,
        ),
      );
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (nextRetryAt.present) {
      map['next_retry_at'] = Variable<DateTime>(nextRetryAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $SyncQueueEntriesTable.$converterstatus.toSql(status.value),
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastFailureCode.present) {
      map['last_failure_code'] = Variable<String>(lastFailureCode.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueEntriesCompanion(')
          ..write('id: $id, ')
          ..write('operationType: $operationType, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('priority: $priority, ')
          ..write('retryCount: $retryCount, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastFailureCode: $lastFailureCode, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$NexoDatabase extends GeneratedDatabase {
  _$NexoDatabase(QueryExecutor e) : super(e);
  $NexoDatabaseManager get managers => $NexoDatabaseManager(this);
  late final $PairedDevicesTable pairedDevices = $PairedDevicesTable(this);
  late final $TransfersTable transfers = $TransfersTable(this);
  late final $ClipboardItemsTable clipboardItems = $ClipboardItemsTable(this);
  late final $SyncQueueEntriesTable syncQueueEntries = $SyncQueueEntriesTable(
    this,
  );
  late final Index idxPairedDevicesRevokedAt = Index(
    'idx_paired_devices_revoked_at',
    'CREATE INDEX idx_paired_devices_revoked_at ON paired_devices (revoked_at)',
  );
  late final Index idxTransfersStatus = Index(
    'idx_transfers_status',
    'CREATE INDEX idx_transfers_status ON transfers (status)',
  );
  late final Index idxTransfersCreatedAt = Index(
    'idx_transfers_created_at',
    'CREATE INDEX idx_transfers_created_at ON transfers (created_at)',
  );
  late final Index idxClipboardItemsExpiresAt = Index(
    'idx_clipboard_items_expires_at',
    'CREATE INDEX idx_clipboard_items_expires_at ON clipboard_items (expires_at)',
  );
  late final Index idxClipboardItemsCreatedAt = Index(
    'idx_clipboard_items_created_at',
    'CREATE INDEX idx_clipboard_items_created_at ON clipboard_items (created_at)',
  );
  late final Index idxSyncQueueDue = Index(
    'idx_sync_queue_due',
    'CREATE INDEX idx_sync_queue_due ON sync_queue (status, next_retry_at)',
  );
  late final Index idxSyncQueueDedupe = Index(
    'idx_sync_queue_dedupe',
    'CREATE INDEX idx_sync_queue_dedupe ON sync_queue (operation_type, entity_type, entity_id, status)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    pairedDevices,
    transfers,
    clipboardItems,
    syncQueueEntries,
    idxPairedDevicesRevokedAt,
    idxTransfersStatus,
    idxTransfersCreatedAt,
    idxClipboardItemsExpiresAt,
    idxClipboardItemsCreatedAt,
    idxSyncQueueDue,
    idxSyncQueueDedupe,
  ];
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$PairedDevicesTableCreateCompanionBuilder =
    PairedDevicesCompanion Function({
      required String deviceId,
      required String name,
      required DevicePlatform platform,
      required String certificatePem,
      required DateTime pairedAt,
      Value<DateTime?> lastSeenAt,
      Value<DateTime?> revokedAt,
      Value<int> rowid,
    });
typedef $$PairedDevicesTableUpdateCompanionBuilder =
    PairedDevicesCompanion Function({
      Value<String> deviceId,
      Value<String> name,
      Value<DevicePlatform> platform,
      Value<String> certificatePem,
      Value<DateTime> pairedAt,
      Value<DateTime?> lastSeenAt,
      Value<DateTime?> revokedAt,
      Value<int> rowid,
    });

class $$PairedDevicesTableFilterComposer
    extends Composer<_$NexoDatabase, $PairedDevicesTable> {
  $$PairedDevicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DevicePlatform, DevicePlatform, String>
  get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get certificatePem => $composableBuilder(
    column: $table.certificatePem,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get pairedAt => $composableBuilder(
    column: $table.pairedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get revokedAt => $composableBuilder(
    column: $table.revokedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PairedDevicesTableOrderingComposer
    extends Composer<_$NexoDatabase, $PairedDevicesTable> {
  $$PairedDevicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get certificatePem => $composableBuilder(
    column: $table.certificatePem,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get pairedAt => $composableBuilder(
    column: $table.pairedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get revokedAt => $composableBuilder(
    column: $table.revokedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PairedDevicesTableAnnotationComposer
    extends Composer<_$NexoDatabase, $PairedDevicesTable> {
  $$PairedDevicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DevicePlatform, String> get platform =>
      $composableBuilder(column: $table.platform, builder: (column) => column);

  GeneratedColumn<String> get certificatePem => $composableBuilder(
    column: $table.certificatePem,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get pairedAt =>
      $composableBuilder(column: $table.pairedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get revokedAt =>
      $composableBuilder(column: $table.revokedAt, builder: (column) => column);
}

class $$PairedDevicesTableTableManager
    extends
        RootTableManager<
          _$NexoDatabase,
          $PairedDevicesTable,
          PairedDeviceRow,
          $$PairedDevicesTableFilterComposer,
          $$PairedDevicesTableOrderingComposer,
          $$PairedDevicesTableAnnotationComposer,
          $$PairedDevicesTableCreateCompanionBuilder,
          $$PairedDevicesTableUpdateCompanionBuilder,
          (
            PairedDeviceRow,
            BaseReferences<
              _$NexoDatabase,
              $PairedDevicesTable,
              PairedDeviceRow
            >,
          ),
          PairedDeviceRow,
          PrefetchHooks Function()
        > {
  $$PairedDevicesTableTableManager(_$NexoDatabase db, $PairedDevicesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PairedDevicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PairedDevicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PairedDevicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> deviceId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DevicePlatform> platform = const Value.absent(),
                Value<String> certificatePem = const Value.absent(),
                Value<DateTime> pairedAt = const Value.absent(),
                Value<DateTime?> lastSeenAt = const Value.absent(),
                Value<DateTime?> revokedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PairedDevicesCompanion(
                deviceId: deviceId,
                name: name,
                platform: platform,
                certificatePem: certificatePem,
                pairedAt: pairedAt,
                lastSeenAt: lastSeenAt,
                revokedAt: revokedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String deviceId,
                required String name,
                required DevicePlatform platform,
                required String certificatePem,
                required DateTime pairedAt,
                Value<DateTime?> lastSeenAt = const Value.absent(),
                Value<DateTime?> revokedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PairedDevicesCompanion.insert(
                deviceId: deviceId,
                name: name,
                platform: platform,
                certificatePem: certificatePem,
                pairedAt: pairedAt,
                lastSeenAt: lastSeenAt,
                revokedAt: revokedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PairedDevicesTableProcessedTableManager =
    ProcessedTableManager<
      _$NexoDatabase,
      $PairedDevicesTable,
      PairedDeviceRow,
      $$PairedDevicesTableFilterComposer,
      $$PairedDevicesTableOrderingComposer,
      $$PairedDevicesTableAnnotationComposer,
      $$PairedDevicesTableCreateCompanionBuilder,
      $$PairedDevicesTableUpdateCompanionBuilder,
      (
        PairedDeviceRow,
        BaseReferences<_$NexoDatabase, $PairedDevicesTable, PairedDeviceRow>,
      ),
      PairedDeviceRow,
      PrefetchHooks Function()
    >;
typedef $$TransfersTableCreateCompanionBuilder = TransfersCompanion Function({
  required String id,
  required String senderDeviceId,
  required String receiverDeviceId,
  required TransferType type,
  required TransferStatus status,
  required TransportType transport,
  required int sizeBytes,
  Value<int> bytesTransferred,
  Value<String?> checksumAlgorithm,
  Value<String?> checksumValue,
  required TransferMetadata metadata,
  Value<String?> failureCode,
  Value<String?> failureMessage,
  Value<bool?> failureIsRetryable,
  required DateTime createdAt,
  Value<DateTime?> startedAt,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});
typedef $$TransfersTableUpdateCompanionBuilder = TransfersCompanion Function({
  Value<String> id,
  Value<String> senderDeviceId,
  Value<String> receiverDeviceId,
  Value<TransferType> type,
  Value<TransferStatus> status,
  Value<TransportType> transport,
  Value<int> sizeBytes,
  Value<int> bytesTransferred,
  Value<String?> checksumAlgorithm,
  Value<String?> checksumValue,
  Value<TransferMetadata> metadata,
  Value<String?> failureCode,
  Value<String?> failureMessage,
  Value<bool?> failureIsRetryable,
  Value<DateTime> createdAt,
  Value<DateTime?> startedAt,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});

class $$TransfersTableFilterComposer
    extends Composer<_$NexoDatabase, $TransfersTable> {
  $$TransfersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get senderDeviceId => $composableBuilder(
    column: $table.senderDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get receiverDeviceId => $composableBuilder(
    column: $table.receiverDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TransferType, TransferType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<TransferStatus, TransferStatus, String>
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<TransportType, TransportType, String>
  get transport => $composableBuilder(
    column: $table.transport,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytesTransferred => $composableBuilder(
    column: $table.bytesTransferred,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksumAlgorithm => $composableBuilder(
    column: $table.checksumAlgorithm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksumValue => $composableBuilder(
    column: $table.checksumValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TransferMetadata, TransferMetadata, String>
  get metadata => $composableBuilder(
    column: $table.metadata,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get failureMessage => $composableBuilder(
    column: $table.failureMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get failureIsRetryable => $composableBuilder(
    column: $table.failureIsRetryable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransfersTableOrderingComposer
    extends Composer<_$NexoDatabase, $TransfersTable> {
  $$TransfersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get senderDeviceId => $composableBuilder(
    column: $table.senderDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get receiverDeviceId => $composableBuilder(
    column: $table.receiverDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transport => $composableBuilder(
    column: $table.transport,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytesTransferred => $composableBuilder(
    column: $table.bytesTransferred,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksumAlgorithm => $composableBuilder(
    column: $table.checksumAlgorithm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksumValue => $composableBuilder(
    column: $table.checksumValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadata => $composableBuilder(
    column: $table.metadata,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureMessage => $composableBuilder(
    column: $table.failureMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get failureIsRetryable => $composableBuilder(
    column: $table.failureIsRetryable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransfersTableAnnotationComposer
    extends Composer<_$NexoDatabase, $TransfersTable> {
  $$TransfersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get senderDeviceId => $composableBuilder(
    column: $table.senderDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get receiverDeviceId => $composableBuilder(
    column: $table.receiverDeviceId,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<TransferType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TransferStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TransportType, String> get transport =>
      $composableBuilder(column: $table.transport, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<int> get bytesTransferred => $composableBuilder(
    column: $table.bytesTransferred,
    builder: (column) => column,
  );

  GeneratedColumn<String> get checksumAlgorithm => $composableBuilder(
    column: $table.checksumAlgorithm,
    builder: (column) => column,
  );

  GeneratedColumn<String> get checksumValue => $composableBuilder(
    column: $table.checksumValue,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<TransferMetadata, String> get metadata =>
      $composableBuilder(column: $table.metadata, builder: (column) => column);

  GeneratedColumn<String> get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get failureMessage => $composableBuilder(
    column: $table.failureMessage,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get failureIsRetryable => $composableBuilder(
    column: $table.failureIsRetryable,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );
}

class $$TransfersTableTableManager
    extends
        RootTableManager<
          _$NexoDatabase,
          $TransfersTable,
          TransferRow,
          $$TransfersTableFilterComposer,
          $$TransfersTableOrderingComposer,
          $$TransfersTableAnnotationComposer,
          $$TransfersTableCreateCompanionBuilder,
          $$TransfersTableUpdateCompanionBuilder,
          (
            TransferRow,
            BaseReferences<_$NexoDatabase, $TransfersTable, TransferRow>,
          ),
          TransferRow,
          PrefetchHooks Function()
        > {
  $$TransfersTableTableManager(_$NexoDatabase db, $TransfersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransfersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransfersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransfersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> senderDeviceId = const Value.absent(),
                Value<String> receiverDeviceId = const Value.absent(),
                Value<TransferType> type = const Value.absent(),
                Value<TransferStatus> status = const Value.absent(),
                Value<TransportType> transport = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<int> bytesTransferred = const Value.absent(),
                Value<String?> checksumAlgorithm = const Value.absent(),
                Value<String?> checksumValue = const Value.absent(),
                Value<TransferMetadata> metadata = const Value.absent(),
                Value<String?> failureCode = const Value.absent(),
                Value<String?> failureMessage = const Value.absent(),
                Value<bool?> failureIsRetryable = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> startedAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion(
                id: id,
                senderDeviceId: senderDeviceId,
                receiverDeviceId: receiverDeviceId,
                type: type,
                status: status,
                transport: transport,
                sizeBytes: sizeBytes,
                bytesTransferred: bytesTransferred,
                checksumAlgorithm: checksumAlgorithm,
                checksumValue: checksumValue,
                metadata: metadata,
                failureCode: failureCode,
                failureMessage: failureMessage,
                failureIsRetryable: failureIsRetryable,
                createdAt: createdAt,
                startedAt: startedAt,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String senderDeviceId,
                required String receiverDeviceId,
                required TransferType type,
                required TransferStatus status,
                required TransportType transport,
                required int sizeBytes,
                Value<int> bytesTransferred = const Value.absent(),
                Value<String?> checksumAlgorithm = const Value.absent(),
                Value<String?> checksumValue = const Value.absent(),
                required TransferMetadata metadata,
                Value<String?> failureCode = const Value.absent(),
                Value<String?> failureMessage = const Value.absent(),
                Value<bool?> failureIsRetryable = const Value.absent(),
                required DateTime createdAt,
                Value<DateTime?> startedAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion.insert(
                id: id,
                senderDeviceId: senderDeviceId,
                receiverDeviceId: receiverDeviceId,
                type: type,
                status: status,
                transport: transport,
                sizeBytes: sizeBytes,
                bytesTransferred: bytesTransferred,
                checksumAlgorithm: checksumAlgorithm,
                checksumValue: checksumValue,
                metadata: metadata,
                failureCode: failureCode,
                failureMessage: failureMessage,
                failureIsRetryable: failureIsRetryable,
                createdAt: createdAt,
                startedAt: startedAt,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TransfersTableProcessedTableManager =
    ProcessedTableManager<
      _$NexoDatabase,
      $TransfersTable,
      TransferRow,
      $$TransfersTableFilterComposer,
      $$TransfersTableOrderingComposer,
      $$TransfersTableAnnotationComposer,
      $$TransfersTableCreateCompanionBuilder,
      $$TransfersTableUpdateCompanionBuilder,
      (
        TransferRow,
        BaseReferences<_$NexoDatabase, $TransfersTable, TransferRow>,
      ),
      TransferRow,
      PrefetchHooks Function()
    >;
typedef $$ClipboardItemsTableCreateCompanionBuilder =
    ClipboardItemsCompanion Function({
      required String id,
      required String content,
      required TransferType contentType,
      Value<bool> isSensitive,
      required String sourceDeviceId,
      required DateTime createdAt,
      Value<DateTime?> expiresAt,
      Value<int> rowid,
    });
typedef $$ClipboardItemsTableUpdateCompanionBuilder =
    ClipboardItemsCompanion Function({
      Value<String> id,
      Value<String> content,
      Value<TransferType> contentType,
      Value<bool> isSensitive,
      Value<String> sourceDeviceId,
      Value<DateTime> createdAt,
      Value<DateTime?> expiresAt,
      Value<int> rowid,
    });

class $$ClipboardItemsTableFilterComposer
    extends Composer<_$NexoDatabase, $ClipboardItemsTable> {
  $$ClipboardItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TransferType, TransferType, String>
  get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<bool> get isSensitive => $composableBuilder(
    column: $table.isSensitive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceDeviceId => $composableBuilder(
    column: $table.sourceDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ClipboardItemsTableOrderingComposer
    extends Composer<_$NexoDatabase, $ClipboardItemsTable> {
  $$ClipboardItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSensitive => $composableBuilder(
    column: $table.isSensitive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceDeviceId => $composableBuilder(
    column: $table.sourceDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ClipboardItemsTableAnnotationComposer
    extends Composer<_$NexoDatabase, $ClipboardItemsTable> {
  $$ClipboardItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TransferType, String> get contentType =>
      $composableBuilder(
        column: $table.contentType,
        builder: (column) => column,
      );

  GeneratedColumn<bool> get isSensitive => $composableBuilder(
    column: $table.isSensitive,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceDeviceId => $composableBuilder(
    column: $table.sourceDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);
}

class $$ClipboardItemsTableTableManager
    extends
        RootTableManager<
          _$NexoDatabase,
          $ClipboardItemsTable,
          ClipboardItemRow,
          $$ClipboardItemsTableFilterComposer,
          $$ClipboardItemsTableOrderingComposer,
          $$ClipboardItemsTableAnnotationComposer,
          $$ClipboardItemsTableCreateCompanionBuilder,
          $$ClipboardItemsTableUpdateCompanionBuilder,
          (
            ClipboardItemRow,
            BaseReferences<
              _$NexoDatabase,
              $ClipboardItemsTable,
              ClipboardItemRow
            >,
          ),
          ClipboardItemRow,
          PrefetchHooks Function()
        > {
  $$ClipboardItemsTableTableManager(
    _$NexoDatabase db,
    $ClipboardItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ClipboardItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ClipboardItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ClipboardItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<TransferType> contentType = const Value.absent(),
                Value<bool> isSensitive = const Value.absent(),
                Value<String> sourceDeviceId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ClipboardItemsCompanion(
                id: id,
                content: content,
                contentType: contentType,
                isSensitive: isSensitive,
                sourceDeviceId: sourceDeviceId,
                createdAt: createdAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String content,
                required TransferType contentType,
                Value<bool> isSensitive = const Value.absent(),
                required String sourceDeviceId,
                required DateTime createdAt,
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ClipboardItemsCompanion.insert(
                id: id,
                content: content,
                contentType: contentType,
                isSensitive: isSensitive,
                sourceDeviceId: sourceDeviceId,
                createdAt: createdAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ClipboardItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$NexoDatabase,
      $ClipboardItemsTable,
      ClipboardItemRow,
      $$ClipboardItemsTableFilterComposer,
      $$ClipboardItemsTableOrderingComposer,
      $$ClipboardItemsTableAnnotationComposer,
      $$ClipboardItemsTableCreateCompanionBuilder,
      $$ClipboardItemsTableUpdateCompanionBuilder,
      (
        ClipboardItemRow,
        BaseReferences<_$NexoDatabase, $ClipboardItemsTable, ClipboardItemRow>,
      ),
      ClipboardItemRow,
      PrefetchHooks Function()
    >;
typedef $$SyncQueueEntriesTableCreateCompanionBuilder =
    SyncQueueEntriesCompanion Function({
      required String id,
      required SyncOperationType operationType,
      required String entityType,
      required String entityId,
      Value<int> priority,
      Value<int> retryCount,
      required DateTime nextRetryAt,
      required SyncStatus status,
      required DateTime createdAt,
      Value<String?> lastFailureCode,
      Value<int> rowid,
    });
typedef $$SyncQueueEntriesTableUpdateCompanionBuilder =
    SyncQueueEntriesCompanion Function({
      Value<String> id,
      Value<SyncOperationType> operationType,
      Value<String> entityType,
      Value<String> entityId,
      Value<int> priority,
      Value<int> retryCount,
      Value<DateTime> nextRetryAt,
      Value<SyncStatus> status,
      Value<DateTime> createdAt,
      Value<String?> lastFailureCode,
      Value<int> rowid,
    });

class $$SyncQueueEntriesTableFilterComposer
    extends Composer<_$NexoDatabase, $SyncQueueEntriesTable> {
  $$SyncQueueEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<SyncOperationType, SyncOperationType, String>
  get operationType => $composableBuilder(
    column: $table.operationType,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<SyncStatus, SyncStatus, String> get status =>
      $composableBuilder(
        column: $table.status,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastFailureCode => $composableBuilder(
    column: $table.lastFailureCode,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncQueueEntriesTableOrderingComposer
    extends Composer<_$NexoDatabase, $SyncQueueEntriesTable> {
  $$SyncQueueEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationType => $composableBuilder(
    column: $table.operationType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastFailureCode => $composableBuilder(
    column: $table.lastFailureCode,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncQueueEntriesTableAnnotationComposer
    extends Composer<_$NexoDatabase, $SyncQueueEntriesTable> {
  $$SyncQueueEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<SyncOperationType, String>
  get operationType => $composableBuilder(
    column: $table.operationType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<SyncStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get lastFailureCode => $composableBuilder(
    column: $table.lastFailureCode,
    builder: (column) => column,
  );
}

class $$SyncQueueEntriesTableTableManager
    extends
        RootTableManager<
          _$NexoDatabase,
          $SyncQueueEntriesTable,
          SyncQueueRow,
          $$SyncQueueEntriesTableFilterComposer,
          $$SyncQueueEntriesTableOrderingComposer,
          $$SyncQueueEntriesTableAnnotationComposer,
          $$SyncQueueEntriesTableCreateCompanionBuilder,
          $$SyncQueueEntriesTableUpdateCompanionBuilder,
          (
            SyncQueueRow,
            BaseReferences<
              _$NexoDatabase,
              $SyncQueueEntriesTable,
              SyncQueueRow
            >,
          ),
          SyncQueueRow,
          PrefetchHooks Function()
        > {
  $$SyncQueueEntriesTableTableManager(
    _$NexoDatabase db,
    $SyncQueueEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncQueueEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncQueueEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncQueueEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<SyncOperationType> operationType = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<DateTime> nextRetryAt = const Value.absent(),
                Value<SyncStatus> status = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> lastFailureCode = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncQueueEntriesCompanion(
                id: id,
                operationType: operationType,
                entityType: entityType,
                entityId: entityId,
                priority: priority,
                retryCount: retryCount,
                nextRetryAt: nextRetryAt,
                status: status,
                createdAt: createdAt,
                lastFailureCode: lastFailureCode,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required SyncOperationType operationType,
                required String entityType,
                required String entityId,
                Value<int> priority = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                required DateTime nextRetryAt,
                required SyncStatus status,
                required DateTime createdAt,
                Value<String?> lastFailureCode = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncQueueEntriesCompanion.insert(
                id: id,
                operationType: operationType,
                entityType: entityType,
                entityId: entityId,
                priority: priority,
                retryCount: retryCount,
                nextRetryAt: nextRetryAt,
                status: status,
                createdAt: createdAt,
                lastFailureCode: lastFailureCode,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncQueueEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$NexoDatabase,
      $SyncQueueEntriesTable,
      SyncQueueRow,
      $$SyncQueueEntriesTableFilterComposer,
      $$SyncQueueEntriesTableOrderingComposer,
      $$SyncQueueEntriesTableAnnotationComposer,
      $$SyncQueueEntriesTableCreateCompanionBuilder,
      $$SyncQueueEntriesTableUpdateCompanionBuilder,
      (
        SyncQueueRow,
        BaseReferences<_$NexoDatabase, $SyncQueueEntriesTable, SyncQueueRow>,
      ),
      SyncQueueRow,
      PrefetchHooks Function()
    >;

class $NexoDatabaseManager {
  final _$NexoDatabase _db;
  $NexoDatabaseManager(this._db);
  $$PairedDevicesTableTableManager get pairedDevices =>
      $$PairedDevicesTableTableManager(_db, _db.pairedDevices);
  $$TransfersTableTableManager get transfers =>
      $$TransfersTableTableManager(_db, _db.transfers);
  $$ClipboardItemsTableTableManager get clipboardItems =>
      $$ClipboardItemsTableTableManager(_db, _db.clipboardItems);
  $$SyncQueueEntriesTableTableManager get syncQueueEntries =>
      $$SyncQueueEntriesTableTableManager(_db, _db.syncQueueEntries);
}
