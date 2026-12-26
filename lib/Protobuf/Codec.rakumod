#| Turns hashes into bytes and back, following a Protobuf::Message
unit class Protobuf::Codec;

use Protobuf::Model;
use Protobuf::Reader;
use Protobuf::Writer;

constant VARINT = Protobuf::Writer::VARINT;
constant I64    = Protobuf::Writer::I64;
constant LEN    = Protobuf::Writer::LEN;
constant I32    = Protobuf::Writer::I32;

my &zigzag   = &Protobuf::Writer::zigzag;
my &unzigzag = &Protobuf::Reader::zigzag;
my &signed   = &Protobuf::Reader::signed;

my subset Signed32   of Int where -2³¹ ≤ * < 2³¹;
my subset Signed64   of Int where -2⁶³ ≤ * < 2⁶³;
my subset Unsigned32 of Int where 0 ≤ * < 2³²;
my subset Unsigned64 of Int where 0 ≤ * < 2⁶⁴;

my class Scalar-Type {
  has $.wire;
  has $.default;
  has &.write;  # takes a writer and a value
  has &.read;   # takes a number for a VARINT, or else a reader
}

sub scalar($wire, $default, &write, &read) {
  Scalar-Type.new: :$wire, :$default, :&write, :&read
}

my %scalars =
  int32    => scalar( VARINT, 0, -> $w, Signed32 $n   { $w.varint: $n },        { signed $_, 32 } ),
  int64    => scalar( VARINT, 0, -> $w, Signed64 $n   { $w.varint: $n },        { signed $_ } ),
  uint32   => scalar( VARINT, 0, -> $w, Unsigned32 $n { $w.varint: $n },        { $_ % 2³² } ),
  uint64   => scalar( VARINT, 0, -> $w, Unsigned64 $n { $w.varint: $n },        { $_ % 2⁶⁴ } ),
  sint32   => scalar( VARINT, 0, -> $w, Signed32 $n   { $w.varint: zigzag $n }, { unzigzag $_ % 2³² } ),
  sint64   => scalar( VARINT, 0, -> $w, Signed64 $n   { $w.varint: zigzag $n }, { unzigzag $_ % 2⁶⁴ } ),
  bool     => scalar( VARINT, False, -> $w, Bool $b   { $w.varint: +$b },       { ?$_ } ),
  fixed32  => scalar( I32, 0,    -> $w, Unsigned32 $n { $w.fixed32: $n },       { .fixed32 } ),
  sfixed32 => scalar( I32, 0,    -> $w, Signed32 $n   { $w.fixed32: $n },       { .sfixed32 } ),
  float    => scalar( I32, 0e0,  -> $w, Real $n       { $w.float: $n },         { .float } ),
  fixed64  => scalar( I64, 0,    -> $w, Unsigned64 $n { $w.fixed64: $n },       { .fixed64 } ),
  sfixed64 => scalar( I64, 0,    -> $w, Signed64 $n   { $w.fixed64: $n },       { .sfixed64 } ),
  double   => scalar( I64, 0e0,  -> $w, Real $n       { $w.double: $n },        { .double } ),
  string   => scalar( LEN, '',   -> $w, Str $text     { $w.prefixed: $text.encode }, { .text } ),
  bytes    => scalar( LEN, Blob.new, -> $w, Blob $b   { $w.prefixed: $b },      { .blob } ),
;

