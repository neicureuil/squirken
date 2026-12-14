// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$FfiDiffRequest {

 String get path;
/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiDiffRequestCopyWith<FfiDiffRequest> get copyWith => _$FfiDiffRequestCopyWithImpl<FfiDiffRequest>(this as FfiDiffRequest, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as FfiDiffRequest;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiDiffRequest&&(identical(other.path, _this.path) || other.path == _this.path));
}


@override
int get hashCode {
  final _this = this as FfiDiffRequest;
  return Object.hash(runtimeType,_this.path);
}

@override
String toString() {
  final _this = this as FfiDiffRequest;
  return 'FfiDiffRequest(path: ${_this.path})';
}


}

/// @nodoc
abstract mixin class $FfiDiffRequestCopyWith<$Res>  {
  factory $FfiDiffRequestCopyWith(FfiDiffRequest value, $Res Function(FfiDiffRequest) _then) = _$FfiDiffRequestCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiDiffRequestCopyWithImpl<$Res>
    implements $FfiDiffRequestCopyWith<$Res> {
  _$FfiDiffRequestCopyWithImpl(this._self, this._then);

  final FfiDiffRequest _self;
  final $Res Function(FfiDiffRequest) _then;

/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,}) {
  return _then(_self.copyWith(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [FfiDiffRequest].
extension FfiDiffRequestPatterns on FfiDiffRequest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiDiffRequest_Unstaged value)?  unstaged,TResult Function( FfiDiffRequest_Staged value)?  staged,TResult Function( FfiDiffRequest_Commit value)?  commit,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiDiffRequest_Unstaged() when unstaged != null:
return unstaged(_that);case FfiDiffRequest_Staged() when staged != null:
return staged(_that);case FfiDiffRequest_Commit() when commit != null:
return commit(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiDiffRequest_Unstaged value)  unstaged,required TResult Function( FfiDiffRequest_Staged value)  staged,required TResult Function( FfiDiffRequest_Commit value)  commit,}){
final _that = this;
switch (_that) {
case FfiDiffRequest_Unstaged():
return unstaged(_that);case FfiDiffRequest_Staged():
return staged(_that);case FfiDiffRequest_Commit():
return commit(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiDiffRequest_Unstaged value)?  unstaged,TResult? Function( FfiDiffRequest_Staged value)?  staged,TResult? Function( FfiDiffRequest_Commit value)?  commit,}){
final _that = this;
switch (_that) {
case FfiDiffRequest_Unstaged() when unstaged != null:
return unstaged(_that);case FfiDiffRequest_Staged() when staged != null:
return staged(_that);case FfiDiffRequest_Commit() when commit != null:
return commit(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String path)?  unstaged,TResult Function( String path)?  staged,TResult Function( String oid,  String path)?  commit,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiDiffRequest_Unstaged() when unstaged != null:
return unstaged(_that.path);case FfiDiffRequest_Staged() when staged != null:
return staged(_that.path);case FfiDiffRequest_Commit() when commit != null:
return commit(_that.oid,_that.path);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String path)  unstaged,required TResult Function( String path)  staged,required TResult Function( String oid,  String path)  commit,}) {final _that = this;
switch (_that) {
case FfiDiffRequest_Unstaged():
return unstaged(_that.path);case FfiDiffRequest_Staged():
return staged(_that.path);case FfiDiffRequest_Commit():
return commit(_that.oid,_that.path);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String path)?  unstaged,TResult? Function( String path)?  staged,TResult? Function( String oid,  String path)?  commit,}) {final _that = this;
switch (_that) {
case FfiDiffRequest_Unstaged() when unstaged != null:
return unstaged(_that.path);case FfiDiffRequest_Staged() when staged != null:
return staged(_that.path);case FfiDiffRequest_Commit() when commit != null:
return commit(_that.oid,_that.path);case _:
  return null;

}
}

}

/// @nodoc


