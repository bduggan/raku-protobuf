unit module Protobuf;

=begin pod

=head1 NAME

Protobuf - Tools for working with Google Protocol Buffers

=head1 SYNOPSIS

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

Now write another program that uses this code to encode
and decode some data:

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

=head1 DESCRIPTION

This is a collection of classes and modules for using Google Protocol Buffers, aka
protobufs.  Protobufs are a serialization format and a data description format.  The
latter comes in the form of typed class hierarchies in C<.proto> files, so they are sometimes
called "protos". Typically, the class hierarchy is used to generate code in a variety
of languages -- each language then has its own way of converting the data into whatever
types it supports.

=head1 GENERATED CLASSES

The classes that are generated look like this:

=begin code :lang<raku>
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
=end code

with types like C<Str> and C<int32>, and the trait C<is field> to describe
the protobuf index.  The protobuf serialization format is intended to be
backwards compatible, so new fields do not break deserialization of messages
that do not have those new fields.

Numbers use native types where possible: C<int32>, C<int64>, C<uint32>, C<uint64>, C<num32>
(a C<float>), and C<num64> (a C<double>).

C<Int> and C<Real> are used for maps, and for C<optional> and C<oneof> fields, since native types
always have a value.  They are also used for lists of C<uint64> and C<fixed64>.

The other options say how a number is sent, using the name of the protobuf type.  An C<Int> or C<Real>
always needs one, and so do native types that are sent in another way.  Maps have C<:key> if the keys are
numbers:

=begin code :lang<raku>
  has int32 $.offset is rw is field(6, :sint32) = 0;
  has Str %.sides{Int} is field(7, :key<int32>);
=end code

An C<Int> that is too big for its protobuf type is an error in C<encode>.  Native types with 32 bits wrap around.

These decisions may change in the future; ideas are welcome!

=head1 GENERATING

The C<protoc-raku> command can be used to generate Raku classes from proto files.

    protoc-raku generate [--output=lib] [--namespace=Proto] [--path=directory] [--replace] files

=head1 OTHER MODULES

For further fascinating reading, here are the other classes.  Note that for lightweight
serialization and deserialization (e.g. for things like mapbox vector tiles) you can just
use the reader and writer classes directly for speed and convenience.

=item L<C<Protobuf::Reader>|https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Reader.md> and L<C<Protobuf::Writer>|https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Writer.md> -- the wire format, look ma, no C<.proto> file

=item C<Protobuf::Object> -- meta object description including the C<is field> trait

=item L<C<Protobuf::Generator>|https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Generator.md> -- code generator

=item L<C<Protobuf::Parser>|https://github.com/bduggan/raku-protobuf/blob/master/docs/lib/Protobuf/Parser.md> -- for parsing, which makes use of the fun...

=item C<Protobuf::Grammar> and C<Protobuf::Actions> -- used by the parser

=head1 TODO

=item proto2, groups and extensions

=item gRPC

=head1 SEE ALSO

L<https://protobuf.dev/reference/protobuf/proto3-spec/>

L<https://protobuf.dev/programming-guides/encoding/>

=head1 AUTHOR

Brian Duggan (bduggan _at_ matatu.org)

with some help and constructive feedback from Opus 5.6

=end pod
