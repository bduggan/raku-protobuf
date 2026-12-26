unit module Protobuf;

use Protobuf::Grammar;
use Protobuf::Actions;

# Parse a file; imports are found in its directory
multi sub parse-proto(IO::Path $file, :$path = $file.parent) is export {
  my $proto = parse-proto $file.slurp, :$path;
  # Its name is relative to the path, since that is how others import it.
  my $dir = $path.list.first: { $file.absolute.starts-with: .IO.absolute.IO.add('x').absolute.chop };
  $proto.file = $dir ?? $file.relative: $dir.IO.absolute !! $file.basename;
  $proto
}

# Parse a string; imports are found in one or more directories
multi sub parse-proto(Str $s, :$path = '.') is export {
  my %loaded;  # files can be imported more than once, but have only one definition

  sub parse($text) {
    Protobuf::Grammar.new.parse( $text, actions => Protobuf::Actions.new: :&load ).made
  }

  sub load($name) {
    CATCH { default { die "$name: { .message }" } }
    return %loaded{ $name } // die 'imports itself' if %loaded{ $name }:exists;
    my $file = $path.list.map( *.IO.add: $name ).first( *.f ) or return;
    %loaded{ $name } = Any;
    my $proto = parse $file.slurp;
    $proto.file = $name;
    %loaded{ $name } = $proto
  }

  parse $s
}

=begin pod

=head1 NAME

Protobuf - Read and write Google Protocol Buffers

=head1 SYNOPSIS

Start with a C<.proto> file:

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

Generate classes from it:

    $ protoc-raku generate eg/music.proto
    lib/Proto/Music.rakumod

And use them:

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

=head1 DESCRIPTION

This turns proto3 files into Raku classes, which can read and write protobuf messages.

=head1 GENERATED CLASSES

This is part of C<lib/Proto/Music.rakumod>:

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

=item C<encode> returns a C<Blob>, and C<decode> makes an object from one.

=item Attributes that are C<optional>, in a C<oneof>, or messages are undefined until they are set.  The
others have a default.  Assign C<Nil> to unset something.

=item C<release_year> is called C<release-year>.  A few names get an underscore, like C<new_>, because
they would conflict with common class methods.

=item A nested message is C<Album::Cover>.

=item A service is a role, with a method for each C<rpc>.  Streams are a C<Supply>.  There is
no networking here: write a class that does the role.

=item Received data that is not in the class is kept in C<unknown-fields>, and sent again by C<encode>.
This also goes for enum numbers without a name.

=head1 GENERATING

    protoc-raku generate [--output=lib] [--namespace=Proto] [--path=directory] files

Every C<.proto> file gets a module, named after the file: C<common/track_list.proto> becomes
C<Proto::Common::TrackList>.  Imported files are generated too.  They are found in the C<path>, which can
be repeated; by default it is where the file is.

If two modules have a class with the same name, load one of them with C<need> and use its full name, like
C<Proto::Music::Album>.

The files that come with Google's C<protoc>, like C<google/protobuf/timestamp.proto>, are not included. To
use them, add its C<include> directory to the C<path>.

=head1 LOOKING AT A PROTO

C<parse-proto> takes a file or a string, and returns a C<Protobuf::Definition>.

=begin code :lang<raku>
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
=end code

If an import cannot be found, the rest of the file still works, and C<$proto.missing> has its name.

With no other arguments than files, C<protoc-raku> lists their services.

=head1 OTHER MODULES

=item C<Protobuf::Reader> and C<Protobuf::Writer> -- the wire format, for when there is no C<.proto> file

=item C<Protobuf::Object> -- the role for messages, and C<is field>

=item C<Protobuf::Generator> -- writes the classes

=item C<Protobuf::Grammar> and C<Protobuf::Actions> -- parse a C<.proto> file

=head1 TODO

=item proto2, groups and extensions

=item gRPC

=head1 SEE ALSO

L<https://protobuf.dev/reference/protobuf/proto3-spec/>

L<https://protobuf.dev/programming-guides/encoding/>

=head1 AUTHOR

Brian Duggan (bduggan _at_ matatu.org)

=end pod