class FfiDiffRequest_Unstaged extends FfiDiffRequest {
  const FfiDiffRequest_Unstaged({required this.path}): super._();
  

@override final  String path;

/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiDiffRequest_UnstagedCopyWith<FfiDiffRequest_Unstaged> get copyWith => _$FfiDiffRequest_UnstagedCopyWithImpl<FfiDiffRequest_Unstaged>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiDiffRequest_Unstaged&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiDiffRequest.unstaged(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiDiffRequest_UnstagedCopyWith<$Res> implements $FfiDiffRequestCopyWith<$Res> {
  factory $FfiDiffRequest_UnstagedCopyWith(FfiDiffRequest_Unstaged value, $Res Function(FfiDiffRequest_Unstaged) _then) = _$FfiDiffRequest_UnstagedCopyWithImpl;
@override @useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiDiffRequest_UnstagedCopyWithImpl<$Res>
    implements $FfiDiffRequest_UnstagedCopyWith<$Res> {
  _$FfiDiffRequest_UnstagedCopyWithImpl(this._self, this._then);

  final FfiDiffRequest_Unstaged _self;
  final $Res Function(FfiDiffRequest_Unstaged) _then;

/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiDiffRequest_Unstaged(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiDiffRequest_Staged extends FfiDiffRequest {
  const FfiDiffRequest_Staged({required this.path}): super._();
  

@override final  String path;

/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiDiffRequest_StagedCopyWith<FfiDiffRequest_Staged> get copyWith => _$FfiDiffRequest_StagedCopyWithImpl<FfiDiffRequest_Staged>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiDiffRequest_Staged&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiDiffRequest.staged(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiDiffRequest_StagedCopyWith<$Res> implements $FfiDiffRequestCopyWith<$Res> {
  factory $FfiDiffRequest_StagedCopyWith(FfiDiffRequest_Staged value, $Res Function(FfiDiffRequest_Staged) _then) = _$FfiDiffRequest_StagedCopyWithImpl;
@override @useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiDiffRequest_StagedCopyWithImpl<$Res>
    implements $FfiDiffRequest_StagedCopyWith<$Res> {
  _$FfiDiffRequest_StagedCopyWithImpl(this._self, this._then);

  final FfiDiffRequest_Staged _self;
  final $Res Function(FfiDiffRequest_Staged) _then;

/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiDiffRequest_Staged(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiDiffRequest_Commit extends FfiDiffRequest {
  const FfiDiffRequest_Commit({required this.oid, required this.path}): super._();
  

 final  String oid;
@override final  String path;

/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiDiffRequest_CommitCopyWith<FfiDiffRequest_Commit> get copyWith => _$FfiDiffRequest_CommitCopyWithImpl<FfiDiffRequest_Commit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiDiffRequest_Commit&&(identical(other.oid, oid) || other.oid == oid)&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid,path);
}

@override
String toString() {
    return 'FfiDiffRequest.commit(oid: $oid, path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiDiffRequest_CommitCopyWith<$Res> implements $FfiDiffRequestCopyWith<$Res> {
  factory $FfiDiffRequest_CommitCopyWith(FfiDiffRequest_Commit value, $Res Function(FfiDiffRequest_Commit) _then) = _$FfiDiffRequest_CommitCopyWithImpl;
@override @useResult
$Res call({
 String oid, String path
});




}
/// @nodoc
class _$FfiDiffRequest_CommitCopyWithImpl<$Res>
    implements $FfiDiffRequest_CommitCopyWith<$Res> {
  _$FfiDiffRequest_CommitCopyWithImpl(this._self, this._then);

  final FfiDiffRequest_Commit _self;
  final $Res Function(FfiDiffRequest_Commit) _then;

/// Create a copy of FfiDiffRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? oid = null,Object? path = null,}) {
  return _then(FfiDiffRequest_Commit(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$FfiFileContent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiFileContent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiFileContent()';
}


}

/// @nodoc
class $FfiFileContentCopyWith<$Res>  {
$FfiFileContentCopyWith(FfiFileContent _, $Res Function(FfiFileContent) __);
}


/// Adds pattern-matching-related methods to [FfiFileContent].
extension FfiFileContentPatterns on FfiFileContent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiFileContent_Text value)?  text,TResult Function( FfiFileContent_Binary value)?  binary,TResult Function( FfiFileContent_TooLarge value)?  tooLarge,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiFileContent_Text() when text != null:
return text(_that);case FfiFileContent_Binary() when binary != null:
return binary(_that);case FfiFileContent_TooLarge() when tooLarge != null:
return tooLarge(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiFileContent_Text value)  text,required TResult Function( FfiFileContent_Binary value)  binary,required TResult Function( FfiFileContent_TooLarge value)  tooLarge,}){
final _that = this;
switch (_that) {
case FfiFileContent_Text():
return text(_that);case FfiFileContent_Binary():
return binary(_that);case FfiFileContent_TooLarge():
return tooLarge(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiFileContent_Text value)?  text,TResult? Function( FfiFileContent_Binary value)?  binary,TResult? Function( FfiFileContent_TooLarge value)?  tooLarge,}){
final _that = this;
switch (_that) {
case FfiFileContent_Text() when text != null:
return text(_that);case FfiFileContent_Binary() when binary != null:
return binary(_that);case FfiFileContent_TooLarge() when tooLarge != null:
return tooLarge(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int lineCount)?  text,TResult Function()?  binary,TResult Function( BigInt size)?  tooLarge,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiFileContent_Text() when text != null:
return text(_that.lineCount);case FfiFileContent_Binary() when binary != null:
return binary();case FfiFileContent_TooLarge() when tooLarge != null:
return tooLarge(_that.size);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int lineCount)  text,required TResult Function()  binary,required TResult Function( BigInt size)  tooLarge,}) {final _that = this;
switch (_that) {
case FfiFileContent_Text():
return text(_that.lineCount);case FfiFileContent_Binary():
return binary();case FfiFileContent_TooLarge():
return tooLarge(_that.size);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int lineCount)?  text,TResult? Function()?  binary,TResult? Function( BigInt size)?  tooLarge,}) {final _that = this;
switch (_that) {
case FfiFileContent_Text() when text != null:
return text(_that.lineCount);case FfiFileContent_Binary() when binary != null:
return binary();case FfiFileContent_TooLarge() when tooLarge != null:
return tooLarge(_that.size);case _:
  return null;

}
}

}

/// @nodoc


class FfiFileContent_Text extends FfiFileContent {
  const FfiFileContent_Text({required this.lineCount}): super._();
  

 final  int lineCount;

/// Create a copy of FfiFileContent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiFileContent_TextCopyWith<FfiFileContent_Text> get copyWith => _$FfiFileContent_TextCopyWithImpl<FfiFileContent_Text>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiFileContent_Text&&(identical(other.lineCount, lineCount) || other.lineCount == lineCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,lineCount);
}

@override
String toString() {
    return 'FfiFileContent.text(lineCount: $lineCount)';
}


}

/// @nodoc
abstract mixin class $FfiFileContent_TextCopyWith<$Res> implements $FfiFileContentCopyWith<$Res> {
  factory $FfiFileContent_TextCopyWith(FfiFileContent_Text value, $Res Function(FfiFileContent_Text) _then) = _$FfiFileContent_TextCopyWithImpl;
@useResult
$Res call({
 int lineCount
});




}
/// @nodoc
class _$FfiFileContent_TextCopyWithImpl<$Res>
    implements $FfiFileContent_TextCopyWith<$Res> {
  _$FfiFileContent_TextCopyWithImpl(this._self, this._then);

  final FfiFileContent_Text _self;
  final $Res Function(FfiFileContent_Text) _then;

/// Create a copy of FfiFileContent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? lineCount = null,}) {
  return _then(FfiFileContent_Text(
lineCount: null == lineCount ? _self.lineCount : lineCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiFileContent_Binary extends FfiFileContent {
  const FfiFileContent_Binary(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiFileContent_Binary);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiFileContent.binary()';
}


}




/// @nodoc


class FfiFileContent_TooLarge extends FfiFileContent {
  const FfiFileContent_TooLarge({required this.size}): super._();
  

 final  BigInt size;

/// Create a copy of FfiFileContent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiFileContent_TooLargeCopyWith<FfiFileContent_TooLarge> get copyWith => _$FfiFileContent_TooLargeCopyWithImpl<FfiFileContent_TooLarge>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiFileContent_TooLarge&&(identical(other.size, size) || other.size == size));
}


@override
int get hashCode {
    return Object.hash(runtimeType,size);
}

@override
String toString() {
    return 'FfiFileContent.tooLarge(size: $size)';
}


}

/// @nodoc
abstract mixin class $FfiFileContent_TooLargeCopyWith<$Res> implements $FfiFileContentCopyWith<$Res> {
  factory $FfiFileContent_TooLargeCopyWith(FfiFileContent_TooLarge value, $Res Function(FfiFileContent_TooLarge) _then) = _$FfiFileContent_TooLargeCopyWithImpl;
@useResult
$Res call({
 BigInt size
});




}
/// @nodoc
class _$FfiFileContent_TooLargeCopyWithImpl<$Res>
    implements $FfiFileContent_TooLargeCopyWith<$Res> {
  _$FfiFileContent_TooLargeCopyWithImpl(this._self, this._then);

  final FfiFileContent_TooLarge _self;
  final $Res Function(FfiFileContent_TooLarge) _then;

/// Create a copy of FfiFileContent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? size = null,}) {
  return _then(FfiFileContent_TooLarge(
size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc
mixin _$FfiInputKind {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiInputKind);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiInputKind()';
}


}

/// @nodoc
class $FfiInputKindCopyWith<$Res>  {
$FfiInputKindCopyWith(FfiInputKind _, $Res Function(FfiInputKind) __);
}


/// Adds pattern-matching-related methods to [FfiInputKind].
extension FfiInputKindPatterns on FfiInputKind {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiInputKind_Text value)?  text,TResult Function( FfiInputKind_Boolean value)?  boolean,TResult Function( FfiInputKind_Number value)?  number,TResult Function( FfiInputKind_Choice value)?  choice,TResult Function( FfiInputKind_Environment value)?  environment,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiInputKind_Text() when text != null:
return text(_that);case FfiInputKind_Boolean() when boolean != null:
return boolean(_that);case FfiInputKind_Number() when number != null:
return number(_that);case FfiInputKind_Choice() when choice != null:
return choice(_that);case FfiInputKind_Environment() when environment != null:
return environment(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiInputKind_Text value)  text,required TResult Function( FfiInputKind_Boolean value)  boolean,required TResult Function( FfiInputKind_Number value)  number,required TResult Function( FfiInputKind_Choice value)  choice,required TResult Function( FfiInputKind_Environment value)  environment,}){
final _that = this;
switch (_that) {
case FfiInputKind_Text():
return text(_that);case FfiInputKind_Boolean():
return boolean(_that);case FfiInputKind_Number():
return number(_that);case FfiInputKind_Choice():
return choice(_that);case FfiInputKind_Environment():
return environment(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiInputKind_Text value)?  text,TResult? Function( FfiInputKind_Boolean value)?  boolean,TResult? Function( FfiInputKind_Number value)?  number,TResult? Function( FfiInputKind_Choice value)?  choice,TResult? Function( FfiInputKind_Environment value)?  environment,}){
final _that = this;
switch (_that) {
case FfiInputKind_Text() when text != null:
return text(_that);case FfiInputKind_Boolean() when boolean != null:
return boolean(_that);case FfiInputKind_Number() when number != null:
return number(_that);case FfiInputKind_Choice() when choice != null:
return choice(_that);case FfiInputKind_Environment() when environment != null:
return environment(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  text,TResult Function()?  boolean,TResult Function()?  number,TResult Function( List<String> options)?  choice,TResult Function()?  environment,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiInputKind_Text() when text != null:
return text();case FfiInputKind_Boolean() when boolean != null:
return boolean();case FfiInputKind_Number() when number != null:
return number();case FfiInputKind_Choice() when choice != null:
return choice(_that.options);case FfiInputKind_Environment() when environment != null:
return environment();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  text,required TResult Function()  boolean,required TResult Function()  number,required TResult Function( List<String> options)  choice,required TResult Function()  environment,}) {final _that = this;
switch (_that) {
case FfiInputKind_Text():
return text();case FfiInputKind_Boolean():
return boolean();case FfiInputKind_Number():
return number();case FfiInputKind_Choice():
return choice(_that.options);case FfiInputKind_Environment():
return environment();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  text,TResult? Function()?  boolean,TResult? Function()?  number,TResult? Function( List<String> options)?  choice,TResult? Function()?  environment,}) {final _that = this;
switch (_that) {
case FfiInputKind_Text() when text != null:
return text();case FfiInputKind_Boolean() when boolean != null:
return boolean();case FfiInputKind_Number() when number != null:
return number();case FfiInputKind_Choice() when choice != null:
return choice(_that.options);case FfiInputKind_Environment() when environment != null:
return environment();case _:
  return null;

}
}

}

/// @nodoc


class FfiInputKind_Text extends FfiInputKind {
  const FfiInputKind_Text(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiInputKind_Text);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiInputKind.text()';
}


}




/// @nodoc


class FfiInputKind_Boolean extends FfiInputKind {
  const FfiInputKind_Boolean(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiInputKind_Boolean);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiInputKind.boolean()';
}


}




/// @nodoc


class FfiInputKind_Number extends FfiInputKind {
  const FfiInputKind_Number(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiInputKind_Number);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiInputKind.number()';
}


}




