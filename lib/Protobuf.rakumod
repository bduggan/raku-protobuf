unit module Protobuf;

=begin pod

=head1 NAME

Protobuf - Tools for working with Google Protocol Buffers

=head1 SYNOPSIS

Given a a proto file like this

  =begin code :lang<proto>
  syntax = "proto3";
  package music;
  ...
  =end code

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

=head1 DESCRIPTION

This takes proto3 files and generates Raku classes which can then read and write protobuf messages.

There are also tools here for decoding protos without .proto specs.

Here is a more complete example:

=begin code :lang<proto>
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
=end code

Then use protoc-raku to generate class files:

    $ protoc-raku generate eg/music.proto
    lib/Proto/Music.rakumod

Then use it like so:

=begin code :lang<raku>
use Proto::Music;

my $album = Album.new:
  title  => 'Blue',
  format => VINYL,
  tracks => [ Track.new(name => 'one', seconds => 61), Track.new(name => 'two') ],
  charts => { uk => 3 };

my $bytes = $album.encode;

my $copy = Album.decode: $bytes;
say $copy.tracks[0].name;   # one
=end code

=head1 GENERATED CLASSES

This is what C<lib/Proto/Music.rakumod> looks like:

=begin code :lang<raku>
our enum Format is export (:UNKNOWN(0), :VINYL(1), :CASSETTE(2));

class Album does Protobuf::Object is export {
  has Str $.title is rw is field(1) = '';
  has Format $.format is rw is field(2) = Format::UNKNOWN;
  has Track @.tracks is field(3);
  has Int32 %.charts{Str} is field(4);
  has Int32 $.year is rw is field(5, :optional);
}
=end code

=head1 GENERATING

    protoc-raku generate [--output=lib] [--namespace=Proto] [--path=directory] files

=head1 OTHER MODULES

=item C<Protobuf::Reader> and C<Protobuf::Writer> -- the wire format, for when there is no C<.proto> file

=item C<Protobuf::Object> -- the role for messages, and C<is field>

=item C<Protobuf::Generator> -- writes the classes

=item C<Protobuf::Parser> -- for parsing, provides C<parse-proto>

=item C<Protobuf::Grammar> and C<Protobuf::Actions> -- used by the parser

=head1 TODO

=item proto2, groups and extensions

=item gRPC

=head1 SEE ALSO

L<https://protobuf.dev/reference/protobuf/proto3-spec/>

L<https://protobuf.dev/programming-guides/encoding/>

=head1 AUTHOR

Brian Duggan (bduggan _at_ matatu.org)

=end pod
