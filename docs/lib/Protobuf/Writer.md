NAME
====

Protobuf::Writer - Write the protobuf wire format

SYNOPSIS
========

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

DESCRIPTION
===========

Low-level writer for the protobuf wire format, and the counterpart to [Protobuf::Reader](Protobuf::Reader).

Everything is added to the end of `bytes`, which is a `buf8`. Methods return the writer, so they can be chained.

METHODS
=======

field
-----

Write a field: its number and a value. An `Int` is written as a varint. A `Str`, a `Blob` or another writer is written with its length in front.

For other types, call `tag` and then `fixed32`, `fixed64`, `float` or `double`.

tag
---

The start of a field: its number and one of these wire types.

    Protobuf::Writer::VARINT   int32, int64, uint32, uint64, sint32, sint64, bool, enum
    Protobuf::Writer::I64      fixed64, sfixed64, double
    Protobuf::Writer::LEN      string, bytes, nested messages, packed fields
    Protobuf::Writer::I32      fixed32, sfixed32, float

varint, varints
---------------

One number, or several. Negative numbers take ten bytes.

prefixed
--------

A `Blob`, with its length in front.

fixed32, fixed64
----------------

A number in four or eight bytes, signed or unsigned.

float, double
-------------

A floating point number in four or eight bytes.

FUNCTIONS
=========

Protobuf::Writer::zigzag
------------------------

Encode an `sint32` or `sint64`, so that small negative numbers stay short. This undoes `Protobuf::Reader::zigzag`.

    say Protobuf::Writer::zigzag -2;   # 3