/// @nodoc


class FfiInputKind_Choice extends FfiInputKind {
  const FfiInputKind_Choice({required  List<String> options}): _options = options,super._();
  

 final  List<String> _options;
 List<String> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}


/// Create a copy of FfiInputKind
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiInputKind_ChoiceCopyWith<FfiInputKind_Choice> get copyWith => _$FfiInputKind_ChoiceCopyWithImpl<FfiInputKind_Choice>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiInputKind_Choice&&const DeepCollectionEquality().equals(other.options, _options));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_options));
}

@override
String toString() {
    return 'FfiInputKind.choice(options: $options)';
}


}

/// @nodoc
abstract mixin class $FfiInputKind_ChoiceCopyWith<$Res> implements $FfiInputKindCopyWith<$Res> {
  factory $FfiInputKind_ChoiceCopyWith(FfiInputKind_Choice value, $Res Function(FfiInputKind_Choice) _then) = _$FfiInputKind_ChoiceCopyWithImpl;
@useResult
$Res call({
 List<String> options
});




}
/// @nodoc
class _$FfiInputKind_ChoiceCopyWithImpl<$Res>
    implements $FfiInputKind_ChoiceCopyWith<$Res> {
  _$FfiInputKind_ChoiceCopyWithImpl(this._self, this._then);

  final FfiInputKind_Choice _self;
  final $Res Function(FfiInputKind_Choice) _then;

/// Create a copy of FfiInputKind
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? options = null,}) {
  return _then(FfiInputKind_Choice(
options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class FfiInputKind_Environment extends FfiInputKind {
  const FfiInputKind_Environment(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiInputKind_Environment);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiInputKind.environment()';
}


}




/// @nodoc
mixin _$FfiOperation {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiOperation);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiOperation()';
}


}

/// @nodoc
class $FfiOperationCopyWith<$Res>  {
$FfiOperationCopyWith(FfiOperation _, $Res Function(FfiOperation) __);
}


/// Adds pattern-matching-related methods to [FfiOperation].
extension FfiOperationPatterns on FfiOperation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiOperation_Merge value)?  merge,TResult Function( FfiOperation_CherryPick value)?  cherryPick,TResult Function( FfiOperation_Revert value)?  revert,TResult Function( FfiOperation_Rebase value)?  rebase,TResult Function( FfiOperation_Conflicts value)?  conflicts,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiOperation_Merge() when merge != null:
return merge(_that);case FfiOperation_CherryPick() when cherryPick != null:
return cherryPick(_that);case FfiOperation_Revert() when revert != null:
return revert(_that);case FfiOperation_Rebase() when rebase != null:
return rebase(_that);case FfiOperation_Conflicts() when conflicts != null:
return conflicts(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiOperation_Merge value)  merge,required TResult Function( FfiOperation_CherryPick value)  cherryPick,required TResult Function( FfiOperation_Revert value)  revert,required TResult Function( FfiOperation_Rebase value)  rebase,required TResult Function( FfiOperation_Conflicts value)  conflicts,}){
final _that = this;
switch (_that) {
case FfiOperation_Merge():
return merge(_that);case FfiOperation_CherryPick():
return cherryPick(_that);case FfiOperation_Revert():
return revert(_that);case FfiOperation_Rebase():
return rebase(_that);case FfiOperation_Conflicts():
return conflicts(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiOperation_Merge value)?  merge,TResult? Function( FfiOperation_CherryPick value)?  cherryPick,TResult? Function( FfiOperation_Revert value)?  revert,TResult? Function( FfiOperation_Rebase value)?  rebase,TResult? Function( FfiOperation_Conflicts value)?  conflicts,}){
final _that = this;
switch (_that) {
case FfiOperation_Merge() when merge != null:
return merge(_that);case FfiOperation_CherryPick() when cherryPick != null:
return cherryPick(_that);case FfiOperation_Revert() when revert != null:
return revert(_that);case FfiOperation_Rebase() when rebase != null:
return rebase(_that);case FfiOperation_Conflicts() when conflicts != null:
return conflicts(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  merge,TResult Function()?  cherryPick,TResult Function()?  revert,TResult Function( String branch,  int step,  int total,  bool ours,  bool picks)?  rebase,TResult Function()?  conflicts,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiOperation_Merge() when merge != null:
return merge();case FfiOperation_CherryPick() when cherryPick != null:
return cherryPick();case FfiOperation_Revert() when revert != null:
return revert();case FfiOperation_Rebase() when rebase != null:
return rebase(_that.branch,_that.step,_that.total,_that.ours,_that.picks);case FfiOperation_Conflicts() when conflicts != null:
return conflicts();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  merge,required TResult Function()  cherryPick,required TResult Function()  revert,required TResult Function( String branch,  int step,  int total,  bool ours,  bool picks)  rebase,required TResult Function()  conflicts,}) {final _that = this;
switch (_that) {
case FfiOperation_Merge():
return merge();case FfiOperation_CherryPick():
return cherryPick();case FfiOperation_Revert():
return revert();case FfiOperation_Rebase():
return rebase(_that.branch,_that.step,_that.total,_that.ours,_that.picks);case FfiOperation_Conflicts():
return conflicts();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  merge,TResult? Function()?  cherryPick,TResult? Function()?  revert,TResult? Function( String branch,  int step,  int total,  bool ours,  bool picks)?  rebase,TResult? Function()?  conflicts,}) {final _that = this;
switch (_that) {
case FfiOperation_Merge() when merge != null:
return merge();case FfiOperation_CherryPick() when cherryPick != null:
return cherryPick();case FfiOperation_Revert() when revert != null:
return revert();case FfiOperation_Rebase() when rebase != null:
return rebase(_that.branch,_that.step,_that.total,_that.ours,_that.picks);case FfiOperation_Conflicts() when conflicts != null:
return conflicts();case _:
  return null;

}
}

}

/// @nodoc


class FfiOperation_Merge extends FfiOperation {
  const FfiOperation_Merge(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiOperation_Merge);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiOperation.merge()';
}


}




/// @nodoc


class FfiOperation_CherryPick extends FfiOperation {
  const FfiOperation_CherryPick(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiOperation_CherryPick);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiOperation.cherryPick()';
}


}




/// @nodoc


class FfiOperation_Revert extends FfiOperation {
  const FfiOperation_Revert(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiOperation_Revert);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiOperation.revert()';
}


}




/// @nodoc


class FfiOperation_Rebase extends FfiOperation {
  const FfiOperation_Rebase({required this.branch, required this.step, required this.total, required this.ours, required this.picks}): super._();
  

 final  String branch;
 final  int step;
 final  int total;
 final  bool ours;
 final  bool picks;

/// Create a copy of FfiOperation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiOperation_RebaseCopyWith<FfiOperation_Rebase> get copyWith => _$FfiOperation_RebaseCopyWithImpl<FfiOperation_Rebase>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiOperation_Rebase&&(identical(other.branch, branch) || other.branch == branch)&&(identical(other.step, step) || other.step == step)&&(identical(other.total, total) || other.total == total)&&(identical(other.ours, ours) || other.ours == ours)&&(identical(other.picks, picks) || other.picks == picks));
}


