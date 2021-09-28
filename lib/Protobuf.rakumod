unit module Protobuf;

use Protobuf::Grammar;
use Protobuf::Actions;

sub parse-proto(Str $s) is export {
  my $a = Protobuf::Actions.new;
  my $g = Protobuf::Grammar.new.parse($s, actions => $a);
  return $g.made;
}

