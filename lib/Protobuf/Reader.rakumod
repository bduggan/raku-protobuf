# Reads the wire format
unit class Protobuf::Reader;

my $limit = 2⁷⁰;  # more than any varint; computed once, for speed

# The default decoder
class UTF8 {
  method decode(@bytes) { Blob.new(@bytes).decode }
}

has $.bytes;
has $.pos = 0;
has $.end = $!bytes.elems;
has $.decoder = UTF8.new;  # for text

# Nearly every byte goes through here, so check for the end just once.
# Multiplying allows values wider than 32 bits
method varint {
  my $n = $!bytes[$!pos++] // 0;
  if $n ≥ 128 {
    $n -= 128;
    my $scale = 128;
    loop {
      my $byte = $!bytes[$!pos++] // 0;  # past the end, 0 stops the loop
      $n += ($byte +& 127) × $scale;
      last if $byte < 128;
      $scale ×= 128;
      die 'a varint is longer than ten bytes' if $scale ≥ $limit;
    }
  }
  die 'truncated: a number continues past the end' if $!pos > $!end;
  $n
}

method varints {
  my @n;
  @n.push: self.varint while $!pos < $!end;
  @n
}

# Is there nothing left?
method done { $!pos ≥ $!end }

method take-bytes($n) {
  die "truncated: expected $n more bytes, got { $!end - $!pos }" if $!pos + $n > $!end;
  my $start = $!pos;
  $!pos += $n;
  self.new: :$!bytes, :$!decoder, pos => $start, end => $!pos
}

# A field number and wire type, together in one number
method !tag {
  my $start = $!pos;
  my $key = self.varint;
  die 'a tag is longer than five bytes' if $!pos - $start > 5;
  $key
}

# Each field's number and value, read as they are needed; nested messages are readers too
method fields {
  gather while $!pos < $!end {
    my $key = self!tag;
    take ($key +> 3, self!value: $key +& 7);
  }
}

# Each field's number, wire type and value
method records {
  gather while $!pos < $!end {
    my $key = self!tag;
    take ($key +> 3, $key +& 7, self!value: $key +& 7);
  }
}

method !value($type) {
  given $type {
    when 0 { self.varint }
    when 1 { self.take-bytes: 8 }
    when 2 { self.take-bytes: self.varint }
    when 5 { self.take-bytes: 4 }
    default { die "unexpected wire type $_" }
  }
}

# The rest of the bytes
method blob {
  Blob.new: $!bytes ~~ Blob ?? $!bytes.subbuf($!pos, $!end - $!pos) !! $!bytes[$!pos ..^ $!end]
}

method fixed32  { self.take-bytes(4).blob.read-uint32: 0, LittleEndian }
method fixed64  { self.take-bytes(8).blob.read-uint64: 0, LittleEndian }
method sfixed32 { self.take-bytes(4).blob.read-int32: 0, LittleEndian }
method sfixed64 { self.take-bytes(8).blob.read-int64: 0, LittleEndian }
method float    { self.take-bytes(4).blob.read-num32: 0, LittleEndian }
method double   { self.take-bytes(8).blob.read-num64: 0, LittleEndian }

method text { $!decoder.decode: $!bytes[$!pos ..^ $!end].Array }

# The signed number in an sint32 or sint64
our sub zigzag($n) { $n +& 1 ?? -($n + 1) div 2 !! $n div 2 }

# The signed number in an int32 or int64, which arrives as an unsigned varint
our sub signed($n, $bits = 64) {
  my $low = $n % 2 ** $bits;
  $low < 2 ** ($bits - 1) ?? $low !! $low - 2 ** $bits
}

=begin pod

=head1 NAME

Protobuf::Reader - Read the protobuf wire format

=head1 SYNOPSIS

    use Protobuf::Reader;

    my $message = Protobuf::Reader.new: bytes => 'tile.pbf'.IO.slurp(:bin);

    for $message.fields -> ($number, $value) {
      say $value.text if $number == 1;                       # a string
      say $value      if $number == 2;                       # an int, bool or enum
      say $value.varints if $number == 3;                    # packed ints
      say Protobuf::Reader::zigzag $value if $number == 4;   # an sint
      say $value.float if $number == 5;                      # a float
    }

=head1 DESCRIPTION

Low-level reader for the protobuf wire format.

Messages contain field numbers, and values that are either numbers or bytes -- this reads
them without assigning types to them.

C<bytes> can be a Blob or a list of numbers.  Bytes are decoded from utf8.

    # field 1, 5 bytes long
    my @bytes = 0x0A, 5, 0x5A, 0x6F, 0xC3, 0xAB, 0x21;

    for Protobuf::Reader.new(:@bytes).fields -> ($number, $value) {
      say "$number: $value.text()";   # 1: Zoë!
    }

To decode them in another way, provide a decoder: an object with a C<decode> method that
takes a list of bytes and returns a string.  Nested messages use the same decoder.  This
can be helpful in browsers or other places where more efficient or native decoders are available.

    class My-Decoder {
      method decode(@bytes) { Blob.new(@bytes).decode: 'utf8' }
    }

    my $message = Protobuf::Reader.new: :@bytes, decoder => My-Decoder.new;
    say $message.fields.head[1].text;   # Zoë!

=head1 METHODS

=head2 fields

A sequence with the number and value of each field.  The value is a number for a varint,
and another reader for everything else.  Groups are not supported.

=head2 records

Like C<fields>, but with three things for each field: the number, the wire type and the value.

=head2 varint, varints

The next number, or all of the rest.

=head2 text

All of it as a string, using the C<decoder>.

=head2 fixed32, fixed64, sfixed32, sfixed64

The next number, from four or eight bytes.  The ones that start with C<s> are signed.

=head2 float, double

The next floating point number, from four or eight bytes.

=head2 blob

All of it as a C<Blob>.

=head2 take-bytes

A reader for this many of the next bytes.

=head2 done

True when there is nothing left to read.

=head1 FUNCTIONS

=head2 Protobuf::Reader::zigzag

Decode an C<sint32> or C<sint64>.

Some protobufs send signed ints by zigzagging back and forth like this:

    on the wire   0   1   2   3   4
    means         0  -1   1  -2   2

    say Protobuf::Reader::zigzag 3;   # -2

Also some formats do this for other fields, like the C<uint32> geometry of vector tiles.

=head2 Protobuf::Reader::signed

The signed number in an C<int64>, or in an C<int32> with C<signed($n, 32)>.

=end pod