@override
int get hashCode {
    return Object.hash(runtimeType,branch,step,total,ours,picks);
}

@override
String toString() {
    return 'FfiOperation.rebase(branch: $branch, step: $step, total: $total, ours: $ours, picks: $picks)';
}


}

/// @nodoc
abstract mixin class $FfiOperation_RebaseCopyWith<$Res> implements $FfiOperationCopyWith<$Res> {
  factory $FfiOperation_RebaseCopyWith(FfiOperation_Rebase value, $Res Function(FfiOperation_Rebase) _then) = _$FfiOperation_RebaseCopyWithImpl;
@useResult
$Res call({
 String branch, int step, int total, bool ours, bool picks
});




}
/// @nodoc
class _$FfiOperation_RebaseCopyWithImpl<$Res>
    implements $FfiOperation_RebaseCopyWith<$Res> {
  _$FfiOperation_RebaseCopyWithImpl(this._self, this._then);

  final FfiOperation_Rebase _self;
  final $Res Function(FfiOperation_Rebase) _then;

/// Create a copy of FfiOperation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? branch = null,Object? step = null,Object? total = null,Object? ours = null,Object? picks = null,}) {
  return _then(FfiOperation_Rebase(
branch: null == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,ours: null == ours ? _self.ours : ours // ignore: cast_nullable_to_non_nullable
as bool,picks: null == picks ? _self.picks : picks // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiOperation_Conflicts extends FfiOperation {
  const FfiOperation_Conflicts(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiOperation_Conflicts);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiOperation.conflicts()';
}


}




/// @nodoc
mixin _$FfiRebaseAction {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRebaseAction);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiRebaseAction()';
}


}

/// @nodoc
class $FfiRebaseActionCopyWith<$Res>  {
$FfiRebaseActionCopyWith(FfiRebaseAction _, $Res Function(FfiRebaseAction) __);
}


/// Adds pattern-matching-related methods to [FfiRebaseAction].
extension FfiRebaseActionPatterns on FfiRebaseAction {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiRebaseAction_Pick value)?  pick,TResult Function( FfiRebaseAction_Reword value)?  reword,TResult Function( FfiRebaseAction_Squash value)?  squash,TResult Function( FfiRebaseAction_Fixup value)?  fixup,TResult Function( FfiRebaseAction_Drop value)?  drop,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiRebaseAction_Pick() when pick != null:
return pick(_that);case FfiRebaseAction_Reword() when reword != null:
return reword(_that);case FfiRebaseAction_Squash() when squash != null:
return squash(_that);case FfiRebaseAction_Fixup() when fixup != null:
return fixup(_that);case FfiRebaseAction_Drop() when drop != null:
return drop(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiRebaseAction_Pick value)  pick,required TResult Function( FfiRebaseAction_Reword value)  reword,required TResult Function( FfiRebaseAction_Squash value)  squash,required TResult Function( FfiRebaseAction_Fixup value)  fixup,required TResult Function( FfiRebaseAction_Drop value)  drop,}){
final _that = this;
switch (_that) {
case FfiRebaseAction_Pick():
return pick(_that);case FfiRebaseAction_Reword():
return reword(_that);case FfiRebaseAction_Squash():
return squash(_that);case FfiRebaseAction_Fixup():
return fixup(_that);case FfiRebaseAction_Drop():
return drop(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiRebaseAction_Pick value)?  pick,TResult? Function( FfiRebaseAction_Reword value)?  reword,TResult? Function( FfiRebaseAction_Squash value)?  squash,TResult? Function( FfiRebaseAction_Fixup value)?  fixup,TResult? Function( FfiRebaseAction_Drop value)?  drop,}){
final _that = this;
switch (_that) {
case FfiRebaseAction_Pick() when pick != null:
return pick(_that);case FfiRebaseAction_Reword() when reword != null:
return reword(_that);case FfiRebaseAction_Squash() when squash != null:
return squash(_that);case FfiRebaseAction_Fixup() when fixup != null:
return fixup(_that);case FfiRebaseAction_Drop() when drop != null:
return drop(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  pick,TResult Function( String subject)?  reword,TResult Function()?  squash,TResult Function()?  fixup,TResult Function()?  drop,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiRebaseAction_Pick() when pick != null:
return pick();case FfiRebaseAction_Reword() when reword != null:
return reword(_that.subject);case FfiRebaseAction_Squash() when squash != null:
return squash();case FfiRebaseAction_Fixup() when fixup != null:
return fixup();case FfiRebaseAction_Drop() when drop != null:
return drop();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  pick,required TResult Function( String subject)  reword,required TResult Function()  squash,required TResult Function()  fixup,required TResult Function()  drop,}) {final _that = this;
switch (_that) {
case FfiRebaseAction_Pick():
return pick();case FfiRebaseAction_Reword():
return reword(_that.subject);case FfiRebaseAction_Squash():
return squash();case FfiRebaseAction_Fixup():
return fixup();case FfiRebaseAction_Drop():
return drop();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  pick,TResult? Function( String subject)?  reword,TResult? Function()?  squash,TResult? Function()?  fixup,TResult? Function()?  drop,}) {final _that = this;
switch (_that) {
case FfiRebaseAction_Pick() when pick != null:
return pick();case FfiRebaseAction_Reword() when reword != null:
return reword(_that.subject);case FfiRebaseAction_Squash() when squash != null:
return squash();case FfiRebaseAction_Fixup() when fixup != null:
return fixup();case FfiRebaseAction_Drop() when drop != null:
return drop();case _:
  return null;

}
}

}

/// @nodoc


class FfiRebaseAction_Pick extends FfiRebaseAction {
  const FfiRebaseAction_Pick(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRebaseAction_Pick);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiRebaseAction.pick()';
}


}




/// @nodoc


class FfiRebaseAction_Reword extends FfiRebaseAction {
  const FfiRebaseAction_Reword({required this.subject}): super._();
  

 final  String subject;

/// Create a copy of FfiRebaseAction
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiRebaseAction_RewordCopyWith<FfiRebaseAction_Reword> get copyWith => _$FfiRebaseAction_RewordCopyWithImpl<FfiRebaseAction_Reword>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRebaseAction_Reword&&(identical(other.subject, subject) || other.subject == subject));
}


@override
int get hashCode {
    return Object.hash(runtimeType,subject);
}

@override
String toString() {
    return 'FfiRebaseAction.reword(subject: $subject)';
}


}

/// @nodoc
abstract mixin class $FfiRebaseAction_RewordCopyWith<$Res> implements $FfiRebaseActionCopyWith<$Res> {
  factory $FfiRebaseAction_RewordCopyWith(FfiRebaseAction_Reword value, $Res Function(FfiRebaseAction_Reword) _then) = _$FfiRebaseAction_RewordCopyWithImpl;
@useResult
$Res call({
 String subject
});




}
/// @nodoc
class _$FfiRebaseAction_RewordCopyWithImpl<$Res>
    implements $FfiRebaseAction_RewordCopyWith<$Res> {
  _$FfiRebaseAction_RewordCopyWithImpl(this._self, this._then);

  final FfiRebaseAction_Reword _self;
  final $Res Function(FfiRebaseAction_Reword) _then;

/// Create a copy of FfiRebaseAction
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? subject = null,}) {
  return _then(FfiRebaseAction_Reword(
subject: null == subject ? _self.subject : subject // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiRebaseAction_Squash extends FfiRebaseAction {
  const FfiRebaseAction_Squash(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRebaseAction_Squash);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiRebaseAction.squash()';
}


}




/// @nodoc


class FfiRebaseAction_Fixup extends FfiRebaseAction {
  const FfiRebaseAction_Fixup(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRebaseAction_Fixup);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiRebaseAction.fixup()';
}


}




/// @nodoc


class FfiRebaseAction_Drop extends FfiRebaseAction {
  const FfiRebaseAction_Drop(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRebaseAction_Drop);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiRebaseAction.drop()';
}


}




