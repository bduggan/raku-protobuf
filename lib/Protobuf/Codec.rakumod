# Turns the attributes of a Protobuf::Object into bytes, and back
unit class Protobuf::Codec;

use Protobuf::Reader;
use Protobuf::Writer;

constant VARINT = Protobuf::Writer::VARINT;
constant I64    = Protobuf::Writer::I64;
constant LEN    = Protobuf::Writer::LEN;
constant I32    = Protobuf::Writer::I32;

my &zigzag   = &Protobuf::Writer::zigzag;
my &unzigzag = &Protobuf::Reader::zigzag;
my &signed   = &Protobuf::Reader::signed;

# These three know how to write a value, and read it from a number (for a VARINT) or a reader.

my class Scalar-Kind {
  has $.wire;
  has &.writer;
  has &.reader;
  method write($w, $value) { &!writer( $w, $value ) }
  method read($raw)        { &!reader( $raw ) }
}

my class Enum-Kind {
  has $.enum;
  has %!by-number = $!enum.^enum_value_list.reverse.map: { .value => $_ };  # the first name wins
  method wire              { VARINT }
  method write($w, $value) { $w.varint: $value.value }
  method read($raw)        { %!by-number{ signed $raw, 32 } }  # undefined if there is no name for it
}

my class Message-Kind {
  has $.class;
  method wire              { LEN }
  method write($w, $value) { $w.prefixed: $value.encode }
  method read($raw)        { merge $!class.new, $raw }
}

sub scalar($wire, &writer, &reader) { Scalar-Kind.new: :$wire, :&writer, :&reader }

# Numbers are checked before they are sent, since an Int can be any size.
my subset Int32  of Int where -2³¹ ≤ * < 2³¹;
my subset Int64  of Int where -2⁶³ ≤ * < 2⁶³;
my subset UInt32 of Int where 0 ≤ * < 2³²;
my subset UInt64 of Int where 0 ≤ * < 2⁶⁴;

my %scalars =
  int32    => scalar( VARINT, -> $w, Int32 $n { $w.varint: $n },         { signed $_, 32 } ),
  int64    => scalar( VARINT, -> $w, Int64 $n { $w.varint: $n },         { signed $_ } ),
  uint32   => scalar( VARINT, -> $w, UInt32 $n { $w.varint: $n },        { $_ % 2³² } ),
  uint64   => scalar( VARINT, -> $w, UInt64 $n { $w.varint: $n },        { $_ % 2⁶⁴ } ),
  # zigzag: small negative numbers are short
  sint32   => scalar( VARINT, -> $w, Int32 $n { $w.varint: zigzag $n },  { unzigzag $_ % 2³² } ),
  sint64   => scalar( VARINT, -> $w, Int64 $n { $w.varint: zigzag $n },  { unzigzag $_ % 2⁶⁴ } ),
  bool     => scalar( VARINT, -> $w, $b { $w.varint: +$b },              { ?$_ } ),
  # always 4 or 8 bytes
  fixed32  => scalar( I32,    -> $w, UInt32 $n { $w.fixed32: $n },       { .fixed32 } ),
  sfixed32 => scalar( I32,    -> $w, Int32 $n { $w.fixed32: $n },        { .sfixed32 } ),
  float    => scalar( I32,    -> $w, $n { $w.float: $n },                { .float } ),
  fixed64  => scalar( I64,    -> $w, UInt64 $n { $w.fixed64: $n },       { .fixed64 } ),
  sfixed64 => scalar( I64,    -> $w, Int64 $n { $w.fixed64: $n },        { .sfixed64 } ),
  double   => scalar( I64,    -> $w, $n { $w.double: $n },               { .double } ),
  string   => scalar( LEN,    -> $w, $s { $w.prefixed: $s.encode },      { .text } ),
  bytes    => scalar( LEN,    -> $w, $b { $w.prefixed: $b },             { .blob } ),
;

# How to send each type, without an option like :sint32
my %usual = |<int32 int64 uint32 uint64>.map({ $_ => $_ }), num32 => 'float', num64 => 'double',
  Bool => 'bool', Str => 'string', Blob => 'bytes';

sub short-name($type) { $type.^name.split('::').tail }

