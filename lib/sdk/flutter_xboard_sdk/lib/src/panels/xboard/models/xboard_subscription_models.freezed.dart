// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'xboard_subscription_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

PlanDetails _$PlanDetailsFromJson(Map<String, dynamic> json) {
  return _PlanDetails.fromJson(json);
}

/// @nodoc
mixin _$PlanDetails {
  String? get name => throw _privateConstructorUsedError;
  int? get id => throw _privateConstructorUsedError;
  double? get price => throw _privateConstructorUsedError;
  String? get description => throw _privateConstructorUsedError;
  @JsonKey(name: 'transfer_enable')
  int? get transferEnable => throw _privateConstructorUsedError;
  @JsonKey(name: 'speed_limit')
  int? get speedLimit => throw _privateConstructorUsedError;

  /// Serializes this PlanDetails to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of PlanDetails
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $PlanDetailsCopyWith<PlanDetails> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PlanDetailsCopyWith<$Res> {
  factory $PlanDetailsCopyWith(
          PlanDetails value, $Res Function(PlanDetails) then) =
      _$PlanDetailsCopyWithImpl<$Res, PlanDetails>;
  @useResult
  $Res call(
      {String? name,
      int? id,
      double? price,
      String? description,
      @JsonKey(name: 'transfer_enable') int? transferEnable,
      @JsonKey(name: 'speed_limit') int? speedLimit});
}

/// @nodoc
class _$PlanDetailsCopyWithImpl<$Res, $Val extends PlanDetails>
    implements $PlanDetailsCopyWith<$Res> {
  _$PlanDetailsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of PlanDetails
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? name = freezed,
    Object? id = freezed,
    Object? price = freezed,
    Object? description = freezed,
    Object? transferEnable = freezed,
    Object? speedLimit = freezed,
  }) {
    return _then(_value.copyWith(
      name: freezed == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String?,
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as int?,
      price: freezed == price
          ? _value.price
          : price // ignore: cast_nullable_to_non_nullable
              as double?,
      description: freezed == description
          ? _value.description
          : description // ignore: cast_nullable_to_non_nullable
              as String?,
      transferEnable: freezed == transferEnable
          ? _value.transferEnable
          : transferEnable // ignore: cast_nullable_to_non_nullable
              as int?,
      speedLimit: freezed == speedLimit
          ? _value.speedLimit
          : speedLimit // ignore: cast_nullable_to_non_nullable
              as int?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$PlanDetailsImplCopyWith<$Res>
    implements $PlanDetailsCopyWith<$Res> {
  factory _$$PlanDetailsImplCopyWith(
          _$PlanDetailsImpl value, $Res Function(_$PlanDetailsImpl) then) =
      __$$PlanDetailsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? name,
      int? id,
      double? price,
      String? description,
      @JsonKey(name: 'transfer_enable') int? transferEnable,
      @JsonKey(name: 'speed_limit') int? speedLimit});
}

/// @nodoc
class __$$PlanDetailsImplCopyWithImpl<$Res>
    extends _$PlanDetailsCopyWithImpl<$Res, _$PlanDetailsImpl>
    implements _$$PlanDetailsImplCopyWith<$Res> {
  __$$PlanDetailsImplCopyWithImpl(
      _$PlanDetailsImpl _value, $Res Function(_$PlanDetailsImpl) _then)
      : super(_value, _then);

  /// Create a copy of PlanDetails
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? name = freezed,
    Object? id = freezed,
    Object? price = freezed,
    Object? description = freezed,
    Object? transferEnable = freezed,
    Object? speedLimit = freezed,
  }) {
    return _then(_$PlanDetailsImpl(
      name: freezed == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String?,
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as int?,
      price: freezed == price
          ? _value.price
          : price // ignore: cast_nullable_to_non_nullable
              as double?,
      description: freezed == description
          ? _value.description
          : description // ignore: cast_nullable_to_non_nullable
              as String?,
      transferEnable: freezed == transferEnable
          ? _value.transferEnable
          : transferEnable // ignore: cast_nullable_to_non_nullable
              as int?,
      speedLimit: freezed == speedLimit
          ? _value.speedLimit
          : speedLimit // ignore: cast_nullable_to_non_nullable
              as int?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$PlanDetailsImpl implements _PlanDetails {
  const _$PlanDetailsImpl(
      {this.name,
      this.id,
      this.price,
      this.description,
      @JsonKey(name: 'transfer_enable') this.transferEnable,
      @JsonKey(name: 'speed_limit') this.speedLimit});

  factory _$PlanDetailsImpl.fromJson(Map<String, dynamic> json) =>
      _$$PlanDetailsImplFromJson(json);

  @override
  final String? name;
  @override
  final int? id;
  @override
  final double? price;
  @override
  final String? description;
  @override
  @JsonKey(name: 'transfer_enable')
  final int? transferEnable;
  @override
  @JsonKey(name: 'speed_limit')
  final int? speedLimit;

  @override
  String toString() {
    return 'PlanDetails(name: $name, id: $id, price: $price, description: $description, transferEnable: $transferEnable, speedLimit: $speedLimit)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PlanDetailsImpl &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.price, price) || other.price == price) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.transferEnable, transferEnable) ||
                other.transferEnable == transferEnable) &&
            (identical(other.speedLimit, speedLimit) ||
                other.speedLimit == speedLimit));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType, name, id, price, description, transferEnable, speedLimit);

  /// Create a copy of PlanDetails
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$PlanDetailsImplCopyWith<_$PlanDetailsImpl> get copyWith =>
      __$$PlanDetailsImplCopyWithImpl<_$PlanDetailsImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$PlanDetailsImplToJson(
      this,
    );
  }
}