/// @nodoc
mixin _$FfiRegion {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRegion);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiRegion()';
}


}

/// @nodoc
class $FfiRegionCopyWith<$Res>  {
$FfiRegionCopyWith(FfiRegion _, $Res Function(FfiRegion) __);
}


/// Adds pattern-matching-related methods to [FfiRegion].
extension FfiRegionPatterns on FfiRegion {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiRegion_Common value)?  common,TResult Function( FfiRegion_Conflict value)?  conflict,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiRegion_Common() when common != null:
return common(_that);case FfiRegion_Conflict() when conflict != null:
return conflict(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiRegion_Common value)  common,required TResult Function( FfiRegion_Conflict value)  conflict,}){
final _that = this;
switch (_that) {
case FfiRegion_Common():
return common(_that);case FfiRegion_Conflict():
return conflict(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiRegion_Common value)?  common,TResult? Function( FfiRegion_Conflict value)?  conflict,}){
final _that = this;
switch (_that) {
case FfiRegion_Common() when common != null:
return common(_that);case FfiRegion_Conflict() when conflict != null:
return conflict(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String text)?  common,TResult Function( String oursLabel,  String theirsLabel,  String ours,  String? base,  String theirs)?  conflict,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiRegion_Common() when common != null:
return common(_that.text);case FfiRegion_Conflict() when conflict != null:
return conflict(_that.oursLabel,_that.theirsLabel,_that.ours,_that.base,_that.theirs);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String text)  common,required TResult Function( String oursLabel,  String theirsLabel,  String ours,  String? base,  String theirs)  conflict,}) {final _that = this;
switch (_that) {
case FfiRegion_Common():
return common(_that.text);case FfiRegion_Conflict():
return conflict(_that.oursLabel,_that.theirsLabel,_that.ours,_that.base,_that.theirs);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String text)?  common,TResult? Function( String oursLabel,  String theirsLabel,  String ours,  String? base,  String theirs)?  conflict,}) {final _that = this;
switch (_that) {
case FfiRegion_Common() when common != null:
return common(_that.text);case FfiRegion_Conflict() when conflict != null:
return conflict(_that.oursLabel,_that.theirsLabel,_that.ours,_that.base,_that.theirs);case _:
  return null;

}
}

}

/// @nodoc


class FfiRegion_Common extends FfiRegion {
  const FfiRegion_Common({required this.text}): super._();
  

 final  String text;

/// Create a copy of FfiRegion
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiRegion_CommonCopyWith<FfiRegion_Common> get copyWith => _$FfiRegion_CommonCopyWithImpl<FfiRegion_Common>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRegion_Common&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text);
}

@override
String toString() {
    return 'FfiRegion.common(text: $text)';
}


}

/// @nodoc
abstract mixin class $FfiRegion_CommonCopyWith<$Res> implements $FfiRegionCopyWith<$Res> {
  factory $FfiRegion_CommonCopyWith(FfiRegion_Common value, $Res Function(FfiRegion_Common) _then) = _$FfiRegion_CommonCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$FfiRegion_CommonCopyWithImpl<$Res>
    implements $FfiRegion_CommonCopyWith<$Res> {
  _$FfiRegion_CommonCopyWithImpl(this._self, this._then);

  final FfiRegion_Common _self;
  final $Res Function(FfiRegion_Common) _then;

/// Create a copy of FfiRegion
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(FfiRegion_Common(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiRegion_Conflict extends FfiRegion {
  const FfiRegion_Conflict({required this.oursLabel, required this.theirsLabel, required this.ours, this.base, required this.theirs}): super._();
  

 final  String oursLabel;
 final  String theirsLabel;
 final  String ours;
 final  String? base;
 final  String theirs;

/// Create a copy of FfiRegion
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiRegion_ConflictCopyWith<FfiRegion_Conflict> get copyWith => _$FfiRegion_ConflictCopyWithImpl<FfiRegion_Conflict>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiRegion_Conflict&&(identical(other.oursLabel, oursLabel) || other.oursLabel == oursLabel)&&(identical(other.theirsLabel, theirsLabel) || other.theirsLabel == theirsLabel)&&(identical(other.ours, ours) || other.ours == ours)&&(identical(other.base, base) || other.base == base)&&(identical(other.theirs, theirs) || other.theirs == theirs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oursLabel,theirsLabel,ours,base,theirs);
}

@override
String toString() {
    return 'FfiRegion.conflict(oursLabel: $oursLabel, theirsLabel: $theirsLabel, ours: $ours, base: $base, theirs: $theirs)';
}


}

/// @nodoc
abstract mixin class $FfiRegion_ConflictCopyWith<$Res> implements $FfiRegionCopyWith<$Res> {
  factory $FfiRegion_ConflictCopyWith(FfiRegion_Conflict value, $Res Function(FfiRegion_Conflict) _then) = _$FfiRegion_ConflictCopyWithImpl;
@useResult
$Res call({
 String oursLabel, String theirsLabel, String ours, String? base, String theirs
});




}
/// @nodoc
class _$FfiRegion_ConflictCopyWithImpl<$Res>
    implements $FfiRegion_ConflictCopyWith<$Res> {
  _$FfiRegion_ConflictCopyWithImpl(this._self, this._then);

  final FfiRegion_Conflict _self;
  final $Res Function(FfiRegion_Conflict) _then;

/// Create a copy of FfiRegion
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oursLabel = null,Object? theirsLabel = null,Object? ours = null,Object? base = freezed,Object? theirs = null,}) {
  return _then(FfiRegion_Conflict(
oursLabel: null == oursLabel ? _self.oursLabel : oursLabel // ignore: cast_nullable_to_non_nullable
as String,theirsLabel: null == theirsLabel ? _self.theirsLabel : theirsLabel // ignore: cast_nullable_to_non_nullable
as String,ours: null == ours ? _self.ours : ours // ignore: cast_nullable_to_non_nullable
as String,base: freezed == base ? _self.base : base // ignore: cast_nullable_to_non_nullable
as String?,theirs: null == theirs ? _self.theirs : theirs // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$FfiSelection {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiSelection);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiSelection()';
}


}

/// @nodoc
class $FfiSelectionCopyWith<$Res>  {
$FfiSelectionCopyWith(FfiSelection _, $Res Function(FfiSelection) __);
}


/// Adds pattern-matching-related methods to [FfiSelection].
extension FfiSelectionPatterns on FfiSelection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiSelection_None value)?  none,TResult Function( FfiSelection_WorkingTree value)?  workingTree,TResult Function( FfiSelection_Commit value)?  commit,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiSelection_None() when none != null:
return none(_that);case FfiSelection_WorkingTree() when workingTree != null:
return workingTree(_that);case FfiSelection_Commit() when commit != null:
return commit(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiSelection_None value)  none,required TResult Function( FfiSelection_WorkingTree value)  workingTree,required TResult Function( FfiSelection_Commit value)  commit,}){
final _that = this;
switch (_that) {
case FfiSelection_None():
return none(_that);case FfiSelection_WorkingTree():
return workingTree(_that);case FfiSelection_Commit():
return commit(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiSelection_None value)?  none,TResult? Function( FfiSelection_WorkingTree value)?  workingTree,TResult? Function( FfiSelection_Commit value)?  commit,}){
final _that = this;
switch (_that) {
case FfiSelection_None() when none != null:
return none(_that);case FfiSelection_WorkingTree() when workingTree != null:
return workingTree(_that);case FfiSelection_Commit() when commit != null:
return commit(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  none,TResult Function()?  workingTree,TResult Function( String oid)?  commit,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiSelection_None() when none != null:
return none();case FfiSelection_WorkingTree() when workingTree != null:
return workingTree();case FfiSelection_Commit() when commit != null:
return commit(_that.oid);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  none,required TResult Function()  workingTree,required TResult Function( String oid)  commit,}) {final _that = this;
switch (_that) {
case FfiSelection_None():
return none();case FfiSelection_WorkingTree():
return workingTree();case FfiSelection_Commit():
return commit(_that.oid);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  none,TResult? Function()?  workingTree,TResult? Function( String oid)?  commit,}) {final _that = this;
switch (_that) {
case FfiSelection_None() when none != null:
return none();case FfiSelection_WorkingTree() when workingTree != null:
return workingTree();case FfiSelection_Commit() when commit != null:
return commit(_that.oid);case _:
  return null;

}
}

}

