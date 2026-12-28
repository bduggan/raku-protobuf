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

The proto3 binary format is supported, and passes all of the required and recommended tests for it in Google's [conformance suite](https://github.com/protocolbuffers/protobuf/tree/main/conformance) (714 tests, using version 37.0 of the test runner). JSON, the text format and proto2 are not supported (yet). See [the conformance directory](https://github.com/bduggan/raku-protobuf/tree/master/conformance) for how to run the tests.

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
  has Int %.charts{Str} is field(4, :int32);
  has Int $.year is rw is field(5, :optional, :int32);
}
```

with types like `Str` and `int32`, and the trait `is field` to describe the protobuf index.

Numbers use native types like `int32`, `int64` where possible and `Int`s and `Real`s where it isn't (e.g. in lists and hashes).

The type mappings may change in the future; ideas and PRs are welcome.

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

