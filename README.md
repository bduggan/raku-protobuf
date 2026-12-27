[![Actions Status](https://github.com/bduggan/raku-protobuf/actions/workflows/linux.yml/badge.svg)](https://github.com/bduggan/raku-protobuf/actions/workflows/linux.yml)
[![Actions Status](https://github.com/bduggan/raku-protobuf/actions/workflows/macos.yml/badge.svg)](https://github.com/bduggan/raku-protobuf/actions/workflows/macos.yml)

NAME
====

Protobuf - Tools for working with Google Protocol Buffers

SYNOPSIS
========

Given a a proto file like this

```proto
syntax = "proto3";
package music;
...
```

Parse it, like this:

    use Protobuf::Parser;
    my $spec = parse-proto 'music.proto';
    say $spec.dump;

Generate a client, like this:

    use Protobuf::Generator;
    my $gen = Protobuf::Generator.new;
    $gen.read-proto: 'music.proto';
    $gen.write(dir => 'lib', prefix => "Proto");
    # writes to lib/Proto/Music.rakumod

Then use that client like this, to do a roundtrip read and write:

    use Proto::Music;

    my $album = Album.new: tracks => [ { name => 'one' ... 
    my $bytes = $album.encode;
    my $copy = Album.decode: $bytes;
    say $copy.tracks[0].name;   # one

DESCRIPTION
===========

This takes proto3 files and generates Raku classes which can then read and write protobuf messages.

There are also tools here for decoding protos without .proto specs.

Here is a more complete example:

```proto
syntax = "proto3";
package music;

enum Format {
  UNKNOWN = 0;
  VINYL = 1;
  CASSETTE = 2;
}

message Track {
  string name = 1;
  int32 seconds = 2;
}

message Album {
  string title = 1;
  Format format = 2;
  repeated Track tracks = 3;
  map<string, int32> charts = 4;
  optional int32 year = 5;
}

message Search {
  string text = 1;
}

service Library {
  rpc Find (Search) returns (Album);
}
```

Then use protoc-raku to generate class files:

    $ protoc-raku generate eg/music.proto
    lib/Proto/Music.rakumod

Then use it like so:

```raku
use Proto::Music;

my $album = Album.new:
  title  => 'Blue',
  format => VINYL,
  tracks => [ Track.new(name => 'one', seconds => 61), Track.new(name => 'two') ],
  charts => { uk => 3 };

my $bytes = $album.encode;

my $copy = Album.decode: $bytes;
say $copy.tracks[0].name;   # one
```

GENERATED CLASSES
=================

This is what `lib/Proto/Music.rakumod` looks like:

```raku
our enum Format is export (:UNKNOWN(0), :VINYL(1), :CASSETTE(2));

class Album does Protobuf::Object is export {
  has Str $.title is rw is field(1) = '';
  has Format $.format is rw is field(2) = Format::UNKNOWN;
  has Track @.tracks is field(3);
  has Int32 %.charts{Str} is field(4);
  has Int32 $.year is rw is field(5, :optional);
}
```

GENERATING
==========

    protoc-raku generate [--output=lib] [--namespace=Proto] [--path=directory] files

OTHER MODULES
=============

  * `Protobuf::Reader` and `Protobuf::Writer` -- the wire format, for when there is no `.proto` file

  * `Protobuf::Object` -- the role for messages, and `is field`

  * `Protobuf::Generator` -- writes the classes

  * `Protobuf::Parser` -- for parsing, provides `parse-proto`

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