/// @nodoc


class FfiSelection_None extends FfiSelection {
  const FfiSelection_None(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiSelection_None);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiSelection.none()';
}


}




/// @nodoc


class FfiSelection_WorkingTree extends FfiSelection {
  const FfiSelection_WorkingTree(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiSelection_WorkingTree);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiSelection.workingTree()';
}


}




/// @nodoc


class FfiSelection_Commit extends FfiSelection {
  const FfiSelection_Commit({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiSelection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiSelection_CommitCopyWith<FfiSelection_Commit> get copyWith => _$FfiSelection_CommitCopyWithImpl<FfiSelection_Commit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiSelection_Commit&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiSelection.commit(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiSelection_CommitCopyWith<$Res> implements $FfiSelectionCopyWith<$Res> {
  factory $FfiSelection_CommitCopyWith(FfiSelection_Commit value, $Res Function(FfiSelection_Commit) _then) = _$FfiSelection_CommitCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiSelection_CommitCopyWithImpl<$Res>
    implements $FfiSelection_CommitCopyWith<$Res> {
  _$FfiSelection_CommitCopyWithImpl(this._self, this._then);

  final FfiSelection_Commit _self;
  final $Res Function(FfiSelection_Commit) _then;

/// Create a copy of FfiSelection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiSelection_Commit(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$FfiSideRow {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiSideRow);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiSideRow()';
}


}

/// @nodoc
class $FfiSideRowCopyWith<$Res>  {
$FfiSideRowCopyWith(FfiSideRow _, $Res Function(FfiSideRow) __);
}


/// Adds pattern-matching-related methods to [FfiSideRow].
extension FfiSideRowPatterns on FfiSideRow {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiSideRow_Header value)?  header,TResult Function( FfiSideRow_Pair value)?  pair,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiSideRow_Header() when header != null:
return header(_that);case FfiSideRow_Pair() when pair != null:
return pair(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiSideRow_Header value)  header,required TResult Function( FfiSideRow_Pair value)  pair,}){
final _that = this;
switch (_that) {
case FfiSideRow_Header():
return header(_that);case FfiSideRow_Pair():
return pair(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiSideRow_Header value)?  header,TResult? Function( FfiSideRow_Pair value)?  pair,}){
final _that = this;
switch (_that) {
case FfiSideRow_Header() when header != null:
return header(_that);case FfiSideRow_Pair() when pair != null:
return pair(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int hunk,  String text)?  header,TResult Function( FfiCell? left,  FfiCell? right)?  pair,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiSideRow_Header() when header != null:
return header(_that.hunk,_that.text);case FfiSideRow_Pair() when pair != null:
return pair(_that.left,_that.right);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int hunk,  String text)  header,required TResult Function( FfiCell? left,  FfiCell? right)  pair,}) {final _that = this;
switch (_that) {
case FfiSideRow_Header():
return header(_that.hunk,_that.text);case FfiSideRow_Pair():
return pair(_that.left,_that.right);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int hunk,  String text)?  header,TResult? Function( FfiCell? left,  FfiCell? right)?  pair,}) {final _that = this;
switch (_that) {
case FfiSideRow_Header() when header != null:
return header(_that.hunk,_that.text);case FfiSideRow_Pair() when pair != null:
return pair(_that.left,_that.right);case _:
  return null;

}
}

}

/// @nodoc


class FfiSideRow_Header extends FfiSideRow {
  const FfiSideRow_Header({required this.hunk, required this.text}): super._();
  

 final  int hunk;
 final  String text;

/// Create a copy of FfiSideRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiSideRow_HeaderCopyWith<FfiSideRow_Header> get copyWith => _$FfiSideRow_HeaderCopyWithImpl<FfiSideRow_Header>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiSideRow_Header&&(identical(other.hunk, hunk) || other.hunk == hunk)&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,hunk,text);
}

@override
String toString() {
    return 'FfiSideRow.header(hunk: $hunk, text: $text)';
}


}

/// @nodoc
abstract mixin class $FfiSideRow_HeaderCopyWith<$Res> implements $FfiSideRowCopyWith<$Res> {
  factory $FfiSideRow_HeaderCopyWith(FfiSideRow_Header value, $Res Function(FfiSideRow_Header) _then) = _$FfiSideRow_HeaderCopyWithImpl;
@useResult
$Res call({
 int hunk, String text
});




}
/// @nodoc
class _$FfiSideRow_HeaderCopyWithImpl<$Res>
    implements $FfiSideRow_HeaderCopyWith<$Res> {
  _$FfiSideRow_HeaderCopyWithImpl(this._self, this._then);

  final FfiSideRow_Header _self;
  final $Res Function(FfiSideRow_Header) _then;

/// Create a copy of FfiSideRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? hunk = null,Object? text = null,}) {
  return _then(FfiSideRow_Header(
hunk: null == hunk ? _self.hunk : hunk // ignore: cast_nullable_to_non_nullable
as int,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiSideRow_Pair extends FfiSideRow {
  const FfiSideRow_Pair({this.left, this.right}): super._();
  

 final  FfiCell? left;
 final  FfiCell? right;

/// Create a copy of FfiSideRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiSideRow_PairCopyWith<FfiSideRow_Pair> get copyWith => _$FfiSideRow_PairCopyWithImpl<FfiSideRow_Pair>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiSideRow_Pair&&(identical(other.left, left) || other.left == left)&&(identical(other.right, right) || other.right == right));
}


@override
int get hashCode {
    return Object.hash(runtimeType,left,right);
}

@override
String toString() {
    return 'FfiSideRow.pair(left: $left, right: $right)';
}


}

/// @nodoc
abstract mixin class $FfiSideRow_PairCopyWith<$Res> implements $FfiSideRowCopyWith<$Res> {
  factory $FfiSideRow_PairCopyWith(FfiSideRow_Pair value, $Res Function(FfiSideRow_Pair) _then) = _$FfiSideRow_PairCopyWithImpl;
@useResult
$Res call({
 FfiCell? left, FfiCell? right
});




}
/// @nodoc
class _$FfiSideRow_PairCopyWithImpl<$Res>
    implements $FfiSideRow_PairCopyWith<$Res> {
  _$FfiSideRow_PairCopyWithImpl(this._self, this._then);

  final FfiSideRow_Pair _self;
  final $Res Function(FfiSideRow_Pair) _then;

/// Create a copy of FfiSideRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? left = freezed,Object? right = freezed,}) {
  return _then(FfiSideRow_Pair(
left: freezed == left ? _self.left : left // ignore: cast_nullable_to_non_nullable
as FfiCell?,right: freezed == right ? _self.right : right // ignore: cast_nullable_to_non_nullable
as FfiCell?,
  ));
}


}

/// @nodoc
mixin _$FfiTreeSource {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiTreeSource);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiTreeSource()';
}


}

/// @nodoc
class $FfiTreeSourceCopyWith<$Res>  {
$FfiTreeSourceCopyWith(FfiTreeSource _, $Res Function(FfiTreeSource) __);
}


