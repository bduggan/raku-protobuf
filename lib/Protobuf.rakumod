unit module Protobuf;

use Protobuf::Grammar;
use Protobuf::Actions;

#| Parse a file; imports are found in its directory
multi sub parse-proto(IO::Path $file, :$path = $file.parent) is export {
  parse-proto $file.slurp, :$path
}

#| Parse a string; imports are found in one or more directories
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
    %loaded{ $name } = parse $file.slurp
  }

  parse $s
}

=begin pod

=head1 NAME

Protobuf - Parse and manage Protobufs with Raku

=head1 SYNOPSIS

=begin code :lang<raku>

use Protobuf;

my $p = parse-proto("my.proto".IO.slurp);
# returns a Protobuf::Definition

for $p.services -> $svc {

  # each one is a Protobuf::Service
  say "service name: " ~ $svc.name;

  for $svc.endpoints -> $e {
    # each one is a Protobuf::Endpoint
    say " endpoint:  " ~ $e.name;

    say '  request params: ' ~ $e.request.name;
    # Requests and responses are Protobuf::Message's

    for $e.request.fields -> $f {
      # These are Protobuf::Field's
      say '   name : ' ~ $f.name;
      # Note that type can be a string or a Protobuf::Message
      say '   type : ' ~ $f.type;
    }
    say '  response params: ' ~ $e.response.name;
    for $e.response.fields -> $f {
      say '   name : ' ~ $f.name;
      say '   type : ' ~ $f.type;
    }
  }
}

=end code

=head1 DESCRIPTION

This package contains utilities for managing protobufs with Raku.

Current contents:

=item Protobuf::Grammar -- parse a protobuf file

=item Protobuf::Actions -- generate a representation from a grammar

=item Protobuf -- provides C<parse-proto> for combining the above

=item protoc.raku -- cli to parse a proto from the command line

There are a few other little classes like Protobuf::Definition,
Protobuf::Service, etc which comprise the structure that is
built by Protobuf::Actions.

=head1 TODO

=item Generate code from a proto

=item A bunch of details in the grammar

=head1 SEE ALSO

L<https://developers.google.com/protocol-buffers/docs/reference/proto3-spec>

=head1 AUTHOR

Brian Duggan (bduggan _at_ matatu.org)

=end pod
