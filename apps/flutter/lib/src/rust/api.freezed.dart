// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'api.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CoreSignal {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreSignal);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreSignal()';
}


}

/// @nodoc
class $CoreSignalCopyWith<$Res>  {
$CoreSignalCopyWith(CoreSignal _, $Res Function(CoreSignal) __);
}


/// Adds pattern-matching-related methods to [CoreSignal].
extension CoreSignalPatterns on CoreSignal {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( CoreSignal_Change value)?  change,TResult Function( CoreSignal_Event value)?  event,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CoreSignal_Change() when change != null:
return change(_that);case CoreSignal_Event() when event != null:
return event(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( CoreSignal_Change value)  change,required TResult Function( CoreSignal_Event value)  event,}){
final _that = this;
switch (_that) {
case CoreSignal_Change():
return change(_that);case CoreSignal_Event():
return event(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( CoreSignal_Change value)?  change,TResult? Function( CoreSignal_Event value)?  event,}){
final _that = this;
switch (_that) {
case CoreSignal_Change() when change != null:
return change(_that);case CoreSignal_Event() when event != null:
return event(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( BigInt revision,  BigInt graphRev,  BigInt diffRev)?  change,TResult Function( FfiEvent field0)?  event,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CoreSignal_Change() when change != null:
return change(_that.revision,_that.graphRev,_that.diffRev);case CoreSignal_Event() when event != null:
return event(_that.field0);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( BigInt revision,  BigInt graphRev,  BigInt diffRev)  change,required TResult Function( FfiEvent field0)  event,}) {final _that = this;
switch (_that) {
case CoreSignal_Change():
return change(_that.revision,_that.graphRev,_that.diffRev);case CoreSignal_Event():
return event(_that.field0);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( BigInt revision,  BigInt graphRev,  BigInt diffRev)?  change,TResult? Function( FfiEvent field0)?  event,}) {final _that = this;
switch (_that) {
case CoreSignal_Change() when change != null:
return change(_that.revision,_that.graphRev,_that.diffRev);case CoreSignal_Event() when event != null:
return event(_that.field0);case _:
  return null;

}
}

}

/// @nodoc


class CoreSignal_Change extends CoreSignal {
  const CoreSignal_Change({required this.revision, required this.graphRev, required this.diffRev}): super._();
  

 final  BigInt revision;
 final  BigInt graphRev;
 final  BigInt diffRev;

/// Create a copy of CoreSignal
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreSignal_ChangeCopyWith<CoreSignal_Change> get copyWith => _$CoreSignal_ChangeCopyWithImpl<CoreSignal_Change>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreSignal_Change&&(identical(other.revision, revision) || other.revision == revision)&&(identical(other.graphRev, graphRev) || other.graphRev == graphRev)&&(identical(other.diffRev, diffRev) || other.diffRev == diffRev));
}


@override
int get hashCode {
    return Object.hash(runtimeType,revision,graphRev,diffRev);
}

@override
String toString() {
    return 'CoreSignal.change(revision: $revision, graphRev: $graphRev, diffRev: $diffRev)';
}


}

/// @nodoc
abstract mixin class $CoreSignal_ChangeCopyWith<$Res> implements $CoreSignalCopyWith<$Res> {
  factory $CoreSignal_ChangeCopyWith(CoreSignal_Change value, $Res Function(CoreSignal_Change) _then) = _$CoreSignal_ChangeCopyWithImpl;
@useResult
$Res call({
 BigInt revision, BigInt graphRev, BigInt diffRev
});




}
/// @nodoc
class _$CoreSignal_ChangeCopyWithImpl<$Res>
    implements $CoreSignal_ChangeCopyWith<$Res> {
  _$CoreSignal_ChangeCopyWithImpl(this._self, this._then);

  final CoreSignal_Change _self;
  final $Res Function(CoreSignal_Change) _then;

/// Create a copy of CoreSignal
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? revision = null,Object? graphRev = null,Object? diffRev = null,}) {
  return _then(CoreSignal_Change(
revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as BigInt,graphRev: null == graphRev ? _self.graphRev : graphRev // ignore: cast_nullable_to_non_nullable
as BigInt,diffRev: null == diffRev ? _self.diffRev : diffRev // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class CoreSignal_Event extends CoreSignal {
  const CoreSignal_Event(this.field0): super._();
  

 final  FfiEvent field0;

/// Create a copy of CoreSignal
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreSignal_EventCopyWith<CoreSignal_Event> get copyWith => _$CoreSignal_EventCopyWithImpl<CoreSignal_Event>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreSignal_Event&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'CoreSignal.event(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $CoreSignal_EventCopyWith<$Res> implements $CoreSignalCopyWith<$Res> {
  factory $CoreSignal_EventCopyWith(CoreSignal_Event value, $Res Function(CoreSignal_Event) _then) = _$CoreSignal_EventCopyWithImpl;
@useResult
$Res call({
 FfiEvent field0
});


$FfiEventCopyWith<$Res> get field0;

}
/// @nodoc
class _$CoreSignal_EventCopyWithImpl<$Res>
    implements $CoreSignal_EventCopyWith<$Res> {
  _$CoreSignal_EventCopyWithImpl(this._self, this._then);

  final CoreSignal_Event _self;
  final $Res Function(CoreSignal_Event) _then;

/// Create a copy of CoreSignal
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(CoreSignal_Event(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as FfiEvent,
  ));
}

/// Create a copy of CoreSignal
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiEventCopyWith<$Res> get field0 {
  
  return $FfiEventCopyWith<$Res>(_self.field0, (value) {
    return _then(_self.copyWith(field0: value));
  });
}
}

// dart format on