/// Adds pattern-matching-related methods to [FfiTreeSource].
extension FfiTreeSourcePatterns on FfiTreeSource {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiTreeSource_WorkingTree value)?  workingTree,TResult Function( FfiTreeSource_Commit value)?  commit,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiTreeSource_WorkingTree() when workingTree != null:
return workingTree(_that);case FfiTreeSource_Commit() when commit != null:
return commit(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiTreeSource_WorkingTree value)  workingTree,required TResult Function( FfiTreeSource_Commit value)  commit,}){
final _that = this;
switch (_that) {
case FfiTreeSource_WorkingTree():
return workingTree(_that);case FfiTreeSource_Commit():
return commit(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiTreeSource_WorkingTree value)?  workingTree,TResult? Function( FfiTreeSource_Commit value)?  commit,}){
final _that = this;
switch (_that) {
case FfiTreeSource_WorkingTree() when workingTree != null:
return workingTree(_that);case FfiTreeSource_Commit() when commit != null:
return commit(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  workingTree,TResult Function( String oid)?  commit,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiTreeSource_WorkingTree() when workingTree != null:
return workingTree();case FfiTreeSource_Commit() when commit != null:
return commit(_that.oid);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  workingTree,required TResult Function( String oid)  commit,}) {final _that = this;
switch (_that) {
case FfiTreeSource_WorkingTree():
return workingTree();case FfiTreeSource_Commit():
return commit(_that.oid);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  workingTree,TResult? Function( String oid)?  commit,}) {final _that = this;
switch (_that) {
case FfiTreeSource_WorkingTree() when workingTree != null:
return workingTree();case FfiTreeSource_Commit() when commit != null:
return commit(_that.oid);case _:
  return null;

}
}

}

/// @nodoc


class FfiTreeSource_WorkingTree extends FfiTreeSource {
  const FfiTreeSource_WorkingTree(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiTreeSource_WorkingTree);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiTreeSource.workingTree()';
}


}




/// @nodoc


class FfiTreeSource_Commit extends FfiTreeSource {
  const FfiTreeSource_Commit({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiTreeSource
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiTreeSource_CommitCopyWith<FfiTreeSource_Commit> get copyWith => _$FfiTreeSource_CommitCopyWithImpl<FfiTreeSource_Commit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiTreeSource_Commit&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiTreeSource.commit(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiTreeSource_CommitCopyWith<$Res> implements $FfiTreeSourceCopyWith<$Res> {
  factory $FfiTreeSource_CommitCopyWith(FfiTreeSource_Commit value, $Res Function(FfiTreeSource_Commit) _then) = _$FfiTreeSource_CommitCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiTreeSource_CommitCopyWithImpl<$Res>
    implements $FfiTreeSource_CommitCopyWith<$Res> {
  _$FfiTreeSource_CommitCopyWithImpl(this._self, this._then);

  final FfiTreeSource_Commit _self;
  final $Res Function(FfiTreeSource_Commit) _then;

/// Create a copy of FfiTreeSource
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiTreeSource_Commit(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$FfiUpdateState {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiUpdateState()';
}


}

/// @nodoc
class $FfiUpdateStateCopyWith<$Res>  {
$FfiUpdateStateCopyWith(FfiUpdateState _, $Res Function(FfiUpdateState) __);
}


/// Adds pattern-matching-related methods to [FfiUpdateState].
extension FfiUpdateStatePatterns on FfiUpdateState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiUpdateState_Idle value)?  idle,TResult Function( FfiUpdateState_Checking value)?  checking,TResult Function( FfiUpdateState_UpToDate value)?  upToDate,TResult Function( FfiUpdateState_Available value)?  available,TResult Function( FfiUpdateState_Downloading value)?  downloading,TResult Function( FfiUpdateState_Installing value)?  installing,TResult Function( FfiUpdateState_Failed value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiUpdateState_Idle() when idle != null:
return idle(_that);case FfiUpdateState_Checking() when checking != null:
return checking(_that);case FfiUpdateState_UpToDate() when upToDate != null:
return upToDate(_that);case FfiUpdateState_Available() when available != null:
return available(_that);case FfiUpdateState_Downloading() when downloading != null:
return downloading(_that);case FfiUpdateState_Installing() when installing != null:
return installing(_that);case FfiUpdateState_Failed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiUpdateState_Idle value)  idle,required TResult Function( FfiUpdateState_Checking value)  checking,required TResult Function( FfiUpdateState_UpToDate value)  upToDate,required TResult Function( FfiUpdateState_Available value)  available,required TResult Function( FfiUpdateState_Downloading value)  downloading,required TResult Function( FfiUpdateState_Installing value)  installing,required TResult Function( FfiUpdateState_Failed value)  failed,}){
final _that = this;
switch (_that) {
case FfiUpdateState_Idle():
return idle(_that);case FfiUpdateState_Checking():
return checking(_that);case FfiUpdateState_UpToDate():
return upToDate(_that);case FfiUpdateState_Available():
return available(_that);case FfiUpdateState_Downloading():
return downloading(_that);case FfiUpdateState_Installing():
return installing(_that);case FfiUpdateState_Failed():
return failed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiUpdateState_Idle value)?  idle,TResult? Function( FfiUpdateState_Checking value)?  checking,TResult? Function( FfiUpdateState_UpToDate value)?  upToDate,TResult? Function( FfiUpdateState_Available value)?  available,TResult? Function( FfiUpdateState_Downloading value)?  downloading,TResult? Function( FfiUpdateState_Installing value)?  installing,TResult? Function( FfiUpdateState_Failed value)?  failed,}){
final _that = this;
switch (_that) {
case FfiUpdateState_Idle() when idle != null:
return idle(_that);case FfiUpdateState_Checking() when checking != null:
return checking(_that);case FfiUpdateState_UpToDate() when upToDate != null:
return upToDate(_that);case FfiUpdateState_Available() when available != null:
return available(_that);case FfiUpdateState_Downloading() when downloading != null:
return downloading(_that);case FfiUpdateState_Installing() when installing != null:
return installing(_that);case FfiUpdateState_Failed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  idle,TResult Function()?  checking,TResult Function()?  upToDate,TResult Function()?  available,TResult Function( double fraction)?  downloading,TResult Function()?  installing,TResult Function( String message)?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiUpdateState_Idle() when idle != null:
return idle();case FfiUpdateState_Checking() when checking != null:
return checking();case FfiUpdateState_UpToDate() when upToDate != null:
return upToDate();case FfiUpdateState_Available() when available != null:
return available();case FfiUpdateState_Downloading() when downloading != null:
return downloading(_that.fraction);case FfiUpdateState_Installing() when installing != null:
return installing();case FfiUpdateState_Failed() when failed != null:
return failed(_that.message);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  idle,required TResult Function()  checking,required TResult Function()  upToDate,required TResult Function()  available,required TResult Function( double fraction)  downloading,required TResult Function()  installing,required TResult Function( String message)  failed,}) {final _that = this;
switch (_that) {
case FfiUpdateState_Idle():
return idle();case FfiUpdateState_Checking():
return checking();case FfiUpdateState_UpToDate():
return upToDate();case FfiUpdateState_Available():
return available();case FfiUpdateState_Downloading():
return downloading(_that.fraction);case FfiUpdateState_Installing():
return installing();case FfiUpdateState_Failed():
return failed(_that.message);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  idle,TResult? Function()?  checking,TResult? Function()?  upToDate,TResult? Function()?  available,TResult? Function( double fraction)?  downloading,TResult? Function()?  installing,TResult? Function( String message)?  failed,}) {final _that = this;
switch (_that) {
case FfiUpdateState_Idle() when idle != null:
return idle();case FfiUpdateState_Checking() when checking != null:
return checking();case FfiUpdateState_UpToDate() when upToDate != null:
return upToDate();case FfiUpdateState_Available() when available != null:
return available();case FfiUpdateState_Downloading() when downloading != null:
return downloading(_that.fraction);case FfiUpdateState_Installing() when installing != null:
return installing();case FfiUpdateState_Failed() when failed != null:
return failed(_that.message);case _:
  return null;

}
}

}

/// @nodoc


class FfiUpdateState_Idle extends FfiUpdateState {
  const FfiUpdateState_Idle(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState_Idle);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiUpdateState.idle()';
}


}




/// @nodoc


class FfiUpdateState_Checking extends FfiUpdateState {
  const FfiUpdateState_Checking(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState_Checking);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiUpdateState.checking()';
}


}




/// @nodoc


class FfiUpdateState_UpToDate extends FfiUpdateState {
  const FfiUpdateState_UpToDate(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState_UpToDate);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiUpdateState.upToDate()';
}


}




/// @nodoc


class FfiUpdateState_Available extends FfiUpdateState {
  const FfiUpdateState_Available(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState_Available);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiUpdateState.available()';
}


}




/// @nodoc


class FfiUpdateState_Downloading extends FfiUpdateState {
  const FfiUpdateState_Downloading({required this.fraction}): super._();
  