sub scalar-named($name) { %scalars{ $name } // die "the type $name is not defined" }

# A type from a missing import is still a name.
sub is-known($type) { $type !~~ Str or %scalars{ $type }:exists }

# A type is a message, an enum, or the name of a scalar

multi wire(Protobuf::Message $) { LEN }
multi wire(Protobuf::Enum $)    { VARINT }
multi wire($name)               { scalar-named($name).wire }

multi write($w, Protobuf::Message $message, $value) {
  die "expected a hash for $message, got $value.raku()" unless $value ~~ Associative;
  $w.prefixed: Protobuf::Codec.encode: $message, $value
}
multi write($w, Protobuf::Enum $enum, $value) { write $w, 'int32', $enum.number-of: $value }
multi write($w, $name, $value)                { scalar-named($name).write.( $w, $value ) }

multi read(Protobuf::Message $message, $raw) { merge $message, $raw, defaults $message }
multi read(Protobuf::Enum $enum, $raw)       { $enum.name-of: signed $raw, 32 }
multi read($name, $raw)                      { scalar-named($name).read.( $raw ) }

multi default(Protobuf::Message $message) { defaults $message }
multi default(Protobuf::Enum $enum)       { $enum.name-of: 0 }
multi default($name)                      { scalar-named($name).default }

method encode($message, %values) {
  for %values.keys.grep: { !$message.field-named: $_ } {
    die "$message has no field named $_"
  }
  my %oneofs = $message.fields.grep({ .oneof && %values{ .name }.defined }).classify: *.oneof;
  for %oneofs.values.grep: * > 1 {
    die "$message: only one of { .map( *.name ).join: ', ' } can be set"
  }

  my $w = Protobuf::Writer.new;
  for $message.in-order -> $field {
    CATCH { default { die "{ $message }.{ $field.name }: { .message }" } }
    write-field $w, $field, $_ with %values{ $field.name };
  }
  $w.bytes
}

sub write-field($w, $field, $value) {
  return write-map $w, $field, $value if $field.is-map;
  return write-list $w, $field, $value if $field.repeated;

  my $written = Protobuf::Writer.new;
  write $written, $field.type, $value;
  # The default value of any type is written as zeros.
  return unless $field.has-presence or $written.bytes.first: * > 0;
  $w.tag: $field.number, wire $field.type;
  $w.bytes.append: $written.bytes;
}

sub write-list($w, $field, $values) {
  die "expected a list, got $values.raku()" unless $values ~~ Positional | Seq;
  my $wire = wire $field.type;
  if $wire == LEN or $field.packed.defined && !$field.packed {
    write $w.tag($field.number, $wire), $field.type, $_ for @$values;
  } elsif @$values {
    my $packed = Protobuf::Writer.new;
    write $packed, $field.type, $_ for @$values;
    $w.field: $field.number, $packed;
  }
}

# On the wire, a map is a list of messages with a key and a value.
sub write-map($w, $field, $values) {
  die "expected a hash, got $values.raku()" unless $values ~~ Associative;
  my $key-type = $field.key-type;
  for $values.pairs.map({ to-key(.key, $key-type) => .value }).sort: *.key -> (:$key, :$value) {
    my $entry = Protobuf::Writer.new;
    write $entry.tag(1, wire $key-type), $key-type, $key;
    write $entry.tag(2, wire $field.type), $field.type, $value;
    $w.field: $field.number, $entry;
  }
}

# The keys of a hash are usually strings.
sub to-key($key, $type) {
  return $key if $type eq 'string' or $key !~~ Str;
  return $key.lc eq 'true' if $type eq 'bool' and $key.lc eq 'true' | 'false';
  $key.Int
}

method decode($message, $bytes) {
  read $message, Protobuf::Reader.new: :$bytes
}

sub defaults($message) {
  my %values;
  for $message.fields.grep: { .is-map || .repeated || !.has-presence && is-known .type } {
    %values{ .name } = .is-map ?? {} !! .repeated ?? [] !! default .type;
  }
  %values
}

# Values can arrive in pieces: the last one wins, but lists and nested messages are combined.
sub merge($message, $reader, %values) {
  for $reader.fields -> ($number, $raw) {
    with $message.field-numbered: $number -> $field {
      CATCH { default { die "{ $message }.{ $field.name }: { .message }" } }
      if $field.is-map      { read-entry $field, $raw, %values{ $field.name } }
      elsif $field.repeated { read-list $field, $raw, %values{ $field.name } }
      else                  { read-one $message, $field, $raw, %values }
    }
  }
  %values
}

# Skip a value that was sent as some other type.
sub fits($raw, $type) { ($raw ~~ Int) == (wire($type) == VARINT) }

sub read-one($message, $field, $raw, %values) {
  return unless fits $raw, $field.type;
  with $field.oneof -> $oneof {
    %values{ .name }:delete for $message.fields.grep: { .oneof ~~ $oneof && .name ne $field.name };
  }
  my $name = $field.name;
  if $field.type ~~ Protobuf::Message and %values{ $name } {
    merge $field.type, $raw, %values{ $name };
  } else {
    %values{ $name } = read $field.type, $raw;
  }
}

sub read-list($field, $raw, @values) {
  my $type = $field.type;
  if wire($type) == VARINT {
    @values.push: read $type, $_ for $raw ~~ Int ?? $raw !! |$raw.varints;
  } elsif $raw ~~ Int {
    return
  } elsif wire($type) == LEN {
    @values.push: read $type, $raw;
  } else {
    @values.push: read $type, $raw until $raw.done;
  }
}

sub read-entry($field, $raw, %values) {
  return if $raw ~~ Int;
  my $key = default $field.key-type;
  my $value = default $field.type;
  for $raw.fields -> ($number, $part) {
    given $number {
      when 1 { $key = read $field.key-type, $part if fits $part, $field.key-type }
      when 2 { $value = read $field.type, $part if fits $part, $field.type }
    }
  }
  %values{ $key } = $value;
}
