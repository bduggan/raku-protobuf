#| Writes the wire format
unit class Protobuf::Writer;

#| Wire types, with the names used in the protobuf docs
our enum Wire (:VARINT(0), :I64(1), :LEN(2), :I32(5));

# signed or unsigned
my subset Integer32 of Int where -2³¹ ≤ * < 2³²;
my subset Integer64 of Int where -2⁶³ ≤ * < 2⁶⁴;
my subset FieldNumber of Int where 1 ≤ * < 2²⁹;

has $.bytes = buf8.new;

#| Negative numbers are sent as 64 bits, so they take ten bytes
method varint(Integer64 $n) {
  my $rest = $n < 0 ?? $n + 2⁶⁴ !! +$n;
  while $rest > 127 {
    $!bytes.push: $rest +& 127 +| 128;
    $rest +>= 7;
  }
  $!bytes.push: $rest;
  self
}

method varints(*@n) {
  self.varint: $_ for @n;
  self
}

method fixed32(Integer32 $n) {
  $!bytes.write-uint32: $!bytes.elems, $n % 2³², LittleEndian;
  self
}

method fixed64(Integer64 $n) {
  $!bytes.write-uint64: $!bytes.elems, $n % 2⁶⁴, LittleEndian;
  self
}

method float($n) {
  $!bytes.write-num32: $!bytes.elems, $n.Num, LittleEndian;
  self
}

method double($n) {
  $!bytes.write-num64: $!bytes.elems, $n.Num, LittleEndian;
  self
}

#| The start of a field
method tag(FieldNumber $number, $wire) {
  self.varint: $number +< 3 +| $wire
}

#| Bytes, with their length in front
method prefixed(Blob $bytes) {
  self.varint: $bytes.elems;
  $!bytes.append: $bytes;
  self
}

multi method field($number, Int $n) {
  self.tag($number, VARINT).varint: $n
}

multi method field($number, Str $text) {
  self.field: $number, $text.encode
}

multi method field($number, Blob $bytes) {
  self.tag($number, LEN).prefixed: $bytes
}

multi method field($number, ::?CLASS $message) {
  self.field: $number, $message.bytes
}

multi method field($number, $value) {
  die "field $number: cannot write $value.raku(); use an Int, Str, Blob or writer, or see tag"
}

#| The number to send for an sint32 or sint64
our sub zigzag($n) { $n < 0 ?? -2 × $n - 1 !! 2 × $n }

=begin pod

=head1 NAME

Protobuf::Writer - Write the protobuf wire format

=head1 SYNOPSIS

    use Protobuf::Writer;

    my $track = Protobuf::Writer.new.field: 1, 'Zoë';

    my $message = Protobuf::Writer.new;
    $message.field: 1, 'a string';
    $message.field: 2, 42;                                            # an int, bool or enum
    $message.field: 3, $track;                                        # a nested message
    $message.field: 4, Protobuf::Writer.new.varints: 3, 270, 86942;   # packed ints
    $message.field: 5, Protobuf::Writer::zigzag -2;                   # an sint
    $message.tag(6, Protobuf::Writer::I32).float: 1.5;                # a float

    'message.pbf'.IO.spurt: $message.bytes;

=head1 DESCRIPTION

Low-level writer for the protobuf wire format, and the counterpart to L<Protobuf::Reader>.

Everything is added to the end of C<bytes>, which is a C<buf8>.  Methods return the writer,
so they can be chained.

=head1 METHODS

=head2 field

Write a field: its number and a value.  An C<Int> is written as a varint.  A C<Str>, a C<Blob>
or another writer is written with its length in front.

For other types, call C<tag> and then C<fixed32>, C<fixed64>, C<float> or C<double>.

=head2 tag

The start of a field: its number and one of these wire types.

    Protobuf::Writer::VARINT   int32, int64, uint32, uint64, sint32, sint64, bool, enum
    Protobuf::Writer::I64      fixed64, sfixed64, double
    Protobuf::Writer::LEN      string, bytes, nested messages, packed fields
    Protobuf::Writer::I32      fixed32, sfixed32, float

=head2 varint, varints

One number, or several.  Negative numbers take ten bytes.

=head2 prefixed

A C<Blob>, with its length in front.

=head2 fixed32, fixed64

A number in four or eight bytes, signed or unsigned.

=head2 float, double

A floating point number in four or eight bytes.

=head1 FUNCTIONS

=head2 Protobuf::Writer::zigzag

Encode an C<sint32> or C<sint64>, so that small negative numbers stay short.
This undoes C<Protobuf::Reader::zigzag>.

    say Protobuf::Writer::zigzag -2;   # 3

=end pod