 final  double fraction;

/// Create a copy of FfiUpdateState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiUpdateState_DownloadingCopyWith<FfiUpdateState_Downloading> get copyWith => _$FfiUpdateState_DownloadingCopyWithImpl<FfiUpdateState_Downloading>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState_Downloading&&(identical(other.fraction, fraction) || other.fraction == fraction));
}


@override
int get hashCode {
    return Object.hash(runtimeType,fraction);
}

@override
String toString() {
    return 'FfiUpdateState.downloading(fraction: $fraction)';
}


}

/// @nodoc
abstract mixin class $FfiUpdateState_DownloadingCopyWith<$Res> implements $FfiUpdateStateCopyWith<$Res> {
  factory $FfiUpdateState_DownloadingCopyWith(FfiUpdateState_Downloading value, $Res Function(FfiUpdateState_Downloading) _then) = _$FfiUpdateState_DownloadingCopyWithImpl;
@useResult
$Res call({
 double fraction
});




}
/// @nodoc
class _$FfiUpdateState_DownloadingCopyWithImpl<$Res>
    implements $FfiUpdateState_DownloadingCopyWith<$Res> {
  _$FfiUpdateState_DownloadingCopyWithImpl(this._self, this._then);

  final FfiUpdateState_Downloading _self;
  final $Res Function(FfiUpdateState_Downloading) _then;

/// Create a copy of FfiUpdateState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? fraction = null,}) {
  return _then(FfiUpdateState_Downloading(
fraction: null == fraction ? _self.fraction : fraction // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc


class FfiUpdateState_Installing extends FfiUpdateState {
  const FfiUpdateState_Installing(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState_Installing);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiUpdateState.installing()';
}


}




/// @nodoc


class FfiUpdateState_Failed extends FfiUpdateState {
  const FfiUpdateState_Failed({required this.message}): super._();
  

 final  String message;

/// Create a copy of FfiUpdateState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiUpdateState_FailedCopyWith<FfiUpdateState_Failed> get copyWith => _$FfiUpdateState_FailedCopyWithImpl<FfiUpdateState_Failed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiUpdateState_Failed&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'FfiUpdateState.failed(message: $message)';
}


}

/// @nodoc
abstract mixin class $FfiUpdateState_FailedCopyWith<$Res> implements $FfiUpdateStateCopyWith<$Res> {
  factory $FfiUpdateState_FailedCopyWith(FfiUpdateState_Failed value, $Res Function(FfiUpdateState_Failed) _then) = _$FfiUpdateState_FailedCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$FfiUpdateState_FailedCopyWithImpl<$Res>
    implements $FfiUpdateState_FailedCopyWith<$Res> {
  _$FfiUpdateState_FailedCopyWithImpl(this._self, this._then);

  final FfiUpdateState_Failed _self;
  final $Res Function(FfiUpdateState_Failed) _then;

/// Create a copy of FfiUpdateState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(FfiUpdateState_Failed(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$FfiWorkspaceIcon {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiWorkspaceIcon);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiWorkspaceIcon()';
}


}

/// @nodoc
class $FfiWorkspaceIconCopyWith<$Res>  {
$FfiWorkspaceIconCopyWith(FfiWorkspaceIcon _, $Res Function(FfiWorkspaceIcon) __);
}


/// Adds pattern-matching-related methods to [FfiWorkspaceIcon].
extension FfiWorkspaceIconPatterns on FfiWorkspaceIcon {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiWorkspaceIcon_Symbol value)?  symbol,TResult Function( FfiWorkspaceIcon_Image value)?  image,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiWorkspaceIcon_Symbol() when symbol != null:
return symbol(_that);case FfiWorkspaceIcon_Image() when image != null:
return image(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiWorkspaceIcon_Symbol value)  symbol,required TResult Function( FfiWorkspaceIcon_Image value)  image,}){
final _that = this;
switch (_that) {
case FfiWorkspaceIcon_Symbol():
return symbol(_that);case FfiWorkspaceIcon_Image():
return image(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiWorkspaceIcon_Symbol value)?  symbol,TResult? Function( FfiWorkspaceIcon_Image value)?  image,}){
final _that = this;
switch (_that) {
case FfiWorkspaceIcon_Symbol() when symbol != null:
return symbol(_that);case FfiWorkspaceIcon_Image() when image != null:
return image(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String name)?  symbol,TResult Function( String id,  String path)?  image,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiWorkspaceIcon_Symbol() when symbol != null:
return symbol(_that.name);case FfiWorkspaceIcon_Image() when image != null:
return image(_that.id,_that.path);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String name)  symbol,required TResult Function( String id,  String path)  image,}) {final _that = this;
switch (_that) {
case FfiWorkspaceIcon_Symbol():
return symbol(_that.name);case FfiWorkspaceIcon_Image():
return image(_that.id,_that.path);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String name)?  symbol,TResult? Function( String id,  String path)?  image,}) {final _that = this;
switch (_that) {
case FfiWorkspaceIcon_Symbol() when symbol != null:
return symbol(_that.name);case FfiWorkspaceIcon_Image() when image != null:
return image(_that.id,_that.path);case _:
  return null;

}
}

}

/// @nodoc


class FfiWorkspaceIcon_Symbol extends FfiWorkspaceIcon {
  const FfiWorkspaceIcon_Symbol({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiWorkspaceIcon
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiWorkspaceIcon_SymbolCopyWith<FfiWorkspaceIcon_Symbol> get copyWith => _$FfiWorkspaceIcon_SymbolCopyWithImpl<FfiWorkspaceIcon_Symbol>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiWorkspaceIcon_Symbol&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiWorkspaceIcon.symbol(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiWorkspaceIcon_SymbolCopyWith<$Res> implements $FfiWorkspaceIconCopyWith<$Res> {
  factory $FfiWorkspaceIcon_SymbolCopyWith(FfiWorkspaceIcon_Symbol value, $Res Function(FfiWorkspaceIcon_Symbol) _then) = _$FfiWorkspaceIcon_SymbolCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiWorkspaceIcon_SymbolCopyWithImpl<$Res>
    implements $FfiWorkspaceIcon_SymbolCopyWith<$Res> {
  _$FfiWorkspaceIcon_SymbolCopyWithImpl(this._self, this._then);

  final FfiWorkspaceIcon_Symbol _self;
  final $Res Function(FfiWorkspaceIcon_Symbol) _then;

/// Create a copy of FfiWorkspaceIcon
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiWorkspaceIcon_Symbol(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiWorkspaceIcon_Image extends FfiWorkspaceIcon {
  const FfiWorkspaceIcon_Image({required this.id, required this.path}): super._();
  

 final  String id;
 final  String path;

/// Create a copy of FfiWorkspaceIcon
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiWorkspaceIcon_ImageCopyWith<FfiWorkspaceIcon_Image> get copyWith => _$FfiWorkspaceIcon_ImageCopyWithImpl<FfiWorkspaceIcon_Image>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiWorkspaceIcon_Image&&(identical(other.id, id) || other.id == id)&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,path);
}

@override
String toString() {
    return 'FfiWorkspaceIcon.image(id: $id, path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiWorkspaceIcon_ImageCopyWith<$Res> implements $FfiWorkspaceIconCopyWith<$Res> {
  factory $FfiWorkspaceIcon_ImageCopyWith(FfiWorkspaceIcon_Image value, $Res Function(FfiWorkspaceIcon_Image) _then) = _$FfiWorkspaceIcon_ImageCopyWithImpl;
@useResult
$Res call({
 String id, String path
});




}
/// @nodoc
class _$FfiWorkspaceIcon_ImageCopyWithImpl<$Res>
    implements $FfiWorkspaceIcon_ImageCopyWith<$Res> {
  _$FfiWorkspaceIcon_ImageCopyWithImpl(this._self, this._then);

  final FfiWorkspaceIcon_Image _self;
  final $Res Function(FfiWorkspaceIcon_Image) _then;

/// Create a copy of FfiWorkspaceIcon
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,Object? path = null,}) {
  return _then(FfiWorkspaceIcon_Image(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
