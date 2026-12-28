[![Actions Status](https://github.com/bduggan/raku-protobuf/actions/workflows/linux.yml/badge.svg)](https://github.com/bduggan/raku-protobuf/actions/workflows/linux.yml)
[![Actions Status](https://github.com/bduggan/raku-protobuf/actions/workflows/macos.yml/badge.svg)](https://github.com/bduggan/raku-protobuf/actions/workflows/macos.yml)

NAME
====

Protobuf - Tools for working with Google Protocol Buffers

SYNOPSIS
========

Short version

    protoc-raku generate --output=protolib music.proto

Longer version

    use Protobuf::Parser;
    use Protobuf::Generator;

    # contents of music.proto:
    my $str = q:to/PROTO/;
      syntax = "proto3";
      package music;
      message Album {
        string name = 1;
        repeated Track tracks = 2;
      }
      message Track {
        string name = 1;
        int32 seconds = 2;
      }
      PROTO

    # parse it to a Protobuf::Definition
    my $p = Protobuf::Parser.new;
    my $def = $p.parse-proto: $str;

    # generate code
    my $g = Protobuf::Generator.new(definition => $def);
    $g.write: dir => 'protolib';

Both of these generate this directory structure:

    protolib
      └── Proto
          └── Music.rakumod

Now write another program that uses this code to encode and decode some data:

    use lib 'protolib';
    use Proto::Music;

    my $album = Proto::Music::Album.new:
      name => "White Album",
      tracks => [
        Proto::Music::Track.new( name => "Back in the USSR", seconds => 163 ),
        Proto::Music::Track.new( name => "Dear Prudence", seconds => 236 )
      ];

    my $bootleg = $album.decode(  $album.encode );
    say $bootleg.tracks[1].name; # Dear Prudence
    say $bootleg.tracks[1].seconds; # 236

DESCRIPTION
===========

This is a collection of classes and modules for using Google Protocol Buffers, aka protobufs. Protobufs are a serialization format and a data description format. The latter comes in the form of typed class hierarchies in `.proto` files, so they are sometimes called "protos". Typically, the class hierarchy is used to generate code in a variety of languages -- each language then has its own way of converting the data into whatever types it supports.

GENERATED CLASSES
=================

The classes that are generated look like this:

```raku
our enum Format is export (:UNKNOWN(0), :VINYL(1), :CASSETTE(2));

class Track does Protobuf::Object is export {
  has Str $.name is rw is field(1) = '';
  has int32 $.seconds is rw is field(2) = 0;
}

class Album does Protobuf::Object is export {
  has Str $.title is rw is field(1) = '';
  has Format $.format is rw is field(2) = Format::UNKNOWN;
  has Track @.tracks is field(3);
  has Int32 %.charts{Str} is field(4);
  has Int32 $.year is rw is field(5, :optional);
}
```

with types like `Str` and `int32`, and the trait `is field` to describe the protobuf index. The protobuf serialization format is intended to be backwards compatible, so new fields do not break deserialization of messages that do not have those new fields.

Numbers use native types where possible: `int32`, `int64`, `uint32`, `uint64`, `num32` (a `float`), `num64` (a `double`), and `sint32`, `fixed32` etc. from `Protobuf::Types`. Native 32-bit integers that are too big wrap around, and so do negative numbers in unsigned types. Assigning to a native float needs a `Num`, like `1.5e0`, but `new` also takes `1.5`.

Types like `Int32` are objects, and an error if the number is too big. They are used for `optional` and `oneof` fields, which can be unset, for maps, and for lists of `uint64` and `fixed64`.

GENERATING
==========

The `protoc-raku` command can be used to generate Raku classes from proto files.

    protoc-raku generate [--output=lib] [--namespace=Proto] [--path=directory] [--replace] files

OTHER MODULES
=============

For further fascinating reading, here are the other classes. Note that for lightweight serialization and deserialization (e.g. for things like mapbox vector tiles) you can just use the reader and writer classes directly for speed and convenience.

  * [`Protobuf::Reader`](https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Reader.md) and [`Protobuf::Writer`](https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Writer.md) -- the wire format, look ma, no `.proto` file

  * `Protobuf::Object` -- meta object description including the `is field` trait

  * [`Protobuf::Generator`](https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Generator.md) -- code generator

  * [`Protobuf::Parser`](https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Parser.md) -- for parsing, which makes use of the fun...

  * `Protobuf::Grammar` and `Protobuf::Actions` -- used by the parser

TODO
====

  * proto2, groups and extensions

  * gRPC

SEE ALSO
========

[https://protobuf.dev/reference/protobuf/proto3-spec/](https://protobuf.dev/reference/protobuf/proto3-spec/)

[https://protobuf.dev/programming-guides/encoding/](https://protobuf.dev/programming-guides/encoding/)

AUTHOR
======

Brian Duggan (bduggan _at_ matatu.org)

with some help and constructive feedback from Opus 5.6

