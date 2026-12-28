NAME
====

Protobuf::Reader - Read the protobuf wire format

SYNOPSIS
========

    use Protobuf::Reader;

    my $message = Protobuf::Reader.new: bytes => 'tile.pbf'.IO.slurp(:bin);

    for $message.fields -> ($number, $value) {
      say $value.text if $number == 1;                       # a string
      say $value      if $number == 2;                       # an int, bool or enum
      say $value.varints if $number == 3;                    # packed ints
      say Protobuf::Reader::zigzag $value if $number == 4;   # an sint
      say $value.float if $number == 5;                      # a float
    }

DESCRIPTION
===========

Low-level reader for the protobuf wire format.

Messages contain field numbers, and values that are either numbers or bytes -- this reads them without assigning types to them.

`bytes` can be a Blob or a list of numbers. Bytes are decoded from utf8.

    # field 1, 5 bytes long
    my @bytes = 0x0A, 5, 0x5A, 0x6F, 0xC3, 0xAB, 0x21;

    for Protobuf::Reader.new(:@bytes).fields -> ($number, $value) {
      say "$number: $value.text()";   # 1: Zoë!
    }

To decode them in another way, provide a decoder: an object with a `decode` method that takes a list of bytes and returns a string. Nested messages use the same decoder. This can be helpful in browsers or other places where more efficient or native decoders are available.

    class My-Decoder {
      method decode(@bytes) { Blob.new(@bytes).decode: 'utf8' }
    }

    my $message = Protobuf::Reader.new: :@bytes, decoder => My-Decoder.new;
    say $message.fields.head[1].text;   # Zoë!

METHODS
=======

fields
------

A sequence with the number and value of each field. The value is a number for a varint, and another reader for everything else. Groups are not supported.

records
-------

Like `fields`, but with three things for each field: the number, the wire type and the value.

varint, varints
---------------

The next number, or all of the rest.

text
----

All of it as a string, using the `decoder`.

fixed32, fixed64, sfixed32, sfixed64
------------------------------------

The next number, from four or eight bytes. The ones that start with `s` are signed.

float, double
-------------

The next floating point number, from four or eight bytes.

blob
----

All of it as a `Blob`.

take-bytes
----------

A reader for this many of the next bytes.

done
----

True when there is nothing left to read.

FUNCTIONS
=========

Protobuf::Reader::zigzag
------------------------

Decode an `sint32` or `sint64`.

Some protobufs send signed ints by zigzagging back and forth like this:

    on the wire   0   1   2   3   4
    means         0  -1   1  -2   2

    say Protobuf::Reader::zigzag 3;   # -2

Also some formats do this for other fields, like the `uint32` geometry of vector tiles.

Protobuf::Reader::signed
------------------------

The signed number in an `int64`, or in an `int32` with `signed($n, 32)`.

