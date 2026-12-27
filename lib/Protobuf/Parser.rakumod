unit module Protobuf::Parser;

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

# Or give its name
multi sub parse-proto(Str $name where *.ends-with('.proto'), |options) is export {
  parse-proto $name.IO, |options
}

# Parse the text of a proto; imports are found in one or more directories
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
