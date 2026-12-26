#| Reads the wire format
unit class Protobuf::Reader;

#| The default decoder
class UTF8 {
  method decode(@bytes) { Blob.new(@bytes).decode }
}

has $.bytes;
has $.pos = 0;
has $.end = $!bytes.elems;
has $.decoder = UTF8.new;  # for text

# multiply rather than shift: values can be wider than 32 bits
method varint {
  my ($n, $scale) = 0, 1;
  loop {
    my $byte = $!bytes[$!pos++];
    $n += ($byte +& 127) × $scale;
    return $n if $byte < 128;
    $scale ×= 128;
  }
}

method varints {
  my @n;
  @n.push: self.varint while $!pos < $!end;
  @n
}

method take-bytes($n) {
  my $start = $!pos;
  $!pos += $n;
  self.new: :$!bytes, :$!decoder, pos => $start, end => $!pos
}

#| Each field's number and value, read as they are needed; nested messages are readers too
method fields {
  gather while $!pos < $!end {
    my $key = self.varint;
    my $value = do given $key +& 7 {
      when 0 { self.varint }
      when 1 { self.take-bytes: 8 }
      when 2 { self.take-bytes: self.varint }
      when 5 { self.take-bytes: 4 }
      default { die "unexpected wire type $_" }
    }
    take ($key +> 3, $value);
  }
}

method text { $!decoder.decode: $!bytes[$!pos ..^ $!end].Array }

#| The signed number in an sint32 or sint64
our sub zigzag($n) { $n +& 1 ?? -($n + 1) div 2 !! $n div 2 }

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

=head2 varint, varints

The next number, or all of the rest.

=head2 text

All of it as a string, using the C<decoder>.

=head2 take-bytes

A reader for this many of the next bytes.

=head1 FUNCTIONS

=head2 Protobuf::Reader::zigzag

Decode an C<sint32> or C<sint64>.

Some protobufs send signed ints by zigzagging back and forth like this:

    on the wire   0   1   2   3   4
    means         0  -1   1  -2   2

    say Protobuf::Reader::zigzag 3;   # -2

Also some formats do this for other fields, like the C<uint32> geometry of vector tiles.

=end pod