abstract class _PlanDetails implements PlanDetails {
  const factory _PlanDetails(
      {final String? name,
      final int? id,
      final double? price,
      final String? description,
      @JsonKey(name: 'transfer_enable') final int? transferEnable,
      @JsonKey(name: 'speed_limit') final int? speedLimit}) = _$PlanDetailsImpl;

  factory _PlanDetails.fromJson(Map<String, dynamic> json) =
      _$PlanDetailsImpl.fromJson;

  @override
  String? get name;
  @override
  int? get id;
  @override
  double? get price;
  @override
  String? get description;
  @override
  @JsonKey(name: 'transfer_enable')
  int? get transferEnable;
  @override
  @JsonKey(name: 'speed_limit')
  int? get speedLimit;

  /// Create a copy of PlanDetails
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$PlanDetailsImplCopyWith<_$PlanDetailsImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

SubscriptionInfo _$SubscriptionInfoFromJson(Map<String, dynamic> json) {
  return _SubscriptionInfo.fromJson(json);
}

/// @nodoc
mixin _$SubscriptionInfo {
  @JsonKey(name: 'subscribe_url')
  String? get subscribeUrl => throw _privateConstructorUsedError;
  PlanDetails? get plan => throw _privateConstructorUsedError;
  String? get token => throw _privateConstructorUsedError;
  @JsonKey(
      name: 'expired_at',
      fromJson: _fromUnixTimestamp,
      toJson: _toUnixTimestamp)
  DateTime? get expiredAt => throw _privateConstructorUsedError;
  int? get u => throw _privateConstructorUsedError; // 上传流量
  int? get d => throw _privateConstructorUsedError; // 下载流量
  @JsonKey(name: 'transfer_enable')
  int? get transferEnable => throw _privateConstructorUsedError; // 总流量限制
  @JsonKey(name: 'plan_id')
  int? get planId => throw _privateConstructorUsedError; // 套餐ID
  String? get email => throw _privateConstructorUsedError; // 邮箱
  String? get uuid => throw _privateConstructorUsedError; // 用户UUID
  @JsonKey(name: 'device_limit')
  int? get deviceLimit => throw _privateConstructorUsedError; // 设备限制
  @JsonKey(name: 'speed_limit')
  int? get speedLimit => throw _privateConstructorUsedError; // 速度限制
  @JsonKey(
      name: 'next_reset_at',
      fromJson: _fromUnixTimestamp,
      toJson: _toUnixTimestamp)
  DateTime? get nextResetAt => throw _privateConstructorUsedError;

  /// Serializes this SubscriptionInfo to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of SubscriptionInfo
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $SubscriptionInfoCopyWith<SubscriptionInfo> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $SubscriptionInfoCopyWith<$Res> {
  factory $SubscriptionInfoCopyWith(
          SubscriptionInfo value, $Res Function(SubscriptionInfo) then) =
      _$SubscriptionInfoCopyWithImpl<$Res, SubscriptionInfo>;
  @useResult
  $Res call(
      {@JsonKey(name: 'subscribe_url') String? subscribeUrl,
      PlanDetails? plan,
      String? token,
      @JsonKey(
          name: 'expired_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      DateTime? expiredAt,
      int? u,
      int? d,
      @JsonKey(name: 'transfer_enable') int? transferEnable,
      @JsonKey(name: 'plan_id') int? planId,
      String? email,
      String? uuid,
      @JsonKey(name: 'device_limit') int? deviceLimit,
      @JsonKey(name: 'speed_limit') int? speedLimit,
      @JsonKey(
          name: 'next_reset_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      DateTime? nextResetAt});

  $PlanDetailsCopyWith<$Res>? get plan;
}

/// @nodoc
class _$SubscriptionInfoCopyWithImpl<$Res, $Val extends SubscriptionInfo>
    implements $SubscriptionInfoCopyWith<$Res> {
  _$SubscriptionInfoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of SubscriptionInfo
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? subscribeUrl = freezed,
    Object? plan = freezed,
    Object? token = freezed,
    Object? expiredAt = freezed,
    Object? u = freezed,
    Object? d = freezed,
    Object? transferEnable = freezed,
    Object? planId = freezed,
    Object? email = freezed,
    Object? uuid = freezed,
    Object? deviceLimit = freezed,
    Object? speedLimit = freezed,
    Object? nextResetAt = freezed,
  }) {
    return _then(_value.copyWith(
      subscribeUrl: freezed == subscribeUrl
          ? _value.subscribeUrl
          : subscribeUrl // ignore: cast_nullable_to_non_nullable
              as String?,
      plan: freezed == plan
          ? _value.plan
          : plan // ignore: cast_nullable_to_non_nullable
              as PlanDetails?,
      token: freezed == token
          ? _value.token
          : token // ignore: cast_nullable_to_non_nullable
              as String?,
      expiredAt: freezed == expiredAt
          ? _value.expiredAt
          : expiredAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      u: freezed == u
          ? _value.u
          : u // ignore: cast_nullable_to_non_nullable
              as int?,
      d: freezed == d
          ? _value.d
          : d // ignore: cast_nullable_to_non_nullable
              as int?,
      transferEnable: freezed == transferEnable
          ? _value.transferEnable
          : transferEnable // ignore: cast_nullable_to_non_nullable
              as int?,
      planId: freezed == planId
          ? _value.planId
          : planId // ignore: cast_nullable_to_non_nullable
              as int?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      uuid: freezed == uuid
          ? _value.uuid
          : uuid // ignore: cast_nullable_to_non_nullable
              as String?,
      deviceLimit: freezed == deviceLimit
          ? _value.deviceLimit
          : deviceLimit // ignore: cast_nullable_to_non_nullable
              as int?,
      speedLimit: freezed == speedLimit
          ? _value.speedLimit
          : speedLimit // ignore: cast_nullable_to_non_nullable
              as int?,
      nextResetAt: freezed == nextResetAt
          ? _value.nextResetAt
          : nextResetAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
    ) as $Val);
  }

  /// Create a copy of SubscriptionInfo
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $PlanDetailsCopyWith<$Res>? get plan {
    if (_value.plan == null) {
      return null;
    }

    return $PlanDetailsCopyWith<$Res>(_value.plan!, (value) {
      return _then(_value.copyWith(plan: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$SubscriptionInfoImplCopyWith<$Res>
    implements $SubscriptionInfoCopyWith<$Res> {
  factory _$$SubscriptionInfoImplCopyWith(_$SubscriptionInfoImpl value,
          $Res Function(_$SubscriptionInfoImpl) then) =
      __$$SubscriptionInfoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {@JsonKey(name: 'subscribe_url') String? subscribeUrl,
      PlanDetails? plan,
      String? token,
      @JsonKey(
          name: 'expired_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      DateTime? expiredAt,
      int? u,
      int? d,
      @JsonKey(name: 'transfer_enable') int? transferEnable,
      @JsonKey(name: 'plan_id') int? planId,
      String? email,
      String? uuid,
      @JsonKey(name: 'device_limit') int? deviceLimit,
      @JsonKey(name: 'speed_limit') int? speedLimit,
      @JsonKey(
          name: 'next_reset_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      DateTime? nextResetAt});

  @override
  $PlanDetailsCopyWith<$Res>? get plan;
}

/// @nodoc
class __$$SubscriptionInfoImplCopyWithImpl<$Res>
    extends _$SubscriptionInfoCopyWithImpl<$Res, _$SubscriptionInfoImpl>
    implements _$$SubscriptionInfoImplCopyWith<$Res> {
  __$$SubscriptionInfoImplCopyWithImpl(_$SubscriptionInfoImpl _value,
      $Res Function(_$SubscriptionInfoImpl) _then)
      : super(_value, _then);

  /// Create a copy of SubscriptionInfo
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? subscribeUrl = freezed,
    Object? plan = freezed,
    Object? token = freezed,
    Object? expiredAt = freezed,
    Object? u = freezed,
    Object? d = freezed,
    Object? transferEnable = freezed,
    Object? planId = freezed,
    Object? email = freezed,
    Object? uuid = freezed,
    Object? deviceLimit = freezed,
    Object? speedLimit = freezed,
    Object? nextResetAt = freezed,
  }) {
    return _then(_$SubscriptionInfoImpl(
      subscribeUrl: freezed == subscribeUrl
          ? _value.subscribeUrl
          : subscribeUrl // ignore: cast_nullable_to_non_nullable
              as String?,
      plan: freezed == plan
          ? _value.plan
          : plan // ignore: cast_nullable_to_non_nullable
              as PlanDetails?,
      token: freezed == token
          ? _value.token
          : token // ignore: cast_nullable_to_non_nullable
              as String?,
      expiredAt: freezed == expiredAt
          ? _value.expiredAt
          : expiredAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      u: freezed == u
          ? _value.u
          : u // ignore: cast_nullable_to_non_nullable
              as int?,
      d: freezed == d
          ? _value.d
          : d // ignore: cast_nullable_to_non_nullable
              as int?,
      transferEnable: freezed == transferEnable
          ? _value.transferEnable
          : transferEnable // ignore: cast_nullable_to_non_nullable
              as int?,
      planId: freezed == planId
          ? _value.planId
          : planId // ignore: cast_nullable_to_non_nullable
              as int?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      uuid: freezed == uuid
          ? _value.uuid
          : uuid // ignore: cast_nullable_to_non_nullable
              as String?,
      deviceLimit: freezed == deviceLimit
          ? _value.deviceLimit
          : deviceLimit // ignore: cast_nullable_to_non_nullable
              as int?,
      speedLimit: freezed == speedLimit
          ? _value.speedLimit
          : speedLimit // ignore: cast_nullable_to_non_nullable
              as int?,
      nextResetAt: freezed == nextResetAt
          ? _value.nextResetAt
          : nextResetAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$SubscriptionInfoImpl extends _SubscriptionInfo {
  const _$SubscriptionInfoImpl(
      {@JsonKey(name: 'subscribe_url') this.subscribeUrl,
      this.plan,
      this.token,
      @JsonKey(
          name: 'expired_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      this.expiredAt,
      this.u,
      this.d,
      @JsonKey(name: 'transfer_enable') this.transferEnable,
      @JsonKey(name: 'plan_id') this.planId,
      this.email,
      this.uuid,
      @JsonKey(name: 'device_limit') this.deviceLimit,
      @JsonKey(name: 'speed_limit') this.speedLimit,
      @JsonKey(
          name: 'next_reset_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      this.nextResetAt})
      : super._();

  factory _$SubscriptionInfoImpl.fromJson(Map<String, dynamic> json) =>
      _$$SubscriptionInfoImplFromJson(json);

  @override
  @JsonKey(name: 'subscribe_url')
  final String? subscribeUrl;
  @override
  final PlanDetails? plan;
  @override
  final String? token;
  @override
  @JsonKey(
      name: 'expired_at',
      fromJson: _fromUnixTimestamp,
      toJson: _toUnixTimestamp)
  final DateTime? expiredAt;
  @override
  final int? u;
// 上传流量
  @override
  final int? d;
// 下载流量
  @override
  @JsonKey(name: 'transfer_enable')
  final int? transferEnable;
// 总流量限制
  @override
  @JsonKey(name: 'plan_id')
  final int? planId;
// 套餐ID
  @override
  final String? email;
// 邮箱
  @override
  final String? uuid;
// 用户UUID
  @override
  @JsonKey(name: 'device_limit')
  final int? deviceLimit;
// 设备限制
  @override
  @JsonKey(name: 'speed_limit')
  final int? speedLimit;
// 速度限制
  @override
  @JsonKey(
      name: 'next_reset_at',
      fromJson: _fromUnixTimestamp,
      toJson: _toUnixTimestamp)
  final DateTime? nextResetAt;

  @override
  String toString() {
    return 'SubscriptionInfo(subscribeUrl: $subscribeUrl, plan: $plan, token: $token, expiredAt: $expiredAt, u: $u, d: $d, transferEnable: $transferEnable, planId: $planId, email: $email, uuid: $uuid, deviceLimit: $deviceLimit, speedLimit: $speedLimit, nextResetAt: $nextResetAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$SubscriptionInfoImpl &&
            (identical(other.subscribeUrl, subscribeUrl) ||
                other.subscribeUrl == subscribeUrl) &&
            (identical(other.plan, plan) || other.plan == plan) &&
            (identical(other.token, token) || other.token == token) &&
            (identical(other.expiredAt, expiredAt) ||
                other.expiredAt == expiredAt) &&
            (identical(other.u, u) || other.u == u) &&
            (identical(other.d, d) || other.d == d) &&
            (identical(other.transferEnable, transferEnable) ||
                other.transferEnable == transferEnable) &&
            (identical(other.planId, planId) || other.planId == planId) &&
            (identical(other.email, email) || other.email == email) &&
            (identical(other.uuid, uuid) || other.uuid == uuid) &&
            (identical(other.deviceLimit, deviceLimit) ||
                other.deviceLimit == deviceLimit) &&
            (identical(other.speedLimit, speedLimit) ||
                other.speedLimit == speedLimit) &&
            (identical(other.nextResetAt, nextResetAt) ||
                other.nextResetAt == nextResetAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      subscribeUrl,
      plan,
      token,
      expiredAt,
      u,
      d,
      transferEnable,
      planId,
      email,
      uuid,
      deviceLimit,
      speedLimit,
      nextResetAt);

  /// Create a copy of SubscriptionInfo
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$SubscriptionInfoImplCopyWith<_$SubscriptionInfoImpl> get copyWith =>
      __$$SubscriptionInfoImplCopyWithImpl<_$SubscriptionInfoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$SubscriptionInfoImplToJson(
      this,
    );
  }
}

abstract class _SubscriptionInfo extends SubscriptionInfo {
  const factory _SubscriptionInfo(
      {@JsonKey(name: 'subscribe_url') final String? subscribeUrl,
      final PlanDetails? plan,
      final String? token,
      @JsonKey(
          name: 'expired_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      final DateTime? expiredAt,
      final int? u,
      final int? d,
      @JsonKey(name: 'transfer_enable') final int? transferEnable,
      @JsonKey(name: 'plan_id') final int? planId,
      final String? email,
      final String? uuid,
      @JsonKey(name: 'device_limit') final int? deviceLimit,
      @JsonKey(name: 'speed_limit') final int? speedLimit,
      @JsonKey(
          name: 'next_reset_at',
          fromJson: _fromUnixTimestamp,
          toJson: _toUnixTimestamp)
      final DateTime? nextResetAt}) = _$SubscriptionInfoImpl;
  const _SubscriptionInfo._() : super._();

  factory _SubscriptionInfo.fromJson(Map<String, dynamic> json) =
      _$SubscriptionInfoImpl.fromJson;

  @override
  @JsonKey(name: 'subscribe_url')
  String? get subscribeUrl;
  @override
  PlanDetails? get plan;
  @override
  String? get token;
  @override
  @JsonKey(
      name: 'expired_at',
      fromJson: _fromUnixTimestamp,
      toJson: _toUnixTimestamp)
  DateTime? get expiredAt;
  @override
  int? get u; // 上传流量
  @override
  int? get d; // 下载流量
  @override
  @JsonKey(name: 'transfer_enable')
  int? get transferEnable; // 总流量限制
  @override
  @JsonKey(name: 'plan_id')
  int? get planId; // 套餐ID
  @override
  String? get email; // 邮箱
  @override
  String? get uuid; // 用户UUID
  @override
  @JsonKey(name: 'device_limit')
  int? get deviceLimit; // 设备限制
  @override
  @JsonKey(name: 'speed_limit')
  int? get speedLimit; // 速度限制
  @override
  @JsonKey(
      name: 'next_reset_at',
      fromJson: _fromUnixTimestamp,
      toJson: _toUnixTimestamp)
  DateTime? get nextResetAt;

  /// Create a copy of SubscriptionInfo
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$SubscriptionInfoImplCopyWith<_$SubscriptionInfoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

SubscriptionResponse _$SubscriptionResponseFromJson(Map<String, dynamic> json) {
  return _SubscriptionResponse.fromJson(json);
}

/// @nodoc
mixin _$SubscriptionResponse {
  bool get success => throw _privateConstructorUsedError;
  String? get message => throw _privateConstructorUsedError;
  SubscriptionInfo? get data => throw _privateConstructorUsedError;

  /// Serializes this SubscriptionResponse to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of SubscriptionResponse
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $SubscriptionResponseCopyWith<SubscriptionResponse> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $SubscriptionResponseCopyWith<$Res> {
  factory $SubscriptionResponseCopyWith(SubscriptionResponse value,
          $Res Function(SubscriptionResponse) then) =
      _$SubscriptionResponseCopyWithImpl<$Res, SubscriptionResponse>;
  @useResult
  $Res call({bool success, String? message, SubscriptionInfo? data});

  $SubscriptionInfoCopyWith<$Res>? get data;
}

/// @nodoc
class _$SubscriptionResponseCopyWithImpl<$Res,
        $Val extends SubscriptionResponse>
    implements $SubscriptionResponseCopyWith<$Res> {
  _$SubscriptionResponseCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of SubscriptionResponse
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? success = null,
    Object? message = freezed,
    Object? data = freezed,
  }) {
    return _then(_value.copyWith(
      success: null == success
          ? _value.success
          : success // ignore: cast_nullable_to_non_nullable
              as bool,
      message: freezed == message
          ? _value.message
          : message // ignore: cast_nullable_to_non_nullable
              as String?,
      data: freezed == data
          ? _value.data
          : data // ignore: cast_nullable_to_non_nullable
              as SubscriptionInfo?,
    ) as $Val);
  }

  /// Create a copy of SubscriptionResponse
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $SubscriptionInfoCopyWith<$Res>? get data {
    if (_value.data == null) {
      return null;
    }

    return $SubscriptionInfoCopyWith<$Res>(_value.data!, (value) {
      return _then(_value.copyWith(data: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$SubscriptionResponseImplCopyWith<$Res>
    implements $SubscriptionResponseCopyWith<$Res> {
  factory _$$SubscriptionResponseImplCopyWith(_$SubscriptionResponseImpl value,
          $Res Function(_$SubscriptionResponseImpl) then) =
      __$$SubscriptionResponseImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({bool success, String? message, SubscriptionInfo? data});

  @override
  $SubscriptionInfoCopyWith<$Res>? get data;
}

/// @nodoc
class __$$SubscriptionResponseImplCopyWithImpl<$Res>
    extends _$SubscriptionResponseCopyWithImpl<$Res, _$SubscriptionResponseImpl>
    implements _$$SubscriptionResponseImplCopyWith<$Res> {
  __$$SubscriptionResponseImplCopyWithImpl(_$SubscriptionResponseImpl _value,
      $Res Function(_$SubscriptionResponseImpl) _then)
      : super(_value, _then);

  /// Create a copy of SubscriptionResponse
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? success = null,
    Object? message = freezed,
    Object? data = freezed,
  }) {
    return _then(_$SubscriptionResponseImpl(
      success: null == success
          ? _value.success
          : success // ignore: cast_nullable_to_non_nullable
              as bool,
      message: freezed == message
          ? _value.message
          : message // ignore: cast_nullable_to_non_nullable
              as String?,
      data: freezed == data
          ? _value.data
          : data // ignore: cast_nullable_to_non_nullable
              as SubscriptionInfo?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$SubscriptionResponseImpl implements _SubscriptionResponse {
  const _$SubscriptionResponseImpl(
      {required this.success, this.message, this.data});

  factory _$SubscriptionResponseImpl.fromJson(Map<String, dynamic> json) =>
      _$$SubscriptionResponseImplFromJson(json);

  @override
  final bool success;
  @override
  final String? message;
  @override
  final SubscriptionInfo? data;

  @override
  String toString() {
    return 'SubscriptionResponse(success: $success, message: $message, data: $data)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$SubscriptionResponseImpl &&
            (identical(other.success, success) || other.success == success) &&
            (identical(other.message, message) || other.message == message) &&
            (identical(other.data, data) || other.data == data));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, success, message, data);

  /// Create a copy of SubscriptionResponse
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$SubscriptionResponseImplCopyWith<_$SubscriptionResponseImpl>
      get copyWith =>
          __$$SubscriptionResponseImplCopyWithImpl<_$SubscriptionResponseImpl>(
              this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$SubscriptionResponseImplToJson(
      this,
    );
  }
}

abstract class _SubscriptionResponse implements SubscriptionResponse {
  const factory _SubscriptionResponse(
      {required final bool success,
      final String? message,
      final SubscriptionInfo? data}) = _$SubscriptionResponseImpl;

  factory _SubscriptionResponse.fromJson(Map<String, dynamic> json) =
      _$SubscriptionResponseImpl.fromJson;

  @override
  bool get success;
  @override
  String? get message;
  @override
  SubscriptionInfo? get data;

  /// Create a copy of SubscriptionResponse
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$SubscriptionResponseImplCopyWith<_$SubscriptionResponseImpl>
      get copyWith => throw _privateConstructorUsedError;
}
