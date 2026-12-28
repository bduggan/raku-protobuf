unit class Protobuf::Parser;

use Protobuf::Grammar;
use Protobuf::Actions;

# Parse a file; imports are found in its directory
multi method parse-proto(IO::Path $file, :$path = $file.parent) {
  my $proto = self.parse-proto: $file.slurp, :$path;
  # Its name is relative to the path, since that is how others import it.
  my $dir = $path.list.first: { $file.absolute.starts-with: .IO.absolute.IO.add('x').absolute.chop };
  $proto.file = $dir ?? $file.relative: $dir.IO.absolute !! $file.basename;
  $proto
}

# Or give its name
multi method parse-proto(Str $name where *.ends-with('.proto'), |options) {
  self.parse-proto: $name.IO, |options
}

# Parse the text of a proto; imports are found in one or more directories
multi method parse-proto(Str $s, :$path = '.') {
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

Protobuf::Parser - Parse protobufs

=head1 DESCRIPTION

Parse protobuf definitions.

=head1 METHODS

=item parse-proto('music.proto', path => ('.'))
=item parse-proto('music.proto'.IO.slurp, path => ('.'))

Parse a proto definition.  Protos can also contain imports from other protos,
so pass a C<path> if you want to look elsewhere for the imports.

=end pod