sub kind-of($type, $scalar) {
  return Message-Kind.new: class => $type
    if $type.HOW ~~ Metamodel::ClassHOW and $type.^can: 'protobuf-layout';
  # Bool is also an enum, but any number except 0 is True
  return Enum-Kind.new: enum => $type if $type.HOW ~~ Metamodel::EnumHOW and $type !~~ Bool;
  %scalars{ $scalar // %usual{ short-name $type } // return }
}

# One attribute
class Field {
  has $.attribute;
  has $.number = $!attribute.field-number;
  has $.name = $!attribute.name.substr: 2;
  has %.options = $!attribute.field-options;
  has $.oneof = %!options<oneof>;
  has Bool $.repeated = $!attribute.name.starts-with: '@';
  has Bool $.is-map = $!attribute.name.starts-with: '%';
  has $.type = $!repeated || $!is-map ?? $!attribute.type.of !! $!attribute.type;
  has Bool $.native = $!type.HOW ~~ Metamodel::NativeHOW;
  has $.kind = kind-of $!type, %!options.keys.first: { %scalars{ $_ }:exists };
  has $.key-type = $!is-map ?? $!attribute.type.keyof !! Nil;
  has $.key-kind = $!is-map ?? kind-of( $!key-type, %!options<key> ) !! Nil;

  # Is "not set" different from having the default value?
  has Bool $.has-presence = so %!options<optional> || $!oneof || $!kind ~~ Message-Kind;

  submethod TWEAK {
    die "$!name needs an option like :int32, to say how { $!type.^name } is sent" unless $!kind;
    die "$!name needs an option like :key<int32>, to say how { $!key-type.^name } is sent"
      if $!is-map and !$!key-kind;
    die "$!name is always set, since { $!type.^name } is a native type; use Int or Real"
      if $!native and %!options<optional> || $!oneof;
  }

  # The container, unless the type is native
  method of($object) is raw { $!attribute.get_value: $object }

  # Native attributes have no container to assign to.
  method set($object, $value) {
    return $!attribute.set_value: $object, $value if $!native;
    $!attribute.get_value( $object ) = $value
  }

  # Native floats need a Num, but 1 and 1.5 are fine for a new object.
  method to-nums($value) {
    $!repeated ?? $value».&to-num !! to-num $value
  }

  sub to-num(Real $n) { $n.Num }

  # Keys are often strings, like in { 1 => 'one' }
  method to-keys(%values) {
    my %typed{Mu} = %values.pairs.map: { self!to-key( .key ) => .value };
    %typed
  }

  method !to-key($key) {
    return $key unless $key ~~ Str;
    return $key.Int unless $!key-type ~~ Bool;
    die "$key is not a Bool" unless $key.lc eq 'true' | 'false';
    $key.lc eq 'true'
  }
}

# All of the fields in a class
class Layout {
  has $.class;
  has @.fields = $!class.^attributes( :local ).grep( *.?field-number ).map({ Field.new: attribute => $_ })
    .sort: *.number;
  has %.by-name = @!fields.map: { .name => $_ };
  has %.by-number = @!fields.map: { .number => $_ };
  has @!keyed-maps = @!fields.grep: { .is-map && .key-type !~~ Str };
  has @!floats = @!fields.grep: { .native && .type ~~ Num };
  has %.oneofs = @!fields.grep( *.oneof ).classify: *.oneof;
  has $.name = short-name $!class;

  # Check the arguments for a new object, and return any that need another value
  method check(%values) {
    for %values.keys.grep: { !%!by-name{ $_ } } {
      die "$!name has no attribute named $_"
    }
    # In a Map, since native arrays cannot be filled from a list in a container
    Map.new:
      |@!keyed-maps.grep({ %values{ .name } ~~ Associative }).map({ .name => .to-keys: %values{ .name } }),
      |@!floats.grep({ %values{ .name }:exists }).map({ .name => .to-nums: %values{ .name } })
  }
}

method encode($object) {
  my $layout = $object.protobuf-layout;
  for $layout.oneofs.values.map: *.grep: { .of( $object ).defined } {
    die "{ $layout.name }: only one of { $_».name.join: ', ' } can be set" if $_ > 1;
  }

  my $w = Protobuf::Writer.new;
  for $layout.fields -> $field {
    CATCH { default { die "{ $layout.name }.{ $field.name }: { .message }" } }
    write-field $w, $field, $_ with $field.of: $object;
  }
  $w.bytes.append: $_ with $object.unknown-fields;
  $w.bytes
}

sub write-field($w, $field, $value) {
  return write-map $w, $field, $value if $field.is-map;
  return write-list $w, $field, $value if $field.repeated;

  my $written = Protobuf::Writer.new;
  $field.kind.write: $written, $value;
  # The default value of any type is written as zeros.
  return unless $field.has-presence or $written.bytes.first: * > 0;
  $w.tag: $field.number, $field.kind.wire;
  $w.bytes.append: $written.bytes;
}

sub write-list($w, $field, @values) {
  return unless @values;
  die "item { @values.first: !*.defined, :k } is not defined" if @values.first: !*.defined, :k;
  my $kind = $field.kind;
  if $kind.wire == LEN or $field.options<packed> === False {
    $kind.write: $w.tag( $field.number, $kind.wire ), $_ for @values;
  } else {
    my $packed = Protobuf::Writer.new;
    $kind.write: $packed, $_ for @values;
    $w.field: $field.number, $packed;
  }
}

# On the wire, a map is a list of messages with a key and a value.
sub write-map($w, $field, %values) {
  my ($key-kind, $kind) = $field.key-kind, $field.kind;
  for %values.pairs.sort: *.key -> (:$key, :$value) {
    die "the value for $key is not defined" unless $value.defined;
    my $entry = Protobuf::Writer.new;
    $key-kind.write: $entry.tag( 1, $key-kind.wire ), $key;
    $kind.write: $entry.tag( 2, $kind.wire ), $value;
    $w.field: $field.number, $entry;
  }
}

method decode($class, $bytes) {
  merge $class.new, Protobuf::Reader.new: :$bytes
}

# Values can arrive in pieces: the last one wins, but lists and nested messages are combined.
sub merge($object, $reader) {
  my $layout = $object.protobuf-layout;
  for $reader.records -> ($number, $wire, $raw) {
    my $field = $layout.by-number{ $number };
    CATCH { default { die "{ $layout.name }.{ $field ?? $field.name !! $number }: { .message }" } }
    next if $field and read-field $object, $field, $wire, $raw;
    keep-unknown $object, $number, $wire, $raw;
  }
  $object
}

sub keep-unknown($object, $number, $wire, $raw) {
  my $w = Protobuf::Writer.new;
  $w.bytes.append: $_ with $object.unknown-fields;
  $w.tag: $number, $wire;
  given $wire {
    when VARINT { $w.varint: $raw % 2⁶⁴ }
    when LEN    { $w.prefixed: $raw.blob }
    default     { $w.bytes.append: $raw.blob }
  }
  $object.unknown-fields = $w.bytes;
}

# These return False for things that the class has no place for.

sub read-field($object, $field, $wire, $raw) {
  return read-entry $object, $field, $wire, $raw if $field.is-map;
  return read-list $object, $field, $wire, $raw if $field.repeated;
  return False unless $wire == $field.kind.wire;

  my $current := $field.of: $object;
  if $field.kind ~~ Message-Kind and $current.defined {
    merge $current, $raw;
  } else {
    $field.set: $object, $field.kind.read( $raw ) // return False;
  }
  with $field.oneof {
    .of( $object ) = Nil for $object.protobuf-layout.oneofs{ $_ }.grep: * !=== $field;
  }
  True
}

sub read-list($object, $field, $wire, $raw) {
  my $kind = $field.kind;
  my @values := $field.of: $object;
  # Assign by index, since push fails for large numbers in a native uint64 array.
  if $wire == $kind.wire {
    @values[ +@values ] = $kind.read( $raw ) // return False;
  } elsif $wire == LEN {
    until $raw.done {
      my $item = $kind.wire == VARINT ?? $raw.varint !! $raw;
      with $kind.read: $item { @values[ +@values ] = $_ }
      else { keep-unknown $object, $field.number, VARINT, $item }
    }
  } else {
    return False
  }
  True
}

sub read-entry($object, $field, $wire, $raw) {
  return False unless $wire == LEN;
  my ($key, $value);
 
  for $raw.clone.records -> ($number, $wire, $part) {  # $raw is still needed if this returns False
    given $number {
      when 1 { $key = $field.key-kind.read: $part if $wire == $field.key-kind.wire }
      when 2 { $value = $field.kind.read( $part ) // return False if $wire == $field.kind.wire }
    }
  }
  # A missing key or value has the default for its type, and that is sent as zeros.
  $key //= zero $field.key-kind;
  $value //= zero $field.kind;
  $field.of( $object ){ $key } = $value;
  True
}

sub zero($kind) {
  $kind.read: $kind.wire == VARINT ?? 0 !! Protobuf::Reader.new:
    bytes => Blob.new: 0 xx ( $kind.wire == I32 ?? 4 !! $kind.wire == I64 ?? 8 !! 0 )
}
