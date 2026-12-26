[![Actions Status](https://github.com/bduggan/raku-protobuf/actions/workflows/linux.yml/badge.svg)](https://github.com/bduggan/raku-protobuf/actions/workflows/linux.yml)
[![Actions Status](https://github.com/bduggan/raku-protobuf/actions/workflows/macos.yml/badge.svg)](https://github.com/bduggan/raku-protobuf/actions/workflows/macos.yml)

NAME
====

Protobuf - Read and write Google Protocol Buffers

SYNOPSIS
========

Start with a `.proto` file:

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

Generate classes from it:

    $ protoc-raku generate eg/music.proto
    lib/Proto/Music.rakumod

And use them:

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

DESCRIPTION
===========

This turns proto3 files into Raku classes, which can read and write protobuf messages.

GENERATED CLASSES
=================

This is part of `lib/Proto/Music.rakumod`:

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

They are ordinary classes, and can also be written by hand. The types say how to send a value: `Int32`, `SInt64`, `Fixed32`, `Float` and so on come from `Protobuf::Types`, and the others are `Str`, `Bool`, `Blob`, enums and other messages.

  * `encode` returns a `Blob`, and `decode` makes an object from one.

  * Attributes that are `optional`, in a `oneof`, or messages are undefined until they are set. The others have a default. Assign `Nil` to unset something.

  * `release_year` is called `release-year`. A few names get an underscore, like `new_`, because they would hide something that every class needs.

  * A nested message is `Album::Cover`.

  * A service is a role, with a method for each `rpc`. Streams are a `Supply`. There is no networking here: write a class that does the role.

  * Received data that is not in the class is kept in `unknown-fields`, and sent again by `encode`. This also goes for enum numbers without a name.

GENERATING
==========

    protoc-raku generate [--output=lib] [--namespace=Proto] [--path=directory] files

Every `.proto` file gets a module, named after the file: `common/track_list.proto` becomes `Proto::Common::TrackList`. Imported files are generated too. They are found in the `path`, which can be repeated; by default it is where the file is.

If two modules have a class with the same name, load one of them with `need` and use its full name, like `Proto::Music::Album`.

The files that come with Google's `protoc`, like `google/protobuf/timestamp.proto`, are not included. To use them, add its `include` directory to the `path`.

LOOKING AT A PROTO
==================

`parse-proto` takes a file or a string, and returns a `Protobuf::Definition`.

```raku
use Protobuf;

my $proto = parse-proto 'eg/music.proto'.IO;

for $proto.services -> $service {
  say $service.name;
  say "  { .name } takes { .request } and returns { .response }" for $service.endpoints;
}
# Library
#   Find takes Search and returns Album

for $proto.messages -> $message {
  say $message.name;
  say "  { .number }: { .name } ({ .type })" for $message.fields;
}
# Track
#   1: name (string)
#   2: seconds (int32)
# ...
```

If an import cannot be found, the rest of the file still works, and `$proto.missing` has its name.

With no other arguments than files, `protoc-raku` lists their services.

OTHER MODULES
=============

  * `Protobuf::Reader` and `Protobuf::Writer` -- the wire format, for when there is no `.proto` file

  * `Protobuf::Object` -- the role for messages, and `is field`

  * `Protobuf::Generator` -- writes the classes

  * `Protobuf::Grammar` and `Protobuf::Actions` -- parse a `.proto` file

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

